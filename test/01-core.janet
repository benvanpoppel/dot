# test/01-core.janet - tests: cells and keys, rendering, routing,
# typing, the region, search, evaluation, undo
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

# Tests: cells and keys, rendering, routing into contracted braille, typing, region, copy ring, cancel, incremental search, Janet evaluation, undo and redo.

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

# Commands defined here are test/...
(setdyn :dot/name-prefix "test")
(use ./helpers)

(print "-- cells and keys")

(check "dots from numbers" (= 0x19 (d "145")))
(check "dots to numbers" (= "145" (cells/dots->string 0x19)))
(check "BRF letters" (= (d "125") (cells/brf->cell (chr "H"))))

# Which key is which, from BRLTTY's names for a display's keys.
(let [emotion [[1 255 "RoutingKey"]
               [0 0 "Dot1"] [0 1 "Dot2"] [0 2 "Dot3"] [0 3 "Dot4"] [0 4 "Dot5"] [0 5 "Dot6"] [0 6 "Dot7"] [0 7 "Dot8"]
               [0 8 "Space"] [0 16 "LeftScrollUp"] [0 19 "LeftScrollDown"] [0 17 "RightScrollUp"] [0 18 "RightScrollDown"]
               [0 11 "Control"] [0 12 "Alt"] [0 22 "F1"] [0 23 "F2"] [0 9 "F3"] [0 10 "F4"]]
      # A model with no table of Dot's own.
      [km how] (key/keymap-for "HIMS" "sample" emotion)
      asm (key/chord-assembler km)
      press (fn [g n] (asm {:press true :group g :number n}))
      release (fn [g n] (asm {:press false :group g :number n}))]
  (check "key names become Dot's: capitals to hyphens"
         (deep= @[:thumb-previous :left-scroll-up :f1 :display1 :action]
                (map key/name-for ["ThumbPrevious" "LeftScrollUp" "F1" "Display1" "Action"])))
  (check "a display with no table of Dot's own is known by BRLTTY's names" (= how :names))
  (check "and has a braille keyboard" (km :braille))
  (press 0 8) (press 0 0) (press 0 3) (release 0 0) (release 0 3)
  (check "its chords work" (deep= {:kind :chord :dots (cells/dots "14")} (release 0 8)))
  (press 0 0)
  (check "and its dots" (deep= {:kind :dots :dots 1} (release 0 0)))
  (press 1 7)
  (check "and its routing keys" (deep= {:kind :route :cell 7 :space false} (release 1 7)))
  (press 0 16)
  (check "its other keys have BRLTTY's names"
         (deep= {:kind :key :name :left-scroll-up :space false :dots 0} (release 0 16)))
  (press 0 22)
  (check "numbers that mean something else on other models are this model's" (= :f1 ((release 0 22) :name)))
  # The eMotion by USB: its keys get the names they have by Bluetooth.
  (def [kmu howu] (key/keymap-for "HIMS" "emotion" emotion))
  (def asmu (key/chord-assembler kmu))
  (defn name-of [num] (asmu {:press true :group 0 :number num}) ((asmu {:press false :group 0 :number num}) :name))
  (check "the eMotion by USB names its keys as it does by Bluetooth"
         (and (= howu :table) (deep= @[:f7 :f8 :f1 :f2 :f3 :f4] (map name-of [22 23 9 10 11 12]))))
  (def saved-emotion (key/tables "HIMS/emotion"))
  # A table of Dot's own gives keys the names the default bindings use.
  (put key/tables "HIMS/emotion" {:names {"LeftScrollUp" :thumb-previous "LeftScrollDown" :thumb-next}})
  (def [km2 how2] (key/keymap-for "HIMS" "emotion" emotion))
  (def asm2 (key/chord-assembler km2))
  (asm2 {:press true :group 0 :number 16})
  (check "a table for the model renames keys"
         (and (= how2 :table) (= :thumb-previous ((asm2 {:press false :group 0 :number 16}) :name))))
  (put key/tables "HIMS/emotion" saved-emotion)
  (put key/tables "HIMS" {:names {"F1" :display1}})
  (check "a table for the driver serves its models"
         (= [:key :display1] (get-in (first (key/keymap-for "HIMS" "sample" emotion)) [:groups 0 22])))
  (put key/tables "HIMS" nil)
  (check "a BRLTTY that can't name keys falls back on a table's numbers"
         (let [[km how] (key/keymap-for "HumanWare" "BI40" nil)]
           (and (= how :numbers) (= [:space] (get-in km [:groups 0 10])))))
  (check "and with neither, BRLTTY's own table runs the display"
         (deep= [nil :commands] (key/keymap-for "Nobody" "x" nil)))
  (def hw (first (key/keymap-for "HumanWare" "BI40"
                                  [[1 255 "RoutingKey"] [0 2 "Dot1"] [0 10 "Space"] [0 17 "ThumbPrevious"] [0 11 "Display1"]])))
  (check "the Brailliant's names come out as they always were"
         (and (= [:key :thumb-previous] (get-in hw [:groups 0 17])) (= [:key :display1] (get-in hw [:groups 0 11]))
              (= 1 (hw :routing-group))))
  (check "space keys by other names are space; backspace isn't"
         (let [km (key/keymap-from-names [[0 1 "LeftSpace"] [0 2 "SpaceRight"] [0 3 "Backspace"]])]
           (and (= [:space] (get-in km [:groups 0 1])) (= [:space] (get-in km [:groups 0 2]))
                (= [:key :backspace] (get-in km [:groups 0 3]))))))

