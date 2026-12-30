# test/12-claude.janet - tests: talking with Claude, against a stand-in
# for Claude Code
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

# Tests: talking with Claude, against a stand-in for Claude Code.

(import spork/sh)
(import ../dot/cells)
(import ../dot/key)
(import ../dot/display)
(import ../dot/buffer)
(import ../dot/render)
(import ../dot/commands :prefix "")
(import ../dot/tables)
(import ../dot/formats)
(import ../dot/customise)
(import ../dot/janet)
(import ../dot/files)
(import ../dot/archives)
(import ../dot/document)
(import ../dot/places)
(import ../dot/writing)
(import ../dot/shell)
(import ../dot/mail)
(import ../dot/json)
(import ../dot/settings)
(import ../dot/config)
(import ../dot/native)
(use ./helpers)
(import ../dot/paths)
(import ../dot/claude)
(import ../dot/hooks)

(print "-- claude")

(def fake (string (os/cwd) "/test/claude/fake_claude.py"))
(def fake-log (string (os/getenv "TMPDIR" "/tmp") "/dot-fake-claude.log"))
(when (os/stat fake-log) (os/rm fake-log))
(os/setenv "FAKE_CLAUDE_LOG" fake-log)
(def work (string (os/getenv "TMPDIR" "/tmp") "/dot-claude-work"))
(sh/rm work)
(os/mkdir work)

(defn logged [] (map |(json/decode $) (filter |(not (empty? $)) (string/split "\n" (string (slurp fake-log))))))
(defn lines-of [buf] (map |(native/utf8-encode $) (buf :lines)))
(defn say [braille] (send ;(type-braille braille) (typed "8")) (settle))
(defn until-idle [buf]
  (var t 0)
  (while (and (get-in buf [:claude :busy]) (< t 600)) (ev/sleep 0.01) (editor/run-posted) (++ t))
  (settle))

