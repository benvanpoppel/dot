#!/usr/bin/env python3
# tools/keychron-nkro.py - turn on N-key rollover in a QMK/VIA keyboard
# (a Keychron's, say), through VIA's raw HID channel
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

#   sudo python3 tools/keychron-nkro.py probe     read only: protocol, layers, where N is
#   sudo python3 tools/keychron-nkro.py on        make N "NKRO on" in the base layers
#   (press N once)
#   sudo python3 tools/keychron-nkro.py restore   put N back
#
# QMK's NKRO setting is kept in the keyboard's EEPROM, so once on it
# stays on. Only the keys that hold N in a base layer are touched, and
# restore puts back exactly what was there (saved in a file beside this
# one). A Keychron's factory reset undoes everything.

import glob, json, os, sys

STATE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "keychron-nkro-saved.json")
KC_N = 0x0011
NKRO_ON = 0x7011        # QK_MAGIC_NKRO_ON, QMK keycodes for VIA protocol 12 and later
MAX_ROWS, MAX_COLS = 8, 24


def via_device():
    """The hidraw node whose report descriptor is VIA's (usage page 0xFF60, usage 0x61)."""
    for h in sorted(glob.glob("/sys/class/hidraw/hidraw*")):
        desc = open(os.path.join(h, "device/report_descriptor"), "rb").read()
        if desc.startswith(bytes([0x06, 0x60, 0xFF, 0x09, 0x61])):
            name = ""
            for line in open(os.path.join(h, "device/uevent")):
                if line.startswith("HID_NAME="):
                    name = line.strip().split("=", 1)[1]
            return "/dev/" + os.path.basename(h), name
    sys.exit("no VIA keyboard found")


def command(fd, *data):
    """Send one VIA command (32 bytes, report ID 0 in front) and read the reply."""
    msg = bytes(data) + bytes(32 - len(data))
    os.write(fd, b"\x00" + msg)
    reply = os.read(fd, 32)
    return reply


def keycode(fd, layer, row, col):
    r = command(fd, 0x04, layer, row, col)
    return (r[4] << 8) | r[5]


def set_keycode(fd, layer, row, col, kc):
    command(fd, 0x05, layer, row, col, kc >> 8, kc & 0xFF)


def main():
    action = sys.argv[1] if len(sys.argv) > 1 else "probe"
    path, name = via_device()
    fd = os.open(path, os.O_RDWR)
    r = command(fd, 0x01)
    protocol = (r[1] << 8) | r[2]
    layers = command(fd, 0x11)[1]
    print(f"{name} at {path}: VIA protocol {protocol}, {layers} layers")
    if protocol < 12:
        sys.exit("this script knows only VIA protocol 12 and later's keycodes; stopping")

    if action == "probe" or action == "on":
        found = []
        for layer in range(layers):
            for row in range(MAX_ROWS):
                for col in range(MAX_COLS):
                    if keycode(fd, layer, row, col) == KC_N:
                        found.append([layer, row, col])
        print("N is at (layer, row, column):", ", ".join(map(str, found)) or "nowhere")
        if action == "on":
            if not found:
                sys.exit("no N key found; nothing changed")
            if os.path.exists(STATE):
                sys.exit(f"{STATE} exists already: run restore first; nothing changed")
            json.dump({"device": name, "keys": found, "keycode": KC_N}, open(STATE, "w"))
            for layer, row, col in found:
                set_keycode(fd, layer, row, col, NKRO_ON)
                if keycode(fd, layer, row, col) != NKRO_ON:
                    print(f"warning: layer {layer} row {row} column {col} didn't take")
            print("N is now 'NKRO on': press N once, then run: sudo python3 tools/keychron-nkro.py restore")

    elif action == "restore":
        if not os.path.exists(STATE):
            sys.exit("nothing saved to restore")
        saved = json.load(open(STATE))
        for layer, row, col in saved["keys"]:
            set_keycode(fd, layer, row, col, saved["keycode"])
            ok = keycode(fd, layer, row, col) == saved["keycode"]
            print(f"layer {layer} row {row} column {col}: {'N again' if ok else 'NOT restored'}")
        os.remove(STATE)
    else:
        sys.exit("usage: keychron-nkro.py probe | on | restore")


if __name__ == "__main__":
    main()