(let [ed (editor-with "one two three four five six seven eight nine ten eleven twelve")]
  (send (chord "5"))
  (check "spc+5 pans forward" (and (= :view/pan-forward (ed :last-command)) (> ((buffer/current) :col) 0)))
  (send (chord "2"))
  (check "spc+2 pans back" (deep= [0 0] (buffer/point (buffer/current))))
  (message "one two three four five six seven eight nine ten eleven twelve thirteen")
  (send (chord "5"))
  (check "and they pan a long message" (= 1 (get-in ed [:message :segment]))))

(let [asm (key/chord-assembler (get-in key/tables ["HumanWare" :numbers]))
      press |{:press true :group 0 :number $}
      release |{:press false :group 0 :number $}]
  (check "keys pressed together give nothing until released"
         (nil? (do (asm (press 10)) (asm (press 2)) (asm (release 2)))))
  (check "space + dot 1 is a chord on the last release"
         (deep= {:kind :chord :dots 1} (asm (release 10))))
  (asm (press 2)) (asm (press 5))
  (asm (release 2))
  (check "dots 1-4 typed" (deep= {:kind :dots :dots (d "14")} (asm (release 5))))
  (asm (press 10))
  (asm {:press true :group 1 :number 7})
  (asm (release 10))
  (check "space + routing key"
         (deep= {:kind :route :cell 7 :space true} (asm {:press false :group 1 :number 7})))
  (asm (press 18))
  (check "thumb key" (= :thumb-left ((asm (release 18)) :name))))

(check "terminal tokens"
       (deep= @[{:kind :dots :dots (d "145")} {:kind :chord :dots (d "14")}
                {:kind :route :cell 3 :space false} space]
              (display/parse-terminal-tokens "d145 c14 r3 _")))

# ------------------------------------------------------------------
(print "-- rendering")

(check "segments break after a blank cell"
       (deep= @[[0 4] [4 7]] (render/segments @[1 1 1 0 1 1 1] 5)))
(check "segments hard-break a long word"
       (deep= @[[0 3] [3 5]] (render/segments @[1 1 1 1 1] 3)))