(let [ed (editor-with "notes")]
  (settings/set-global :claude/program fake)
  (settings/set-global :claude/folder work)
  (call-command :claude/open)
  (def buf (buffer/current))
  (check "claude/open with nothing kept starts a conversation, in a braille buffer"
         (and (= :claude (buf :mode)) (= :braille (buffer/source-format buf))
              (string/find "a new conversation, working in" (editor/message-text))))
  (say "⠓⠑⠇⠇⠕")
  (until-idle buf)
  (def ls (lines-of buf))
  (when (os/getenv "DOT_SHOW") (each l ls (print l)))
  (check "what you said is shown, marked as yours" (= "⠶⠀⠓⠑⠇⠇⠕" (in ls 0)))
  (check "the answer is shown as a document: heading, text, list"
         (and (index-of "⠠⠏⠇⠁⠝" ls)
              (some |(string/has-prefix? "⠠⠓⠑⠇⠇⠕⠀⠘⠂⠐⠮" $) ls)
              (index-of "⠸⠲⠀⠐⠕" ls) (index-of "⠸⠲⠀⠞⠺⠕" ls)))
  (check "code in it is uncontracted" (some |(string/find "⠃⠥⠋⠋⠑⠗⠸⠌⠛⠕⠞⠕" $) ls))
  (check "what Claude did is noted on a line of its own"
         (some |(and (string/has-prefix? "⠒⠀" $) (string/find "⠍⠁⠅⠑⠀⠞⠑⠌" $)) ls))
  (check "its helpers' words are left out" (not (some |(string/find "⠓⠑⠇⠏⠻" $) ls)))
  (check "the cursor is at the start of the answer"
         (= "⠠⠏⠇⠁⠝" (in ls (buf :line))))
  (check "what you were typing is still at the end, empty" (= "" (last ls)))
  (def first-call (first (logged)))
  (check "Claude Code is run in the folder, with your words on its input"
         (and (= "hello" (first-call :said)) (= (os/realpath work) (os/realpath (first-call :cwd)))
              (index-of "-p" (first-call :args)) (index-of "stream-json" (first-call :args))
              (index-of "acceptEdits" (first-call :args)) (nil? (index-of "--resume" (first-call :args)))))
  (check "spc+i says where it is working and that it waits for you"
         (and (string/find "working in" (modes/line buf)) (string/find "waiting for you, 1 answer" (modes/line buf))))
  # A second turn carries the conversation on.
  (settings/set-global :claude/allowed-tools "Bash(git *)")
  (say "⠁⠛")
  (until-idle buf)
  (def second-call (last (logged)))
  (check "the next turn resumes the same conversation"
         (and (= "again" (second-call :said))
              (= "sess-1" (get (second-call :args) (inc (index-of "--resume" (second-call :args)))))
              (= "Bash(git *)" (get (second-call :args) (inc (index-of "--allowedTools" (second-call :args)))))))
  (settings/set-global :claude/allowed-tools "")
  # A computer keyboard's Enter sends, as dot 8 does.
  (def before-enter (length (logged)))
  (key/set-keyboard-mode :typing)
  (send ;(map |{:kind :char :text (string/from-bytes $)} "Is it 9 to 5?") {:kind :key :name :enter :space false :dots 0})
  (settle)
  (until-idle buf)
  (check "Enter on a computer keyboard sends what you've typed"
         (and (= (inc before-enter) (length (logged))) (= "Is it 9 to 5?" ((last (logged)) :said))))
  (def second-start (buf :line))
  (send (chord "26"))
  (check "spc+26 goes to the answer before" (< (buf :line) second-start))
  (send (chord "35"))
  (check "spc+35 to the next" (= second-start (buf :line)))
  # Attaching files.
  (def notes (string work "/notes.txt"))
  (spit notes "line one\n```janet\n(+ 1 2)\n```\n")
  (spit (string work "/blob.bin") "a\0b")
  (call-command :claude/attach notes)
  (check "spc+m a attaches a file, and says so"
         (and (string/find "attached" (editor/message-text))
              (string/find "1 file attached" (modes/line buf))))
  (call-command :claude/attach notes)
  (check "attaching it again replaces it" (= 1 (length (get-in buf [:claude :attachments]))))
  (check "a file that isn't text is refused"
         (not (first (protect (call-command :claude/attach (string work "/blob.bin"))))))
  (check "nor one that isn't there"
         (not (first (protect (call-command :claude/attach (string work "/nothing.txt"))))))
  (say "⠇⠕⠕⠅")
  (until-idle buf)
  (def attach-call (last (logged)))
  (check "it goes after what you said, whole, fenced past its own backticks"
         (and (string/has-prefix? "look\n\nAttached file: " (attach-call :said))
              (string/find (string notes "\n\n````\nline one\n```janet\n(+ 1 2)\n```\n````") (attach-call :said))))
  (check "the conversation notes it, not its text"
         (and (find |(and (= ($ :who) :note) (string/has-prefix? "attached: " ($ :text))) (get-in buf [:claude :entries]))
              (find |(and (= ($ :who) :you) (= ($ :text) "look")) (get-in buf [:claude :entries]))))
  (check "and it goes only once" (and (empty? (get-in buf [:claude :attachments]))
                                     (not (string/find "attached" (modes/line buf)))))
  # Print pasted in among what you type: shown in computer braille, sent as it is.
  (buffer/insert-string buf "Error: `filter` at line 10")
  (check "print pasted into the conversation shows in computer braille"
         (deep= (seq [d :in (get (native/louis-translate "en-us-comp8-ext.utb" "Error:") :dots)] d)
                (array/slice ((formats/render-text buf "Error:") :cells) 0 6)))
  (say "⠀⠇⠕⠕⠅")
  (until-idle buf)
  (check "and goes to Claude as it is, beside what was typed, read as print"
         (string/has-prefix? "Error: `filter` at line 10 look" ((last (logged)) :said)))
  # Things that go wrong are said in the conversation.
  (say "⠙⠑⠝⠽")
  (until-idle buf)
  (check "something it wasn't allowed to do is noted"
         (some |(and (string/has-prefix? "⠒⠀" $) (string/find "⠛⠊⠞⠀⠏⠥⠩" $)) (lines-of buf)))
  (say "⠉⠗⠁⠩")
  (until-idle buf)
  (check "a program that fails says why, in the conversation"
         (some |(and (string/has-prefix? "⠒⠀" $) (string/find "⠠⠔⠧⠁⠇⠊⠙" $)) (lines-of buf)))
  # Stopping.
  (send ;(type-braille "⠎⠇⠪") (typed "8"))
  (settle)
  (check "while it answers, spc+i says so" (string/find "answering" (modes/line buf)))
  (send ;(type-braille "⠍⠕⠗⠑") (typed "8"))
  (check "and nothing more can be sent" (string/find "still answering" (editor/message-text)))
  (send (chord "134") (typed "234"))
  (until-idle buf)
  (check "spc+m s stops it"
         (and (nil? (get-in buf [:claude :busy])) (some |(string/find "⠌⠕⠏⠏⠫" $) (lines-of buf))))
  (check "what you were typing is kept" (= "⠍⠕⠗⠑" (last (lines-of buf))))
  # Saying something by the way while it works.
  (buffer/delete-range buf (buf :input-start) [(dec (buffer/line-count buf)) 4])
  (send ;(type-braille "⠺⠁⠊⠞") (typed "8"))
  (settle)
  (send ;(type-braille "⠸⠌⠃⠞⠺⠀⠍⠊⠇⠅") (typed "8"))
  (settle)
  (check "/btw while it answers is sent, and shown as yours"
         (and (some |(string/has-prefix? "⠶⠀⠸⠌⠃⠞⠺" $) (lines-of buf))
              (= "" (last (lines-of buf)))))
  (until-idle buf)
  (check "it goes to Claude as it works, without /btw, in the same turn"
         (and (= "milk" ((last (logged)) :aside))
              (= "wait" ((last (filter |($ :said) (logged))) :said))
              (some |(string/find "⠝⠕⠞⠫⠒⠀⠍⠊⠇⠅" $) (lines-of buf))))
  (send ;(type-braille "⠸⠌⠃⠞⠺⠀⠞⠑⠁") (typed "8"))
  (until-idle buf)
  (check "/btw when it isn't answering sends what follows as usual"
         (= "tea" ((last (logged)) :said)))
  (settings/set-local buf :input-table "g3m.janet")
  (send ;(type-braille "⣌⠃⠞⠺⠀⠍⠊⠇⠅") (typed "8"))
  (until-idle buf)
  (settings/set-local buf :input-table nil)
  (check "in G3M, /btw without a letter sign reads as /btward, which does as well"
         (= "milk" ((last (logged)) :said)))
  (check "the message from send mentions /btw while it's busy"
         (do (send ;(type-braille "⠎⠇⠪") (typed "8")) (settle)
             (send ;(type-braille "⠍⠕⠗⠑") (typed "8"))
             (def said (editor/message-text))
             (send (chord "134") (typed "234")) (until-idle buf)
             (string/find "/btw" said)))
  # Another table shows the conversation again.
  (buffer/goto buf [(get-in buf [:claude :replies 1]) 0])
  (check "answers are contracted" (and (some |(string/find "⠐⠮" $) (lines-of buf))
                                       (not (some |(string/find "⠞⠓⠑⠗⠑" $) (lines-of buf)))))
  (send (chord "12") (typed "2345") (typed "135"))
  (check "spc+b t o asks for a table"
         (and (editor/waiting) (string/has-prefix? (label-braille "document table:") (prompt-text))))
  (send ;(comp "en-ueb-g1.ctb") (typed "8"))
  (check "and shows the conversation again with it"
         (and (some |(string/find "⠞⠓⠑⠗⠑" $) (lines-of buf))
              (not (some |(string/find "⠐⠮" $) (lines-of buf)))
              (= "shown with en-ueb-g1.ctb" (editor/message-text))))
  (check "where you were, and what you were typing"
         (and (= (buf :line) (get-in buf [:claude :replies 1])) (= "⠠⠏⠇⠁⠝" (in (lines-of buf) (buf :line)))
              (= "⠍⠕⠗⠑" (last (lines-of buf)))))
  (send (chord "35"))
  (check "answers are still found" (= (buf :line) (get-in buf [:claude :replies 2])))
  (send (chord "12") (typed "2345") (typed "135") (typed "8"))
  (check "empty goes back to the usual table" (some |(string/find "⠐⠮" $) (lines-of buf)))
  # Kept, and opened again.
  (def before (length (get-in buf [:claude :entries])))
  (buffer/remove buf)
  (call-command :claude/open)
  (def again (buffer/current))
  (check "claude/open brings back the last conversation, with what was said"
         (and (not= again buf) (= "sess-1" (get-in again [:claude :id]))
              (= before (length (get-in again [:claude :entries])))
              (= "⠶⠀⠓⠑⠇⠇⠕" (first (lines-of again)))
              (index-of "⠠⠏⠇⠁⠝" (lines-of again))))
  (call-command :claude/conversations)
  (check "claude/conversations lists them by what you first said"
         (and (= "conversations" ((buffer/current) :name)) (string/has-prefix? "hello, " (text-of))))
  (send (typed "8"))
  (check "return opens one" (= "sess-1" (get-in (buffer/current) [:claude :id])))
  # Naming one.
  (send (chord "134") (typed "1235") ;(type-braille "⠙⠕⠞") (typed "8"))
  (check "spc+m r names this conversation"
         (and (= "dot" (get-in (claude/conversation-index) ["sess-1" :name]))
              (= "named dot" (editor/message-text))))
  (call-command :claude/conversations)
  (check "and the list shows the name" (string/has-prefix? "dot, " (text-of)))
  (send (typed "1235") (typed "8"))
  (check "r in the list names one; empty goes back to what you first said"
         (and (nil? (get-in (claude/conversation-index) ["sess-1" :name]))
              (string/has-prefix? "hello, " (text-of))))
  (send (typed "1235") ;(type-braille "⠙⠕⠞") (typed "8"))
  (send (typed "8"))
  (say "⠁⠛⠁⠔")
  (until-idle (buffer/current))
  (check "a name is kept when the conversation is kept again"
         (= "dot" (get-in (claude/conversation-index) ["sess-1" :name])))
  (call-command :claude/rename-conversation "")
  # Deleting one from the list.
  (call-command :claude/conversations)
  (send (typed "145"))
  (check "d won't delete a conversation that's open"
         (and (string/find "close it first" (editor/message-text))
              (get (claude/conversation-index) "sess-1")))
  (buffer/remove (find |($ :claude) (editor/buffers)))
  (def index-path (string (paths/dot-home) "/claude/conversations.jdn"))
  (spit index-path (string/format "%j" (put (claude/conversation-index) "sess-0"
                                             {:title "older" :folder work :time 1})))
  (call-command :claude/conversations)
  (def kept (string (paths/dot-home) "/claude/sess-1.md"))
  (def conv-list (buffer/current))
  (defn line [i] (in (lines-of conv-list) i))
  (send (typed "1346"))
  (check "x with nothing marked says so" (= "nothing is marked for deletion" (editor/message-text)))
  (put ed :message nil)
  (send (typed "145"))
  (check "d marks a conversation and moves on, saying nothing"
         (and (string/has-prefix? "- hello, " (line 0)) (= 1 (conv-list :line))
              (nil? (ed :message)) (os/stat kept)))
  (buffer/goto conv-list [0 0])
  (send (typed "145"))
  (check "d again unmarks it and stays"
         (and (string/has-prefix? "hello, " (line 0)) (= 0 (conv-list :line))))
  (send (typed "145"))
  (buffer/goto conv-list [0 0])
  (send (typed "8"))
  (buffer/show conv-list)
  (send (typed "1346"))
  (check "x won't delete one opened since it was marked"
         (and (string/find "close it first" (editor/message-text)) (os/stat kept)
              (= 2 (length (claude/conversation-index)))))
  (buffer/remove (find |($ :claude) (editor/buffers)))
  (buffer/show conv-list)
  (put ed :message nil)
  (send (typed "1346"))
  (check "x deletes what's marked, and only that, saying nothing"
         (and (nil? (os/stat kept)) (deep= @["sess-0"] (keys (claude/conversation-index)))
              (string/has-prefix? "older, " (text-of)) (= 0 (conv-list :line))
              (nil? (ed :message))))
  (send (typed "145") (typed "1346"))
  (check "deleting the last closes the list"
         (and (empty? (claude/conversation-index)) (not= conv-list (buffer/current))
              (= "no conversations left" (editor/message-text))))
  (call-command :claude/open)
  (send (chord "134") (typed "1345"))
  (check "spc+m n starts a new conversation" (nil? (get-in (buffer/current) [:claude :id])))
  (settings/set-global :claude/program "claude-that-isnt-there")
  (send ;(type-braille "⠓⠊") (typed "8"))
  (check "without Claude Code, sending says what's missing"
         (string/find "Claude Code needs installing" (editor/message-text)))
  (sh/rm work))

