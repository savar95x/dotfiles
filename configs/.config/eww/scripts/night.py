#!/usr/bin/env python3
"""Night light on Wayland. Started and told about changes by night.sh, which has the commands.

Stays running and glides to every new warmth. gammastep can't: for a new warmth it has to start
again, and the screen jumps. The times come from gammastep's config, so dwm follows the same ones.
It speaks wlr-gamma-control itself, over the socket, so it needs nothing but Python.
"""
import array, configparser, fcntl, math, os, select, signal, socket, struct, sys, time

HOME = os.path.expanduser("~")
STATE = os.path.join(os.environ.get("XDG_STATE_HOME") or HOME + "/.local/state", "night-light")
CONFIG = os.path.join(os.environ.get("XDG_CONFIG_HOME") or HOME + "/.config", "gammastep/config.ini")
RUN = os.environ.get("XDG_RUNTIME_DIR") or "/tmp"
DAY = 6500  # neutral
SPEED = 5  # how fast it glides: about 6 / SPEED seconds until it has arrived
FRAME = 1 / 60

# what white looks like at a temperature (green, blue; red is always full), as in redshift
WHITE = {1000: (.182, 0), 1500: (.423, 0), 2000: (.544, .087), 2500: (.644, .288), 3000: (.720, .429),
         3500: (.780, .546), 4000: (.829, .648), 4500: (.869, .737), 5000: (.902, .815), 5500: (.939, .881),
         6000: (.971, .943), 6500: (1, 1)}