(let [ed (editor-with "the knowledge of the world")]
  (check "line shown in contracted UEB" (string/has-prefix? "⠮⠀⠅⠀⠷⠀⠮⠀⠸⠺" (line-shown)))
  (check "cursor blinks with dots 7-8 on cell 0"
         (= cells/dots-7-8 (band 0xC0 (in ((ed :frame) :dots) 0)))))

(let [ed (editor-with (string/repeat "word " 12) :width 12)]
  (check "a long line shows only the segment with the cursor" (= "⠘⠺⠀⠘⠺⠀⠘⠺⠀⠘⠺⠀" (line-shown)))
  (send {:kind :key :name :thumb-next :space false :dots 0})
  (check "panning moves to the next segment" (= 20 ((buffer/current) :col))))

# ------------------------------------------------------------------
(print "-- routing into contracted braille")

(let [ed (editor-with "the knowledge")]
  (send (route 2))
  (check "routing to the 'knowledge' wordsign parks on its first letter"
         (= 4 ((buffer/current) :col)))
  (send (route 0))
  (check "routing to the 'the' sign parks on 't'" (= 0 ((buffer/current) :col))))

(let [ed (editor-with "the knowledge")]
  (settings/set-local (buffer/current) :route-style :expand)
  (send (route 2))
  (editor/redraw)
  (check "expand mode shows the word under the cursor uncontracted"
         (string/has-prefix? "⠮⠀⠅⠝⠕⠺⠇⠑⠙⠛⠑" (line-shown))))

# ------------------------------------------------------------------
(print "-- typing")

(let [ed (editor-with "")]
  (send ;(type-braille "⠮⠀⠅"))
  (check "contracted cells stay pending until the word ends" (= "the " (text-of)))
  (check "pending cells are shown at the cursor" (string/has-prefix? "⠮⠀⠅" (line-shown)))
  (send (chord "8"))
  (check "return commits the word" (= "the knowledge\n" (text-of))))

(let [ed (editor-with "")]
  (send ;(type-braille "⠓⠑⠇⠏") (typed "7"))
  (check "dot 7 deletes the last pending cell" (deep= @[(d "125") (d "15") (d "123")]
                                                      ((buffer/current) :composition)))
  (send (chord "123456"))
  (check "Z chord discards pending input first" (empty? ((buffer/current) :composition))))

(let [ed (editor-with "" :kind :braille :mode :braille)]
  (send (typed "1") (typed "12") (typed "7") (typed "12378"))
  (check "in braille mode dot 7 alone is backspace, by default" (= "⠁⣇" (text-of)))
  (send (chord "7") (chord "8"))
  (check "and spc+7 and spc+8 type dots 7 and 8" (= "⠁⣇⡀⢀" (text-of)))
  (send (typed "8"))
  (check "dot 8 alone is return" (= "⠁⣇⡀⢀\n" (text-of)))
  (settings/set-local (buffer/current) :require-chord-for-backspace? true)
  (send (typed "7") (typed "8"))
  (check "with require-chord-for-backspace? on, dots 7 and 8 alone are typed"
         (= "⠁⣇⡀⢀\n⡀⢀" (text-of)))
  (send (chord "7"))
  (check "and spc+7 is backspace" (= "⠁⣇⡀⢀\n⡀" (text-of))))

(let [ed (editor-with "a")]
  (buffer/goto (buffer/current) [0 1])
  (send (chord "7"))
  (check "in print, spc+7 is backspace too" (= "" (text-of))))

# A buffer that takes typing only at its end (a conversation, a story).
(let [ed (editor-with "said> ")
      buf (buffer/current)]
  (put buf :input-start [0 6])
  (buffer/goto buf [0 6])
  (send (typed "7"))
  (check "backspacing past where typing starts says start of input"
         (and (= "start of input" (editor/message-text)) (= "said> " (text-of))))
  (buffer/goto buf [0 3])
  (send (typed "7"))
  (check "changing what's before it says read-only text"
         (and (= "read-only text" (editor/message-text)) (= "said> " (text-of)))))