# Claude asks before doing what its mode doesn't allow, and you answer.
(os/mkdir work)
(let [ed (editor-with "notes")]
  (settings/set-global :claude/program fake)
  (settings/set-global :claude/folder work)
  (call-command :claude/open)
  (when (get-in (buffer/current) [:claude :id]) (send (chord "134") (typed "1345")))
  (def buf (buffer/current))
  (defn notes [] (map |($ :text) (filter |(= :note ($ :who)) (get-in buf [:claude :entries]))))
  (defn asked []
    (var t 0)
    (while (and (not (editor/waiting)) (< t 500)) (ev/sleep 0.01) (editor/run-posted) (++ t))
    (editor/waiting))
  (say "⠁⠎⠅")
  (check "Claude Code is told to ask Dot, through its helper"
         (let [args ((last (filter |($ :args) (logged))) :args)]
           (and (= "mcp__dot__permit" (get args (inc (index-of "--permission-prompt-tool" args))))
                (string/find "claude-permit.janet" (get args (inc (index-of "--mcp-config" args)))))))
  (check "what Claude wants to do is asked, y or n" (asked))
  (editor/redraw)
  (check "and no message hides the question" (nil? (ed :message)))
  (send (typed "13456"))
  (until-idle buf)
  (check "y allows it, unchanged"
         (let [d ((last (filter |($ :decision) (logged))) :decision)]
           (and (= "allow" (d :behavior))
                (= "rm -r build" (get-in d [:updatedInput :command]))
                (= "Clean up" (get-in d [:updatedInput :description])))))
  (check "and the conversation notes it" (index-of "allowed: Bash: rm -r build" (notes)))
  (say "⠁⠎⠅")
  (asked)
  (send (typed "1345"))
  (until-idle buf)
  (check "n refuses it" (= "deny" (get-in (last (filter |($ :decision) (logged))) [:decision :behavior])))
  (check "noted once, not again as not allowed"
         (and (index-of "refused: Bash: rm -r build" (notes))
              (not (index-of "not allowed: Bash: rm -r build" (notes)))))
  (say "⠁⠎⠅")
  (asked)
  (send (chord "123456"))
  (until-idle buf)
  (check "cancelling the question refuses it too"
         (= "deny" (get-in (last (filter |($ :decision) (logged))) [:decision :behavior])))
  (settings/set-global :claude/permission-timeout 0.005)
  (say "⠁⠎⠅")
  (asked)
  (until-idle buf)
  (check "a question not answered in time is a no, and is taken down"
         (and (= "deny" (get-in (last (filter |($ :decision) (logged))) [:decision :behavior]))
              (nil? (editor/waiting))))
  (settings/set-global :claude/permission-timeout 10)
  (settings/set-global :claude/ask-permission? false)
  (say "⠁⠎⠅")
  (until-idle buf)
  (check "with claude/ask-permission? off, nothing is asked and it isn't allowed"
         (and (nil? (index-of "--permission-prompt-tool" ((last (filter |($ :args) (logged))) :args)))
              (= "not allowed: Bash: rm -r build" (last (notes)))))
  (settings/set-global :claude/ask-permission? true)
  (sh/rm work))