def white(temp):
    low = min(int(temp // 500) * 500, 6000)
    part = (temp - low) / 500
    return [1] + [a + (b - a) * part for a, b in zip(WHITE[low], WHITE[low + 500])]


def times():
    """dawn and dusk, each from and to, in minutes"""
    ini = configparser.ConfigParser()
    try:
        ini.read(CONFIG)
        return [[int(h) * 60 + int(m) for h, m in (t.split(":") for t in ini["general"][k].split("-"))]
                for k in ("dawn-time", "dusk-time")]
    except (configparser.Error, KeyError, ValueError):
        return [[360, 420], [1140, 1260]]


def night_now():
    """0 by day, 1 at night, in between at dawn and dusk"""
    t = time.localtime()
    now = t.tm_hour * 60 + t.tm_min + t.tm_sec / 60
    ramp = lambda a, b: min(max((now - a) / max(b - a, 1), 0), 1)
    dawn, dusk = times()
    return max(1 - ramp(*dawn), ramp(*dusk))


class Screens:
    """The Wayland side: one gamma control for every output"""

    def __init__(self):
        name = os.environ.get("WAYLAND_DISPLAY", "wayland-0")
        self.sock = socket.socket(socket.AF_UNIX)
        self.sock.connect(os.path.join(RUN, name))
        self.last, self.data = 2, b""
        self.manager, self.outputs = None, {}  # name -> its id
        self.controls, self.sizes, self.retry = {}, {}, {}  # control -> output name, its size; output name -> when
        self.shown = None
        self.send(1, 1, struct.pack("=I", 2))  # get_registry
        self.waiting = self.new()  # sync: its answer comes after all outputs
        self.send(1, 0, struct.pack("=I", self.waiting))
        while self.waiting:
            self.read()
        if not self.manager:
            sys.exit("no wlr-gamma-control here")

    def new(self):
        self.last += 1
        return self.last

    def send(self, obj, op, args=b"", fds=()):
        msg = struct.pack("=II", obj, (8 + len(args)) << 16 | op) + args
        socket.send_fds(self.sock, [msg], fds)

    def bind(self, name, kind, version):
        s = kind.encode() + b"\0"
        new = self.new()
        self.send(2, 0, struct.pack("=II", name, len(s)) + s + b"\0" * (-len(s) % 4) + struct.pack("=II", version, new))
        return new

    def control(self, name):
        new = self.new()
        self.send(self.manager, 0, struct.pack("=II", new, self.outputs[name]))
        self.controls[new] = name

    def drop(self, control):
        self.send(control, 1)
        self.sizes.pop(control, None)
        return self.controls.pop(control)

    def read(self):
        got = self.sock.recv(65536)
        if not got:
            sys.exit()  # the compositor is gone
        self.data += got
        while len(self.data) >= 8:
            obj, word = struct.unpack_from("=II", self.data)
            size = word >> 16
            if len(self.data) < size:
                break
            self.event(obj, word & 0xFFFF, self.data[8:size])
            self.data = self.data[size:]

    def event(self, obj, op, args):
        first = struct.unpack_from("=I", args)[0] if len(args) >= 4 else 0
        if obj == 1 and op == 0:
            sys.exit(f"wayland: {args[12:].decode(errors='replace')}")
        elif obj == 2 and op == 0:
            length = struct.unpack_from("=I", args, 4)[0]
            kind = args[8:8 + length - 1].decode()
            if kind == "zwlr_gamma_control_manager_v1":
                self.manager = self.bind(first, kind, 1)
                for name in self.outputs:
                    self.control(name)
            elif kind == "wl_output":
                self.outputs[first] = self.bind(first, kind, 1)
                if self.manager:
                    self.control(first)
        elif obj == 2 and op == 1 and first in self.outputs:  # unplugged
            del self.outputs[first]
            self.retry.pop(first, None)
            for c in [c for c, name in self.controls.items() if name == first]:
                self.drop(c)
        elif obj in self.controls and op == 0:
            self.sizes[obj] = first
            if self.shown:
                self.paint(obj, self.shown)
        elif obj in self.controls and op == 1:  # taken by another program: ask again later
            self.retry[self.drop(obj)] = time.monotonic() + 5
        elif obj == self.waiting:
            self.waiting = None

    def again(self):
        for name in [n for n, at in self.retry.items() if at <= time.monotonic()]:
            del self.retry[name]
            self.control(name)

    def paint(self, control, colour):
        size = self.sizes[control]
        table = array.array("H")
        for part in colour:
            step = 65535 * part / max(size - 1, 1)
            table.extend([int(i * step) for i in range(size)])
        fd = os.memfd_create("night")
        try:
            os.write(fd, table.tobytes())
            self.send(control, 0, fds=[fd])
        finally:
            os.close(fd)

    def show(self, temp):
        colour = white(temp)
        if colour != self.shown:
            self.shown = colour
            for control in list(self.sizes):
                self.paint(control, colour)


def main():
    # changes arrive as a signal, which has to wake up select
    wake, waker = socket.socketpair()
    wake.setblocking(False)
    waker.setblocking(False)
    signal.set_wakeup_fd(waker.fileno(), warn_on_full_buffer=False)
    signal.signal(signal.SIGUSR1, lambda *_: None)

    # one at a time. night.sh only signals the number in here while the lock is held
    lock = open(os.path.join(RUN, "night-light.pid"), "a+")
    for _ in range(25):
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            break
        except OSError:
            time.sleep(0.02)
    else:
        sys.exit()
    lock.truncate(0)
    lock.write(str(os.getpid()))
    lock.flush()

    screens = Screens()
    mode, warmth = "auto", 83
    # In mireds, 1000000 / temperature: equal steps look equal. A spring, so a new goal halfway
    # there (a slider being dragged) bends the movement and never breaks it.
    at = goal = 1e6 / DAY
    speed, before = 0, time.monotonic()
    while True:
        try:
            with open(STATE) as f:
                m, w = f.read().split()
                mode, warmth = m, min(max(int(w), 0), 100)
        except (OSError, ValueError):
            pass  # none yet
        night = {"off": 0, "on": 1}.get(mode)
        if night is None:
            night = night_now()
        goal = 1e6 / (DAY + (6000 - warmth * 40 - DAY) * night)

        now = time.monotonic()
        step, before = min(now - before, 2 * FRAME), now
        off = at - goal
        pull = (speed + SPEED * off) * step
        fade = math.exp(-SPEED * step)
        at, speed = goal + (off + pull) * fade, (speed - SPEED * pull) * fade
        moving = abs(at - goal) > 0.05 or abs(speed) > 0.05
        if not moving:
            at, speed = goal, 0
        screens.show(1e6 / at)

        screens.again()
        rest = FRAME if moving else 5 if mode == "auto" or screens.retry else None
        ready = select.select([screens.sock, wake], [], [], rest)[0]
        if wake in ready:
            wake.recv(4096)
        if screens.sock in ready:
            screens.read()


main()