(let [ed (editor-with "")]
  (settings/set-local (buffer/current) :require-chord-for-backspace? true)
  (send (typed "7"))
  (check "a print buffer can type dot 7 too"
         (deep= @[(d "7")] ((buffer/current) :composition))))

(let [ed (editor-with "")]
  (send (chord "1346") ;(type-braille "⠞⠕⠛⠛⠇⠑⠤⠺⠗⠁⠏") (typed "8"))
  (check "spc+x runs a command by name (view/toggle-wrap)"
         (= "wrap lines" (editor/message-text)))
  # The start of a unique name runs it, and the history has the name.
  (send (chord "1346") ;(type-braille "⠞⠕⠛⠛⠇⠑⠤⠺⠗") (typed "8"))
  (check "the start of a name will do" (= "wrap reflow" (editor/message-text)))
  (send (chord "1346") (chord "1") (typed "8"))
  (check "spc+1 at spc+x brings back the last command, by its full name"
         (and (= "wrap lines" (editor/message-text))
              (deep= @["view/toggle-wrap"] (get-in ed [:histories :command])))))

# ------------------------------------------------------------------
(print "-- region, copy ring, cancel")

# Narrowing, and spc+i's own keys.
(let [ed (editor-with "one two three\nfour five six\nseven")
      buf (buffer/current)
      file (string (os/getenv "TMPDIR" "/tmp") "/dot-narrow.txt")]
  (send (chord "134578"))
  (check "narrowing with no region says so" (= "no region" (editor/message-text)))
  (put buf :mark [0 4])
  (buffer/goto buf [1 4])
  (send (chord "134578"))
  (check "spc+134578 narrows to the region" (= "two three\nfour" (text-of)))
  (send (chord "24") (chord "24"))
  (check "spc+i twice says so, among the rest" (string/find "narrowed" (editor/message-text)))
  (buffer/goto buf [1 2])
  (send (chord "24") (typed "1"))
  (check "spc+i a: how far in, within the narrowing" (= "character 13 of 14" (editor/message-text)))
  (send (chord "24") (typed "17"))
  (check "spc+i 17: how far in the whole buffer" (= "character 17 of 33 in all" (editor/message-text)))
  (send (chord "24") (typed "123"))
  (check "spc+i l: the line" (= "line 2 of 2" (editor/message-text)))
  (send (chord "24") (typed "14"))
  (check "spc+i c: the column" (= "column 3 of 4" (editor/message-text)))
  (send (chord "24") (typed "2456"))
  (check "spc+i w: the words" (string/has-prefix? "3 words" (editor/message-text)))
  (buffer/goto buf [0 0])
  (buffer/insert-string buf "big ")
  (put buf :file file)
  (buffer/save-file buf)
  (check "saving while narrowed writes the whole"
         (= "one big two three\nfour five six\nseven" (string (slurp file))))
  (os/rm file)
  (send (chord "245678"))
  (check "spc+245678 widens, keeping what was done"
         (and (= "one big two three\nfour five six\nseven" (text-of))
              (not (string/find "narrowed" (modes/line buf)))))
  (send (chord "1356"))
  (check "and undo carries on across it" (= "one two three\nfour five six\nseven" (text-of)))
  (send (chord "245678"))
  (check "widening what isn't narrowed says so" (= "not narrowed" (editor/message-text))))


(let [ed (editor-with "one two three")]
  (send (route 0 true))
  (words-forward 2)
  (check "space + routing key sets the mark" (deep= [0 0] ((buffer/current) :mark)))
  (send (chord "2578"))
  (check "X chord cuts the region" (= "three" (text-of)))
  (send (chord "456") (chord "1234"))
  (check "P chord pastes" (= "threeone two " (text-of)))
  (send (route 0 true) (chord "123456"))
  (check "Z chord clears the mark at top level" (nil? ((buffer/current) :mark))))