# A long conversation is shown in the background, with Dot still there.
(os/mkdir work)
(let [ed (editor-with "notes")
      index (claude/conversation-index)
      dir (string (paths/dot-home) "/claude/")]
  (settings/set-global :claude/folder work)
  (spit (string dir "long.md")
        (string/join (seq [i :range [0 120]] (string "<!-- " (if (even? i) "you" "claude") " -->\nthe entry " i "\n")) "\n"))
  (spit (string dir "conversations.jdn")
        (string/format "%j" (put (claude/conversation-index) "long" {:title "long" :folder work :time (+ 1000 (os/time))})))
  (each b (filter |($ :claude) (editor/buffers)) (buffer/remove b))
  # With an event loop, as in use: what's posted arrives here.
  (def ch (ev/chan 1000))
  (put ed :channel ch)
  (defn pump [secs ok?]
    (def until (+ (os/clock) secs))
    (while (and (not (ok?)) (< (os/clock) until))
      (ev/sleep 0.01)
      (while (> (ev/count ch) 0) (def m (ev/take ch)) (when (= :call (m :kind)) ((m :fn))))))
  (call-command :claude/open)
  (def buf (buffer/current))
  (def st (buf :claude))
  (check "a long conversation opens at once, at its end"
         (and (st :redrawing) (= 40 (length (st :starts))) (= 120 (length (st :entries)))))
  (buffer/goto buf [(in (st :starts) 39) 0])
  (pump 60 |(nil? (st :redrawing)))
  (check "the rest is filled in" (= 120 (length (st :starts)) (length (st :entries))))
  (check "with the cursor still on the same entry" (= (last (st :starts)) (buf :line)))
  # A change of table, with an entry coming and something typed meanwhile.
  (def before (array/slice (buf :lines)))
  (buffer/goto buf [(in (st :starts) 60) 0])
  (call-command :claude/set-table "en-ueb-g1.ctb")
  (check "a change of table doesn't hold Dot up" (and (st :redrawing) (deep= before (buf :lines))))
  (ev/sleep 0.05)
  ((get-in (require "../dot/claude") ['show-entry :value]) buf {:who :note :text "came meanwhile"})
  (array/concat (last (buf :lines)) [0x2801 0x2803])
  (pump 60 |(nil? (st :redrawing)))
  (check "it changes when all of it is ready" (not (deep= before (array/slice (buf :lines) 0 (length before)))))
  (check "with what came meanwhile, what you typed, and your place"
         (and (= 121 (length (st :starts)) (length (st :entries)))
              (= "⠁⠃" (native/utf8-encode (last (buf :lines))))
              (= (in (st :starts) 60) (buf :line))))
  # Closing it part way stops it.
  (call-command :claude/set-table "en-ueb-g2.ctb")
  (buffer/remove buf)
  (pump 1 |false)
  (check "closing it part way does no harm" (not (index-of buf (editor/buffers))))
  (check "and leaves no files behind" (empty? (filter |(string/has-prefix? "showing" $) (os/dir dir))))
  (os/rm (string dir "long.md"))
  (def index (claude/conversation-index))
  (put index "long" nil)
  (spit (string dir "conversations.jdn") (string/format "%j" index))
  (sh/rm work))

# Files it names, and files it gives you.
(os/mkdir work)
(os/mkdir (string work "/sub"))
(spit (string work "/plan.txt") "one\ntwo\n")
(spit (string work "/sub/more.txt") "more\n")
(def fake-home (string (os/getenv "TMPDIR" "/tmp") "/dot-claude-home"))
(sh/rm fake-home)
(os/mkdir fake-home)
(def real-home (os/getenv "HOME"))
(def files-dir (string (paths/dot-home) "/claude/files"))
(let [ed (editor-with "notes")]
  (settings/set-global :claude/program fake)
  (settings/set-global :claude/folder work)
  (call-command :claude/new)
  (def buf (buffer/current))
  (def st (buf :claude))
  (os/setenv "HOME" fake-home)
  (defn rows [p] (distinct (map |($ :row) (filter |(string/has-suffix? p ($ :path)) (st :files)))))
  (defn on [row &opt col] (buffer/show buf) (buffer/goto buf [row (or col 0)]) (editor/redraw) (send (typed "8")))
  (say "⠝⠁⠍⠑")
  (until-idle buf)
  (check "Claude is told where to put files for you"
         (let [args ((last (filter |($ :args) (logged))) :args)]
           (and (= files-dir (get args (inc (index-of "--add-dir" args))))
                (string/find files-dir (get args (inc (index-of "--append-system-prompt" args)))))))
  (check "only files that are there are links" (and (empty? (rows "gone.txt")) (= 2 (length (rows "plan.txt")))))
  (on (first (rows "plan.txt")))
  (check "return on a line naming a file opens it, at its line number"
         (and (= "one\ntwo\n" (text-of)) (= 1 ((buffer/current) :line))))
  (buffer/remove (buffer/current))
  (on (last (rows "plan.txt")))
  (check "with two on a line, a menu asks which" (editor/waiting))
  (send (chord "123456"))
  (def more (find |(and (= ($ :row) (last (rows "plan.txt"))) (string/has-suffix? "more.txt" ($ :path))) (st :files)))
  (on (more :row) (more :from))
  (check "or the one at the cursor opens" (= "more\n" (text-of)))
  (buffer/remove (buffer/current))
  (on (last (rows "more.txt")))
  (check "a line of a code block that's a path opens too" (= "more\n" (text-of)))
  (buffer/remove (buffer/current))
  (buffer/show buf)
  (buffer/goto buf [(inc (last (rows "more.txt"))) 0])
  (send (typed "8"))
  (check "on any other line return still sends" (= "type something to send first" (editor/message-text)))
  # A file given, and not saved yet.
  (buffer/goto buf (buf :input-start))
  (say "⠛⠊⠧⠑")
  (until-idle buf)
  (check "a file given is asked about" (editor/waiting))
  (editor/redraw)
  (check "by name" (string/find (label-braille "jeeves.txt") (prompt-text)))
  (send (typed "1345"))
  (check "n leaves it, and a link in the folder is never offered"
         (and (nil? (editor/waiting)) (os/stat (string files-dir "/jeeves.txt"))
              (empty? (os/dir fake-home))
              (not (some |(string/find "link.txt" ($ :text)) (st :entries)))))
  (def for-you (last (rows "files/jeeves.txt")))
  (on for-you)
  (check "return on its line offers to save or open it" (editor/waiting))
  (send (typed "8"))
  (send (typed "8"))
  (check "saving moves it to the place given"
         (and (= "What ho!" (string (slurp (string fake-home "/jeeves.txt"))))
              (nil? (os/stat (string files-dir "/jeeves.txt")))
              (= "saved ~/jeeves.txt" (editor/message-text))))
  (check "and the conversation notes where" (= "saved: ~/jeeves.txt" ((last (st :entries)) :text)))
  (on (last (rows "/jeeves.txt")))
  (check "which return opens" (= "What ho!" (text-of)))
  (buffer/remove (buffer/current))
  # Again, with the name taken.
  (buffer/show buf)
  (os/rm (string files-dir "/link.txt"))
  (buffer/goto buf (buf :input-start))
  (say "⠛⠊⠧⠑")
  (until-idle buf)
  (send (typed "13456") (typed "8"))
  (check "a name that's taken is offered with a number"
         (and (= "What ho!" (string (slurp (string fake-home "/jeeves 2.txt"))))
              (= 2 (length (os/dir fake-home)))))
  # While you're typing, it isn't asked.
  (os/rm (string files-dir "/link.txt"))
  (buffer/goto buf (buf :input-start))
  (send ;(type-braille "⠛⠊⠧⠑") (typed "8"))
  (send ;(type-braille "⠽⠑⠎"))
  (until-idle buf)
  (check "nothing is asked while you're typing"
         (and (nil? (editor/waiting)) (os/stat (string files-dir "/jeeves.txt"))
              (string/find "return on its line" (editor/message-text))))
  (os/setenv "HOME" real-home)
  (sh/rm fake-home)
  (sh/rm files-dir)
  (sh/rm work))

# An incognito conversation: kept by neither Dot nor Claude Code.
(os/mkdir work)
(def claude-home (string (os/getenv "TMPDIR" "/tmp") "/dot-claude-config"))
(sh/rm claude-home)
(os/setenv "CLAUDE_CONFIG_DIR" claude-home)
(def record (string claude-home "/projects/-work/sess-1.jsonl"))
(def other-record (string claude-home "/projects/-work/sess-other.jsonl"))
(def pending-file (string (paths/dot-home) "/claude/incognito.jdn"))
(defn make-records []
  (sh/create-dirs (string claude-home "/projects/-work/sess-1/tool-results"))
  (sh/create-dirs (string claude-home "/session-env/sess-1"))
  (spit record "{}\n")
  (spit other-record "{}\n"))
(let [ed (editor-with "notes")]
  (settings/set-global :claude/program fake)
  (settings/set-global :claude/folder work)
  # Earlier tests' sess-1 is forgotten, so that a copy would show.
  (def store (string (paths/dot-home) "/claude/"))
  (when (os/stat (string store "sess-1.md")) (os/rm (string store "sess-1.md")))
  (def index (claude/conversation-index))
  (put index "sess-1" nil)
  (spit (string store "conversations.jdn") (string/format "%j" index))
  (def kept (length (claude/conversation-index)))
  (make-records)
  (call-command :claude/incognito)
  (def buf (buffer/current))
  (check "claude/incognito starts a conversation, and says it's incognito"
         (and (= :claude (buf :mode)) (= "claude incognito" (buf :name))
              (string/find "incognito, working in" (editor/message-text))
              (string/find "incognito, " (modes/line buf))))
  (say "⠓⠑⠇⠇⠕")
  (until-idle buf)
  (def args ((last (filter |($ :args) (logged))) :args))
  (check "Claude is told it's incognito, with auto-memory off"
         (and (string/find "incognito" (get args (inc (index-of "--append-system-prompt" args))))
              (= false ((json/decode (get args (inc (index-of "--settings" args)))) :autoMemoryEnabled))))
  (check "Dot keeps no copy of it"
         (and (= kept (length (claude/conversation-index)))
              (nil? (os/stat (string (paths/dot-home) "/claude/sess-1.md")))))
  (check "only its id is noted, to erase it" (deep= @["sess-1"] (parse (slurp pending-file))))
  (buffer/remove buf)
  (check "closing it erases Claude Code's record of it, and nothing else"
         (and (nil? (os/stat record)) (nil? (os/stat (string claude-home "/projects/-work/sess-1")))
              (nil? (os/stat (string claude-home "/session-env/sess-1")))
              (os/stat other-record) (nil? (os/stat pending-file))))
  # Quitting with one open.
  (make-records)
  (call-command :claude/incognito)
  (say "⠓⠑⠇⠇⠕")
  (until-idle (buffer/current))
  (hooks/run-hooks :quit)
  (check "quitting erases it too" (and (nil? (os/stat record)) (nil? (os/stat pending-file))))
  # One Dot couldn't erase is erased when the next conversation starts.
  (make-records)
  (spit pending-file "@[\"sess-1\"]\n")
  (call-command :claude/new)
  (check "one left over is erased when the next starts"
         (and (nil? (os/stat record)) (os/stat other-record) (nil? (os/stat pending-file))))
  (check "and an ordinary conversation is still kept" (not (get-in (buffer/current) [:claude :incognito]))))
(os/setenv "CLAUDE_CONFIG_DIR" nil)
(sh/rm claude-home)
(sh/rm work)

# Pasting braille into print.
(let [ed (editor-with "notes")
      code "(settings/set-global :a \"Bash(x *),y\")\n  (+ 1 2)"
      braille (string/join (map |(get (native/louis-translate "en-us-comp8-ext.utb" $) :braille)
                                (string/split "\n" code))
                           "\n")
      from (buffer/add (buffer/make :name "from" :format :braille :text braille))
      to (buffer/add (buffer/make :name "to.janet" :mode :janet :text ""))
      other (buffer/add (buffer/make :name "other" :format :braille :text ""))
      literal (buffer/add (buffer/make :name "src.janet" :mode :janet :text "\"⠶⠀\""))]
  (defn copy-all [buf]
    (buffer/show buf)
    (put buf :mark [0 0])
    (buffer/goto buf [(dec (buffer/line-count buf)) (buffer/line-length buf (dec (buffer/line-count buf)))])
    (call-command :editing/copy))
  (defn text [buf] (string/join (map native/utf8-encode (buf :lines)) "\n"))
  (defn paste-into [buf &opt arg]
    (buffer/show buf)
    (put buf :lines @[@[]])
    (buffer/goto buf [0 0])
    (put ed :arg arg)
    (call-command :editing/paste)
    (text buf))
  (copy-all from)
  (check "braille pasted into a Janet buffer is exact Janet" (= code (paste-into to)))
  (check "spc+u first keeps the braille characters" (= braille (paste-into to 4)))
  (check "braille pasted into a braille buffer stays braille" (= braille (paste-into other)))
  (copy-all literal)
  (check "braille characters in print are left alone" (= "\"⠶⠀\"" (paste-into to))))

# spc+h 16 in a conversation says what print the cell came from.
(let [ed (editor-with "notes")]
  (settings/set-global :claude/program fake)
  (settings/set-global :claude/folder work)
  (call-command :claude/open)
  (def buf (buffer/current))
  ((get-in (require "../dot/claude") ['show-entry :value]) buf {:who :claude :text "An arrow → here."})
  (def arrow (get (native/louis-translate (document/table-for buf) "→") :braille))
  (def l (find-index |(string/find arrow (native/utf8-encode $)) (buf :lines)))
  (def line (native/utf8-encode (in (buf :lines) l)))
  (buffer/goto buf [l (length (native/utf8-decode (string/slice line 0 (string/find arrow line))))])
  (call-command :help/describe-char)
  (check "spc+h 16 in a conversation says the print character"
         (string/has-prefix? "rightwards arrow, U+2192" (editor/message-text)))
  (buffer/remove buf))

(finish)
