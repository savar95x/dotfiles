#!/usr/bin/env python3
"""Wifi page of the control center. Talks to iwd over D-Bus.

wifi-page.py list            state as JSON, for eww
wifi-page.py connect PATH    PATH is iwd's id for a network; names never reach a shell
wifi-page.py disconnect | scan | power
"""
import json, subprocess, sys, time
from gi.repository import Gio, GLib

IWD = "net.connman.iwd"
bus = Gio.bus_get_sync(Gio.BusType.SYSTEM)


def call(path, iface, method, args=None, timeout=5000):
    return bus.call_sync(IWD, path, iface, method, args, None, 0, timeout, None).unpack()


def eww(**values):
    subprocess.run(["eww", "update", *(f"{k}={v}" for k, v in values.items())])


def objects():
    return call("/", "org.freedesktop.DBus.ObjectManager", "GetManagedObjects")[0]


def device(objs):
    """The first wifi device: (path, properties), or (None, {})."""
    return next(((p, i[IWD + ".Device"]) for p, i in objs.items() if IWD + ".Device" in i), (None, {}))


def state():
    out = {"on": False, "scanning": False, "networks": []}
    try:
        objs = objects()
        dev, props = device(objs)
        station = objs.get(dev, {}).get(IWD + ".Station")
        out["on"] = bool(props.get("Powered") and station is not None)
        if not out["on"]:
            return out
        out["scanning"] = station.get("Scanning", False)
        current, status = station.get("ConnectedNetwork"), station.get("State")
        for path, dbm in call(dev, IWD + ".Station", "GetOrderedNetworks")[0]:
            net = objs.get(path, {}).get(IWD + ".Network")
            if not net:
                continue
            here, dbm = path == current, dbm / 100
            saved, is_open = "KnownNetwork" in net, net["Type"] == "open"
            out["networks"].append({
                "path": path,
                "name": net["Name"],
                "current": here,
                "detail": ("Connecting…" if status == "connecting" else "Connected") if here
                          else "Saved" if saved else "Open" if is_open else "Needs a password",
                "bars": 4 if dbm >= -55 else 3 if dbm >= -65 else 2 if dbm >= -75 else 1,
            })
        out["networks"].sort(key=lambda n: not n["current"])
    except GLib.Error:
        pass  # iwd is not running: same as off
    return out


def refresh():
    eww(wifi=json.dumps(state()))


def connect(path):
    net = objects().get(path, {}).get(IWD + ".Network")
    if not net:
        return refresh()
    if "KnownNetwork" not in net and net["Type"] != "open":
        # needs a password: impala can ask for it, a panel without keyboard focus can't
        subprocess.run(["scripts/control_center", "close"])
        subprocess.Popen(["st", "-c", "floating", "-g", "80x20", "-e", "impala"], start_new_session=True)
        return
    eww(wifi_busy=path)
    try:
        call(path, IWD + ".Network", "Connect", timeout=40000)
    except GLib.Error:
        subprocess.run(["notify-send", "-a", "scripts", "Wifi", "Couldn't connect to " + net["Name"]])
    eww(wifi_busy="", wifi=json.dumps(state()))


def main(cmd, *args):
    if cmd == "list":
        print(json.dumps(state()))
    elif cmd == "connect":
        connect(*args)
    else:
        dev, props = device(objects())
        try:
            if cmd == "disconnect":
                call(dev, IWD + ".Station", "Disconnect")
            elif cmd == "scan":
                call(dev, IWD + ".Station", "Scan")
            elif cmd == "power":
                value = GLib.Variant("(ssv)", (IWD + ".Device", "Powered", GLib.Variant("b", not props["Powered"])))
                call(dev, "org.freedesktop.DBus.Properties", "Set", value)
                time.sleep(0.3)
        except GLib.Error as e:
            if "Busy" not in e.message and "InProgress" not in e.message:
                subprocess.run(["notify-send", "-a", "scripts", "Wifi", e.message])
        refresh()


main(*(sys.argv[1:] or ["list"]))
