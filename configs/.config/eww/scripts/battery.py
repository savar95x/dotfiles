#!/usr/bin/env python3
"""The battery and memory panel, as JSON for eww.

battery.py       what the apps use is measured over the last seconds
battery.py now   for the moment the panel opens: answers at once, with the average since the
                 panel was last open (or since the computer started). Never an empty list.
"""
import glob, json, os, sys, time

SNAPSHOT = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "eww-apps-cpu")
GENERIC = ("python", "node", "bash", "sh", "perl", "ruby", "wine")  # these run something else, name that

PAGE = os.sysconf("SC_PAGE_SIZE")
memory = {}  # app: bytes of its own


def cpu_times():
    """Ticks used so far: ({"pid": [app, ticks]}, all cores together). Fills "memory" on the way."""
    apps = {}
    memory.clear()
    for stat in glob.glob("/proc/[0-9]*/stat"):
        try:
            with open(stat) as f:
                head, tail = f.read().rsplit(")", 1)
            comm, fields = head.split("(", 1)[1], tail.split()
            pid = stat.split("/")[2]
            try:  # helper processes of a browser share its executable
                app = os.path.basename(os.readlink(f"/proc/{pid}/exe")).removesuffix(" (deleted)")
            except OSError:
                app = comm
            if app.startswith(GENERIC) or app[:1].isdigit():  # or a version number
                app = comm
            apps[pid] = [app, int(fields[11]) + int(fields[12])]
            # without what it shares, or the many processes of a browser would count that many times
            with open(f"/proc/{pid}/statm") as f:
                resident, shared = map(int, f.read().split()[1:3])
            memory[app] = memory.get(app, 0) + (resident - shared) * PAGE
        except (OSError, IndexError):
            continue  # it ended meanwhile
    with open("/proc/stat") as f:
        return apps, sum(map(int, f.readline().split()[1:9]))


def cpu_use(at_once):
    """{app: percent}, per core like top: one fully busy core is 100%."""
    try:
        with open(SNAPSHOT) as f:
            when, before, total_before, known = json.load(f)
    except (OSError, ValueError):
        when, before, total_before, known = 0, {}, 0, {}  # everything since the start
    age = time.time() - when
    if age < 1:  # too short to say anything
        if at_once and known:
            return known
        time.sleep(1 - age)
    after, total = cpu_times()

    used = {}
    for pid, (app, ticks) in after.items():
        if pid != str(os.getpid()):
            used[app] = used.get(app, 0) + max(0, ticks - before.get(pid, [app, 0])[1])
    scale = 100 * os.cpu_count() / max(1, total - total_before)
    known = {app: ticks * scale for app, ticks in used.items()}

    with open(SNAPSHOT + ".new", "w") as f:
        json.dump([time.time(), after, total, known], f)
    os.replace(SNAPSHOT + ".new", SNAPSHOT)
    return known


def apps_and_memory(at_once):
    cpu = cpu_use(at_once)
    if not memory:
        cpu_times()
    with open("/proc/meminfo") as f:
        info = {line.split(":")[0]: int(line.split()[1]) * 1024 for line in f}
    total, used, gb = info["MemTotal"], info["MemTotal"] - info["MemAvailable"], 1024 ** 3

    # the ones that weigh most on either: a whole core counts as much as all of the memory
    top = sorted(memory, key=lambda app: -(cpu.get(app, 0) / 100 + memory[app] / total))[:4]
    rows = []
    for app in top:
        percent, size = cpu.get(app, 0), memory[app]
        rows.append({"name": app, "cpu": f"{percent:.0f}%" if percent >= 0.5 else "0%",
                     "memory": f"{size / gb:.1f} GB" if size >= 0.95 * gb else f"{size / 1024 ** 2:.0f} MB"})
    return {"apps": rows, "memory": {
        "percent": round(100 * used / total),
        "detail": f"{used / gb:.1f} of {total / gb:.0f} GB used",
        "state": "low" if used > 0.9 * total else "",
    }}


def duration(hours):
    minutes = round(hours * 60)
    return f"{minutes // 60} h {minutes % 60} min" if minutes >= 60 else f"{minutes} min"


def state():
    path = next(iter(sorted(glob.glob("/sys/class/power_supply/BAT*"))), None)
    if not path:
        return {"percent": 0, "icon": "\uf244", "detail": "No battery", "state": "", "facts": []}

    def read(name):
        try:
            with open(os.path.join(path, name)) as f:
                return f.read().strip()
        except OSError:
            return "0"

    status, percent = read("status"), int(read("capacity"))
    now, full, design, watts = (int(read(n)) / 1e6 for n in ("energy_now", "energy_full", "energy_full_design", "power_now"))

    if status == "Discharging":
        detail = f"Empty in {duration(now / watts)}" if watts else "On battery"
        icon = "\uf244" if percent <= 14 else "\uf242" if percent < 60 else "\uf240"
    else:
        icon = "\uf0e7"
        detail = f"Full in {duration((full - now) / watts)}" if status == "Charging" and watts else \
                 "Charging" if status == "Charging" else "Full" if status == "Full" else "Plugged in, not charging"

    facts = [{"name": "Charging" if status == "Charging" else "Using", "value": f"{watts:.1f} W"}]
    if design:
        facts.append({"name": "Health", "value": f"{100 * full / design:.0f}%"})
    if read("cycle_count") != "0":
        facts.append({"name": "Cycles", "value": read("cycle_count")})
    # same limit as "critical" in the bar
    low = status == "Discharging" and percent <= 14
    return {"percent": percent, "icon": icon, "detail": detail, "state": "low" if low else "", "facts": facts}


print(json.dumps({**state(), **apps_and_memory(sys.argv[1:] == ["now"])}))
