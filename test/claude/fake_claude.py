#!/usr/bin/env python3
# test/claude/fake_claude.py - a stand-in for Claude Code, for the tests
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

"""Stands in for Claude Code in the tests: reads what was said on its
input, a message a line as `--input-format stream-json` has it, and
prints the events `claude -p --output-format stream-json` would, a line
each. What it does depends on what was said. Like Claude Code, it ends
only when its input is closed."""
import json, os, sys, time

args = sys.argv[1:]
log = os.environ.get("FAKE_CLAUDE_LOG")

def hear():
    """The next message on its input, or None when it's closed."""
    line = sys.stdin.readline()
    if not line:
        return None
    content = json.loads(line)["message"]["content"]
    return (content if isinstance(content, str) else json.dumps(content)).strip()

said = hear() or ""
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

def ask_permission(tool_name, inp):
    """Ask the --permission-prompt-tool, as Claude Code does: start its
    MCP server from --mcp-config, then call the tool. The decision, as
    a dict, or None if there is no tool."""
    import subprocess
    if "--permission-prompt-tool" not in args:
        return None
    name = args[args.index("--permission-prompt-tool") + 1]
    _, server_name, tool_name_mcp = name.split("__", 2)
    config = json.loads(args[args.index("--mcp-config") + 1])
    server = config["mcpServers"][server_name]
    env = dict(os.environ)
    env.update(server.get("env", {}))
    p = subprocess.Popen([server["command"]] + server.get("args", []), env=env,
                         stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
    def rpc(msg):
        p.stdin.write(json.dumps(msg) + "\n")
        p.stdin.flush()
        if "id" in msg:
            return json.loads(p.stdout.readline())
    rpc({"jsonrpc": "2.0", "id": 1, "method": "initialize",
         "params": {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "fake", "version": "1"}}})
    rpc({"jsonrpc": "2.0", "method": "notifications/initialized"})
    tools = rpc({"jsonrpc": "2.0", "id": 2, "method": "tools/list"})["result"]["tools"]
    assert any(t["name"] == tool_name_mcp for t in tools)
    res = rpc({"jsonrpc": "2.0", "id": 3, "method": "tools/call",
               "params": {"name": tool_name_mcp,
                          "arguments": {"tool_name": tool_name, "input": inp, "tool_use_id": "t9"}}})
    p.stdin.close()
    p.wait()
    decision = json.loads(res["result"]["content"][0]["text"])
    if log:
        with open(log, "a") as f:
            f.write(json.dumps({"decision": decision}) + "\n")
    return decision

if said == "ask":
    inp = {"command": "rm -r build", "description": "Clean up"}
    decision = ask_permission("Bash", inp)
    denials = []
    if decision and decision["behavior"] == "allow":
        tool("Bash", decision["updatedInput"])
        text("Cleaned up.")
    else:
        denials = [{"tool_name": "Bash", "tool_input": inp}]
        text("I wasn't allowed to clean up.")
    out({"type": "result", "subtype": "success", "is_error": False, "result": "done",
         "session_id": session, "num_turns": 1, "permission_denials": denials})
elif said == "give":
    folder = args[args.index("--add-dir") + 1]
    with open(os.path.join(folder, "jeeves.txt"), "w") as fh:
        fh.write("What ho!")
    os.symlink("/etc/hostname", os.path.join(folder, "link.txt"))
    text("It's in `jeeves.txt`.")
    out({"type": "result", "subtype": "success", "is_error": False, "result": "x", "session_id": session})
elif said == "name":
    text("See `plan.txt:2`, or the word plan alone.\n\nBoth `plan.txt` and `sub/more.txt` on a line.\n\n```\n"
         + os.getcwd() + "/sub/more.txt\nnot a file\n```\n\nAnd `gone.txt`.")
    out({"type": "result", "subtype": "success", "is_error": False, "result": "x", "session_id": session})
elif said == "slow":
    text("Thinking about it.")
    time.sleep(60)
elif said == "wait":
    # Works until told something by the way, and takes it in.
    text("Working on it.")
    aside = hear()
    if log:
        with open(log, "a") as f:
            f.write(json.dumps({"aside": aside}) + "\n")
    text("Noted: " + str(aside))
    out({"type": "result", "subtype": "success", "is_error": False, "result": "x", "session_id": session})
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

# Anything more that comes is ignored; it ends when its input closes.
while hear() is not None:
    pass
