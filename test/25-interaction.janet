# test/25-interaction.janet - tests: buffers with an input area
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

(use ./helpers)
(import spork/sh)
(import ../dot/native)
(import ../dot/buffer)
(import ../dot/render)
(import ../dot/settings)
(import ../dot/modes)
(import ../dot/keymap)
(import ../dot/key)
(import ../dot/cells)
(import ../dot/editor)
(import ../dot/commands :prefix "")
(import ../dot/interaction)

(print "-- interaction buffers")

(modes/defmode talk "A test's conversation." :parent :interaction)
(modes/defmode code-talk "A test's REPL." :parent [:program :interaction])

(def sent @[])
(defn talk-buffer [&named mode format private closed]
  (def buf (buffer/make :name "talk" :format (or format :text)))
  (modes/set-major buf (or mode :talk))
  (interaction/setup buf :private private :closed closed
                     :send (fn [buf text]
                             (when (= text "bad") (error "refused"))
                             (array/push sent text)
                             (interaction/accept buf text)))
  (buffer/add buf)
  buf)
(defn type-in [text] (send ;(map |{:kind :char :text (string/from-bytes $)} text)))
(defn press [name] (send {:kind :key :name name :space false :dots 0}))
(defn say [text] (type-in text) (press :enter))
(defn line [s] (array ;(native/utf8-decode s)))
(defn typed-now [buf] (native/utf8-encode (buffer/slice-range buf (buf :input-start) (interaction/end-of buf))))

(editor-with "")
(key/set-keyboard-mode :typing)

(let [buf (talk-buffer)]
  (say "one")
  (check "return sends what's typed, and clears it" (and (deep= @["one"] sent) (= "" (typed-now buf))))
  (press :enter)
  (check "nothing typed: return says so" (= "type something to send first" (editor/message-text)))
  (say "bad")
  (check "what's refused is still there" (and (= "bad" (typed-now buf)) (= "refused" (editor/message-text))))
  (interaction/set-input buf "")
  (say "two")
  (type-in "half")
  (call-command :interaction/previous-input)
  (check "the one before comes back" (= "two" (typed-now buf)))
  (call-command :interaction/previous-input)
  (check "and the one before that" (= "one" (typed-now buf)))
  (check "none before the first" (not (first (protect (call-command :interaction/previous-input)))))
  (call-command :interaction/next-input)
  (call-command :interaction/next-input)
  (check "forward past the last, what you were typing is back" (= "half" (typed-now buf)))
  (send (chord "134") (typed "1234"))
  (check "spc+m p does it too" (= "two" (typed-now buf)))
  (send (chord "134") (chord "4"))
  (check "and spc+m spc+4 goes forward" (= "half" (typed-now buf))))

(let [buf (talk-buffer)]
  (say "typed")
  (send {:kind :key :name :m :mods [:alt]} {:kind :char :text "p"})
  (check "Alt+m p does it from a computer keyboard" (= "typed" (typed-now buf)))
  (send {:kind :key :name :m :mods [:alt]})
  (press :down)
  (check "and Alt+m with the down arrow goes forward" (= "" (typed-now buf))))
(check "a mode with two parents has Alt+m as well"
       (= :interaction/previous-input (get-in keymap/modes [:code-talk [:alt :m] [:char "p"]])))

# Output around what's being typed
(let [buf (talk-buffer)]
  (type-in "abc")
  (press :left)
  (interaction/insert-output buf [(line "hello") (line "there")])
  (check "output goes above, your typing and place kept"
         (and (= "hello\nthere\nabc" (text-of)) (deep= [2 2] (buffer/point buf))))
  (buffer/goto buf [0 1])
  (interaction/insert-output buf [(line "more")])
  (check "reading above, you stay where you are" (deep= [0 1] (buffer/point buf)))
  (check "output can't be changed" (not (first (protect (buffer/delete-range buf [0 0] [0 2])))))
  (buffer/goto buf [3 1])
  (interaction/write-output buf (fn [] (buffer/insert-string buf "\nlast\n> ")))
  (check "output written on ends with a prompt, and typing carries on after it"
         (and (= "> abc" (last (string/split "\n" (text-of))))
              (= "abc" (typed-now buf)) (= "bc" (native/utf8-encode (buffer/slice-range buf (buffer/point buf) (interaction/end-of buf))))))
  (def [ok _] (protect (interaction/write-output buf (fn [] (error "no")))))
  (check "if writing fails, what you're typing is safe" (and (not ok) (= "abc" (typed-now buf)))))

