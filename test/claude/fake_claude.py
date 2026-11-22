#!/usr/bin/env python3
"""Stands in for Claude Code in the tests: reads what was said on its
input and prints the events `claude -p --output-format stream-json`
would, a line each. What it does depends on what was said."""
import json, os, sys, time

said = sys.stdin.read().strip()
args = sys.argv[1:]
log = os.environ.get("FAKE_CLAUDE_LOG")
if log:
    with open(log, "a") as f:
        f.write(json.dumps({"args": args, "said": said, "cwd": os.getcwd()}) + "\n")

session = args[args.index("--resume") + 1] if "--resume" in args else "sess-1"

def out(ev):
    sys.stdout.write(json.dumps(ev) + "\n")
    sys.stdout.flush()

def text(t, parent=None):
    out({"type": "assistant", "parent_tool_use_id": parent, "session_id": session,
         "message": {"role": "assistant", "content": [{"type": "text", "text": t}]}})

def tool(name, inp):
    out({"type": "assistant", "parent_tool_use_id": None, "session_id": session,
         "message": {"role": "assistant", "content": [{"type": "tool_use", "id": "t1", "name": name, "input": inp}]}})
    out({"type": "user", "session_id": session,
         "message": {"role": "user", "content": [{"type": "tool_result", "tool_use_id": "t1", "content": "ok"}]}})

if said == "crash":
    sys.stderr.write("Invalid API key · Please run /login\n")
    sys.exit(1)

out({"type": "system", "subtype": "init", "session_id": session, "model": "fake", "cwd": os.getcwd(), "tools": []})

if said == "slow":
    text("Thinking about it.")
    time.sleep(60)
elif said == "deny":
    text("I tried to push.")
    out({"type": "result", "subtype": "success", "is_error": False, "result": "I tried to push.",
         "session_id": session, "num_turns": 1,
         "permission_denials": [{"tool_name": "Bash", "tool_input": {"command": "git push"}}]})
else:
    text("# Plan\n\nHello **there**, about: " + said + "\n\n- one\n- two\n\nUse `buffer/goto` for that.")
    text("a helper's own words", parent="t0")
    tool("Bash", {"command": "make test", "description": "Run the tests"})
    text("Done.")
    out({"type": "result", "subtype": "success", "is_error": False, "result": "Done.",
         "session_id": session, "num_turns": 2, "total_cost_usd": 0.01, "permission_denials": []})