(let [ed (editor-with "abc def")]
  (send (route 0 true) (chord "6") (chord "6") (chord "6") (chord "14"))
  (send (route 4 true) (chord "456") (chord "14"))
  (send (chord "456") (chord "1234"))
  (check "spc+p pastes the entry at the pointer" (= "abc defdef" (text-of)))
  (send (chord "12347"))
  (check "spc+12347 rotates to an older entry, replacing the paste" (= "abc defabc" (text-of)))
  (send (chord "12348"))
  (check "spc+12348 rotates back to a newer one" (= "abc defdef" (text-of)))
  (send (chord "1234"))
  (check "spc+p again pastes another copy" (= "abc defdefdef" (text-of)))
  (send (chord "6") (chord "12347"))
  (check "rotating after a move inserts instead of replacing" (= "abc defdefdefabc" (text-of))))

# ------------------------------------------------------------------
(print "-- incremental search")

(let [ed (editor-with "alpha\nbeta\ngamma beta")]
  (send (chord "234") ;(type-braille "⠃⠑"))
  (check "isearch moves to the first match" (deep= [1 0] (buffer/point (buffer/current))))
  (check "isearch shows a status cell" (= (d "234") (band 0x3F (in (last ((editor/display) :frames)) 0))))
  (send (chord "234"))
  (check "S chord again finds the next match" (deep= [2 6] (buffer/point (buffer/current))))
  (send (typed "1"))
  (check "a failing search stays on the last match" (deep= [2 6] (buffer/point (buffer/current))))
  (check "and flags the failure" (= 0x3F (band 0x3F (in (last ((editor/display) :frames)) 0))))
  (send (chord "123456"))
  (check "Z chord returns to the start" (deep= [0 0] (buffer/point (buffer/current)))))

(let [ed (editor-with "alpha\nbeta")]
  (send (chord "234") ;(type-braille "⠃⠑") (typed "8"))
  (check "return accepts and leaves the mark at the start"
         (and (deep= [1 0] (buffer/point (buffer/current))) (deep= [0 0] ((buffer/current) :mark)))))

(let [ed (editor-with "alpha\nbeta")]
  (send (chord "234") ;(type-braille "⠃⠑") (chord "4"))
  (check "another command ends the search and runs" (deep= [1 0] (buffer/point (buffer/current)))))

# ------------------------------------------------------------------
(print "-- Janet evaluation")

(check "last form start" (= 8 (eval/last-form-start "(+ 1 2) (* 3 4)")))
(check "last form start, symbol at end" (= 8 (eval/last-form-start "(foo) x yy")))
(check "last form start, unfinished form" (nil? (eval/last-form-start "(+ 1")))

(let [ed (editor-with "(+ 1 2)\n(* 6 7)" :mode :janet)]
  (send (chord "456") (chord "23568"))
  (check "eval/print-last-form inserts the result" (string/has-suffix? "(* 6 7)\n42\n" (text-of))))

(let [ed (editor-with "(defcommand hello \"Say hi.\" [] (message \"hi\"))" :mode :janet)]
  (send (chord "456") (chord "2356"))
  (check "a command defined from a Janet buffer exists" (not (nil? (command/defined :hello))))
  (send (chord "1346") ;(type-braille "⠓⠑⠇⠇⠕") (typed "8"))
  (check "and runs by name" (= "hi" (editor/message-text))))

(let [ed (editor-with "(error \"boom\")" :mode :janet)]
  (send (chord "456") (chord "2356"))
  (check "errors become messages, not crashes" (string/has-prefix? "error: boom" (editor/message-text))))

# ------------------------------------------------------------------
(print "-- undo and redo")

(let [ed (editor-with "")]
  (send ;(type-braille "⠮⠀⠅⠀"))
  (send ;(type-braille "⠷⠀"))
  (check "typing" (= "the knowledge of " (text-of)))
  (send (chord "1356"))
  (check "spc+z undoes the last word" (= "the knowledge " (text-of)))
  (send (chord "1356"))
  (check "and the one before" (= "the " (text-of)))
  (send (chord "2346"))
  (check "spc+the redoes" (= "the knowledge " (text-of)))
  (send (chord "7") (chord "7"))
  (send (chord "1356") (chord "1356"))
  (check "undo restores deleted text, a step at a time" (= "the knowledge " (text-of))))

