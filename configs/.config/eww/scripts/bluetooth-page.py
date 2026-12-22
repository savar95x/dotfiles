#!/usr/bin/env python3
"""Bluetooth page of the control center. Talks to BlueZ over D-Bus.

bluetooth-page.py list                      state as JSON, for eww
bluetooth-page.py connect|disconnect PATH   PATH is BlueZ's id; names never reach a shell
bluetooth-page.py power

Only paired devices. Pairing a new one can need a code, so that is left to bluetui.
"""
import json, subprocess, sys, time
from gi.repository import Gio, GLib

BLUEZ = "org.bluez"
ICONS = {"audio": "\uf025", "phone": "\uf3cd", "computer": "\uf109",
         "input-gaming": "\uf11b", "input-keyboard": "\uf11c", "input-mouse": "\uf8cc"}
bus = Gio.bus_get_sync(Gio.BusType.SYSTEM)


def call(path, iface, method, args=None, timeout=5000):
    return bus.call_sync(BLUEZ, path, iface, method, args, None, 0, timeout, None).unpack()


def eww(**values):
    subprocess.run(["eww", "update", *(f"{k}={v}" for k, v in values.items())])


def notify(text):
    subprocess.run(["notify-send", "-a", "scripts", "Bluetooth", text])


def objects():
    return call("/", "org.freedesktop.DBus.ObjectManager", "GetManagedObjects")[0]


def adapter(objs):
    """The first adapter: (path, properties), or (None, {})."""
    return next(((p, i[BLUEZ + ".Adapter1"]) for p, i in objs.items() if BLUEZ + ".Adapter1" in i), (None, {}))


def state():
    out = {"on": False, "devices": []}
    try:
        objs = objects()
    except GLib.Error:
        return out  # bluetoothd is not running: same as off
    out["on"] = bool(adapter(objs)[1].get("Powered"))
    if not out["on"]:
        return out
    for path, ifaces in objs.items():
        dev = ifaces.get(BLUEZ + ".Device1")
        if not dev or not dev.get("Paired"):
            continue
        here, kind = dev.get("Connected", False), dev.get("Icon", "")
        battery = ifaces.get(BLUEZ + ".Battery1", {}).get("Percentage")
        out["devices"].append({
            "path": path,
            "name": dev.get("Alias") or dev.get("Address", ""),
            "current": here,
            "detail": "Not connected" if not here else "Connected" if battery is None
                      else f"Connected, {battery}% battery",
            "icon": next((g for k, g in ICONS.items() if kind.startswith(k)), "\uf0c1"),
        })
    out["devices"].sort(key=lambda d: (not d["current"], d["name"].lower()))
    return out


def main(cmd, path=None):
    if cmd == "list":
        print(json.dumps(state()))
        return
    if cmd == "power":
        try:
            path, props = adapter(objects())
            if path is None:
                return notify("No Bluetooth adapter found")
            value = GLib.Variant("(ssv)", (BLUEZ + ".Adapter1", "Powered", GLib.Variant("b", not props["Powered"])))
            call(path, "org.freedesktop.DBus.Properties", "Set", value)
            time.sleep(0.3)
        except GLib.Error as e:
            notify(e.message)
    elif cmd in ("connect", "disconnect"):
        eww(bluetooth_busy=path)
        try:
            call(path, BLUEZ + ".Device1", cmd.capitalize(), timeout=40000)
        except GLib.Error:
            name = next((d["name"] for d in state()["devices"] if d["path"] == path), "the device")
            notify(f"Couldn't {cmd} {name}" if cmd == "disconnect" else f"Couldn't connect to {name}")
    eww(bluetooth_busy="", bluetooth=json.dumps(state()))


main(*(sys.argv[1:] or ["list"]))