(let [buf (talk-buffer :closed true)]
  (check "closed, there's no input area yet" (nil? (buf :input-start)))
  (interaction/write-output buf (fn [] (buffer/insert-string buf "> ")))
  (say "go")
  (check "until something is written" (= "go" (last sent))))

# Braille, or both
(let [buf (talk-buffer :format :braille)]
  (type-in "the ")
  (send ;(type-braille "⠙⠕⠛"))
  (check "input is print however it's typed" (= "the dog" (interaction/input buf)))
  (press :enter)
  (check "and so is what's sent" (= "the dog" (last sent))))

# The input table, in a print buffer too
(let [buf (talk-buffer)
      cells-of (fn [l] (native/cells->braille (mapcat |($ :cells) (render/layout-block buf [l l] 40))))
      as (fn [t text] ((native/louis-translate t text) :braille))]
  (settings/set-local buf :input-table "en-ueb-g1.ctb")
  (interaction/write-output buf (fn [] (buffer/insert-string buf "the\nthe ")))
  (type-in "the")
  (def out (buffer/table-for buf :out))
  (check "output is shown in the output table" (= (as out "the") (cells-of 0)))
  (check "what you type after it, in the input table" (= (string (as out "the ") (as "en-ueb-g1.ctb" "the")) (cells-of 1))))

# Settings: the nearest wins
(let [buf (talk-buffer)]
  (settings/set-for-mode :interaction :input-table "en-ueb-g1.ctb")
  (check "a setting for all interaction buffers" (= "en-ueb-g1.ctb" (buffer/table-for buf :in)))
  (settings/set-for-mode :talk :input-table "en-us-comp8-ext.utb")
  (check "one kind can have its own" (= "en-us-comp8-ext.utb" (buffer/table-for buf :in)))
  (settings/set-local buf :input-table "en-ueb-g2.ctb")
  (check "and one buffer" (= "en-ueb-g2.ctb" (buffer/table-for buf :in)))
  (put (settings/mode-settings :interaction) :input-table nil)
  (put (settings/mode-settings :talk) :input-table nil))

# Several parents
(check "several parents: in order, one they share after both"
       (deep= @[:code-talk :program :interaction :text] (settings/mode-chain :code-talk)))
(check "its keys come from both"
       (= :interaction/enter (get (keymap/modes :code-talk) [:dots (cells/dots "8")])))

# Saving the history
(def file (string test-home "/history/talk.jdn"))
(check "nothing is saved unless you say" (nil? (os/stat file)))
(settings/set-for-mode :talk :interaction/save-history? true)
(let [buf (talk-buffer)]
  (say "kept")
  (say "kept too")
  (check "saved, for you alone to read"
         (and (deep= ["kept" "kept too"] (parse (slurp file))) (= "rw-------" (os/stat file :permissions)))))
(let [buf (talk-buffer)]
  (call-command :interaction/previous-input)
  (check "another buffer of the mode has it" (= "kept too" (typed-now buf)))
  (settings/set-local buf :interaction/save-history? false)
  (interaction/set-input buf "")
  (say "not this")
  (check "one buffer can leave it off" (deep= ["kept" "kept too"] (parse (slurp file)))))
(let [buf (talk-buffer :private true)]
  (settings/set-local buf :interaction/save-history? true)
  (say "secret")
  (call-command :interaction/previous-input)
  (check "a private buffer has its own history, never saved"
         (and (= "secret" (typed-now buf)) (deep= ["kept" "kept too"] (parse (slurp file)))))
  (check "nor shows what was saved" (not (first (protect (call-command :interaction/previous-input))))))
(let [buf (talk-buffer)]
  (settings/set-local buf :interaction/history-limit 2)
  (say "third")
  (check "only so many are kept" (deep= ["kept too" "third"] (parse (slurp file)))))
(spit file "{broken")
(let [buf (talk-buffer)]
  (say "on")
  (check "a history that can't be read doesn't stop you" (= "on" (last sent))))

(finish)