(let [ed (editor-with "one two three")]
  (send (route 0 true))
  (words-forward 1)
  (send (chord "2578") (chord "1356"))
  (check "undo restores a cut region" (= "one two three" (text-of))))

(let [ed (editor-with "abc")]
  (send (chord "145"))
  (check "spc+d deletes at the cursor" (= "bc" (text-of))))

# The ends of a line.
(let [ed (editor-with "(a b)\n(longer line)\n" :mode :janet)]
  (def buf (buffer/current))
  (buffer/goto buf [1 4])
  (send (chord "46"))
  (check "spc+46 goes to the end of a line of text" (deep= [1 13] (buffer/point buf)))
  (send (chord "46"))
  (check "and stays there" (deep= [1 13] (buffer/point buf)))
  (send (chord "13") (chord "13"))
  (check "spc+k goes to its start, and stays" (deep= [1 0] (buffer/point buf)))
  (buffer/goto buf [1 4])
  (put buf :input-start [1 2])
  (send (chord "13"))
  (check "what's typed in an input area starts after its prompt" (deep= [1 2] (buffer/point buf)))
  (buffer/goto buf [1 1])
  (send (chord "13"))
  (check "the prompt has its own start" (deep= [1 0] (buffer/point buf)))
  (buffer/goto buf [2 0])
  (send (chord "46") (chord "13"))
  (check "an empty line is both" (deep= [2 0] (buffer/point buf))))

(let [ed (editor-with (string prose "\n\nlast") :width 20)]
  (def buf (buffer/current))
  (def lines (render/layout-block buf (render/block-of buf 0) 20))
  (check "the text wraps" (> (length lines) 2))
  (var ok true)
  (each k (range (length lines))
    (buffer/goto buf ((in lines k) :start))
    (editor/redraw)
    (def width (get-in ed [:frame :width]))
    (send (chord "46"))
    (def end (buffer/point buf))
    (def at (render/locate buf end width))
    (unless (= k (at :k)) (set ok false))
    (send (chord "46"))
    (unless (deep= end (buffer/point buf)) (set ok false))
    (send (chord "13"))
    (unless (deep= ((in lines k) :start) (buffer/point buf)) (set ok false)))
  (check "in reflowed text they're the ends of each display line" ok)
  (buffer/goto buf ((last lines) :start))
  (send (chord "46"))
  (check "the last ends where the paragraph does" (deep= [3 (buffer/line-length buf 3)] (buffer/point buf))))

(let [ed (editor-with "" )]
  (send ;(type-braille "⠺⠕⠗⠙") (chord "13"))
  (check "what's being typed goes in first" (and (= "word" (text-of)) (deep= [0 0] (buffer/point (buffer/current)))))
  (send (chord "46"))
  (check "and the end is after it" (deep= [0 4] (buffer/point (buffer/current)))))

# The editor in force
(let [ed1 (editor-with "one")
      ed2 (editor-with "two")]
  (check "a new editor is the one in force" (= ed2 (editor)))
  (check "an editor is known as one, a buffer isn't"
         (and (editor? ed1) (not (editor? (buffer/current))) (not (editor? nil))))
  (check "functions use the one in force" (= "two" (buffer/text (buffer/current))))
  (message "hello")
  (check "with arguments too" (= "hello" ((ed2 :message) :text)))
  (check "with-editor makes another the one in force inside"
         (with-editor ed1 (= "one" (buffer/text (buffer/current)))))
  (check "and puts back the one before after it" (= ed2 (editor)))
  (check "even when what's inside fails"
         (and (not (first (protect (with-editor ed1 (error "no")))))
              (= ed2 (editor))))
  (with-editor ed1
    (defcommand where-am-i "Say which buffer." [] (message (buffer/text (buffer/current))))
    (defcommand add "Add to a number." [(n :number "n")] (message (string (+ n 1))))
    (call-command :test/where-am-i)
    (check "a command uses the editor in force" (= "one" ((ed1 :message) :text)))
    (call-command :test/add 41)
    (check "and reads its arguments" (= "42" ((ed1 :message) :text)))))

