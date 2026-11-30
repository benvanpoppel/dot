#!/usr/bin/env python3
# test/devices/fake_nmcli.py - a stand-in for nmcli, for the tests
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

# Keeps what it's told in FAKE_NMCLI_STATE, and logs its arguments and
# its input apart, so a test can tell which a passphrase came in.
import json, os, sys

state_file = os.environ["FAKE_NMCLI_STATE"]
try:
    st = json.load(open(state_file))
except OSError:
    st = {"saved": {"11111111-1111-1111-1111-111111111111": "Home"}, "joined": "Home", "radio": "enabled", "log": []}
a = sys.argv[1:]
inp = sys.stdin.read() if "edit" in a else ""
st["log"].append({"args": a, "input": inp})
NEW = "22222222-2222-2222-2222-222222222222"
out, code = "", 0
def ident(): return a[a.index("uuid") + 1]
if a[-2:] == ["radio", "wifi"]:
    out = st["radio"]
elif "radio" in a:
    st["radio"] = "enabled" if a[-1] == "on" else "disabled"
elif "list" in a and "wifi" in a:
    if st["radio"] == "enabled":
        for sig, sec, ssid in [(90, "WPA2", "Home"), (60, "WPA2", "Home"), (70, "WPA2", "Caf\\:e"), (40, "", "Free"),
                               (30, "WPA2 802.1X", "Work"), (20, "WPA2", "")]:
            out += "%s:%d:%s:%s\n" % ("*" if ssid.replace("\\:", ":") == st["joined"] and sig != 60 else " ", sig, sec, ssid)
elif "add" in a:
    st["saved"][NEW] = a[a.index("ssid") + 1]
    out = "Connection 'x' (%s) successfully added.\n" % NEW
elif "edit" in a:
    st["pass"] = inp
elif "up" in a:
    if ident() == NEW and "wrongpass" in st.get("pass", ""):
        sys.stderr.write("Error: Connection activation failed: Secrets were required, but not provided.\n"); code = 4
    else:
        st["joined"] = st["saved"][ident()]
elif "down" in a:
    st["joined"] = None
elif "delete" in a:
    st["saved"].pop(ident(), None)
elif "-g" in a:
    out = st["saved"].get(ident(), "") + "\n"
elif "show" in a:
    out = "".join("%s:802-11-wireless\n" % u for u in st["saved"]) + "33333333-3333-3333-3333-333333333333:loopback\n"
json.dump(st, open(state_file, "w"))
sys.stdout.write(out)
sys.exit(code)
