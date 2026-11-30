#!/usr/bin/env python3
# test/devices/fake_bluetoothctl.py - a stand-in for bluetoothctl, for the tests
#
# This file is part of Dot.
#
# Dot is free software; you are free to copy and/or modify it under the
# terms of the GNU General Public License (GPL) as published by the Free
# Software Foundation - version 3 or, at your option, any later version.
#
# Dot is distributed in the hope that it will be useful, but without any
# warranty; without even the implied warranty of merchantability or
# fitness for a particular purpose. See the file COPYING for further
# details.

# Keeps its devices in FAKE_BLUETOOTH_STATE, and logs what it's asked.
import json, os, sys

state_file = os.environ["FAKE_BLUETOOTH_STATE"]
def load():
    try:
        return json.load(open(state_file))
    except OSError:
        D = lambda n, i, p, c: {"name": n, "icon": i, "paired": p, "connected": c}
        return {"power": True, "log": [], "near": {},
                "devices": {"AA:AA:AA:AA:AA:01": D("Display", "", True, True),
                            "AA:AA:AA:AA:AA:02": D("Speaker", "audio-card", True, False),
                            "AA:AA:AA:AA:AA:03": D("Keys", "input-keyboard", True, True),
                            "AA:AA:AA:AA:AA:04": D("AA-AA-AA-AA-AA-04", "", False, False),
                            "AA:AA:AA:AA:AA:05": D("Phone", "phone", False, False)}}
def save(st): json.dump(st, open(state_file, "w"))
def yn(b): return "yes" if b else "no"
def say(s): sys.stdout.write(s); sys.stdout.flush()

st = load()
a = sys.argv[1:]
st["log"].append(a); save(st)
if a[:1] == ["--agent"]:
    say("\x1b[0;94m[bluetoothctl]> \x1b[0mAgent registered\r\n")
    for line in sys.stdin:
        w = line.split()
        st = load(); st["log"].append(w); save(st)
        if w[:1] == ["pair"]:
            say("Attempting to pair with %s\r\n\x1b[0;91m[agent]\x1b[0m Confirm passkey 123456 (yes/no): " % w[1])
            if sys.stdin.readline().strip() == "yes":
                st = load(); st["devices"][w[1]]["paired"] = True; save(st)
                say("\r\nPairing successful\r\n")
            else:
                say("\r\nFailed to pair: org.bluez.Error.AuthenticationRejected\r\n")
        elif w[:1] == ["quit"]:
            break
elif a[0] == "--timeout":
    st["devices"]["AA:AA:AA:AA:AA:06"] = {"name": "Found", "icon": "audio-card", "paired": False, "connected": False}
elif a[0] == "devices":
    say("".join("Device %s %s\n" % (k, v["name"]) for k, v in st["devices"].items()))
elif a[0] == "info":
    d = st["devices"].get(a[1])
    if d: say("Device %s (public)\n\tName: %s\n\tAlias: %s\n\tIcon: %s\n\tPaired: %s\n\tTrusted: no\n\tConnected: %s\n"
              % (a[1], d["name"], d["name"], d["icon"], yn(d["paired"]), yn(d["connected"])))
    else: say("Device %s not available\n" % a[1])
elif a[0] == "show":
    say("Controller 00:00:00:00:00:00 (public)\n\tPowered: %s\n" % yn(st["power"]))
elif a[0] in ("connect", "disconnect"):
    st["devices"][a[1]]["connected"] = a[0] == "connect"
elif a[0] == "remove":
    st["devices"].pop(a[1], None)
elif a[0] == "power":
    st["power"] = a[1] == "on"
if a[:1] != ["--agent"]: save(st)