# A command is a function too.
(let [ed (editor-with "")]
  (defcommand double "Double a number, saying so when run as a command."
    [(n :number "n")]
    (when (called-as-command?) (message (string (* 2 n))))
    (* 2 n))
  (check "defcommand defines a function, called with its arguments" (= 10 (double 5)))
  (check "called from Janet, it isn't run as a command" (nil? (editor/message-text)))
  (check "call-command runs it as one, and returns its value"
         (and (= 14 (call-command :test/double 7)) (= "14" (editor/message-text))))
  (defcommand outer "Call double from inside a command." [] (double 1))
  (put ed :message nil)
  (call-command :test/outer)
  (check "a command another calls isn't run as a command" (nil? (editor/message-text)))
  (defcommand optional "Plain arguments at the end may be left out." [(a :string "a") b] [a b])
  (check "plain arguments at the end may be left out" (deep= ["x" nil] (optional "x")))
  (check "a command's old name finds it" (= :buffer/save (command/name :save)))
  (check "and runs it" (= (command/entry :save) (command/entry :buffer/save)))
  (check "spc+x finds a command by the part after its prefix"
         (deep= @[:cursor/to-line] (command/complete "to-line")))
  (check "or by its old name" (deep= @[:buffer/save] (command/complete "save")))
  # In a module's own file, the module's name is put on for you.
  (def soup (with-dyns [:current-file "/tmp/autoload/soup.janet" :dot/name-prefix :file]
              (eval '(do (defcommand make "Make soup." [] :soup) make))))
  (check "a command defined in a module takes the module's name as its prefix"
         (and (command/entry :soup/make) (nil? (command/entry :make))))
  (check "its function has the name it was given"
         (and (function? soup) (= :soup (soup)) (= :soup (call-command :soup/make))))
  (check "a name with a slash is refused: a slash means a module"
         (not (first (protect (eval '(defcommand other/stir "Stir." [] :stirred))))))
  (eval/evaluate "(defcommand typed-here \"Typed here.\" [] :typed)" "/tmp/notes.janet")
  (check "evaluated code keeps the name given, wherever its file is"
         (= :typed (call-command :typed-here)))
  (with-dyns [:current-file "/tmp/autoload/soup.janet" :dot/name-prefix :file]
    (eval '(defsetting salt 1 "Salt." :type :number)))
  (check "a setting declared in a module takes the module's name as its prefix"
         (and (settings/all-settings :soup/salt) (nil? (settings/all-settings :salt))))
  (check "and a setting's name with a slash is refused"
         (not (first (protect (eval '(defsetting other/pepper 1 "Pepper." :type :number))))))
  (check "Dot's own settings have no prefix" (settings/all-settings :status-cells)))

# A slash means a module: no module of Dot's defines a name with one.
(let [here (dyn :current-file)
      dir (string (string/slice here 0 (inc (last (string/find-all "/" here)))) "../dot/")
      def-slash ~(* (any " ") "(" (+ "defcommand" "defmacro" "defmove" "defn" "def" "var") (? "-") " "
                    (some (+ :w (set "-?!*<>="))) "/")]
  (check "no module of Dot's defines a name with a slash in it"
         (empty? (seq [f :in (os/dir dir) :when (string/has-suffix? ".janet" f)
                       line :in (string/split "\n" (slurp (string dir f)))
                       :when (peg/match def-slash line)]
                   [f line]))))

(check "with none in force, asking for it is an error"
       (with-editor nil (not (first (protect (editor))))))

(finish)
