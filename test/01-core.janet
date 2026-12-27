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
(import ../dot/keys)
(import ../dot/display)
(import ../dot/buffer :as b)
(import ../dot/render :as r)
(import ../dot/commands :as e)
(import ../dot/tables)
(import ../dot/formats :as f)
(import ../dot/customise)
(import ../dot/janet :as jm)
(import ../dot/files :as fm)
(import ../dot/archives :as ar)
(import ../dot/document :as doc)
(import ../dot/places :as pl)
(import ../dot/writing :as w)
(import ../dot/shell)
(import ../dot/mail)
(import ../dot/json)
(import ../dot/settings :as s)
(import ../dot/config)
(import ../dot/native :as n)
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
      [km how] (keys/keymap-for "HIMS" "sample" emotion)
      asm (keys/chord-assembler km)
      press (fn [g n] (asm {:press true :group g :number n}))
      release (fn [g n] (asm {:press false :group g :number n}))]
  (check "key names become Dot's: capitals to hyphens"
         (deep= @[:thumb-previous :left-scroll-up :f1 :display1 :action]
                (map keys/name-for ["ThumbPrevious" "LeftScrollUp" "F1" "Display1" "Action"])))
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
  (def [kmu howu] (keys/keymap-for "HIMS" "emotion" emotion))
  (def asmu (keys/chord-assembler kmu))
  (defn name-of [num] (asmu {:press true :group 0 :number num}) ((asmu {:press false :group 0 :number num}) :name))
  (check "the eMotion by USB names its keys as it does by Bluetooth"
         (and (= howu :table) (deep= @[:f7 :f8 :f1 :f2 :f3 :f4] (map name-of [22 23 9 10 11 12]))))
  (def saved-emotion (keys/tables "HIMS/emotion"))
  # A table of Dot's own gives keys the names the default bindings use.
  (put keys/tables "HIMS/emotion" {:names {"LeftScrollUp" :thumb-previous "LeftScrollDown" :thumb-next}})
  (def [km2 how2] (keys/keymap-for "HIMS" "emotion" emotion))
  (def asm2 (keys/chord-assembler km2))
  (asm2 {:press true :group 0 :number 16})
  (check "a table for the model renames keys"
         (and (= how2 :table) (= :thumb-previous ((asm2 {:press false :group 0 :number 16}) :name))))
  (put keys/tables "HIMS/emotion" saved-emotion)
  (put keys/tables "HIMS" {:names {"F1" :display1}})
  (check "a table for the driver serves its models"
         (= [:key :display1] (get-in (first (keys/keymap-for "HIMS" "sample" emotion)) [:groups 0 22])))
  (put keys/tables "HIMS" nil)
  (check "a BRLTTY that can't name keys falls back on a table's numbers"
         (let [[km how] (keys/keymap-for "HumanWare" "BI40" nil)]
           (and (= how :numbers) (= [:space] (get-in km [:groups 0 10])))))
  (check "and with neither, BRLTTY's own table runs the display"
         (deep= [nil :commands] (keys/keymap-for "Nobody" "x" nil)))
  (def hw (first (keys/keymap-for "HumanWare" "BI40"
                                  [[1 255 "RoutingKey"] [0 2 "Dot1"] [0 10 "Space"] [0 17 "ThumbPrevious"] [0 11 "Display1"]])))
  (check "the Brailliant's names come out as they always were"
         (and (= [:key :thumb-previous] (get-in hw [:groups 0 17])) (= [:key :display1] (get-in hw [:groups 0 11]))
              (= 1 (hw :routing-group))))
  (check "space keys by other names are space; backspace isn't"
         (let [km (keys/keymap-from-names [[0 1 "LeftSpace"] [0 2 "SpaceRight"] [0 3 "Backspace"]])]
           (and (= [:space] (get-in km [:groups 0 1])) (= [:space] (get-in km [:groups 0 2]))
                (= [:key :backspace] (get-in km [:groups 0 3]))))))

(let [ed (editor-with "one two three four five six seven eight nine ten eleven twelve")]
  (send ed (chord "5"))
  (check "spc+5 pans forward" (and (= :pan-forward (ed :last-command)) (> ((e/current ed) :col) 0)))
  (send ed (chord "2"))
  (check "spc+2 pans back" (deep= [0 0] (b/point (e/current ed))))
  (e/message ed "one two three four five six seven eight nine ten eleven twelve thirteen")
  (send ed (chord "5"))
  (check "and they pan a long message" (= 1 (get-in ed [:message :segment]))))

