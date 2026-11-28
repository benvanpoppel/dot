# dot/claude-permit.janet - the helper through which Claude Code asks
# you before it acts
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

# Dot's helper for Claude Code's permission questions. Not a module of
# Dot's: Claude Code runs it, as an MCP server on its standard input and
# output, when Dot starts a turn with
#
#   --mcp-config {"mcpServers": {"dot": {... this file ...}}}
#   --permission-prompt-tool mcp__dot__permit
#
# Then, whenever Claude wants to do something its permission mode
# doesn't allow, Claude Code calls this server's one tool, permit, with
# the tool Claude wants and its input. The helper asks the Dot that
# started the turn, over the socket DOT_PERMIT_SOCKET names, and Dot
# asks you, y or n. The answer goes back to Claude Code as
#
#   {"behavior": "allow", "updatedInput": <the input, unchanged>}
#   {"behavior": "deny", "message": <why>}
#
# On the socket: one line of JSON from here, {"turn", "tool_name",
# "input"}, and one back, {"allow": true} or {"allow": false,
# "message"}. If Dot can't be reached, the answer is no.

(import ./json)

(defn- send [msg]
  (file/write stdout (json/encode msg) "\n")
  (file/flush stdout))

(defn- ask-dot
  "Dot's answer for a tool call: {:allow :message}."
  [args]
  (def path (os/getenv "DOT_PERMIT_SOCKET"))
  (def [ok res]
    (protect
      (with [conn (net/connect :unix path)]
        (:write conn (string (json/encode {:turn (os/getenv "DOT_PERMIT_TURN")
                                           :tool_name (get args :tool_name)
                                           :input (get args :input {})})
                             "\n"))
        (def got @"")
        (while (not (string/find "\n" got))
          (def chunk (:read conn 4096))
          (unless chunk (break))
          (buffer/push got chunk))
        (json/decode got))))
  (if (and ok (dictionary? res))
    res
    {:allow false :message (string "Dot couldn't be asked: " res)}))

(def- tool
  {:name "permit"
   :description "Asks the person using Dot whether Claude may use a tool."
   :inputSchema {:type "object"
                 :properties {:tool_name {:type "string"}
                              :input {:type "object"}
                              :tool_use_id {:type "string"}}
                 :required ["tool_name" "input"]}})

(defn- reply [id result] {:jsonrpc "2.0" :id id :result result})

(defn- call [args]
  (def answer (ask-dot args))
  (def decision
    (if (answer :allow)
      {:behavior "allow" :updatedInput (get args :input {})}
      {:behavior "deny" :message (get answer :message "The person using Dot said no.")}))
  {:content [{:type "text" :text (json/encode decision)}]})

(defn main [&]
  (while true
    (def line (file/read stdin :line))
    (unless line (break))
    (def [ok msg] (protect (json/decode line)))
    # Only requests have an id; notifications need no answer.
    (when (and ok (dictionary? msg) (not (nil? (msg :id))))
      (def id (msg :id))
      (send
        (case (msg :method)
          "initialize"
          (reply id {:protocolVersion (get-in msg [:params :protocolVersion] "2025-06-18")
                     :capabilities {:tools {}}
                     :serverInfo {:name "dot" :version "1"}})
          "tools/list" (reply id {:tools [tool]})
          "tools/call" (reply id (call (get-in msg [:params :arguments] {})))
          "ping" (reply id {})
          {:jsonrpc "2.0" :id id
           :error {:code -32601 :message (string "no method " (msg :method))}})))))
