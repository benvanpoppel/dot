#!/usr/bin/env python3
# test/mail/fake_himalaya.py - a stand-in for Himalaya, for the tests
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

# Notes each command it's given (FAKE_HIMALAYA_LOG, a line of JSON each:
# the arguments after --json) and lists the same three messages whatever
# is done to them: enough to check what Dot asks of Himalaya.
import json, os, sys

args = sys.argv[1:]
args = args[args.index("--json") + 1:] if "--json" in args else args
log = os.environ.get("FAKE_HIMALAYA_LOG")
if log:
    with open(log, "a") as f:
        f.write(json.dumps(args) + "\n")

def env(i, subject, seen, flagged=False):
    flags = ([{"iana": "seen"}] if seen else []) + ([{"iana": "flagged"}] if flagged else [])
    return {"id": str(i), "subject": subject, "flags": flags,
            "from": [{"name": "Ada", "email": "ada@example.org"}],
            "date": "2026-11-29T09:00:00+11:00"}

if args[:2] in (["envelope", "list"], ["envelope", "search"]):
    print(json.dumps({"envelopes": [env(3, "Lunch", False), env(2, "Plans", True, True),
                                    env(1, "Hello", True)]}))
elif args[:2] == ["mailbox", "list"]:
    print(json.dumps({"mailboxes": [{"id": "INBOX", "name": "Inbox"},
                                    {"id": "Archive", "name": "Archive"}]}))