(let [asm (keys/chord-assembler (get-in keys/tables ["HumanWare" :numbers]))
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
       (deep= @[[0 4] [4 7]] (r/segments @[1 1 1 0 1 1 1] 5)))
(check "segments hard-break a long word"
       (deep= @[[0 3] [3 5]] (r/segments @[1 1 1 1 1] 3)))

(let [ed (editor-with "the knowledge of the world")]
  (check "line shown in contracted UEB" (string/has-prefix? "⠮⠀⠅⠀⠷⠀⠮⠀⠸⠺" (line-shown ed)))
  (check "cursor blinks with dots 7-8 on cell 0"
         (= cells/dots-7-8 (band 0xC0 (in ((ed :frame) :dots) 0)))))

(let [ed (editor-with (string/repeat "word " 12) :width 12)]
  (check "a long line shows only the segment with the cursor" (= "⠘⠺⠀⠘⠺⠀⠘⠺⠀⠘⠺⠀" (line-shown ed)))
  (send ed {:kind :key :name :thumb-next :space false :dots 0})
  (check "panning moves to the next segment" (= 20 ((e/current ed) :col))))

# ------------------------------------------------------------------
(print "-- routing into contracted braille")

(let [ed (editor-with "the knowledge")]
  (send ed (route 2))
  (check "routing to the 'knowledge' wordsign parks on its first letter"
         (= 4 ((e/current ed) :col)))
  (send ed (route 0))
  (check "routing to the 'the' sign parks on 't'" (= 0 ((e/current ed) :col))))

(let [ed (editor-with "the knowledge")]
  (e/set-local (e/current ed) :route-style :expand)
  (send ed (route 2))
  (e/redraw ed)
  (check "expand mode shows the word under the cursor uncontracted"
         (string/has-prefix? "⠮⠀⠅⠝⠕⠺⠇⠑⠙⠛⠑" (line-shown ed))))

# ------------------------------------------------------------------
(print "-- typing")

(let [ed (editor-with "")]
  (send ed ;(type-braille "⠮⠀⠅"))
  (check "contracted cells stay pending until the word ends" (= "the " (text-of ed)))
  (check "pending cells are shown at the cursor" (string/has-prefix? "⠮⠀⠅" (line-shown ed)))
  (send ed (chord "8"))
  (check "return commits the word" (= "the knowledge\n" (text-of ed))))

(let [ed (editor-with "")]
  (send ed ;(type-braille "⠓⠑⠇⠏") (typed "7"))
  (check "dot 7 deletes the last pending cell" (deep= @[(d "125") (d "15") (d "123")]
                                                      ((e/current ed) :composition)))
  (send ed (chord "123456"))
  (check "Z chord discards pending input first" (empty? ((e/current ed) :composition))))

(let [ed (editor-with "" :kind :braille :mode :braille)]
  (send ed (typed "1") (typed "12") (typed "7") (typed "12378"))
  (check "in braille mode dot 7 alone is backspace, by default" (= "⠁⣇" (text-of ed)))
  (send ed (chord "7") (chord "8"))
  (check "and spc+7 and spc+8 type dots 7 and 8" (= "⠁⣇⡀⢀" (text-of ed)))
  (send ed (typed "8"))
  (check "dot 8 alone is return" (= "⠁⣇⡀⢀\n" (text-of ed)))
  (e/set-local (e/current ed) :require-chord-for-backspace? true)
  (send ed (typed "7") (typed "8"))
  (check "with require-chord-for-backspace? on, dots 7 and 8 alone are typed"
         (= "⠁⣇⡀⢀\n⡀⢀" (text-of ed)))
  (send ed (chord "7"))
  (check "and spc+7 is backspace" (= "⠁⣇⡀⢀\n⡀" (text-of ed))))

(let [ed (editor-with "a")]
  (b/goto (e/current ed) [0 1])
  (send ed (chord "7"))
  (check "in print, spc+7 is backspace too" (= "" (text-of ed))))

# A buffer that takes typing only at its end (a conversation, a story).
(let [ed (editor-with "said> ")
      buf (e/current ed)]
  (put buf :input-start [0 6])
  (b/goto buf [0 6])
  (send ed (typed "7"))
  (check "backspacing past where typing starts says start of input"
         (and (= "start of input" (get-in ed [:message :text])) (= "said> " (text-of ed))))
  (b/goto buf [0 3])
  (send ed (typed "7"))
  (check "changing what's before it says read-only text"
         (and (= "read-only text" (get-in ed [:message :text])) (= "said> " (text-of ed)))))

(let [ed (editor-with "")]
  (e/set-local (e/current ed) :require-chord-for-backspace? true)
  (send ed (typed "7"))
  (check "a print buffer can type dot 7 too"
         (deep= @[(d "7")] ((e/current ed) :composition))))

(let [ed (editor-with "")]
  (send ed (chord "1346") ;(type-braille "⠞⠕⠛⠛⠇⠑⠤⠺⠗⠁⠏") (typed "8"))
  (check "spc+x runs a command by name (toggle-wrap)"
         (= "wrap lines" (get-in ed [:message :text])))
  # The start of a unique name runs it, and the history has the name.
  (send ed (chord "1346") ;(type-braille "⠞⠕⠛⠛⠇⠑⠤⠺⠗") (typed "8"))
  (check "the start of a name will do" (= "wrap reflow" (get-in ed [:message :text])))
  (send ed (chord "1346") (chord "1") (typed "8"))
  (check "spc+1 at spc+x brings back the last command, by its full name"
         (and (= "wrap lines" (get-in ed [:message :text]))
              (deep= @["toggle-wrap"] (get-in ed [:histories :command])))))

# ------------------------------------------------------------------
(print "-- region, copy ring, cancel")

# Narrowing, and spc+i's own keys.
(let [ed (editor-with "one two three\nfour five six\nseven")
      buf (e/current ed)
      file (string (os/getenv "TMPDIR" "/tmp") "/dot-narrow.txt")]
  (send ed (chord "134578"))
  (check "narrowing with no region says so" (= "no region" (get-in ed [:message :text])))
  (put buf :mark [0 4])
  (b/goto buf [1 4])
  (send ed (chord "134578"))
  (check "spc+134578 narrows to the region" (= "two three\nfour" (text-of ed)))
  (send ed (chord "24") (chord "24"))
  (check "spc+i twice says so, among the rest" (string/find "narrowed" (get-in ed [:message :text])))
  (b/goto buf [1 2])
  (send ed (chord "24") (typed "1"))
  (check "spc+i a: how far in, within the narrowing" (= "character 13 of 14" (get-in ed [:message :text])))
  (send ed (chord "24") (typed "17"))
  (check "spc+i 17: how far in the whole buffer" (= "character 17 of 33 in all" (get-in ed [:message :text])))
  (send ed (chord "24") (typed "123"))
  (check "spc+i l: the line" (= "line 2 of 2" (get-in ed [:message :text])))
  (send ed (chord "24") (typed "14"))
  (check "spc+i c: the column" (= "column 3 of 4" (get-in ed [:message :text])))
  (send ed (chord "24") (typed "2456"))
  (check "spc+i w: the words" (string/has-prefix? "3 words" (get-in ed [:message :text])))
  (b/goto buf [0 0])
  (b/insert-string buf "big ")
  (put buf :file file)
  (b/save-file buf)
  (check "saving while narrowed writes the whole"
         (= "one big two three\nfour five six\nseven" (string (slurp file))))
  (os/rm file)
  (send ed (chord "245678"))
  (check "spc+245678 widens, keeping what was done"
         (and (= "one big two three\nfour five six\nseven" (text-of ed))
              (not (string/find "narrowed" (e/mode-line ed buf)))))
  (send ed (chord "1356"))
  (check "and undo carries on across it" (= "one two three\nfour five six\nseven" (text-of ed)))
  (send ed (chord "245678"))
  (check "widening what isn't narrowed says so" (= "not narrowed" (get-in ed [:message :text]))))


(let [ed (editor-with "one two three")]
  (send ed (route 0 true))
  (words-forward ed 2)
  (check "space + routing key sets the mark" (deep= [0 0] ((e/current ed) :mark)))
  (send ed (chord "2578"))
  (check "X chord cuts the region" (= "three" (text-of ed)))
  (send ed (chord "456") (chord "1234"))
  (check "P chord pastes" (= "threeone two " (text-of ed)))
  (send ed (route 0 true) (chord "123456"))
  (check "Z chord clears the mark at top level" (nil? ((e/current ed) :mark))))

(let [ed (editor-with "abc def")]
  (send ed (route 0 true) (chord "6") (chord "6") (chord "6") (chord "14"))
  (send ed (route 4 true) (chord "456") (chord "14"))
  (send ed (chord "456") (chord "1234"))
  (check "spc+p pastes the entry at the pointer" (= "abc defdef" (text-of ed)))
  (send ed (chord "12347"))
  (check "spc+12347 rotates to an older entry, replacing the paste" (= "abc defabc" (text-of ed)))
  (send ed (chord "12348"))
  (check "spc+12348 rotates back to a newer one" (= "abc defdef" (text-of ed)))
  (send ed (chord "1234"))
  (check "spc+p again pastes another copy" (= "abc defdefdef" (text-of ed)))
  (send ed (chord "6") (chord "12347"))
  (check "rotating after a move inserts instead of replacing" (= "abc defdefdefabc" (text-of ed))))

# ------------------------------------------------------------------
(print "-- incremental search")

(let [ed (editor-with "alpha\nbeta\ngamma beta")]
  (send ed (chord "234") ;(type-braille "⠃⠑"))
  (check "isearch moves to the first match" (deep= [1 0] (b/point (e/current ed))))
  (check "isearch shows a status cell" (= (d "234") (band 0x3F (in (last ((ed :display) :frames)) 0))))
  (send ed (chord "234"))
  (check "S chord again finds the next match" (deep= [2 6] (b/point (e/current ed))))
  (send ed (typed "1"))
  (check "a failing search stays on the last match" (deep= [2 6] (b/point (e/current ed))))
  (check "and flags the failure" (= 0x3F (band 0x3F (in (last ((ed :display) :frames)) 0))))
  (send ed (chord "123456"))
  (check "Z chord returns to the start" (deep= [0 0] (b/point (e/current ed)))))

(let [ed (editor-with "alpha\nbeta")]
  (send ed (chord "234") ;(type-braille "⠃⠑") (typed "8"))
  (check "return accepts and leaves the mark at the start"
         (and (deep= [1 0] (b/point (e/current ed))) (deep= [0 0] ((e/current ed) :mark)))))

(let [ed (editor-with "alpha\nbeta")]
  (send ed (chord "234") ;(type-braille "⠃⠑") (chord "4"))
  (check "another command ends the search and runs" (deep= [1 0] (b/point (e/current ed)))))

# ------------------------------------------------------------------
(print "-- Janet evaluation")

(check "last form start" (= 8 (e/last-form-start "(+ 1 2) (* 3 4)")))
(check "last form start, symbol at end" (= 8 (e/last-form-start "(foo) x yy")))
(check "last form start, unfinished form" (nil? (e/last-form-start "(+ 1")))

(let [ed (editor-with "(+ 1 2)\n(* 6 7)" :mode :janet)]
  (send ed (chord "456") (chord "23568"))
  (check "eval-print-last-form inserts the result" (string/has-suffix? "(* 6 7)\n42\n" (text-of ed))))

(let [ed (editor-with "(defcommand hello \"Say hi.\" [ed] (message ed \"hi\"))" :mode :janet)]
  (send ed (chord "456") (chord "2356"))
  (check "a command defined from a Janet buffer exists" (not (nil? (e/commands :hello))))
  (send ed (chord "1346") ;(type-braille "⠓⠑⠇⠇⠕") (typed "8"))
  (check "and runs by name" (= "hi" (get-in ed [:message :text]))))

(let [ed (editor-with "(error \"boom\")" :mode :janet)]
  (send ed (chord "456") (chord "2356"))
  (check "errors become messages, not crashes" (string/has-prefix? "error: boom" (get-in ed [:message :text]))))

# ------------------------------------------------------------------
(print "-- undo and redo")

(let [ed (editor-with "")]
  (send ed ;(type-braille "⠮⠀⠅⠀"))
  (send ed ;(type-braille "⠷⠀"))
  (check "typing" (= "the knowledge of " (text-of ed)))
  (send ed (chord "1356"))
  (check "spc+z undoes the last word" (= "the knowledge " (text-of ed)))
  (send ed (chord "1356"))
  (check "and the one before" (= "the " (text-of ed)))
  (send ed (chord "2346"))
  (check "spc+the redoes" (= "the knowledge " (text-of ed)))
  (send ed (chord "7") (chord "7"))
  (send ed (chord "1356") (chord "1356"))
  (check "undo restores deleted text, a step at a time" (= "the knowledge " (text-of ed))))

(let [ed (editor-with "one two three")]
  (send ed (route 0 true))
  (words-forward ed 1)
  (send ed (chord "2578") (chord "1356"))
  (check "undo restores a cut region" (= "one two three" (text-of ed))))

(let [ed (editor-with "abc")]
  (send ed (chord "145"))
  (check "spc+d deletes at the cursor" (= "bc" (text-of ed))))

# The ends of a line.
(let [ed (editor-with "(a b)\n(longer line)\n" :mode :janet)]
  (def buf (e/current ed))
  (b/goto buf [1 4])
  (send ed (chord "46"))
  (check "spc+46 goes to the end of a line of text" (deep= [1 13] (b/point buf)))
  (send ed (chord "46"))
  (check "and stays there" (deep= [1 13] (b/point buf)))
  (send ed (chord "13") (chord "13"))
  (check "spc+k goes to its start, and stays" (deep= [1 0] (b/point buf)))
  (b/goto buf [1 4])
  (put buf :input-start [1 2])
  (send ed (chord "13"))
  (check "what's typed in an input area starts after its prompt" (deep= [1 2] (b/point buf)))
  (b/goto buf [1 1])
  (send ed (chord "13"))
  (check "the prompt has its own start" (deep= [1 0] (b/point buf)))
  (b/goto buf [2 0])
  (send ed (chord "46") (chord "13"))
  (check "an empty line is both" (deep= [2 0] (b/point buf))))

(let [ed (editor-with (string prose "\n\nlast") :width 20)]
  (def buf (e/current ed))
  (def lines (r/layout-block buf (r/block-of buf 0) 20))
  (check "the text wraps" (> (length lines) 2))
  (var ok true)
  (each k (range (length lines))
    (b/goto buf ((in lines k) :start))
    (e/redraw ed)
    (def width (get-in ed [:frame :width]))
    (send ed (chord "46"))
    (def end (b/point buf))
    (def at (r/locate buf end width))
    (unless (= k (at :k)) (set ok false))
    (send ed (chord "46"))
    (unless (deep= end (b/point buf)) (set ok false))
    (send ed (chord "13"))
    (unless (deep= ((in lines k) :start) (b/point buf)) (set ok false)))
  (check "in reflowed text they're the ends of each display line" ok)
  (b/goto buf ((last lines) :start))
  (send ed (chord "46"))
  (check "the last ends where the paragraph does" (deep= [3 (b/line-length buf 3)] (b/point buf))))

(let [ed (editor-with "" )]
  (send ed ;(type-braille "⠺⠕⠗⠙") (chord "13"))
  (check "what's being typed goes in first" (and (= "word" (text-of ed)) (deep= [0 0] (b/point (e/current ed)))))
  (send ed (chord "46"))
  (check "and the end is after it" (deep= [0 4] (b/point (e/current ed)))))

# The editor in force
(let [ed1 (editor-with "one")
      ed2 (editor-with "two")]
  (check "a new editor is the one in force" (= ed2 (e/editor)))
  (check "an editor is known as one, a buffer isn't"
         (and (e/editor? ed1) (not (e/editor? (e/current ed1))) (not (e/editor? nil))))
  (check "a function given the editor uses it" (= "one" (b/text (e/current ed1))))
  (check "left out, it's the one in force" (= "two" (b/text (e/current))))
  (e/message "hello")
  (check "with more arguments too" (= "hello" ((ed2 :message) :text)))
  (check "another bound with with-dyns is in force inside"
         (with-dyns [:editor ed1] (= "one" (b/text (e/current)))))
  (send ed1 (chord "46"))
  (check "an event's editor is in force while it's handled" (= ed1 (e/editor)))
  (e/defed both "Its editor and argument." [ed x] [ed x])
  (check "defed: with the editor or without" (and (deep= [ed2 1] (both ed2 1)) (deep= [ed1 1] (both 1))))
  (check "defed documents that it may be left out"
         (string/has-suffix? "The editor may be left out." ((dyn 'e/message) :doc)))
  (e/defcommand test/where-am-i "Say which buffer." [] (e/message (b/text (e/current))))
  (e/defcommand test/add "Add to a number." [(n :number "n")] (e/message (string (+ n 1))))
  (e/defcommand test/old-style "As before." [ed (n :number "n")] (e/message ed (string n)))
  (e/call-command :test/where-am-i)
  (check "a command without ed uses the editor in force" (= "one" ((ed1 :message) :text)))
  (e/call-command :test/add 41)
  (check "and reads its arguments" (= "42" ((ed1 :message) :text)))
  (e/call-command ed2 :test/old-style 7)
  (check "a command with ed is given it" (= "7" ((ed2 :message) :text))))

(check "with none in force, asking for it is an error"
       (with-dyns [:editor false] (not (first (protect (e/editor))))))

(finish)
