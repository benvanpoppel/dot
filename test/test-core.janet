# Tests for the Janet core, driven through events on a recording display.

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
(import ../dot/fiction :as fic)
(import ../dot/document :as doc)
(import ../dot/places :as pl)
(import ../dot/writing :as w)
(import ../dot/shell)
(import ../dot/mail)
(import ../dot/json)
(import ../dot/settings :as s)
(import ../dot/config)
(import ../dot/native :as n)

# Tests keep their Dot files out of your own ~/.dot.d.
(def test-home (string (os/getenv "TMPDIR" "/tmp") "/dot-test-home"))
(sh/rm test-home)
(os/mkdir test-home)
(os/setenv "DOT_HOME" test-home)

(var failures 0)
(defn check [what ok]
  (unless ok (++ failures) (eprint "FAIL: " what))
  (when ok (print "ok   " what)))

(defn d [s] (cells/dots s))
(defn braille-of [dots] (n/utf8-encode (map cells/cell->cp dots)))

(defn editor-with [text &named kind mode width]
  (def ed (e/new-editor (display/test :width (or width 40))))
  (e/add-buffer ed (b/new :text text :format (if (= kind :braille) :braille nil) :mode (or mode :text)))
  (e/redraw ed)
  ed)

(defn send [ed & evs]
  (each ev evs (e/handle-event ed ev) (e/redraw ed))
  ed)

(defn typed [s] {:kind :dots :dots (d s)})
(defn chord [s] {:kind :chord :dots (d s)})
(def space {:kind :dots :dots 0})
(defn route [c &opt sp] {:kind :route :cell c :space (truthy? sp)})

(defn type-braille
  "Events for typing a Unicode braille string."
  [s]
  (map |(if (= $ 0x2800) space {:kind :dots :dots (cells/cp->cell $)})
       (n/utf8-decode s)))

(defn label-braille [text] (get (n/louis-translate "en-ueb-g2.ctb" text) :braille))

# Key events for typing `text` in computer braille (replaces Janet's comp).
(defn comp [text] (type-braille (get (n/louis-translate "en-us-comp8-ext.utb" text) :braille)))

(defn text-of [ed] (b/text (e/current ed)))
(defn line-shown [ed] (braille-of (map |(band $ 0x3F) ((ed :frame) :dots))))

# ------------------------------------------------------------------
(print "-- cells and keys")

(check "dots from numbers" (= 0x19 (d "145")))
(check "dots to numbers" (= "145" (cells/dots->string 0x19)))
(check "BRF letters" (= (d "125") (cells/brf->cell (chr "H"))))

# Which key is which, from BRLTTY's names for a display's keys.
(let [emotion [[1 255 "RoutingKey"]
               [0 0 "Dot1"] [0 1 "Dot2"] [0 2 "Dot3"] [0 3 "Dot4"] [0 4 "Dot5"] [0 5 "Dot6"] [0 6 "Dot7"] [0 7 "Dot8"]
               [0 8 "Space"] [0 16 "LeftScrollUp"] [0 19 "LeftScrollDown"] [0 17 "RightScrollUp"] [0 18 "RightScrollDown"]
               [0 11 "Control"] [0 12 "Alt"] [0 22 "F1"] [0 23 "F2"] [0 9 "F3"] [0 10 "F4"]]
      [km how] (keys/keymap-for "HIMS" "emotion" emotion)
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
  # A table of Dot's own gives keys the names the default bindings use.
  (put keys/tables "HIMS/emotion" {:names {"LeftScrollUp" :thumb-previous "LeftScrollDown" :thumb-next}})
  (def [km2 how2] (keys/keymap-for "HIMS" "emotion" emotion))
  (def asm2 (keys/chord-assembler km2))
  (asm2 {:press true :group 0 :number 16})
  (check "a table for the model renames keys"
         (and (= how2 :table) (= :thumb-previous ((asm2 {:press false :group 0 :number 16}) :name))))
  (put keys/tables "HIMS/emotion" nil)
  (put keys/tables "HIMS" {:names {"F1" :display1}})
  (check "a table for the driver serves its models"
         (= [:key :display1] (get-in (first (keys/keymap-for "HIMS" "emotion" emotion)) [:groups 0 22])))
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
  (send ed (chord "1356"))
  (check "Z chord discards pending input first" (empty? ((e/current ed) :composition))))

(let [ed (editor-with "" :kind :braille)]
  (send ed (typed "7") (typed "8") (typed "12378"))
  (check "braille buffers type dots 7 and 8 as dots" (= "⡀⢀⣇" (text-of ed)))
  (send ed (chord "7"))
  (check "and use the dot 7 chord for backspace" (= "⡀⢀" (text-of ed))))

(let [ed (editor-with "")]
  (send ed (chord "123456") ;(type-braille "⠞⠕⠛⠛⠇⠑⠤⠙⠕⠞⠎⠼⠛⠓") (typed "8"))
  (send ed (typed "7"))
  (check "spc+123456 runs a command by name (toggle-dots78)"
         (deep= @[(d "7")] ((e/current ed) :composition))))

# ------------------------------------------------------------------
(print "-- region, copy ring, cancel")

(defn words-forward [ed n] (repeat n (e/call-command ed :next-word)) (e/redraw ed) ed)

(let [ed (editor-with "one two three")]
  (send ed (route 0 true))
  (words-forward ed 2)
  (check "space + routing key sets the mark" (deep= [0 0] ((e/current ed) :mark)))
  (send ed (chord "1346"))
  (check "X chord cuts the region" (= "three" (text-of ed)))
  (send ed (chord "456") (chord "1234"))
  (check "P chord pastes" (= "threeone two " (text-of ed)))
  (send ed (route 0 true) (chord "1356"))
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
  (send ed (chord "1356"))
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
  (send ed (chord "123456") ;(type-braille "⠓⠑⠇⠇⠕") (typed "8"))
  (check "and runs by name" (= "hi" (get-in ed [:message :text]))))

(let [ed (editor-with "(error \"boom\")" :mode :janet)]
  (send ed (chord "456") (chord "2356"))
  (check "errors become messages, not crashes" (= "boom" (get-in ed [:message :text]))))

# ------------------------------------------------------------------
(print "-- undo and redo")

(let [ed (editor-with "")]
  (send ed ;(type-braille "⠮⠀⠅⠀"))
  (send ed ;(type-braille "⠷⠀"))
  (check "typing" (= "the knowledge of " (text-of ed)))
  (send ed (chord "2346"))
  (check "spc+the undoes the last word" (= "the knowledge " (text-of ed)))
  (send ed (chord "2346"))
  (check "and the one before" (= "the " (text-of ed)))
  (send ed (chord "23467"))
  (check "spc+the with dot 7 redoes" (= "the knowledge " (text-of ed)))
  (send ed (chord "7") (chord "7"))
  (send ed (chord "2346") (chord "2346"))
  (check "undo restores deleted text, a step at a time" (= "the knowledge " (text-of ed))))

(let [ed (editor-with "one two three")]
  (send ed (route 0 true))
  (words-forward ed 1)
  (send ed (chord "1346") (chord "2346"))
  (check "undo restores a cut region" (= "one two three" (text-of ed))))

(let [ed (editor-with "abc")]
  (send ed (chord "145"))
  (check "spc+d deletes at the cursor" (= "bc" (text-of ed))))

(print "-- prefixes, arguments, help")

(let [ed (editor-with "one\ntwo\n\nthree\nfour\n\nfive")]
  (send ed (chord "46"))
  (check "spc+46 moves to the next paragraph" (deep= [3 0] (b/point (e/current ed))))
  (send ed (chord "46") (chord "13"))
  (check "spc+k moves back a paragraph" (deep= [3 0] (b/point (e/current ed))))
  (send ed (chord "245"))
  (check "a prefix key shows its name" (string/has-prefix? "⠚⠥⠍⠏⠀⠤" (braille-of (last ((ed :display) :frames)))))
  (send ed (typed "123") ;(type-braille "⠼⠑") (typed "8"))
  (check "spc+j l jumps to a line typed at a prompt" (= 4 ((e/current ed) :line)))
  (send ed (chord "245") (chord "123"))
  (check "a chord after a prefix is its own key, not its letter"
         (and (= 4 ((e/current ed) :line)) (nil? (ed :waiting)) (nil? (ed :prefix))
              (= "spc+j spc+l is not bound" (get-in ed [:message :text]))))
  (send ed (chord "245") (typed "1346"))
  (check "a letter after a prefix that isn't bound says so, and isn't typed"
         (and (= "spc+j x is not bound" (get-in ed [:message :text])) (not (string/find "x" (text-of ed)))))
  (send ed (chord "245") (chord "125"))
  (check "spc+h after a prefix lists the keys under it"
         (and (= "keys" ((e/current ed) :name))
              (= "spc+j a places/add-bookmark\nspc+j b places/bookmarks\nspc+j l jump-to-line\nspc+j m jump-to-mark\nspc+j p jump-to-position"
                 (text-of ed))))
  (send ed (typed "12345") (chord "124") (typed "134") (chord "125"))
  (check "after several prefixes, those under the last"
         (= "spc+f m b buffer-manager\nspc+f m f files/open\nspc+f m m mail/open" (text-of ed)))
  (send ed (typed "12345") (chord "124") (chord "125"))
  (check "a prefix inside a prefix is listed with its own keys"
         (and (string/find "\nspc+f m manager prefix\nspc+f m b buffer-manager\n" (text-of ed))
              (string/find "\nspc+f s save\n" (text-of ed))))
  (send ed (typed "12345"))
  (send ed (chord "156"))
  (check "so does a key on its own" (= "spc+156 is not bound" (get-in ed [:message :text])))
  (send ed {:kind :key :name :thumb-left :dots (d "1")})
  (check "and any control" (= "thumb-left+a is not bound" (get-in ed [:message :text])))
  (send ed (chord "245") (typed "123") (chord "156"))
  (check "at a prompt too, which carries on"
         (and (= "spc+156 is not bound" (get-in ed [:message :text])) (ed :waiting)))
  (send ed (chord "1356"))
  (put (e/current ed) :read-only true)
  (send ed (typed "1356") space)
  (check "where nothing can be typed, a letter is a key like any other"
         (= (string "space is not bound; " ((e/current ed) :name) " is read-only") (get-in ed [:message :text])))
  (put (e/current ed) :read-only false)
  (send ed (chord "136") (typed "1") (typed "245") (chord "245") (typed "123"))
  (check "or the line comes from a numeric argument" (= 6 ((e/current ed) :line)))
  (send ed (chord "136") (typed "1") (typed "1") (chord "245") (typed "1234"))
  (check "spc+j p jumps to a character position" (deep= [3 1] (b/point (e/current ed)))))

(let [ed (editor-with "abcdefghijklmnopqrstuvwxyz")]
  (send ed (chord "136") (chord "6"))
  (check "spc+u repeats the next command 4 times" (= 4 ((e/current ed) :col)))
  (send ed (chord "136") (chord "136") (chord "6"))
  (check "spc+u twice makes 16" (= 20 ((e/current ed) :col)))
  (send ed (chord "6"))
  (check "the argument is used once" (= 21 ((e/current ed) :col)))
  (send ed (chord "136") (typed "3456") (typed "14") (chord "3"))
  (check "spc+u takes typed digits, with the number sign" (= 18 ((e/current ed) :col)))
  (send ed (chord "136") (typed "1") (typed "2") (typed "7") (chord "3"))
  (check "dot 7 deletes a digit" (= 17 ((e/current ed) :col))))

(let [ed (editor-with "abc")]
  (send ed (chord "125") (typed "13") (chord "14"))
  (check "spc+h k describes a key" (string/has-prefix? "copy:" (get-in ed [:message :text])))
  (send ed (chord "125") (typed "13") (chord "124") (typed "234"))
  (check "including keys under a prefix" (string/has-prefix? "save:" (get-in ed [:message :text])))
  (send ed (chord "125") (typed "13") (chord "12") (typed "2345") (typed "134"))
  (check "and under nested prefixes" (string/has-prefix? "set-message-table (table-name):" (get-in ed [:message :text])))
  (send ed (chord "24"))
  (check "spc+i gives buffer info" (string/has-prefix? "untitled, line 1 of 1" (get-in ed [:message :text])))
  (send ed (chord "125") (typed "12"))
  (check "spc+h b lists bindings in a buffer"
         (and (= "keys" ((e/current ed) :name))
              (string/find "spc+c copy" (text-of ed))
              (string/find "spc+f s save" (text-of ed))))
  (check "the bindings buffer is read-only"
         (do (send ed (typed "1")) (string/find "read-only" (get-in ed [:message :text]))))
  (send ed (chord "134"))
  (check "spc+m lists applications" (= "applications" ((e/current ed) :name)))
  (send ed (chord "4") (chord "4") (chord "4") (typed "8"))
  (check "return in the menu runs one (messages)"
         (and (= "messages" ((e/current ed) :name)) (string/find "untitled, line" (text-of ed))))
  (send ed (chord "125") (typed "1") ;(type-braille "⠏⠁⠎⠞⠑") (typed "8"))
  (check "spc+h a lists matching commands" (and (= "apropos" ((e/current ed) :name))
                                                (string/find "paste-older" (text-of ed))))
  (send ed (chord "125") (typed "134"))
  (check "spc+h m describes the mode" (string/find "output table: en-us-comp8" (text-of ed)))
  (send ed (chord "125") (typed "124") ;(type-braille "⠗⠑⠁⠙⠤⠝⠥⠍⠃⠑⠗") (typed "8"))
  (check "spc+h f shows a function's documentation"
         (string/find "numeric argument" (text-of ed))))

(let [ed (editor-with "abc")]
  (def km @{})
  (put e/minor-mode-keymaps :test km)
  (e/bind (e/chord "1256") :end-of-buffer km)
  (array/push ((e/current ed) :minor-modes) :test)
  (send ed (chord "1256"))
  (check "minor mode keymaps are searched first" (= 3 ((e/current ed) :col)))
  (put e/minor-mode-keymaps :test nil))

(let [ed (editor-with "abc")]
  (send ed (chord "125") (typed "2456") ;(type-braille "⠚⠥⠍⠏⠤⠞⠕⠤⠇⠊⠝⠑") (typed "8"))
  (check "spc+h w says where a command is"
         (= "jump-to-line is on spc+j l" (get-in ed [:message :text])))
  (send ed (chord "125") (typed "2456") ;(type-braille "⠊⠝⠎⠑⠗⠞⠤⠋⠊⠇⠑") (typed "8"))
  (check "including prefixes" (string/find "spc+f i" (get-in ed [:message :text])))
  (send ed (chord "125") (typed "2456") ;(type-braille "⠁⠉⠞⠊⠧⠁⠞⠑⠤⠊⠞⠑⠍") (typed "8"))
  (check "and commands with no key here" (string/find "not on any key" (get-in ed [:message :text])))
  (send ed (chord "123456") ;(type-braille "⠑⠝⠙⠤⠕⠋⠤⠃⠥⠋⠋⠑⠗") (typed "8"))
  (check "running a bound command by name mentions its key"
         (and (= 3 ((e/current ed) :col))
              (= "end-of-buffer is on spc+456" (get-in ed [:message :text])))))

(print "-- completion (spc+45)")

(defn prompt-text
  "The last frame, without trailing blank cells (dots 7-8 kept)."
  [ed]
  (def cs (seq [x :in (last ((ed :display) :frames))] x))
  (while (and (not (empty? cs)) (= 0 (last cs))) (array/pop cs))
  (braille-of cs))

(let [ed (editor-with "abc")]
  (send ed (chord "123456") ;(type-braille "⠚⠥⠍⠏⠤⠞⠕⠤⠇") (chord "45"))
  (check "spc+45 completes a command name at the prompt"
         (string/has-suffix? "⠚⠥⠍⠏⠤⠞⠕⠤⠇⠊⠝⠑⣀" (prompt-text ed)))
  (send ed (typed "8"))
  (check "and the completed command runs" (not (nil? (ed :waiting))))
  (send ed (chord "1356"))
  (send ed (chord "123456") ;(type-braille "⠎⠁⠧") (chord "45"))
  (check "several matches complete to their common part"
         (string/has-suffix? "⠎⠁⠧⠑⣀" (prompt-text ed)))
  (send ed (chord "45"))
  (check "then spc+45 cycles through the others"
         (string/has-suffix? "⠎⠁⠧⠑⠤⠁⠎⣀" (prompt-text ed)))
  (send ed (chord "45"))
  (check "to the next one" (string/has-suffix? "⠎⠁⠧⠑⠤⠞⠗⠁⠝⠎⠇⠁⠞⠊⠕⠝⠤⠗⠥⠇⠑⠎⣀" (prompt-text ed)))
  (send ed (chord "1356") (chord "123456") ;(type-braille "⠟⠟⠟") (chord "45"))
  (check "no match says so" (= "no completions" (get-in ed [:message :text])))
  (send ed (typed "7") (chord "1356")))

(let [ed (editor-with "abc")]
  (send ed (chord "123456") ;(type-braille "⠎⠁⠧") (chord "48"))
  (check "spc+48 at a prompt shows the first completion" (string/has-suffix? "⠎⠁⠧⠑⣀" (prompt-text ed)))
  (send ed (chord "48"))
  (check "and the next" (string/has-suffix? "⠎⠁⠧⠑⠤⠁⠎⣀" (prompt-text ed)))
  (send ed (chord "17"))
  (check "spc+17 goes back" (string/has-suffix? "⠎⠁⠧⠑⣀" (prompt-text ed)))
  (send ed (chord "17"))
  (check "and round to the last" (string/has-suffix? "⠎⠁⠧⠑⠤⠞⠗⠁⠝⠎⠇⠁⠞⠊⠕⠝⠤⠗⠥⠇⠑⠎⣀" (prompt-text ed)))
  (send ed (typed "7") (typed "7") (chord "45") (chord "48"))
  (check "after spc+45, spc+48 steps from what's there"
         (string/has-suffix? "⠎⠁⠧⠑⠤⠞⠗⠁⠝⠎⠇⠁⠞⠊⠕⠝⠤⠗⠥⠇⠑⠎⣀" (prompt-text ed)))
  (send ed (chord "1356"))
  (send ed (chord "123456") ;(type-braille "⠵⠵⠵") (chord "48"))
  (check "with nothing to offer it says so" (= "no completions" (get-in ed [:message :text])))
  (send ed (typed "7") (chord "1356"))
  (check "a prompt's label ends in a colon, a question in its question mark"
         (and (= "file:" (e/prompt-label "file")) (= "save to:" (e/prompt-label "save to: "))
              (= "send it?" (e/prompt-label "send it?"))))
  (send ed (chord "245") (typed "123"))
  (check "so a prompt reads as one" (string/has-prefix? "⠇⠔⠑⠒" (prompt-text ed)))
  (send ed (chord "1356")))

(let [ed (editor-with "(string/tri" :mode :janet)]
  (send ed (chord "456") (chord "45"))
  (check "spc+45 in a Janet buffer completes as far as it can" (= "(string/trim" (text-of ed)))
  (send ed (chord "48"))
  (check "then spc+48 shows the next completion" (= "(string/triml" (text-of ed)))
  (send ed (chord "48"))
  (check "and the next" (= "(string/trimr" (text-of ed)))
  (send ed (chord "17"))
  (check "spc+17 the one before" (= "(string/triml" (text-of ed)))
  (send ed (chord "3") (chord "17"))
  (check "after anything else, spc+17 is whatever else it's bound to"
         (and (= "(string/triml" (text-of ed)) (= "spc+17 is not bound" (get-in ed [:message :text])))))

(let [dir (string (os/getenv "TMPDIR" "/tmp") "/dot-here")]
  (sh/rm dir)
  (sh/create-dirs (string dir "/notes"))
  (spit (string dir "/notes/todo.txt") "milk")
  (def ed (editor-with ""))
  (put (e/current ed) :directory dir)
  (send ed (chord "124") (typed "135"))
  (check "a file prompt starts from the buffer's folder"
         (string/has-suffix? (string (get (n/louis-translate "en-us-comp8-ext.utb" (string dir "/")) :braille) "⣀")
                             (prompt-text ed)))
  (send ed ;(comp "no") (chord "45") (chord "45") (typed "8"))
  (check "so a name in it is all that's typed" (= "milk" (text-of ed)))
  (put ed :buffer (first (ed :buffers)))
  (send ed (chord "124") (typed "135") ;(comp (string dir "/notes/to")) (chord "45"))
  (check "a path from the root can be typed straight after it, and completes"
         (string/has-suffix? (string (get (n/louis-translate "en-us-comp8-ext.utb" (string "/" dir "/notes/todo.txt")) :braille) "⣀")
                             (prompt-text ed)))
  (send ed (typed "8"))
  (check "and opens" (and (= "milk" (text-of ed)) (= (string dir "/notes/todo.txt") ((e/current ed) :file))))
  (put ed :buffer (first (ed :buffers)))
  (check "a second start is where the path begins"
         (and (= "/etc/hosts" (e/path-typed "~/notes//etc/hosts"))
              (= (string (os/getenv "HOME") "/x") (e/path-typed "/a/b/~/x"))
              (= "/a/b" (e/path-typed " /a/b "))))
  (send ed (chord "124") (typed "135") (typed "8"))
  (check "return on the folder alone opens the file manager there"
         (and (= :files ((e/current ed) :mode)) (= dir ((e/current ed) :directory))))
  (send ed (chord "124") (typed "135") (chord "1") (chord "1"))
  (check "file prompts remember what you gave them"
         (string/has-suffix? (string (get (n/louis-translate "en-us-comp8-ext.utb" "notes/todo.txt") :braille) "⣀") (prompt-text ed)))
  (send ed (chord "1356"))
  (sh/rm dir))

(let [ed (editor-with "first")]
  (e/add-buffer ed (b/new :name "shopping list" :text "eggs"))
  (send ed (chord "124") (typed "12") ;(type-braille "⠎⠓") (chord "45") (typed "8"))
  (check "buffer names complete" (= "eggs" (text-of ed))))

(let [dir (string (os/getenv "TMPDIR" "/tmp") "/dot-complete")]
  (os/mkdir dir) (os/mkdir (string dir "/notes"))
  (spit (string dir "/notes/todo.txt") "milk")
  (def ed (editor-with ""))
  (def typed-path (get (n/louis-translate "en-us-comp8-ext.utb" (string dir "/no")) :braille))
  (send ed (chord "124") (typed "135") ;(type-braille typed-path) (chord "45") (chord "45") (typed "8"))
  (check "file paths complete a folder, then a file in it" (= "milk" (text-of ed)))
  (os/rm (string dir "/notes/todo.txt")) (os/rmdir (string dir "/notes")) (os/rmdir dir))

(let [ed (editor-with "")]
  (send ed (chord "12") (typed "2345") (typed "135")
        ;(type-braille (get (n/louis-translate "en-us-comp8-ext.utb" "en-ueb-g") :braille))
        (chord "45") (chord "45") (typed "8"))
  (check "table names complete from liblouis's list"
         (string/has-prefix? "output table en-ueb-g" (get-in ed [:message :text]))))

(let [ed (editor-with "(string/asc" :mode :janet)]
  (send ed (chord "456") (chord "45"))
  (check "spc+45 completes a Janet name in a Janet buffer" (= "(string/ascii-" (text-of ed)))
  (send ed (chord "45"))
  (check "and cycles" (= "(string/ascii-lower" (text-of ed)))
  (send ed (chord "45"))
  (check "through the choices" (= "(string/ascii-upper" (text-of ed))))

(let [ed (editor-with "")]
  (send ed (chord "125") (typed "124")
        ;(type-braille (get (n/louis-translate "en-us-comp8-ext.utb" "read-num") :braille))
        (chord "45") (typed "8"))
  (check "spc+h f completes function names" (string/find "numeric argument" (text-of ed))))

(print "-- buffers, reverse search, quit")

(let [ed (editor-with "first")]
  (e/add-buffer ed (b/new :name "second" :text "second"))
  (send ed (chord "56"))
  (check "spc+56 shows the next buffer" (= "first" (text-of ed)))
  (send ed (chord "23"))
  (check "spc+23 shows the previous buffer" (= "second" (text-of ed)))
  (send ed (chord "124") (typed "134") (typed "12"))
  (check "spc+f m b lists buffers" (and (= "buffers" ((e/current ed) :name))
                                        (= "untitled\nsecond" (text-of ed))))
  (send ed (typed "8"))
  (check "and return shows one" (= "first" (text-of ed)))
  (send ed ;(type-braille "⠭⠀"))
  (put (e/current ed) :file "/nonexistent")
  (send ed (chord "124") (typed "13"))
  (check "closing a modified buffer asks y or n" (not (nil? (ed :waiting))))
  (send ed (typed "1345"))
  (check "n keeps it" (and (nil? (ed :waiting)) (= "it first" (text-of ed))))
  (send ed (chord "124") (typed "13") (typed "13456"))
  (check "y closes it" (= "second" (text-of ed))))

(print "-- leaving buffers")

(let [ed (editor-with "one")]
  (def one (e/current ed))
  (def two (e/add-buffer ed (b/new :name "two" :text "two")))
  (def three (e/add-buffer ed (b/new :name "three" :text "three")))
  (e/redraw ed)
  # Look at one, then three, then close three: back to one, not two.
  (send ed (chord "124") (typed "12") ;(type-braille "⠥⠝⠞") (chord "45") (typed "8"))
  (check "switched to the first buffer" (= one (e/current ed)))
  (put ed :buffer three) (e/redraw ed)
  (send ed (chord "124") (typed "13"))
  (check "closing a buffer goes back to the one you were looking at before" (= one (e/current ed)))
  (send ed (chord "124") (typed "12345"))
  (check "spc+f q leaves a buffer without closing it" (and (= two (e/current ed)) (index-of one (ed :buffers))))
  (send ed (chord "124") (typed "12345"))
  (check "and goes to the back: leaving the next doesn't return to it yet" (= one (e/current ed)))
  (def list (e/add-buffer ed (b/new :name "list" :text "a\nb" :read-only true)))
  (e/redraw ed)
  (send ed (typed "12345"))
  (check "q leaves a read-only buffer" (and (= one (e/current ed)) (index-of list (ed :buffers))))
  (send ed (typed "12345"))
  (check "but is a letter where you can type"
         (and (= one (e/current ed)) (= 1 (length (one :composition)))))
  (e/remove-buffer ed two) (e/remove-buffer ed list)
  (send ed (chord "124") (typed "12345"))
  (check "with no other buffer, there's nowhere to go"
         (and (= one (e/current ed)) (= "there's no other buffer" (get-in ed [:message :text])))))

(let [ed (editor-with "a")]
  (e/add-buffer ed (b/new :name "b" :text "b"))
  (e/add-buffer ed (b/new :name "c" :text "c"))
  (e/add-buffer ed (b/new :name "d" :text "d"))
  (e/redraw ed)
  (defn now [] (text-of ed))
  (send ed (chord "23"))
  (check "spc+23 goes to the buffer you looked at before" (= "c" (now)))
  (send ed (chord "23"))
  (check "again goes further back, not to and fro" (= "b" (now)))
  (send ed (chord "56"))
  (check "spc+56 undoes it" (= "c" (now)))
  (send ed (chord "56"))
  (check "and again" (= "d" (now)))
  (send ed (chord "23") (chord "23") (chord "23") (chord "23"))
  (check "going back far enough comes round" (= "d" (now))))

(let [ed (editor-with "text")]
  (def text (e/current ed))
  (e/add-buffer ed (b/new :name "other" :text "other"))
  (e/redraw ed)
  (send ed (chord "124") (typed "134") (typed "12") (typed "8"))
  (check "a list that led somewhere goes to the back" (= text (e/current ed)))
  (send ed (chord "124") (typed "13"))
  (check "so closing where it led returns to what you had before it" (= "other" ((e/current ed) :name))))

(print "-- the file manager")


(let [root (string (os/getenv "TMPDIR" "/tmp") "/dot-fm")
      dir (string root "/here")
      home (string root "/home")]
  (sh/rm root)
  (os/mkdir root) (os/mkdir dir) (os/mkdir home)
  (os/setenv "DOT_HOME" home)
  (os/mkdir (string dir "/sub"))
  (spit (string dir "/a.txt") "hello file")
  (spit (string dir "/b.txt") "bee")
  (spit (string dir "/.hidden") "x")
  (def ed (editor-with ""))
  (put (e/current ed) :directory dir)
  (send ed (chord "124") (typed "134") (typed "124"))
  (def today (string ", " (fm/date-text (os/time))))
  (check "spc+f m f lists the folder, folders first, hidden files hidden"
         (= (string "../\nsub/, 0 entries\na.txt, 10 bytes" today "\nb.txt, 3 bytes" today)
            (text-of ed)))
  (check "the buffer is in files mode" (= :files ((e/current ed) :mode)))
  (check "spc+i says where and how much"
         (string/find (string dir ", 1 folder, 2 files, sorted by name")
                      (e/mode-line ed (e/current ed))))
  (check "dates are short" (and (= "1 jan 2020" (fm/date-text (os/mktime {:year 2020 :month 0 :month-day 0 :hours 12})))
                                (string/has-prefix? "today " (fm/date-text (os/time)))))
  # h shows hidden files; s sorts by size; again for date; once more for name.
  (send ed (typed "125"))
  (check "h shows hidden files" (string/find ".hidden" (text-of ed)))
  (send ed (typed "125") (typed "234"))
  (check "s sorts by size, largest first"
         (string/has-prefix? "../\nsub/, 0 entries\na.txt" (text-of ed)))
  (send ed (typed "234") (typed "234"))
  # x marks and moves on; u unmarks.
  (send ed (chord "123") (chord "4") (chord "4") (typed "1346"))
  (check "x marks the entry" (string/find "* a.txt" (text-of ed)))
  (check "and moves to the next" (= 3 ((e/current ed) :line)))
  (send ed (typed "136"))
  (check "u unmarks all" (not (string/find "*" (text-of ed))))
  # c copies the entry under the cursor (b.txt) into sub/.
  (send ed (typed "14") ;(type-braille "⠎⠥⠃") (typed "8"))
  (check "c copies into a folder" (= "bee" (string (slurp (string dir "/sub/b.txt")))))
  (check "the folder's count changes" (string/find "sub/, 1 entry" (text-of ed)))
  # c onto an existing file asks first.
  (send ed (typed "14") ;(type-braille "⠎⠥⠃") (typed "8"))
  (check "copying over a file asks" (not (nil? (ed :waiting))))
  (send ed (typed "1345"))
  (check "n leaves it" (nil? (ed :waiting)))
  # r renames b.txt to c.txt; the cursor follows it.
  (send ed (typed "1235") (typed "7") (typed "7") (typed "7") (typed "7") (typed "7")
        ;(type-braille "⠉⠨⠞⠭⠞") (typed "8"))
  (check "r renames" (and (os/stat (string dir "/c.txt")) (not (os/stat (string dir "/b.txt")))))
  (check "and the cursor stays on it"
         (string/has-prefix? "c.txt" (n/utf8-encode (b/line-at (e/current ed) ((e/current ed) :line)))))
  # m moves marked entries: a.txt and c.txt into sub.
  (send ed (chord "123") (chord "4") (chord "4") (typed "1346") (typed "1346"))
  (send ed (typed "134") ;(type-braille "⠎⠥⠃") (typed "8"))
  (check "m moves the marked entries"
         (and (os/stat (string dir "/sub/a.txt")) (os/stat (string dir "/sub/c.txt"))
              (not (os/stat (string dir "/a.txt")))))
  (check "and unmarks them" (= "../\nsub/, 3 entries" (text-of ed)))
  # n makes a folder.
  (send ed (typed "1345") ;(type-braille "⠝⠑⠺") (typed "8"))
  (check "n makes a folder" (fm/dir? (string dir "/new")))
  # return goes in; return on ../ comes back to the folder you left.
  (send ed (chord "123") (chord "4") (chord "4") (typed "8"))
  (check "return enters a folder" (string/has-prefix? "../\na.txt" (text-of ed)))
  (send ed (chord "123") (typed "8"))
  (check "../ goes up, back onto the folder you left"
         (string/has-prefix? "sub/" (n/utf8-encode (b/line-at (e/current ed) ((e/current ed) :line)))))
  (send ed (typed "8") (chord "4") (typed "8"))
  (check "return opens a file" (= "hello file" (text-of ed)))
  (check "in the mode its name chooses" (= :text ((e/current ed) :mode)))
  # Back to the file manager: it opens on the file's folder.
  (send ed (chord "124") (typed "134") (typed "124") (chord "4"))
  (check "spc+f m f opens on the file's folder" (string/has-suffix? "/sub" ((e/current ed) :directory)))
  # d sends a.txt to the trash, after asking.
  (send ed (typed "145"))
  (check "d asks first" (not (nil? (ed :waiting))))
  (send ed (typed "13456"))
  (check "d moves to the trash"
         (and (not (os/stat (string dir "/sub/a.txt")))
              (= 1 (length (fm/trash-index)))
              (= "hello file" (string (slurp (string (fm/trash-dir) "/" (first (keys (fm/trash-index)))))))))
  (e/start-command ed |(e/call-command ed :files/restore-from-trash))
  (check "restore-from-trash lists it" (string/has-prefix? "a.txt, from " (text-of ed)))
  (send ed (typed "8"))
  (check "return puts it back" (and (= "hello file" (string (slurp (string dir "/sub/a.txt"))))
                                    (empty? (fm/trash-index))))
  (fm/trash (string dir "/sub/c.txt"))
  (e/start-command ed |(e/call-command ed :files/empty-trash))
  (send ed ;(type-braille "⠽⠑⠎") (typed "8"))
  (check "empty-trash deletes for good"
         (and (empty? (fm/trash-index)) (deep= @["index.jdn"] (os/dir (fm/trash-dir)))))
  (os/setenv "DOT_HOME" test-home)
  (sh/rm root))

(let [root (string (os/getenv "TMPDIR" "/tmp") "/dot-links")
      home (string root "/home")]
  (sh/rm root)
  (sh/create-dirs (string root "/kept"))
  (sh/create-dirs (string root "/here/folder/inner"))
  (spit (string root "/kept/precious.txt") "keep me")
  (spit (string root "/here/folder/inner/a.txt") "a")
  (os/symlink (string root "/kept") (string root "/here/link"))
  (os/setenv "DOT_HOME" home)
  (fm/trash (string root "/here/link"))
  (def ed (editor-with ""))
  (e/start-command ed |(e/call-command ed :files/empty-trash))
  (send ed ;(type-braille "⠽⠑⠎") (typed "8"))
  (check "deleting a link to a folder leaves the folder alone"
         (and (empty? (fm/trash-index)) (= "keep me" (string (slurp (string root "/kept/precious.txt"))))))
  (fm/move-path (string root "/here/folder") (string root "/here/moved"))
  (check "a folder moves with everything in it"
         (and (= "a" (string (slurp (string root "/here/moved/inner/a.txt")))) (not (os/stat (string root "/here/folder")))))
  (check "paths: folder, extension, stem, absolute"
         (and (= "/a/b" (e/folder-of "/a/b/c.txt")) (= "/" (e/folder-of "/a")) (= "." (e/folder-of "c.txt"))
              (= "docx" (e/extension "/x/Notes.DOCX")) (= "" (e/extension "/x.d/Makefile")) (= "" (e/extension ".hidden"))
              (= "/a.b/notes" (e/stem "/a.b/notes.txt")) (= "/a.b/notes" (e/stem "/a.b/notes"))
              (= "/a/c" (e/absolute "/a/b/../c/")) (= (string (os/cwd) "/x") (e/absolute "x"))))
  (os/setenv "DOT_HOME" test-home)
  (sh/rm root))

(print "-- archives and compressed files")

(let [root (string (os/getenv "TMPDIR" "/tmp") "/dot-archives")
      dir (string root "/here")]
  (sh/rm root)
  (sh/create-dirs (string dir "/notes/deep"))
  (spit (string dir "/a.txt") "alpha\n")
  (spit (string dir "/b.txt") "beta\n")
  (spit (string dir "/notes/n.txt") "a note\n")
  (spit (string dir "/notes/deep/d.md") "# Deep\n")
  (check "names say what's packed"
         (deep= @[:tar :tar :tar :zip :single :single nil nil]
                (map ar/kind-of ["x.tar" "x.tar.gz" "X.TGZ" "x.zip" "x.txt.gz" "x.xz" "x.txt" ".gz"])))
  (def ed (editor-with ""))
  (def files (fm/open-folder ed dir))
  (defn names [] (map |($ :name) (filter |(not ($ :up)) (files :items))))
  (defn on [name] (b/goto files [(find-index |(= ($ :name) name) (files :items)) 0]) (e/redraw ed))
  # z packs one file as a zip, and unpacks it again.
  (on "a.txt")
  (send ed (typed "1356"))
  (check "z packs a file as a zip, and the cursor is on it"
         (and (index-of "a.zip" (names)) (= "a.zip" (get-in files [:items (files :line) :name]))
              (= "made a.zip" (get-in ed [:message :text]))))
  (send ed (typed "1356"))
  (check "z on a packed file won't replace what's there" (= "a.txt is there already" (get-in ed [:message :text])))
  (os/rm (string dir "/a.txt"))
  (on "a.zip")
  (send ed (typed "1356"))
  (check "z unpacks it" (= "alpha\n" (string (slurp (string dir "/a.txt")))))
  (check "and keeps the zip" (os/stat (string dir "/a.zip")))
  # A folder.
  (on "notes")
  (send ed (typed "1356"))
  (os/rename (string dir "/notes") (string dir "/notes-was"))
  (fm/relist ed)
  (on "notes.zip")
  (send ed (typed "1356"))
  (check "a folder packs and unpacks whole" (= "# Deep\n" (string (slurp (string dir "/notes/deep/d.md")))))
  # Several marked entries get a folder of their own when unpacked.
  (on "a.txt") (send ed (typed "1346"))
  (on "b.txt") (send ed (typed "1346"))
  (send ed (typed "1356"))
  (check "packing several asks for a name, offering the folder's" (string/has-suffix? "⠓⠑⠗⠑⣀" (prompt-text ed)))
  (send ed (typed "7") (typed "7") (typed "7") (typed "7") ;(type-braille "⠃⠕⠞⠓") (typed "8"))
  (check "and packs them" (and (index-of "both.zip" (names)) (empty? (files :marks))))
  (on "both.zip")
  (send ed (typed "1356"))
  (check "several things unpack into a folder named after the archive"
         (and (= "beta\n" (string (slurp (string dir "/both/b.txt")))) (= "both" (get-in files [:items (files :line) :name]))))
  # Other formats.
  (each [fmt one many] [[:gz "b.txt.gz" "notes.tar.gz"] [:bz2 "b.txt.bz2" "notes.tar.bz2"] [:xz "b.txt.xz" "notes.tar.xz"]]
    (s/set-global :archives/format fmt)
    (on "b.txt") (send ed (typed "1356"))
    (on "notes") (send ed (typed "1356"))
    (check (string fmt ": a file becomes " one ", a folder " many) (and (index-of one (names)) (index-of many (names))))
    (os/rm (string dir "/b.txt"))
    (sh/rm (string dir "/notes"))
    (fm/relist ed)
    (on one) (send ed (typed "1356"))
    (on many) (send ed (typed "1356"))
    (check (string fmt ": and both come back")
           (and (= "beta\n" (string (slurp (string dir "/b.txt"))))
                (= "a note\n" (string (slurp (string dir "/notes/n.txt")))))))
  (s/set-global :archives/format :zip)
  # Looking inside a tar archive.
  (on "notes.tar.gz")
  (send ed (typed "8"))
  (def arch (e/current ed))
  (check "return on a tar archive looks inside" (and (= :archive (arch :mode)) (= "../\nnotes/" (text-of ed))))
  (send ed (chord "4") (typed "8"))
  (check "return goes into a folder" (= "../\ndeep/\nn.txt" (text-of ed)))
  (check "spc+i says where" (string/find "notes.tar.gz, in notes, 1 folder, 1 file" (e/mode-line ed arch)))
  (send ed (chord "4") (chord "4") (typed "8"))
  (check "return on a file opens a copy to read"
         (and (= "a note\n" (text-of ed)) ((e/current ed) :read-only) (nil? ((e/current ed) :file))))
  (put ed :buffer arch) (e/redraw ed)
  (send ed (chord "123") (typed "8"))
  (check "../ goes up, onto the folder you left" (and (= "../\nnotes/" (text-of ed)) (= 1 (arch :line))))
  (send ed (typed "1356"))
  (check "z inside unpacks the whole archive, replacing nothing" (= "notes is there already" (get-in ed [:message :text])))
  (send ed (chord "123") (typed "8"))
  (check "../ at the top goes back to the folder, on the archive"
         (and (= files (e/current ed)) (= "notes.tar.gz" (get-in files [:items (files :line) :name]))
              (not (index-of arch (ed :buffers)))))
  # An archive that would write outside is refused.
  (spit (string root "/outside.txt") "x")
  (os/execute ["tar" "-cf" (string dir "/evil.tar") "-C" dir "-P" "../outside.txt"] :p)
  (fm/relist ed)
  (on "evil.tar") (send ed (typed "1356"))
  (check "an archive that would write outside the folder is refused"
         (string/has-prefix? "not unpacking: ../outside.txt" (get-in ed [:message :text])))
  (sh/rm root))

(print "-- choosing a mode for a file")

(let [root (string (os/getenv "TMPDIR" "/tmp") "/dot-modes")]
  (sh/rm root)
  (os/mkdir root)
  (os/mkdir (string root "/src"))
  (check "by extension" (= :janet (b/mode-for-file "x/y.janet")))
  (check "unknown names are text" (= :text (b/mode-for-file "notes")))
  (check "build files, source and configuration keep their lines"
         (deep= @[:program :program :program :program :program :program :program :markdown :text]
                (map b/mode-for-file ["/x/Makefile" "makefile" "rules.mk" "a.c" "conf.toml" "data.csv" "Makefile.in"
                                      "notes.md" "Makefiles and me.txt"])))
  (check "a script with no mode of its own is a program" (= :program (b/mode-for-file "run" "#!/bin/sh\necho hi")))
  (check "by #! line" (= :janet (b/mode-for-file "tool" "#!/usr/bin/env janet\n(print 1)")))
  (check "#! with a path" (= :janet (b/mode-for-file "tool" "#!/usr/local/bin/janet -s\n")))
  (check "#! beats the name" (= :janet (b/mode-for-file "tool.txt" "#!/usr/bin/env janet\n")))
  (check "globs" (and (s/glob-match? "README*" "README.md") (s/glob-match? "*.txt" "a.txt")
                      (not (s/glob-match? "*.txt" "a.txt.bak")) (s/glob-match? "Makefile" "Makefile")))
  (check "a whole name outweighs a pattern" (> (s/glob-weight "Makefile") (s/glob-weight "*.txt")))
  (put b/auto-modes "notes-*" :list)
  (check "user patterns" (= :list (b/mode-for-file "/a/notes-2026")))
  (put b/auto-modes "notes-*" nil)
  (array/push b/content-modes [(fn [text] (string/has-prefix? "LIST:" text)) :list])
  (check "content can decide" (= :list (b/mode-for-file "x" "LIST:\na")))
  (array/pop b/content-modes)
  # Folder settings map names to modes; the file's own setting wins.
  (spit (string root "/.dot") "{:file-modes {\"*.log\" :list \"*.txt\" :program}}")
  (spit (string root "/src/run.log") "a\nb")
  (spit (string root "/src/own.txt") "dot: {:mode :text}\nhi")
  (def ed (editor-with ""))
  (e/visit ed (string root "/src/run.log"))
  (check "a folder's :file-modes chooses" (= :list ((e/current ed) :mode)))
  (e/visit ed (string root "/src/own.txt"))
  (check "the file's own :mode wins" (= :text ((e/current ed) :mode)))
  (spit (string root "/src/s.janet") "(def x 1)")
  (e/visit ed (string root "/src/s.janet"))
  (check "names the folder doesn't map keep their mode" (= :janet ((e/current ed) :mode)))
  (sh/rm root))

(let [ed (editor-with "beta\nalpha beta\ngamma")]
  (send ed (chord "456") (chord "1235") ;(type-braille "⠃⠑"))
  (check "spc+r searches backward" (deep= [1 6] (b/point (e/current ed))))
  (send ed (chord "1235"))
  (check "R chord again finds the previous match" (deep= [0 0] (b/point (e/current ed))))
  (send ed (typed "8")))

(let [ed (editor-with "x")]
  (put (e/current ed) :file "/nonexistent/x.txt")
  (send ed ;(type-braille "⠁⠀") (chord "12345"))
  (check "quit asks about unsaved files" (and (not (ed :quit)) (ed :waiting)))
  (send ed (typed "13456") (typed "8"))
  (check "and wants a whole word" (and (not (ed :quit)) (= "please type yes or no" (get-in ed [:message :text]))))
  (send ed ;(type-braille "⠽⠑⠎") (typed "8"))
  (check "yes quits" (ed :quit)))

(print "-- prompts from code, thumb keys")

(let [ed (editor-with "(if (y-or-n? editor \"sure?\") :yes :no)" :mode :janet)]
  (send ed (chord "456") (chord "2356"))
  (check "evaluated code can prompt" (not (nil? (ed :waiting))))
  (send ed (typed "13456"))
  (check "and gets the answer" (= ":yes" (get-in ed [:message :text]))))

(let [ed (editor-with "one\n\ntwo")]
  (send ed {:kind :key :name :thumb-right :space false :dots 0})
  (check "inner thumb keys move by line" (= 1 ((e/current ed) :line)))
  (e/bind [:key :thumb-left (d "14")] :end-of-buffer)
  (send ed {:kind :key :name :thumb-left :space false :dots (d "14")})
  (check "a thumb key with dots is a key of its own" (deep= [2 3] (b/point (e/current ed))))
  (put e/global-keymap [:key :thumb-left (d "14")] nil))

(print "-- translation")

(let [ed (editor-with "the knowledge")]
  (send ed (chord "12") (typed "2345") (typed "12"))
  (check "spc+b t b makes a braille copy" (and (= :braille (b/source-format (e/current ed)))
                                               (= "⠮⠀⠅" (text-of ed))))
  (send ed (chord "12") (typed "2345") (typed "12"))
  (check "and back again" (= "the knowledge" (text-of ed))))

(let [home (string (os/getenv "TMPDIR" "/tmp") "/dot-home")
      ed (editor-with "knowledge")]
  (os/setenv "DOT_HOME" home)
  (send ed (chord "12") (typed "2345") (typed "1") (typed "13456")
        ;(type-braille "⠺⠕⠗⠙⠀⠅⠝⠕⠺⠇⠑⠙⠛⠑⠀⠂⠤⠆⠤⠒") (typed "8"))
  (put ed :message nil)
  (e/redraw ed)
  (check "spc+b t a adds a rule that overrides UEB at once"
         (string/has-prefix? "⠁⠂⠄" (line-shown ed)))
  (send ed (chord "12") (typed "2345") (typed "1") (typed "13456")
        ;(type-braille "⠝⠕⠝⠎⠑⠝⠎⠑") (typed "8"))
  (check "a bad rule is refused with liblouis's reason"
         (string/find "not defined" (get-in ed [:message :text])))
  (put ed :message nil)
  (e/redraw ed)
  (check "and the good one still works" (string/has-prefix? "⠁⠂⠄" (line-shown ed)))
  (send ed (chord "12") (typed "2345") (typed "1235"))
  (check "spc+b t r saves it" (deep= @["word knowledge 1-2-3"] (tables/saved-rules :text :out)))
  (os/setenv "DOT_HOME" test-home)
  (tables/reload)
  (each f (os/dir (string home "/tables")) (os/rm (string home "/tables/" f)))
  (os/rmdir (string home "/tables")) (os/rmdir home))

(print "-- region styles and status cells")

(defn frame-dots [ed] (seq [x :in (last ((ed :display) :frames))] x))
(defn has78? [ed k] (= cells/dots-7-8 (band 0xC0 (in (frame-dots ed) k))))

(let [ed (editor-with "abcdef")]
  (send ed (chord "6") (chord "36") (chord "6") (chord "6") (chord "6"))
  (check "spc+36 sets the mark at the cursor" (deep= [0 1] ((e/current ed) :mark)))
  (check "block style: the whole region has dots 7-8" (and (has78? ed 1) (has78? ed 2) (has78? ed 3)))
  (send ed (chord "12") (typed "134"))
  (put ed :message nil) (e/redraw ed)
  (check "spc+b m: mark style marks only the mark's cell"
         (and (has78? ed 1) (not (has78? ed 2)) (not (has78? ed 3))))
  (e/set-local (e/current ed) :mark-blink 2)
  (put ed :ticks 2) (e/redraw ed)
  (check "the mark can blink at its own rate (off)" (not (has78? ed 1)))
  (put ed :ticks 4) (e/redraw ed)
  (check "(and on)" (has78? ed 1)))

(let [ed (editor-with "abc")]
  (send ed (chord "12") (typed "234"))
  (put ed :message nil) (e/redraw ed)
  (def f (frame-dots ed))
  (check "spc+b s turns status cells on, at the right: m, r, time"
         (and (= 0 (in f 30)) (= 0 (in f 31)) (= 0 (in f 33)) (= (d "3456") (in f 35))))
  (send ed ;(type-braille "⠭⠀"))
  (def f2 (frame-dots ed))
  (check "the modified cell shows m" (= (d "134") (in f2 31)))
  (e/set-local (e/current ed) :status-cells [:modified])
  (e/set-local (e/current ed) :status-side :left)
  (e/redraw ed)
  (def f3 (frame-dots ed))
  (check "status cells can go on the left"
         (and (= (d "134") (in f3 0)) (= 0 (in f3 1)) (= (d "1346") (band 0x3F (in f3 2)))))
  (send ed (route 2))
  (check "routing keys allow for left status cells" (= 0 ((e/current ed) :col)))
  (send ed (route 0))
  (check "and do nothing over them" (= 0 ((e/current ed) :col)))
  (put e/global :status-cells nil))

(print "-- argument specs and nested prompts")

(let [ed (editor-with "one\ntwo\nthree")]
  (e/call-command ed :jump-to-line 3)
  (check "call-command passes arguments without prompting"
         (and (= 2 ((e/current ed) :line)) (nil? (ed :waiting))))
  (put e/arg-readers :colour (fn [ed p] (e/read-string ed p nil (fn [_] ["red" "green"]))))
  (e/defcommand pick "Pick a colour." [ed (c :colour "colour")] (e/message ed c))
  (send ed (chord "123456") ;(type-braille "⠏⠊⠉⠅") (typed "8")
        (typed "1245") (chord "45") (typed "8"))
  (check "new argument kinds can be added" (= "green" (get-in ed [:message :text])))
  (send ed (chord "125") (typed "14") ;(type-braille "⠏⠊⠉⠅") (typed "8"))
  (check "help shows argument names" (string/has-prefix? "pick (c): Pick" (get-in ed [:message :text]))))

(let [ed (editor-with "abc")]
  (send ed (chord "124") (typed "135") (chord "24"))
  (check "a command runs on top of a prompt"
         (string/has-prefix? "untitled, line 1" (get-in ed [:message :text])))
  (check "and the prompt carries on" (not (nil? (ed :waiting))))
  (send ed (chord "123456") ;(type-braille "⠃⠥⠋⠋⠑⠗⠤⠊⠝⠋⠕") (typed "8"))
  (check "even one that prompts itself (recursive prompt)"
         (and (string/has-prefix? "untitled" (get-in ed [:message :text])) (not (nil? (ed :waiting)))))
  (send ed (chord "1356"))
  (check "spc+z leaves the outer prompt" (nil? (ed :waiting))))

(print "-- Janet keys, braille files, merging")

(let [ed (editor-with "(+ 1 2)" :mode :janet)]
  (send ed (chord "456") (chord "15"))
  (check "spc+e in a Janet buffer evaluates and inserts" (= "(+ 1 2)\n3\n" (text-of ed)))
  (send ed (typed "8"))
  (check "dot 8 is a plain new line" (= "(+ 1 2)\n3\n\n" (text-of ed))))

(let [path (string (os/getenv "TMPDIR" "/tmp") "/dot-braille.txt")]
  (spit path "⠓⠑⠇⠇⠕\n⣿⠁")
  (def buf (b/load-file path))
  (check "Unicode braille files open as braille buffers" (= :braille (b/source-format buf)))
  (b/insert-string buf "⠁")
  (b/save-file buf)
  (check "and save as Unicode braille" (= "⠁⠓⠑⠇⠇⠕\n⣿⠁" (string (slurp path))))
  (os/rm path))

(let [home (string (os/getenv "TMPDIR" "/tmp") "/dot-merge")
      ed (editor-with "knowledge")]
  (os/setenv "DOT_HOME" home)
  (tables/add-rule :text :out "word knowledge 1-2-3")
  (send ed (chord "12") (typed "2345") (typed "245") (typed "13456") ;(type-braille "⠽⠑⠎") (typed "8"))
  (def merged (tables/merged-file :text :out))
  (check "spc+b t j merges into a standalone table"
         (and (os/stat merged)
              (not (string/find "\ninclude" (slurp merged)))))
  (put ed :message nil) (e/redraw ed)
  (check "which keeps the rule" (string/has-prefix? "⠁⠂⠄" (line-shown ed)))
  (os/setenv "DOT_HOME" test-home)
  (tables/reload)
  (each f (os/dir (string home "/tables")) (os/rm (string home "/tables/" f)))
  (os/rmdir (string home "/tables")) (os/rmdir home))

(print "-- settings")

(let [buf (b/new :text "x")]
  (check "a setting starts at its default"
         (and (= :park (e/setting buf :route-style)) (= "default" (e/setting-source buf :route-style))))
  (e/set-global :route-style :expand)
  (check "global overrides the default" (= "global" (e/setting-source buf :route-style)))
  (e/set-for-mode :text :route-style :park)
  (check "the major mode overrides global" (= "text mode" (e/setting-source buf :route-style)))
  (put e/minor-mode-settings :wide @{:route-style :expand})
  (array/push (buf :minor-modes) :wide)
  (check "a minor mode overrides the major mode"
         (and (= :expand (e/setting buf :route-style)) (= "wide mode" (e/setting-source buf :route-style))))
  (e/set-local buf :route-style :park)
  (check "the buffer's own value wins" (= "buffer" (e/setting-source buf :route-style)))
  (e/kill-local buf :route-style)
  (check "and can be dropped again" (= "wide mode" (e/setting-source buf :route-style)))
  (check "bad values are refused" (not (first (protect (e/set-local buf :route-style :sideways)))))
  (put e/global :route-style nil)
  (put e/mode-settings :text nil)
  (put e/minor-mode-settings :wide nil))

(def setdir (string (os/getenv "TMPDIR" "/tmp") "/dot-settings"))
(defn clean-setdir []
  (when (os/stat setdir)
    (each f (os/dir (string setdir "/sub")) (os/rm (string setdir "/sub/" f)))
    (os/rmdir (string setdir "/sub"))
    (each f (os/dir setdir) (os/rm (string setdir "/" f)))
    (os/rmdir setdir)))
(clean-setdir)
(os/mkdir setdir) (os/mkdir (string setdir "/sub"))
(e/define-setting :secret-thing 1 "A test setting files may not set." :check number?)

(spit (string setdir "/.dot") "{:route-style :expand :region-style :mark :secret-thing 5}")
(spit (string setdir "/sub/.dot") "{:region-style :block :modes {:janet {:route-style :park}}}")
(spit (string setdir "/sub/notes.txt") "# dot: {:status-side :left}\nhello")
(spit (string setdir "/sub/code.janet") "(print 1)")
(spit (string setdir "/sub/song.brl") "⠓⠊")
(spit (string setdir "/sub/song.brl.dot") "{:status-side :left :route-style (os/exit 1)}")

(let [buf (b/load-file (string setdir "/sub/notes.txt"))]
  (check "folder settings apply" (= :expand (e/setting buf :route-style)))
  (check "the nearest folder wins" (and (= :block (e/setting buf :region-style))
                                       (= "folder" (e/setting-source buf :region-style))))
  (check "a dot: line in the file sets file settings"
         (and (= :left (e/setting buf :status-side)) (= "file" (e/setting-source buf :status-side))))
  (check "unsafe settings in files are ignored and reported"
         (and (= 1 (e/setting buf :secret-thing))
              (string/find "secret-thing" (string/join (buf :settings-problems) " ")))))

(let [buf (b/load-file (string setdir "/sub/code.janet"))]
  (check "folder settings can be per mode" (= :park (e/setting buf :route-style))))

(let [buf (b/load-file (string setdir "/sub/song.brl"))]
  (check "a braille file takes settings from a sidecar"
         (and (= :braille (b/source-format buf)) (= :left (e/setting buf :status-side))))
  (check "code in settings files is never run, only refused as a bad value"
         (and (= :expand (e/setting buf :route-style))
              (string/find "route-style" (string/join (buf :settings-problems) " ")))))

(spit (string setdir "/sub/page.txt") "<!-- dot: {:mode :janet} -->\n(+ 1 2)")
(let [buf (b/load-file (string setdir "/sub/page.txt"))]
  (check "a file can choose its major mode" (= :janet (buf :mode))))
(clean-setdir)
(put e/all-settings :secret-thing nil)

(let [ed (editor-with "abc")]
  (send ed (chord "125") (typed "1236") ;(type-braille "⠗⠕⠥⠞") (chord "45") (typed "8"))
  (check "spc+h v describes a setting, completing its name"
         (and (string/has-prefix? "route-style: :park\nfrom: default" (text-of ed))
              (string/find "contraction" (text-of ed)))))

(let [ed (editor-with "abc")]
  (def code |(get (n/louis-translate "en-us-comp8-ext.utb" $) :braille))
  (send ed (chord "123456") ;(type-braille "⠎⠑⠞⠤⠎⠑⠞⠞⠊⠝⠛") (typed "8")
        ;(type-braille (code "status-cells")) (typed "8") ;(type-braille (code "[:modified]")) (typed "8"))
  (check "set-setting sets a value for this buffer"
         (and (deep= [:modified] (e/setting (e/current ed) :status-cells))
              (= "buffer" (e/setting-source (e/current ed) :status-cells))))
  (send ed (chord "123456") ;(type-braille "⠅⠊⠇⠇⠤⠇") (chord "45") (typed "8")
        ;(type-braille (code "status-cells")) (typed "8"))
  (check "kill-local-setting drops it" (= "default" (e/setting-source (e/current ed) :status-cells)))
  (send ed (chord "136") (chord "12") (typed "1235"))
  (check "spc+u before a toggle sets it for every buffer"
         (and (= :expand (e/setting (b/new) :route-style))
              (= "global" (e/setting-source (e/current ed) :route-style))))
  (put e/global :route-style nil)
  (send ed (chord "12") (typed "1235"))
  (check "without it, just this buffer" (and (= "buffer" (e/setting-source (e/current ed) :route-style))
                                            (= :park (e/setting (b/new) :route-style))))
  (send ed (chord "123456") ;(type-braille "⠇⠊⠎⠞⠤⠎⠑⠞⠞⠊⠝⠛⠎") (typed "8"))
  (check "list-settings lists them with where each comes from"
         (string/find "route-style :expand, buffer" (text-of ed))))

(print "-- source formats and views")

(let [ed (editor-with "⠮⠀⠅⠀⠷⠀⠺⠕⠗⠇⠙" :kind :braille)]
  (check "a braille buffer shows its braille" (string/has-prefix? "⠮⠀⠅⠀⠷" (line-shown ed)))
  (send ed (chord "12") (typed "1236"))
  (put ed :message nil) (e/redraw ed)
  (check "spc+b v shows its print, back-translated, in computer braille"
         (string/has-prefix? "⠞⠓⠑⠀⠅⠝⠕⠺⠇⠑⠙⠛⠑⠀⠕⠋⠀⠺⠕⠗⠇⠙" (line-shown ed)))
  (send ed (route 8))
  (check "routing in the print view lands on the braille cell it came from"
         (= 2 ((e/current ed) :col)))
  (check "and the cursor shows on the print word"
         (= cells/dots-7-8 (band 0xC0 (in ((ed :frame) :dots) 4))))
  (send ed (typed "1"))
  (check "derived print can't be typed into"
         (and (= "⠮⠀⠅⠀⠷⠀⠺⠕⠗⠇⠙" (text-of ed)) (string/find "spc+b v" (get-in ed [:message :text]))))
  (send ed (chord "123") (chord "234") ;(type-braille "⠺⠕⠗"))
  (check "isearch in the print view searches the print"
         (deep= [0 6] (b/point (e/current ed))))
  (send ed (typed "8") (chord "12") (typed "1236"))
  (put ed :message nil) (e/redraw ed)
  (check "and spc+b v goes back to braille" (string/has-prefix? "⠮⠀⠅⠀⠷" (line-shown ed))))

(let [ed (editor-with "Hi")]
  (send ed (chord "12") (typed "1236"))
  (put ed :message nil) (e/redraw ed)
  (send ed (chord "456"))
  (check "a print buffer's print view shows the exact text in computer braille"
         (string/has-prefix? "⡓⠊" (braille-of (frame-dots ed))))
  (send ed ;(type-braille "⠠⠀⠲⠆⠮"))
  (check "and takes typing in computer braille, a character per cell" (= "Hi, 42!" (text-of ed)))
  (send ed (typed "7"))
  (check "with dot 7 still backspace" (= "Hi, 42" (text-of ed))))

(let [dir (string (os/getenv "TMPDIR" "/tmp") "/dot-formats")]
  (os/mkdir dir)
  (spit (string dir "/.dot") "{:source-format :braille}")
  (spit (string dir "/plain.txt") "hello")
  (def buf (b/load-file (string dir "/plain.txt")))
  (check "folder settings can choose the source format" (= :braille (b/source-format buf)))
  (os/rm (string dir "/plain.txt")) (os/rm (string dir "/.dot")) (os/rmdir dir))

(let [ed (editor-with "abc")]
  (f/define :shout
    {:canonical :print :default-view :braille
     :views @{:braille {:render (fn [buf text cursor]
                                  (f/translate "en-ueb-g1.ctb" (string/ascii-upper text)))
                        :input :code :search :print}}})
  (e/set-local (e/current ed) :source-format :shout)
  (e/redraw ed)
  (check "new source formats can be defined" (string/has-prefix? "⠠⠠⠁⠃⠉" (line-shown ed)))
  (put f/formats :shout nil))

(print "-- layout and wrapping")

# Words that don't contract, so a line of print is a line of cells.
(def word "qzx")
(defn words [n] (string/join (seq [_ :range [0 n]] word) " "))
(def prose (string/join [(words 13) (words 13) (words 13) (words 13)] "\n"))

(defn display-widths [buf width]
  (def out @[])
  (var l 0)
  (while (< l (b/line-count buf))
    (def [a z] (r/block-of buf l))
    (each dl (r/layout-block buf [a z] width) (array/push out (length (dl :cells))))
    (set l (inc z)))
  out)

(let [buf (b/new :text prose)]
  (e/set-local buf :wrap :lines)
  (def lw (display-widths buf 40))
  (check "keeping lines gives long, short, long, short" (deep= @[40 11 40 11 40 11 40 11] lw))
  (e/set-local buf :wrap :reflow)
  (def rw (display-widths buf 40))
  (check "reflowing fills every display line but the last"
         (and (all |(>= $ 36) (slice rw 0 -2)) (< (length rw) (length lw)))))

(let [ed (editor-with "one two\nthree four" :width 40)]
  (check "a paragraph shows as one display line" (string/has-prefix? "⠐⠕⠀⠞⠺⠕⠀⠹⠗⠑⠑⠀⠋⠳⠗" (line-shown ed)))
  (send ed (route 8))
  (check "routing into the second line of text lands there" (deep= [1 2] (b/point (e/current ed))))
  (send ed (chord "1356") (route 0 true) (route 12))
  (e/redraw ed)
  (check "the region runs across the joined lines"
         (and (= cells/dots-7-8 (band 0xC0 (in ((ed :frame) :dots) 0)))
              (= cells/dots-7-8 (band 0xC0 (in ((ed :frame) :dots) 10))))))

(let [ed (editor-with (string prose "\n\nend") :width 40)]
  (send ed (chord "4"))
  (check "spc+4 moves by display line when reflowing"
         (let [[l c] (b/point (e/current ed))] (and (= 0 l) (> c 30))))
  (send ed (chord "12") (typed "2456"))
  (put ed :message nil)
  (send ed (chord "123") (chord "4"))
  (check "spc+b w keeps lines instead; spc+4 then moves by line of text"
         (deep= [1 0] (b/point (e/current ed))))
  (send ed {:kind :key :name :thumb-next :space false :dots 0})
  (check "the thumb keys still move by display line" (deep= [1 40] (b/point (e/current ed)))))

(let [ed (editor-with "(defn f []\n  1)" :mode :janet)]
  (check "Janet buffers keep their lines" (= :lines (r/wrap-mode (e/current ed)))))

(let [ed (editor-with "⠁⠃\n⠉⠙" :kind :braille)]
  (check "braille keeps its lines by default" (= :lines (r/wrap-mode (e/current ed)))))

(print "-- translation engines")

(let [ed (editor-with "Café, 42% understanding.")]
  (e/set-local (e/current ed) :route-style :expand)
  (b/goto (e/current ed) [0 7])
  (e/redraw ed)
  (check "expand writes the word uncontracted with liblouis too, not computer braille"
         (string/has-prefix? "⠠⠉⠁⠋⠘⠌⠑⠂⠀⠼⠙⠃⠨⠴⠀⠐⠥⠌⠯⠬⠲" (line-shown ed))))

(check "a paragraph splits into sentences for translation"
       (= 3 (length (r/sentence-units (n/utf8-decode "One. Two? THREE. FOUR. Five.")))))
(check "but not inside a capitals passage"
       (deep= @[[0 10] [10 28]] (r/sentence-units (n/utf8-decode "It ended. THE END. BOOK TWO."))))

(if (nil? n/engine)
  (print "     (janet-braille isn't installed: skipping its checks)")
  (do
    (let [ed (editor-with "the knowledge of the world")]
      (e/set-local (e/current ed) :output-table "g3m.janet")
      (b/goto (e/current ed) [0 26])
      (e/redraw ed)
      (check "a .janet table translates with janet-braille" (string/has-prefix? "⠮⠐⠅⠀⠷⠮⠸⠺" (line-shown ed)))
      (e/set-local (e/current ed) :output-table "ueb-g2.janet")
      (e/redraw ed)
      (check "and UEB through it matches liblouis" (string/has-prefix? "⠮⠀⠅⠀⠷⠀⠮⠀⠸⠺" (line-shown ed)))
      (check "its tables are offered for completion"
             (find |(string/has-suffix? "/g3m.janet" $) (n/louis-list-tables)))
      (send ed (chord "12") (typed "2345") (typed "1") (typed "13456")
            ;(type-braille "⠺⠕⠗⠙⠀⠭⠀⠂") (typed "8"))
      (check "liblouis rules aren't added for a janet-braille table"
             (string/find "table file itself" (get-in ed [:message :text]))))
    (let [ed (editor-with "⠮⠐⠅" :kind :braille)]
      (e/set-local (e/current ed) :input-table "g3m.janet")
      (send ed (chord "12") (typed "1236"))
      (put ed :message nil) (e/redraw ed)
      (check "a braille buffer's print view reads back through janet-braille (G3M by search)"
             (string/has-prefix? "⠞⠓⠑⠀⠅⠝⠕⠺⠇⠑⠙⠛⠑" (line-shown ed))))))

(print "-- typed settings")

(check "settings check their type" (not (first (protect (e/set-global :region-style :sideways)))))
(check "nullable settings take nil" (do (e/set-global :mark-blink nil) true))
(check "values read as words" (= "modified, time" (e/value-text [:modified :time])))
(check "settings sit in nested groups"
       (let [[gs ss] (e/group-members :display)]
         (and (index-of :status gs) (index-of :wrap ss) (index-of :status-side (last (e/group-members :status))))))
(table/clear e/global)

(print "-- prompt widgets")

(defn run-in-command
  "Start `f` as a command and return a function giving its result."
  [ed f]
  (def box @{})
  (e/start-command ed (fn [] (put box :v (f))))
  (fn [] (box :v)))

(let [ed (editor-with "")]
  (def result (run-in-command ed |(e/read-field ed "name:" :initial "abc" :history :test)))
  (send ed (typed "7") (typed "1245") (typed "8"))
  (check "an edit field starts from its value" (= "abg" (result)))
  (def r2 (run-in-command ed |(e/read-field ed "name:" :history :test)))
  (send ed (chord "1") (typed "8"))
  (check "spc+1 brings back the last answer" (= "abg" (r2))))

(let [ed (editor-with "")]
  (def result (run-in-command ed |(e/choose ed "salad" [{:text "dressing" :selectable false} :crisp :tired :glutinous])))
  (e/redraw ed)
  (check "a menu starts on its first selectable line" (string/has-prefix? "⠉⠗⠊⠎⠏" (braille-of (last ((ed :display) :frames)))))
  (send ed (chord "4") (typed "8"))
  (check "spc+4 moves, return picks" (= :tired (result)))
  (def r2 (run-in-command ed |(e/choose ed "salad" [:crisp :tired :glutinous])))
  (send ed (typed "1245") (typed "8"))
  (check "a typed letter jumps to the line starting with it" (= :glutinous (r2)))
  (def r3 (run-in-command ed |(e/choose-many ed "cells" [:modified :region :time] :chosen [:time])))
  (send ed (typed "8") (chord "4") (chord "4") (typed "8") (chord "8"))
  (check "a multi-select menu ticks with dot 8, finishes with spc+8" (deep= [:modified] (r3))))

(print "-- Customise")

(def custom-home (string (os/getenv "TMPDIR" "/tmp") "/dot-custom"))
(defn clean-custom []
  (when (os/stat custom-home)
    (each d ["apps" ""]
      (def dir (string custom-home "/" d))
      (when (os/stat dir) (each f (os/dir dir) (unless (= :directory (os/stat (string dir "/" f) :mode)) (os/rm (string dir "/" f))))))
    (when (os/stat (string custom-home "/apps")) (os/rmdir (string custom-home "/apps")))
    (os/rmdir custom-home)))
(clean-custom)
(os/setenv "DOT_HOME" custom-home)

(let [ed (editor-with "")]
  (send ed (chord "123456") ;(type-braille "⠉⠥⠎⠞⠕⠍⠊⠎⠑") (typed "8"))
  (check "Customise opens on the top groups"
         (and (= "customise" ((e/current ed) :name))
              (string/has-prefix? "save for future sessions: nothing to save\nbraille: group\ndisplay: group" (text-of ed))))
  (send ed (chord "4") (chord "4") (typed "8"))
  (check "return opens a group" (string/find "region style: block" (text-of ed)))
  (b/goto (e/current ed) [(index-of "region style: block" (string/split "\n" (text-of ed))) 0])
  (send ed (typed "8"))
  (check "dot 8 cycles a choice of a few states"
         (and (= :mark (e/setting nil :region-style)) (string/find "region style: mark" (text-of ed))))
  (b/goto (e/current ed) [(index-of "mark blink: none" (string/split "\n" (text-of ed))) 0])
  (send ed (typed "8") ;(type-braille "⠼⠃") (typed "8"))
  (check "a number gets an edit field after the colon" (= 2 (e/setting nil :mark-blink)))
  (b/goto (e/current ed) [0 0])
  (send ed (typed "8"))
  (b/goto (e/current ed) [(index-of "status cells: none" (string/split "\n" (text-of ed))) 0])
  (send ed (typed "8") (typed "8") (chord "4") (typed "8") (chord "8"))
  (check "a set gets a menu with ticks" (deep= [:modified :region] (e/setting nil :status-cells)))
  (send ed (chord "1356"))
  (check "spc+z goes up a group" (string/find "status: group" (text-of ed)))
  (send ed (chord "1356"))
  (check "and up to the top, which counts the unsaved changes"
         (string/has-prefix? "save for future sessions: 3 changes" (text-of ed)))
  (send ed (chord "1356"))
  (check "leaving asks whether to save" (not (nil? (ed :waiting))))
  (send ed (typed "13456"))
  (def saved (parse (slurp (config/custom-file))))
  (check "and saves to custom.janet, as data"
         (and (= :mark (saved :region-style)) (= 2 (saved :mark-blink))
              (deep= [:modified :region] (saved :status-cells)))))

(let [ed (editor-with "")]
  (e/defsetting salad-preference :crisp "How you like your salad."
    :type :choice :choices [:crisp :tired :glutinous] :group :display)
  (e/defsetting dressing :oil "Dressing." :type :choice :choices [:oil :vinegar :mayo :none-at-all :tahini])
  (send ed (chord "123456") ;(type-braille "⠉⠥⠎⠞⠕⠍⠊⠎⠑") (typed "8") (chord "4") (chord "4") (typed "8"))
  (b/goto (e/current ed) [(index-of "salad preference: crisp" (string/split "\n" (text-of ed))) 0])
  (send ed (typed "8") (typed "8"))
  (check "salad preference cycles crisp, tired, glutinous" (= :glutinous (e/setting nil :salad-preference)))
  (send ed (chord "1356"))
  (b/goto (e/current ed) [(index-of "dressing: oil" (string/split "\n" (text-of ed))) 0])
  (send ed (typed "8"))
  (check "a choice of many opens a menu instead" (not (nil? (ed :waiting))))
  (send ed (chord "4") (chord "4") (typed "8"))
  (check "which picks from it" (= :mayo (e/setting nil :dressing)))
  (put e/all-settings :salad-preference nil) (put e/all-settings :dressing nil)
  (table/clear config/customised))
(table/clear e/global)

(print "-- startup from ~/.dot.d")

(os/mkdir (string custom-home "/apps"))
(spit (config/custom-file) "{:wrap :lines :not-a-setting 3}")
(spit (string custom-home "/apps/salad.janet")
      "(defcommand salad \"Salad.\" [ed] (message ed \"salad\"))\n(register-application \"salad\" :salad)")
(spit (config/init-file) "(set-global :status-side :left)\n(error \"oops\")")
(let [problems (config/start)]
  (check "custom.janet applies first" (= :lines (e/setting nil :wrap)))
  (check "apps load and can join the menu" (find |(= ($ :name) "salad") e/applications))
  (check "init.janet runs, with the last word" (= :left (e/setting nil :status-side)))
  (check "problems are reported, not fatal" (find |(string/find "oops" $) problems))
  # A setting nothing has declared may belong to an app not loaded yet.
  (check "a value for a setting not declared yet waits for it"
         (= 3 (config/waiting :not-a-setting)))
  (config/save-custom)
  (check "and is saved again meanwhile" (string/find ":not-a-setting 3" (slurp (config/custom-file))))
  (e/define-setting :not-a-setting 1 "For the test." :type :number)
  (check "declaring it applies the value"
         (and (= 3 (e/setting nil :not-a-setting)) (nil? (config/waiting :not-a-setting))))
  (put e/all-settings :not-a-setting nil)
  (put config/customised :not-a-setting nil))

# Settings saved under their names from before they were named by module.
(spit (config/custom-file) "{:document-table \"en-us-g2.ctb\" :places-kept 50}")
(config/load-custom)
(check "a custom.janet with the old setting names is read as the new"
       (and (= "en-us-g2.ctb" (e/setting nil :document/table)) (= 50 (e/setting nil :places/limit))))
(config/save-custom)
(check "and saved with the new" (string/find ":document/table" (slurp (config/custom-file))))
(each k [:document/table :places/limit] (put e/global k nil) (put config/customised k nil))
(os/rm (config/custom-file))

# Modules that load when first used: found, read once, loaded when used.
(let [dir (string custom-home "/autoload")
      ed (editor-with "")]
  (os/mkdir dir)
  (spit (string dir "/soup.janet")
        (string "(defsetting soup/salt 1 \"Salt.\" :type :number)\n"
                "(defcommand soup/make \"Make soup.\" [ed (n :number \"bowls\")] (message ed (string \"soup \" n)))\n"
                "(defcommand soup/stir \"Stir.\" [ed] (message ed \"stirred\"))\n"
                "(defmode soup \"Soup notes.\" :parent :text :settings {:wrap :lines} :files [\".soup\"])\n"
                "(defmode stew \"Stew.\" :parent :list :files [\".stew\"]\n"
                "  :open (fn [ed path] (list-buffer ed \"stew\" [path] string (fn [ed it] nil))))\n"
                "(register-application \"soup\" :soup/make)\n"))
  (spit (string dir "/broth.janet") "(error \"burnt\")\n")
  (def problems (e/index-modules))
  (check "a lazy module's commands are known without loading it"
         (and (= "soup" (get-in e/commands [:soup/make :autoload]))
              (= "Make soup." (get-in e/commands [:soup/make :doc]))
              (nil? (e/modes :soup)) (nil? (e/all-settings :soup/salt))
              (find |(= ($ :name) "soup") e/applications)))
  (check "its file patterns are in auto-modes" (= :soup (b/mode-for-file "/x/pea.soup")))
  (check "what was found is kept" (string/find ":soup/make" (slurp (string custom-home "/cache/lazy.jdn"))))
  (check "a module that can't be read is a problem, not a crash"
         (find |(and (string/find "broth couldn't be read" $) (string/find "burnt" $)) problems))
  (e/call-command ed :soup/make 2)
  (check "running a command loads the module and runs the real one, with its arguments"
         (and (= "soup 2" (get-in ed [:message :text])) (e/modes :soup) (e/all-settings :soup/salt)
              (nil? (get-in e/commands [:soup/make :autoload]))))
  (check "the module loads once" (true? (e/autoloads "soup")))
  (check "a command in a module that couldn't be read still tries it"
         (string/find "couldn't load broth" (string (try (e/call-command ed :broth/boil) ([err] err)))))
  # By file.
  (put e/autoloads "soup" false)
  (each m [:soup :stew] (put e/modes m nil))
  (spit (string custom-home "/pea.soup") "peas\n")
  (e/visit ed (string custom-home "/pea.soup"))
  (check "opening a file its mode claims loads it"
         (and (= :soup ((e/current ed) :mode)) (= :lines (r/wrap-mode (e/current ed)))))
  (put e/autoloads "soup" false)
  (each m [:soup :stew] (put e/modes m nil))
  (e/visit ed (string custom-home "/beef.stew"))
  (check "and a mode with :open shows such files its own way" (= "stew" ((e/current ed) :name)))
  # A module that changes is read again.
  (spit (string dir "/broth.janet") "(defcommand broth/boil \"Boil it.\" [ed] (message ed \"boiling\"))\n")
  (check "a changed module is read again" (empty? (e/index-modules)))
  (e/call-command ed :broth/boil)
  (check "and its commands run" (= "boiling" (get-in ed [:message :text])))
  (each c [:soup/make :soup/stir :broth/boil :soup-mode :stew-mode] (put e/commands c nil))
  (each m [:soup :stew] (put e/modes m nil) (put e/mode-keymaps m nil) (put e/mode-autoloads m nil))
  (each g [".soup" ".stew"] (put b/auto-modes g nil))
  (each a ["soup" "broth"] (put e/autoloads a nil))
  (put e/all-settings :soup/salt nil)
  (array/remove e/applications (find-index |(= ($ :name) "soup") e/applications))
  (sh/rm dir)
  (sh/rm (string custom-home "/cache"))
  (each f ["pea.soup" "beef.stew"] (when (os/stat (string custom-home "/" f)) (os/rm (string custom-home "/" f)))))

# Dot itself starts without mail or fiction, and loads each when asked.
(let [script (string "(import ./dot/startup) (import ./dot/commands :as e)"
                     "(assert (deep= @[\"fiction\" \"mail\"] (map |($ :name) (e/lazy-modules))))"
                     "(assert (empty? (e/index-modules)))"
                     "(assert (nil? (e/modes :fiction))) (assert (nil? (e/modes :mail)))"
                     "(assert (get-in e/commands [:fiction/stories :autoload]))"
                     "(assert (= :fiction (e/auto-modes \".z5\")))"
                     "(assert (find |(= ($ :name) \"mail\") e/applications))"
                     "(e/command-entry :fiction/stories) (e/ensure-mode :mail-compose)"
                     "(assert (e/modes :fiction)) (assert (e/modes :mail))"
                     "(assert (nil? (get-in e/commands [:mail/open :autoload])))"
                     "(assert (empty? (e/lazy-modules)))"
                     "(print \"lazy ok\")")
      out (sh/exec-slurp "janet" "-e" script)]
  (check "mail and fiction are found, and load when first used, into the same Dot" (string/find "lazy ok" out))
  (when (os/stat (string custom-home "/cache")) (sh/rm (string custom-home "/cache"))))
(os/setenv "DOT_HOME" test-home)
(table/clear e/global)
(table/clear config/customised)
(put e/applications (find-index |(= ($ :name) "salad") e/applications) nil)
(array/remove e/applications (dec (length e/applications)))
(clean-custom)

(print "-- modes")

(let [log @[]]
  (e/defmode salad "Salad notes." :parent :text :files [".salad"] :title "Salad"
    :bindings {(e/chord "1256") :end-of-buffer}
    :settings {:route-style :expand}
    :info (fn [ed buf] "fresh"))
  (e/defmode caesar "Caesar salad notes." :parent :salad :files [".caesar.salad"]
    :settings {:region-style :mark})
  (e/add-hook :salad-mode (fn [ed buf] (array/push log :salad)))
  (e/add-hook :caesar-mode (fn [ed buf] (array/push log :caesar)))
  (def ed (editor-with "lettuce"))
  (def buf (e/current ed))
  (e/set-local buf :wrap :lines)
  (e/set-local buf :source-format :text)
  (array/push (buf :minor-modes) :customise)
  (send ed (chord "123456") ;(type-braille "⠉⠁⠑⠎⠁⠗⠤⠍⠕⠙⠑") (typed "8"))
  (check "a mode command switches the buffer's major mode" (= :caesar (buf :mode)))
  (check "hooks run for the mode's ancestors, oldest first" (deep= @[:salad :caesar] log))
  (check "changing mode clears the buffer's own settings"
         (and (= "caesar mode" (e/setting-source buf :region-style)) (= :auto (e/setting buf :wrap))))
  (check "but keeps permanent ones" (= "buffer" (e/setting-source buf :source-format)))
  (check "and its minor modes" (empty? (buf :minor-modes)))
  (check "settings are inherited from the parent mode" (= "salad mode" (e/setting-source buf :route-style)))
  (send ed (chord "1256"))
  (check "and keys" (= 7 (buf :col)))
  (send ed (chord "24"))
  (check "spc+i gives the mode line, with what the mode adds"
         (string/find "Caesar, fresh" (get-in ed [:message :text])))
  (check "files open in a mode by suffix, the longest suffix first"
         (and (= :salad (b/mode-for-file "lunch.salad")) (= :caesar (b/mode-for-file "x.caesar.salad"))))
  (e/defminor croutons "Crunchy." :title "crunchy" :settings {:status-side :left}
    :info (fn [ed buf] "3 croutons"))
  (send ed (chord "123456") ;(type-braille "⠉⠗⠕⠥⠞⠕⠝⠎⠤⠍⠕⠙⠑") (typed "8"))
  (check "a minor mode switches on" (and (= "crunchy on" (get-in ed [:message :text]))
                                        (= :left (e/setting buf :status-side))))
  (send ed (chord "24"))
  (check "and shows in the mode line" (string/find "Caesar crunchy, fresh, 3 croutons" (get-in ed [:message :text])))
  (send ed (chord "125") (typed "134"))
  (check "spc+h m describes the mode and its parents" (and (string/find "Caesar mode: Caesar salad notes." (text-of ed))
                                                          (string/find "inherits from: Salad, Text" (text-of ed))))
  (each m [:salad :caesar] (put e/modes m nil) (put e/mode-keymaps m nil) (put e/mode-settings m nil) (put e/mode-parents m nil))
  (put e/minor-modes :croutons nil)
  (put e/hooks :salad-mode nil) (put e/hooks :caesar-mode nil)
  (each sfx [".salad" ".caesar.salad"] (put b/auto-modes sfx nil)))

(let [log @[] ed (editor-with "")]
  (def path (string (os/getenv "TMPDIR" "/tmp") "/dot-hooks.txt"))
  (spit path "soup")
  (def f1 (fn [ed buf] (array/push log [:visit (buf :name)])))
  (def f2 (fn [ed buf] (array/push log :before)))
  (def f3 (fn [ed buf] (array/push log :after)))
  (e/add-hook :after-visit f1) (e/add-hook :before-save f2) (e/add-hook :after-save f3)
  (e/call-command ed :open-file path)
  (send ed (chord "124") (typed "234"))
  (check "hooks run on visiting and saving" (deep= @[[:visit "dot-hooks.txt"] :before :after] log))
  (e/remove-hook :after-visit f1) (e/remove-hook :before-save f2) (e/remove-hook :after-save f3)
  (os/rm path))

(print "-- Janet mode")

(def jsrc ``(def x "a ( string" # a comment (
  `long ) string`)

(defn render [buf width]
  (let [a @[1 2]
        b {:k 'q}]
    (+ a b)))
``)

(let [forms (jm/scan (n/utf8-decode jsrc))]
  (check "the scanner skips brackets in strings and comments"
         (= 2 (length (filter |(and (= 0 ($ :depth)) ($ :list)) forms)))))

(let [ed (editor-with jsrc :mode :janet)]
  (def buf (e/current ed))
  (check "Janet buffers use computer braille and keep lines"
         (and (= "en-us-comp8-ext.utb" (b/table-for buf :out)) (= :lines (r/wrap-mode buf))))
  (send ed (chord "46"))
  (check "spc+46 goes to the next definition" (deep= [3 0] (b/point buf)))
  (send ed (chord "4") (chord "4"))
  (b/goto buf [5 4])
  (send ed (chord "24"))
  (check "spc+i says which definition and how deep"
         (string/find "Janet, in defn render, depth 3" (get-in ed [:message :text])))
  (send ed (chord "236"))
  (check "spc+236 goes up to the enclosing form" (deep= [4 7] (b/point buf)))
  (send ed (chord "35"))
  (check "spc+35 moves past a form" (deep= [5 18] (b/point buf)))
  (send ed (chord "26"))
  (check "spc+26 moves back over one" (deep= [4 7] (b/point buf)))
  (send ed (chord "13") (chord "13"))
  (check "spc+k goes back a definition" (deep= [0 0] (b/point buf)))
  (b/goto buf [6 6])
  (send ed (chord "125") (typed "124"))
  (send ed (typed "8"))
  (check "spc+h f starts from the name under the cursor" (string/has-prefix? "+\n" (text-of ed))))

(let [ed (editor-with "")]
  (e/call-command ed :open-file "dot/render.janet")
  (send ed (chord "46") (chord "46") (chord "46"))
  (send ed (chord "24"))
  (check "Dot's own source opens in Janet mode and reads by definition"
         (and (= :janet ((e/current ed) :mode))
              (string/find "in import" (get-in ed [:message :text])))))

(let [ed (editor-with "abc" :width 20)]
  (e/message ed "this message is rather longer than twenty cells")
  (e/redraw ed)
  (def first-part (braille-of (last ((ed :display) :frames))))
  (send ed {:kind :key :name :thumb-next :space false :dots 0})
  (check "the outer thumb key pans a long message"
         (and (ed :message) (not= first-part (braille-of (last ((ed :display) :frames)))) (= 1 (get-in ed [:message :segment]))))
  (send ed {:kind :key :name :thumb-previous :space false :dots 0})
  (check "and back" (= first-part (braille-of (last ((ed :display) :frames)))))
  (send ed (chord "6"))
  (check "any other key dismisses it and does its own job" (and (nil? (ed :message)) (= 1 ((e/current ed) :col)))))

(print "-- files")

(def tmp (string (os/getenv "TMPDIR" "/tmp") "/dot-test.brf"))
(spit tmp "HELLO ,WORLD\nABC")
(let [buf (b/load-file tmp)]
  (check "BRF loads as a braille buffer" (= :braille (b/source-format buf)))
  (check "BRF text becomes Unicode braille" (= "⠓⠑⠇⠇⠕⠀⠠⠺⠕⠗⠇⠙\n⠁⠃⠉" (b/text buf)))
  (b/save-file buf)
  (check "and saves back as BRF" (= "HELLO ,WORLD\nABC" (string (slurp tmp)))))
(os/rm tmp)

(print "-- JSON")

(check "JSON reads objects, arrays, escapes"
       (deep= @{:a @[1 2.5 true "xé\n\xF0\x9F\x98\x80"] :b @{}}
              (json/decode "{\"a\": [1, 2.5, true, \"x\\u00e9\\n\\ud83d\\ude00\"], \"b\": {}}")))
(check "null can be kept" (= :null ((json/decode "{\"t\":null}" :null) :t)))
(check "JSON writes" (deep= @{:type "line" :gen 3 :value "a \"b\""}
                            (json/decode (json/encode {:type "line" :gen 3 :value "a \"b\""}))))
(let [sp (json/splitter)]
  (check "a stream splits into values"
         (and (deep= @["{\"a\":\"}\"}"] (sp "{\"a\":\"}\"}\n\n{\"b\":"))
              (deep= @["{\"b\":[1]}" "[2]"] (sp "[1]} [2]")))))

(print "-- documents")

(defn doc-lines [ed] (string/split "\n" (text-of ed)))

(defn route-at
  "Press the routing key over buffer position `pos`."
  [ed pos]
  (b/goto (e/current ed) pos)
  (e/redraw ed)
  (def cell (find-index |(deep= $ pos) ((ed :frame) :positions)))
  (send ed (route (+ cell (get ed :text-offset 0)))))

(def sample (string (os/cwd) "/test/documents/sample.md"))

(let [ed (editor-with "")]
  (def buf (doc/view ed sample))
  (def ls (doc-lines ed))
  (check "a document is a read-only braille buffer in document mode"
         (and (= :document (buf :mode)) (buf :read-only) (= :braille (b/source-format buf))))
  (check "the title, then the first heading straight above its text"
         (and (= "⠠⠎⠁⠇⠁⠙⠀⠠⠐⠙⠎" (in ls 0)) (= "⠠⠇⠂⠧⠑⠎" (in ls 1))
              (string/has-prefix? "⠠⠇⠑⠞⠞⠥⠉⠑⠀⠊⠎" (in ls 2))))
  (check "italics and bold get their indicators; code is uncontracted"
         (and (string/find "⠨⠂⠉⠗⠊⠎⠏" (in ls 2)) (string/find "⠘⠂⠞⠊⠗⠫" (in ls 2))
              (string/find "⠛⠇⠥⠞⠊⠝⠕⠥⠎" (in ls 2))))
  (check "blocks are separated by a blank line" (= "" (in ls 3)))
  (check "lists start in cell 1; lists inside them are indented"
         (deep= @["⠠⠅⠔⠙⠎" "⠸⠲⠀⠠⠉⠕⠎" "⠸⠲⠀⠠⠊⠉⠑⠃⠻⠛" "⠀⠀⠸⠲⠀⠠⠩⠗⠫⠙⠫" "⠀⠀⠸⠲⠀⠠⠱⠕⠇⠑" "⠸⠲⠀⠠⠗⠕⠉⠅⠑⠞"]
                (array/slice ls 4 10)))
  (check "numbered lists" (deep= @["⠼⠁⠲⠀⠠⠺⠁⠩" "⠼⠃⠲⠀⠠⠙⠗⠽"] (array/slice ls 11 13)))
  (check "a level 4 heading runs into its text after two cells"
         (string/has-prefix? "⠠⠌⠕⠗⠁⠛⠑⠀⠀⠠⠅⠑⠑⠏⠀⠭⠀⠉⠕⠇⠙⠲" (in ls 14)))
  (check "with nothing to run into, it stands alone" (= "⠠⠕⠗⠏⠓⠁⠝" (in ls 16)))
  (check "quotations are indented" (= "⠀⠀⠠⠁⠀⠟⠥⠕⠞⠫⠀⠇⠔⠑⠲" (in ls 18)))
  (check "code keeps its lines, in computer braille"
         (deep= @["⠷⠙⠑⠋⠀⠎⠁⠇⠁⠙⠀⠱⠉⠗⠊⠎⠏⠾" "⠀⠀⠷⠞⠕⠎⠎⠀⠎⠁⠇⠁⠙⠾"] (array/slice ls 20 22)))
  (check "a table is a row a line"
         (deep= @["⠠⠇⠂⠋⠀⠸⠀⠠⠌⠁⠞⠑" "⠠⠉⠕⠎⠀⠸⠀⠉⠗⠊⠎⠏" "⠠⠗⠕⠉⠅⠑⠞⠀⠸⠀⠞⠊⠗⠫"] (array/slice ls 23 26)))
  (check "a rule" (= "⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒" (in ls 27)))
  (check "a picture is its description, as a transcriber's note, once"
         (and (= "⠈⠨⠣⠠⠁⠀⠃⠪⠇⠀⠷⠀⠇⠂⠧⠑⠎⠈⠨⠜" (in ls 29)) (= "" (in ls 30))))
  (check "notes come at the end, numbered"
         (deep= @["⠠⠝⠕⠞⠑⠎" "⠼⠁⠀⠠⠋⠳⠗⠀⠙⠑⠛⠗⠑⠑⠎⠀⠊⠎⠀⠁⠃⠀⠐⠗⠲"] (array/slice ls -3)))
  # Getting about.
  (send ed (chord "35"))
  (check "spc+35 goes to the next heading" (= 1 (buf :line)))
  (send ed (chord "35") (chord "35"))
  (check "run-in headings count" (= 14 (buf :line)))
  (check "spc+i says where you are"
         (string/find "under Storage, heading 4 of 7, level 4" (e/mode-line ed buf)))
  (send ed (chord "26"))
  (check "spc+26 goes back" (= 4 (buf :line)))
  (send ed (typed "135"))
  (check "o lists the headings in the document's braille, indented by level"
         (and (= "outline" ((e/current ed) :name))
              (string/has-prefix? "⠠⠎⠁⠇⠁⠙⠀⠠⠐⠙⠎\n⠠⠇⠂⠧⠑⠎\n⠀⠀⠠⠅⠔⠙⠎\n⠀⠀⠀⠀⠀⠀⠠⠌⠕⠗⠁⠛⠑\n" (text-of ed))))
  (check "starting on the heading you were under" (= 2 ((e/current ed) :line)))
  (send ed (chord "456") (typed "8"))
  (check "return goes to one" (and (= buf (e/current ed)) (= "⠠⠝⠕⠞⠑⠎" (in ls (buf :line)))))
  (send ed (typed "123"))
  (check "l lists the links"
         (= "dressing: #dressing\nthe board: https://example.org/salad" (text-of ed)))
  (send ed (typed "8"))
  (check "return goes to the link" (deep= [2 61] (b/point buf)))
  (route-at ed [2 73])
  (check "a routing key on a link says where it goes"
         (= "https://example.org/salad" (get-in ed [:message :text])))
  (route-at ed [2 62])
  (check "or goes there, inside the document" (= "⠠⠙⠗⠑⠎⠎⠬" (in ls (buf :line))))
  (route-at ed [14 23])
  (check "a routing key on a note's number reads the note"
         (= "note 1: Four degrees is about right." (get-in ed [:message :text])))
  (send ed ;(type-braille "⠁"))
  (check "a document can't be typed into" (= (text-of ed) (string/join ls "\n")))
  # Saving makes it a braille file to edit.
  (def out (string (os/getenv "TMPDIR" "/tmp") "/dot-doc-saved.txt"))
  (b/save-file buf out)
  (e/run-hooks :after-save ed buf)
  (check "saving writes Unicode braille" (string/has-prefix? "⠠⠎⠁⠇⠁⠙⠀⠠⠐⠙⠎\n⠠⠇⠂⠧⠑⠎\n" (string (slurp out))))
  (check "and makes the buffer an editable braille file"
         (and (not (buf :read-only)) (= :text (buf :mode)) (= :braille (b/source-format buf))))
  (os/rm out))

(let [ed (editor-with "")]
  (e/visit ed (string (os/cwd) "/test/documents/sample.docx"))
  (check "Word files open as documents"
         (and (= :document ((e/current ed) :mode)) (string/find "⠠⠇⠑⠞⠞⠥⠉⠑⠀⠊⠎" (text-of ed)))))

(let [tree (doc/text-tree "One line\nand the next, hyphen-\nated. Well-\nKnown.\n\nSecond.\fThird page.\n")]
  (check "plain text becomes paragraphs: lines joined, hyphenated words mended"
         (deep= @["One line and the next, hyphenated. Well- Known." "Second." "Third page."]
                (map |(get-in $ [:c 0 :c]) (tree :blocks)))))

(let [tree (doc/structure-tree ``
H1 (block):
   /SpaceBefore 0.48
  "Leaves"
P (block):
  "Lettuce is "
  Span (inline)
    "crisp"
  " at first."
L (block):
  LI (block)
    Lbl (block)
      "•"
    LBody (block)
      P (block):
        "Cos"
L (block):
  LI (block)
    Lbl (block)
      "1."
    LBody (block)
      P (block):
        "Wash"
Table (block):
  TR:
    TH:
      P (block):
        "Leaf"
  TR:
    TD:
      P (block):
        "Cos"
``)
      blocks (tree :blocks)]
  (check "a tagged PDF's structure becomes headings, paragraphs, lists and tables"
         (deep= @["Header" "Para" "LabelledList" "Table"] (map |($ :t) blocks)))
  (check "with its heading levels and text"
         (and (= 1 (get-in blocks [0 :c 0])) (= "Leaves" (doc/plain-text (blocks 0)))
              (= "Lettuce is crisp at first." (doc/plain-text (blocks 1)))))
  (check "lists that follow one another are one list, labels kept"
         (deep= @["\xE2\x80\xA2" "1."] (map first (get-in blocks [2 :c]))))
  (check "a table's first row of headings is its head"
         (and (= 1 (length (get-in blocks [3 :c 3 1]))) (= 1 (length (get-in blocks [3 :c 4 0 3]))))))

(if (not (and (os/stat "/usr/bin/pdftotext") (os/stat "/usr/bin/pdfinfo")))
  (print "skipped: no pdfinfo")
  (let [ed (editor-with "")]
    (e/visit ed (string (os/cwd) "/test/documents/tagged.pdf"))
    (def buf (e/current ed))
    (def ls (doc-lines ed))
    (check "a tagged PDF opens with its structure"
           (and (find |(= "⠠⠇⠂⠧⠑⠎" $) ls) (find |(= "⠸⠲⠀⠠⠉⠕⠎" $) ls) (find |(= "⠼⠁⠲⠀⠠⠺⠁⠩" $) ls)
                (find |(= "⠠⠇⠂⠋⠀⠸⠀⠠⠌⠁⠞⠑" $) ls)))
    (send ed (chord "35") (chord "35"))
    (check "so headings can be moved between"
           (and (= "⠠⠅⠔⠙⠎" (in ls (buf :line)))
                (string/find "under Kinds, heading 2 of 5, level 2" (e/mode-line ed buf))))))

(if (not (os/stat "/usr/bin/pdftotext"))
  (print "skipped: no pdftotext")
  (let [ed (editor-with "")]
    (e/visit ed (string (os/cwd) "/test/documents/sample.pdf"))
    (def ls (doc-lines ed))
    (check "a PDF opens as plain paragraphs"
           (and (= :document ((e/current ed) :mode))
                (string/has-prefix? "⠠⠎⠁⠇⠁⠙⠀⠠⠐⠙⠎⠀⠠⠇⠑⠞⠞⠥⠉⠑⠀⠊⠎" (in ls 0))
                (= "" (in ls 1))
                (= "⠠⠁⠀⠝⠑⠺⠀⠏⠁⠛⠑⠲" (in ls 2))))))

# Tables.
(let [ed (editor-with "")]
  (def shown (doc/view ed sample))
  (check "a document is in your usual braille" (find |(= "⠠⠅⠔⠙⠎" $) (doc-lines ed)))
  (b/goto shown [14 0])
  (send ed (typed "2345"))
  (check "t asks for a table" (and (ed :waiting) (string/has-prefix? (label-braille "document table:") (prompt-text ed))))
  (send ed ;(comp "en-ueb-g1.ctb") (typed "8"))
  (def again (e/current ed))
  (check "and shows the document again with it"
         (and (not= again shown) (not (index-of shown (ed :buffers)))
              (find |(= "⠠⠅⠊⠝⠙⠎" $) (doc-lines ed))
              (= "shown with en-ueb-g1.ctb" (get-in ed [:message :text]))))
  (check "where you were" (= 14 (again :line)))
  (send ed (typed "1245"))
  (check "g shows it again, table kept" (and (not= again (e/current ed)) (find |(= "⠠⠅⠊⠝⠙⠎" $) (doc-lines ed))))
  (send ed (chord "12") (typed "2345") (typed "135"))
  (check "spc+b t o in a document is its table too"
         (and (ed :waiting) (string/has-prefix? (label-braille "document table:") (prompt-text ed))))
  (send ed (typed "8"))
  (check "an empty answer goes back to the usual table" (find |(= "⠠⠅⠔⠙⠎" $) (doc-lines ed)))
  (e/remove-buffer ed (e/current ed))
  (s/set-global :output-table "en-ueb-g1.ctb")
  (doc/view ed sample)
  (check "your output table, if you've set one, is the usual table" (find |(= "⠠⠅⠊⠝⠙⠎" $) (doc-lines ed)))
  (s/set-global :output-table nil)
  (e/remove-buffer ed (e/current ed))
  (when n/engine
    (def g3 (doc/view ed sample "g3m.janet"))
    (check "a janet-braille table can show a document"
           (and (> (b/line-count g3) 30) (not (find |(= "⠠⠅⠔⠙⠎" $) (doc-lines ed)))
                (= "g3m.janet" (doc/table-for g3))))))

# Styles.
(let [ed (editor-with "")]
  (s/set-global :document/paragraphs :indent)
  (s/set-global :document/run-in-headings 7)
  (s/set-global :document/emphasis false)
  (s/set-global :document/tables :cells)
  (s/set-global :document/styles {:heading-2 {:prefix "⠿⠀"} :quote {:indent 4}})
  (doc/view ed sample)
  (def ls (doc-lines ed))
  (check "paragraphs can be marked by two cells instead of a blank line"
         (string/has-prefix? "⠀⠀⠠⠇⠑⠞⠞⠥⠉⠑⠀⠊⠎" (in ls 2)))
  (check "emphasis can be left out" (string/find "⠊⠎⠀⠉⠗⠊⠎⠏⠀⠁⠞" (in ls 2)))
  (check "your styles change an element" (find |(= "⠿⠀⠠⠅⠔⠙⠎" $) ls))
  (check "and its fields" (find |(= "⠀⠀⠀⠀⠀⠀⠠⠁⠀⠟⠥⠕⠞⠫⠀⠇⠔⠑⠲" $) ls))
  (check "headings needn't run in" (find |(= "⠠⠌⠕⠗⠁⠛⠑" $) ls))
  (check "a table can be a cell a line, after its column's heading"
         (and (find |(= "⠠⠇⠂⠋⠒⠀⠠⠉⠕⠎" $) ls) (find |(= "⠠⠌⠁⠞⠑⠒⠀⠞⠊⠗⠫" $) ls)))
  (each k [:document/paragraphs :document/run-in-headings :document/emphasis :document/tables :document/styles]
    (s/set-global k ((s/all-settings k) :default)))
  (def old-rule (doc/renderers "HorizontalRule"))
  (doc/define-style :bullet-item {:prefix "⠤⠀"})
  (doc/define-renderer "HorizontalRule" (fn [ctx c] (doc/emit ctx (doc/braille ctx "* * *") {:kind :rule})))
  (doc/view ed sample)
  (def ls2 (doc-lines ed))
  (check "defstyle changes a style from Janet" (find |(= "⠤⠀⠠⠉⠕⠎" $) ls2))
  (check "define-renderer replaces how an element is shown" (find |(= "⠐⠔⠀⠐⠔⠀⠐⠔" $) ls2))
  (doc/define-style :bullet-item {:prefix "⠸⠲⠀"})
  (doc/define-renderer "HorizontalRule" old-rule)
  (e/expose-modules)
  (check "init.janet can reach every module's names by its name"
         (and (= doc/define-style (eval-string "document/define-style" e/eval-env))
              (= b/goto (eval-string "buffer/goto" e/eval-env))
              (= fm/open-folder (eval-string "files/open-folder" e/eval-env))
              (= mail/account (eval-string "mail/account" e/eval-env))
              (= n/utf8-encode (eval-string "native/utf8-encode" e/eval-env))))
  (e/use-module "places")
  (check "use-module brings a module's names in bare"
         (= pl/key-for (eval-string "key-for" e/eval-env)))
  (e/use-module "buffer" "bf/")
  (check "or under a prefix of your own" (= b/goto (eval-string "bf/goto" e/eval-env))))


(print "-- places and bookmarks")

(let [dir (string (os/getenv "TMPDIR" "/tmp") "/dot-places")
      file (string dir "/notes.txt")]
  (sh/rm dir)
  (os/mkdir dir)
  (spit file "one\ntwo\nthree\nfour\nfive")
  (def ed (editor-with ""))
  (def buf (e/visit ed file))
  (b/goto buf [3 2])
  (e/remove-buffer ed buf)
  (check "leaving a file remembers the place"
         (= 3 (get-in (pl/known) [(os/realpath file) :line])))
  (def again (e/visit ed file))
  (check "opening it again goes back there" (deep= [3 2] (b/point again)))
  (s/set-global :places/remember false)
  (check "unless you'd rather it didn't" (deep= [0 0] (b/point (e/visit ed file))))
  (s/set-global :places/remember true)
  (e/remove-buffer ed (e/current ed))
  # Bookmarks.
  (put ed :buffer again)
  (b/goto again [1 0])
  (send ed (chord "245") (typed "1"))
  (b/goto again [4 1])
  (send ed (chord "245") (typed "1"))
  (check "spc+j a adds bookmarks" (= "bookmark 2 added" (get-in ed [:message :text])))
  (send ed (chord "245") (typed "12"))
  (check "spc+j b lists them" (= "line 2: two\nline 5: five" (text-of ed)))
  (send ed (chord "4") (typed "8"))
  (check "return goes to one" (and (= again (e/current ed)) (deep= [4 1] (b/point again))))
  (send ed (chord "245") (typed "12") (typed "145"))
  (check "d removes one" (= "line 5: five" (text-of ed)))
  (check "and they're kept in places.jdn, as data"
         (deep= [{:line 4 :col 1 :total 5}]
                (get-in (parse (slurp (pl/file))) [(os/realpath file) :bookmarks])))
  (send ed (typed "12345"))
  # A document.
  (def d (doc/view ed sample))
  (b/goto d [14 5])
  (e/remove-buffer ed d)
  (def d2 (doc/view ed sample))
  (check "a document opens where you left it" (deep= [14 5] (b/point d2)))
  (send ed (chord "245") (typed "1") (chord "245") (typed "12"))
  (check "a document's bookmarks are in its braille"
         (string/has-prefix? "⠠⠌⠕⠗⠁⠛⠑⠀⠀⠠⠅⠑⠑⠏" (text-of ed)))
  (send ed (typed "12345"))
  (e/remove-buffer ed d2)
  (s/set-global :document/tables :cells)
  (def d3 (doc/view ed sample))
  (check "shown differently, it's as far through"
         (and (not= (b/line-count d3) 39) (= (d3 :line) (math/floor (* (b/line-count d3) (/ 14 39))))))
  (s/set-global :document/tables :rows)
  (e/remove-buffer ed d3)
  (send ed (chord "124") (typed "1235"))
  (check "spc+f r lists recent files, newest first, with how far through"
         (and (string/has-prefix? "notes.txt, 100 percent, today" (text-of ed))
              (string/find "\nsample.md, " (text-of ed))))
  (send ed (chord "4") (typed "8"))
  (check "return opens one where you left it"
         (and (= sample (get-in (e/current ed) [:document :source])) (<= 13 ((e/current ed) :line) 15)))
  (sh/rm dir))

(print "-- writing tools")

(let [ed (editor-with "one two  three\nfour")]
  (send ed (chord "124") (typed "2456"))
  (check "spc+f w counts the buffer" (= "4 words, 18 characters, 2 lines" (get-in ed [:message :text])))
  (send ed (chord "36"))
  (words-forward ed 2)
  (send ed (chord "124") (typed "2456"))
  (check "or the region" (= "2 words, 9 characters, 1 line in the region" (get-in ed [:message :text]))))

(if (not (os/stat "/usr/local/bin/hunspell"))
  (print "skipped: no hunspell to test spelling with")
  (let [ed (editor-with "teh quick\nthsi fox")]
    (s/set-global :writing/spell-program "hunspell")
    (s/set-global :writing/spell-language "en_US")
    (def sp (w/start-speller (e/current ed)))
    (check "the checker names the words it doesn't know, with suggestions"
           (let [ms (w/misspellings sp "A colour wors than thsi, naive")]
             (and (deep= @["colour" "wors" "thsi"] (map |($ :word) ms))
                  (index-of "this" ((in ms 2) :suggestions)))))
    (w/stop-speller sp)
    (send ed (chord "16"))
    (check "spc+ch stops at the first unknown word and offers suggestions"
           (and (ed :waiting) (= "⠮" (prompt-text ed))))
    (send ed (chord "1"))
    (check "above them, the word and where it is" (string/has-prefix? "⠞⠑⠓⠂⠀⠊⠝⠒⠀⠞⠑⠓⠀⠟⠅" (prompt-text ed)))
    (send ed (chord "4") (typed "8"))
    (check "choosing one replaces the word, and it moves on"
           (and (= "the quick\nthsi fox" (text-of ed)) (ed :waiting)
                (deep= [1 0] (b/point (e/current ed)))))
    (send ed (chord "1356"))
    (check "spc+z stops" (and (nil? (ed :waiting)) (= "the quick\nthsi fox" (text-of ed))))
    (s/set-global :writing/spell-program "aspell")
    (s/set-global :writing/spell-language "en_AU")))

(let [dir (string (os/getenv "TMPDIR" "/tmp") "/dot-search")]
  (sh/rm dir)
  (os/mkdir dir) (os/mkdir (string dir "/sub"))
  (spit (string dir "/a.txt") "salad days\nnothing here\nmore Salad")
  (spit (string dir "/sub/b.md") "x\nA SALAD")
  (spit (string dir "/c.bin") "salad\0\0")
  (spit (string dir "/.hidden") "salad")
  (check "search-folder finds lines in text files, whatever the case"
         (deep= @[["a.txt" 0] ["a.txt" 2] ["sub/b.md" 1]]
                (map |[(string/slice ($ :path) (inc (length dir))) ($ :line)] (w/search-folder dir "salad"))))
  (def ed (editor-with ""))
  (put (e/current ed) :directory dir)
  (send ed (chord "124") (typed "1245") ;(type-braille "⠎⠁⠇⠁⠙") (typed "8"))
  (check "spc+f g lists them"
         (= "a.txt, line 1: salad days\na.txt, line 3: more Salad\nsub/b.md, line 2: A SALAD" (text-of ed)))
  (send ed (chord "4") (typed "8"))
  (check "return opens the file at the line"
         (and (string/has-suffix? "/a.txt" ((e/current ed) :file)) (= 2 ((e/current ed) :line))))
  # Exporting.
  (def plain (b/new :text "Para one\nline two\n\n*Starred* two" :file (string dir "/p.txt")))
  (def out (string dir "/p.docx"))
  (w/export plain out)
  (def back (doc/read plain out))
  (check "plain text exports as paragraphs, its characters left alone"
         (deep= @["Para one line two" "*Starred* two"] (map doc/plain-text (back :blocks))))
  (def md (b/new :text "# Head\n\nSome *starred* text." :file (string dir "/m.md")))
  (w/export md (string dir "/m.docx"))
  (def back2 (doc/read md (string dir "/m.docx")))
  (check "Markdown exports as what it means"
         (and (= "Header" (get-in back2 [:blocks 0 :t]))
              (find |(= "Emph" ($ :t)) (get-in back2 [:blocks 1 :c]))))
  (e/add-buffer ed md)
  (e/redraw ed)
  (send ed (chord "124") (typed "15"))
  (check "spc+f e offers the file's name as a Word file"
         (string/has-suffix? "⠍⠨⠙⠕⠉⠭⣀" (prompt-text ed)))
  (send ed (typed "8"))
  (check "and asks before replacing one" (ed :waiting))
  (send ed (typed "1345"))
  (sh/rm dir))


(print "-- interactive fiction")

(defn settle
  "Let the story's interpreter answer, and show what it said."
  [ed]
  (var quiet 0)
  (var t 0)
  (while (and (< quiet 15) (< t 800))
    (ev/sleep 0.01) (++ t)
    (if (> (e/run-posted ed) 0) (set quiet 0) (++ quiet)))
  (e/redraw ed))

(defn line-at-cursor [ed]
  (def buf (e/current ed))
  (n/utf8-encode (b/line-at buf (buf :line))))

(defn play-command [ed s] (send ed ;(type-braille s) (typed "8")) (settle ed))

(def stories (string (os/cwd) "/test/stories"))

(if (not (and (e/find-program "glulxe") (e/find-program "bocfel")))
  (print "skipped: no glulxe or bocfel (see Interactive fiction in the README)")
  (each [file kind] [["cloak.z5" :zcode] ["cloak.ulx" :glulx]]
    (def home (string (os/getenv "TMPDIR" "/tmp") "/dot-if-" kind))
    (sh/rm home)
    (os/mkdir home)
    (os/setenv "DOT_HOME" home)
    (def path (string stories "/" file))
    (def what (string " (" kind ")"))
    (check (string "story files are recognised" what) (= kind (fic/story-format path)))
    (def ed (editor-with ""))
    (e/visit ed path)
    (settle ed)
    (def buf (e/current ed))
    (check (string "a story opens in fiction mode" what) (= :fiction (buf :mode)))
    (check (string "the cursor starts on the story's first words" what)
           (= "TEST PANTRY" (line-at-cursor ed)))
    (check (string "spc+i gives the status line and what the story wants" what)
           (string/find "Kitchen, Score: 0, Moves: 0, waiting for a command" (e/mode-line ed buf)))
    # Contracted typing: north is n o r th.
    (send ed ;(type-braille "⠝⠕⠗⠹") (typed "8"))
    (send ed ;(type-braille "⠇⠕⠕⠅"))
    (settle ed)
    (check (string "after a command the cursor is on the reply" what) (= "Pantry" (line-at-cursor ed)))
    (send ed (chord "4"))
    (check (string "typing while the story is busy is kept" what) (string/has-suffix? "\n>look" (text-of ed)))
    (check (string "the status line follows" what) (string/find "Pantry, Score: 0, Moves: 1" (e/mode-line ed buf)))
    (send ed (chord "123") (chord "4") (chord "4") (chord "6") (typed "7"))
    (check (string "the story so far can't be changed" what)
           (and (= "only what you're typing can be changed here" (get-in ed [:message :text]))
                (string/has-prefix? "\n\nTEST PANTRY" (text-of ed))))
    # Typing elsewhere goes to the end.
    (send ed (typed "7") (typed "7") (typed "7") (typed "7") (chord "456") (typed "7") (typed "7") (typed "7") (typed "7"))
    (send ed (chord "1"))
    (check (string "spc+1 on the command line brings back a command" what)
           (string/has-suffix? "\n>north" (text-of ed)))
    (send ed (chord "4"))
    (check (string "spc+4 goes forward again" what) (string/has-suffix? "\n>" (text-of ed)))
    (play-command ed "⠰⠭⠀⠚⠜")
    (check (string "a quotation shows as a message" what)
           (= "CROUTONS / Crunchy since 1923" (get-in ed [:message :text])))
    (send ed (chord "2456"))
    (check (string "spc+w shows the other windows" what) (string/find "CROUTONS" (text-of ed)))
    (send ed (chord "23"))
    (check (string "and spc+23 comes back" what) (= buf (e/current ed)))
    # A key.
    (play-command ed "⠺⠁⠊⠞⠅⠑⠽")
    (check (string "the story can want a key" what) (string/find "waiting for a key" (e/mode-line ed buf)))
    (send ed ;(type-braille "⠁"))
    (settle ed)
    (check (string "a typed letter sends it, and the cursor goes to the reply" what)
           (= "You pressed 97." (line-at-cursor ed)))
    # Replies.
    (send ed (chord "26"))
    (check (string "spc+26 goes back a reply" what) (= "Press a key." (line-at-cursor ed)))
    (send ed (chord "26") (chord "26"))
    (check (string "and again" what) (= "Pantry" (line-at-cursor ed)))
    (send ed (chord "35"))
    (check (string "spc+35 goes forward" what) (= ">waitkey" (line-at-cursor ed)))
    (send ed (chord "2345"))
    (check (string "spc+t goes to the last reply" what) (= "You pressed 97." (line-at-cursor ed)))
    # Saving and restoring.
    (play-command ed "⠎⠁⠧⠑")
    (check (string "saving asks where, starting in the story's save folder" what)
           (and (ed :waiting) (string/has-suffix? "⠉⠇⠕⠁⠅⠌⣀" (prompt-text ed))))
    (send ed ;(type-braille "⠋⠊⠗⠎⠞") (typed "8"))
    (settle ed)
    (check (string "and saves there" what)
           (find |(string/has-prefix? "first" $) (os/dir (fic/save-dir path))))
    (play-command ed "⠎⠳⠹")
    (check (string "moving on" what) (string/find "Kitchen" (e/mode-line ed buf)))
    (play-command ed "⠗⠑⠌⠕⠗⠑")
    (send ed ;(type-braille "⠋⠊⠗⠎⠞") (typed "8"))
    (settle ed)
    (check (string "restoring goes back" what) (string/find "Pantry" (e/mode-line ed buf)))
    # Closing and opening again carries on.
    (e/remove-buffer ed buf)
    (e/visit ed path)
    (settle ed)
    (def again (e/current ed))
    (check (string "a story opened again carries on" what)
           (and (not= again buf) (string/find "Pantry" (e/mode-line ed again))
                (string/find ">waitkey" (text-of ed))))
    (play-command ed "⠎⠳⠹")
    (check (string "and plays" what) (string/find "Kitchen" (e/mode-line ed again)))
    # Quitting ends it.
    (play-command ed "⠟⠥⠊⠞")
    (play-command ed "⠰⠽")
    (check (string "quitting ends the story" what)
           (and (string/find "ended" (e/mode-line ed again)) (not (fic/has-autosave? path))))
    (send ed ;(type-braille "⠁"))
    (check (string "and typing says so" what)
           (string/has-prefix? "the story has ended" (get-in ed [:message :text])))
    (e/visit ed path)
    (settle ed)
    (check (string "opening it again starts afresh" what)
           (and (= "TEST PANTRY" (line-at-cursor ed)) (string/find "Kitchen" (e/mode-line ed (e/current ed)))))
    (e/remove-buffer ed (e/current ed))
    (os/setenv "DOT_HOME" test-home)
    (sh/rm home)))

(let [ed (editor-with "")]
  (s/set-global :fiction/folder stories)
  (e/call-command ed :fiction/stories)
  (check "the games menu lists stories"
         (= "cloak, Z-machine\ncloak, Glulx" (text-of ed)))
  (s/set-global :fiction/folder "~/.dot.d/games"))


(print "-- joining lines, brackets, indentation")

(defn at [ed pos] (b/goto (e/current ed) pos) (e/redraw ed) ed)

(let [ed (editor-with "one  \n   two\nthree")]
  (send (at ed [1 4]) (chord "357"))
  (check "spc+357 joins this line to the one before, with one space"
         (and (= "one two\nthree" (text-of ed)) (deep= [0 3] (b/point (e/current ed)))))
  (send ed (chord "136") (chord "357"))
  (check "with spc+u it joins the next line to this one" (= "one two three" (text-of ed)))
  (send ed (chord "357"))
  (check "on the first line it says so" (= "this is the first line" (get-in ed [:message :text])))
  (send ed (chord "2346") (chord "2346"))
  (check "and it undoes" (= "one  \n   two\nthree" (text-of ed))))

(let [ed (editor-with "(foo\n  )\n[a\n  b]\n\n  x" :mode :janet)]
  (send (at ed [1 0]) (chord "357"))
  (check "no space before a closing bracket" (= "(foo)\n[a\n  b]\n\n  x" (text-of ed)))
  (send (at ed [2 0]) (chord "357"))
  (check "one between words" (= "(foo)\n[a b]\n\n  x" (text-of ed)))
  (send (at ed [3 0]) (chord "357"))
  (check "none at the start of a line" (= "(foo)\n[a b]\nx" (text-of ed))))

(let [ed (editor-with "⠁⠃⠉\n⠀⠀⠙⠑" :kind :braille)]
  (send (at ed [1 0]) (chord "357"))
  (check "braille lines join with a blank cell" (= "⠁⠃⠉⠀⠙⠑" (text-of ed)))
  (send ed (chord "12356"))
  (check "brackets are for print buffers" (= "insert-parentheses is for print buffers" (get-in ed [:message :text]))))

(let [ed (editor-with "(print  x)" :mode :janet)]
  (send (at ed [0 7]) (chord "12356"))
  (check "spc+12356 puts brackets round the cursor"
         (and (= "(print () x)" (text-of ed)) (deep= [0 8] (b/point (e/current ed)))))
  (send ed ;(type-braille "⠁") (chord "456") (chord "3") (chord "12356"))
  (check "with a space before, after a word" (= "(print (a) x ())" (text-of ed)))
  (send (at ed [0 7]) (chord "136") (typed "12") (chord "12356"))
  (check "with a number, round that many expressions"
         (and (= "(print ((a) x) ())" (text-of ed)) (deep= [0 8] (b/point (e/current ed)))))
  (send (at ed [0 16]) (chord "136") (typed "12") (chord "12356"))
  (check "more than there are says so" (= "not that many expressions after the cursor" (get-in ed [:message :text]))))

(let [ed (editor-with "see the cat sat")]
  (send (at ed [0 4]) (chord "136") (typed "12") (chord "12356"))
  (check "in text, round words" (= "see (the cat) sat" (text-of ed))))

(let [ed (editor-with "(defn f [x]\n  (print x\n    )\n  )" :mode :janet)]
  (send (at ed [1 9]) (chord "23456"))
  (check "spc+23456 moves past the closing bracket, bringing it up, and starts an indented line"
         (and (= "(defn f [x]\n  (print x)\n  \n  )" (text-of ed)) (deep= [2 2] (b/point (e/current ed)))))
  (send ed ;(type-braille "⠭") (chord "23456"))
  (check "again closes the next one" (and (= "(defn f [x]\n  (print x)\n  x)\n" (text-of ed))
                                         (deep= [3 0] (b/point (e/current ed)))))
  (send ed (chord "23456"))
  (check "with none left it says so" (= "no closing bracket after the cursor" (get-in ed [:message :text]))))

(let [ed (editor-with "(foo # note\n  )" :mode :janet)]
  (send (at ed [0 4]) (chord "23456"))
  (check "a bracket isn't pulled up into a comment" (= "(foo # note\n  )\n" (text-of ed))))

(let [ed (editor-with "a list (of\n    things\n  ) here")]
  (send (at ed [1 6]) (chord "23456"))
  (check "in text, the new line starts under the one above"
         (and (= "a list (of\n    things)\n    here" (text-of ed)) (deep= [2 4] (b/point (e/current ed))))))

# Indentation agrees with spork's formatter on its own output.
(let [source ``
(defn f [a
         b]
  (print "a"
         "b")
  (foo
    bar
    baz)
  (let [x 1
        y 2]
    (if x
      y
      z))
  (-> x
      (inc))
  {:a 1
   :b 2}
  @[1
    2]
  ((fn [] 1)
    2)
  (try (foo)
    ([err] bar))
  ~(a
     b)
  (def s "two
  lines")
  # (a comment
  (my-macro x
            y))
(next-one)
``
      ed (editor-with source :mode :janet)
      buf (e/current ed)
      wrong @[]]
  (for l 0 (b/line-count buf)
    (def want (jm/indent-for buf l))
    (def line (b/line-string buf l))
    (def have (- (length line) (length (string/triml line))))
    (when (and want (not= want have)) (array/push wrong [l want have])))
  (check "Janet indentation matches janet-format" (empty? wrong))
  (check "lines inside a string are left alone"
         (nil? (jm/indent-for buf (find-index |(= "  lines\")" $) (map |(b/line-string buf $) (range (b/line-count buf)))))))
  (b/goto buf [5 4])
  (b/delete-range buf [5 0] [5 4])
  (e/call-command ed :indent-line)
  (check "indent-line puts a line where it belongs"
         (and (= "    bar" (b/line-string buf 5)) (deep= [5 4] (b/point buf)))))

(print "-- shell commands")


(let [dir (string (os/getenv "TMPDIR" "/tmp") "/dot-shell")]
  (sh/rm dir)
  (sh/create-dirs dir)
  (spit (string dir "/f.txt") "x")
  (def ed (editor-with "text"))
  (def buf (e/current ed))
  (put buf :directory dir)
  (send ed (chord "146"))
  (check "spc+sh asks for a command" (string/has-prefix? "⠩⠑⠇⠇⠒" (prompt-text ed)))
  (send ed ;(comp "echo hi") (typed "8"))
  (check "one line of output is a message" (= "hi" (get-in ed [:message :text])))
  (send ed (chord "146") ;(comp "ls") (typed "8"))
  (check "it runs in the buffer's folder" (= "f.txt" (get-in ed [:message :text])))
  (send ed (chord "146") ;(comp "printf 'a\\nb\\n'") (typed "8"))
  (check "more goes to *Shell Output*, which is shown"
         (and (= "*Shell Output*" ((e/current ed) :name)) (= "a\nb" (text-of ed)) ((e/current ed) :read-only)))
  (send ed (typed "12345"))
  (check "q leaves it" (= buf (e/current ed)))
  (send ed (chord "146") ;(comp "exit 3") (typed "8"))
  (check "a failure gives the exit code" (= "exit 3 failed, exit code 3" (get-in ed [:message :text])))
  (send ed (chord "146") ;(comp "ls nothere") (typed "8"))
  (check "errors are output too" (string/find "nothere" (get-in ed [:message :text])))
  (send ed (chord "146") ;(comp "true") (typed "8"))
  (check "no output says it's done" (= "done: true" (get-in ed [:message :text])))
  (send ed (chord "456") (chord "136") (chord "146") ;(comp "echo ' more'") (typed "8"))
  (check "with spc+u the output is inserted" (= "text more" (text-of ed)))
  (send ed (chord "2346"))
  (check "spc+the undoes" (= "text" (text-of ed)))
  (send ed (chord "23467"))
  (check "spc+the with dot 7 redoes" (= "text more" (text-of ed)))
  # In the background.
  (send ed (chord "123467"))
  (check "spc+123467 says when nothing has run" (= "no background commands have run" (get-in ed [:message :text])))
  (send ed (chord "12346") ;(comp "echo one; sleep 0.05; echo two") (typed "8"))
  (check "spc+and starts a command and stays where you are"
         (and (= buf (e/current ed)) (string/has-prefix? "started echo one" (get-in ed [:message :text]))))
  (settle ed)
  (check "a message says when it's done" (string/has-prefix? "done: echo one" (get-in ed [:message :text])))
  (send ed (chord "12346") ;(comp "echo three; exit 2") (typed "8"))
  (settle ed)
  (check "or that it failed, with the exit code" (= "echo three; exit 2 failed, exit code 2" (get-in ed [:message :text])))
  (send ed (chord "123467"))
  (check "spc+123467 shows the output, each command after its own line"
         (and (= "*Async Shell Output*" ((e/current ed) :name))
              (= "$ echo one; sleep 0.05; echo two\none\ntwo\n$ echo three; exit 2\nthree\n" (text-of ed))))
  (send ed (typed "12345"))
  (send ed (chord "12346") ;(comp "sleep 30") (typed "8") (chord "123467") (typed "13"))
  (settle ed)
  (check "k there stops what's running" (= "stopped: sleep 30" (get-in ed [:message :text])))
  # Stopping a command you're waiting for, as the event loop would see it.
  (put ed :channel (ev/chan 8))
  (ev/spawn (ev/sleep 0.2) (ev/give (ed :channel) {:kind :chord :dots (d "1356")}))
  (def started (os/clock))
  (def stopped (protect (shell/run-and-wait ed "sleep 20; echo late" dir)))
  (put ed :channel nil)
  (check "spc+z stops a command you're waiting for, and what it started"
         (and (deep= [false "stopped"] stopped) (< (- (os/clock) started) 5)))
  (check "colour codes and carriage returns are dropped"
         (= "red plain" (shell/tidy "\e[31mred\e[0m plain\r")))
  (sh/rm dir))

(defn name-command [ed name & keys]
  (send ed (chord "123456") ;(type-braille name) (typed "8") ;keys))

(print "-- braille mode")

(let [ed (editor-with "")
      buf (e/current ed)]
  (name-command ed "⠃⠗⠁⠊⠇⠇⠑⠤⠍⠕⠙⠑")
  (check "braille-mode switches an empty buffer" (and (= :braille (buf :mode)) (= :braille (b/source-format buf))
                                                      (string/find "Braille" (e/mode-line ed buf))))
  (send ed ;(type-braille "⠮⠀⠅⠝⠪") (typed "7") (typed "78"))
  (check "what you type is what goes in: no contractions undone, dots 7 and 8 as dots"
         (= "⠮⠀⠅⠝⠪⡀⣀" (text-of ed)))
  (check "and what's shown is what's there" (string/has-prefix? "⠮⠀⠅⠝⠪⡀⣀" (braille-of ((ed :frame) :dots))))
  (send ed (chord "7") (chord "8") ;(type-braille "⠁"))
  (check "spc+7 deletes and spc+8 starts a line" (= "⠮⠀⠅⠝⠪⡀\n⠁" (text-of ed)))
  (send ed (chord "12") (typed "1236"))
  (check "there's no print view" (and (string/has-prefix? "braille mode is braille only" (get-in ed [:message :text]))
                                     (= "braille" (string (f/view-name buf)))))
  (name-command ed "⠞⠑⠭⠞⠤⠍⠕⠙⠑")
  (send ed (chord "12") (typed "1236"))
  (check "text-mode keeps the braille and allows one" (and (= :braille (b/source-format buf)) (= "print" (string (f/view-name buf)))))
  (def print-buf (e/add-buffer ed (b/new :name "p" :text "some print")))
  (e/redraw ed)
  (name-command ed "⠃⠗⠁⠊⠇⠇⠑⠤⠍⠕⠙⠑")
  (check "a buffer of print isn't called braille"
         (and (= :text (print-buf :mode)) (string/has-prefix? "this buffer holds print" (get-in ed [:message :text]))))
  (send ed (chord "12") (typed "2345") (typed "12"))
  (check "its braille copy is in braille mode" (= :braille ((e/current ed) :mode)))
  (def dir (string (os/getenv "TMPDIR" "/tmp") "/dot-braille-mode"))
  (sh/rm dir) (sh/create-dirs dir)
  (spit (string dir "/a.brf") "ABC\n")
  (spit (string dir "/b.txt") "⠁⠃⠉\n")
  (check "BRF files and files of braille open in braille mode"
         (and (= :braille ((e/visit ed (string dir "/a.brf")) :mode))
              (= :braille ((e/visit ed (string dir "/b.txt")) :mode))
              (= :braille ((e/visit ed (string dir "/new.brf")) :mode))))
  (sh/rm dir))

(print "-- rebinding keys")



(let [ed (editor-with "one\ntwo\nthree")
      buf (e/current ed)
      saved-global (table/clone e/global-keymap)
      file-map (e/global-keymap (e/chord "124"))
      saved-file (table/clone file-map)
      janet-map (e/mode-keymaps :janet)
      saved-janet (table/clone janet-map)]
  (name-command ed "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠛⠇⠕⠃⠁⠇⠇⠽")
  (check "bind-key-globally asks for a key" (and (ed :waiting) (string/has-prefix? "⠃⠔⠙⠀⠅⠑⠽⠒" (prompt-text ed))))
  (send ed (chord "156"))
  (check "then for a command, naming the key" (= (string (label-braille "bind spc+156 to:") "⠀⣀") (prompt-text ed)))
  (send ed ;(type-braille "⠑⠝⠙⠤⠕⠋⠤⠃⠥") (chord "45") (typed "8"))
  (check "and says what it did" (= "spc+156 now runs end-of-buffer" (get-in ed [:message :text])))
  (send ed (chord "156"))
  (check "the key runs the command" (deep= [2 5] (b/point buf)))
  # A key after a prefix.
  (name-command ed "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠛⠇⠕⠃⠁⠇⠇⠽" (chord "124"))
  (check "a prefix waits for the next press" (and (ed :waiting) (= (label-braille "bind key: spc+f -") (prompt-text ed))))
  (send ed (typed "1346") ;(type-braille "⠃⠑⠛") (chord "45") (typed "8"))
  (check "and the whole key is bound" (= "spc+f x now runs beginning-of-buffer" (get-in ed [:message :text])))
  (send ed (chord "124") (typed "1346"))
  (check "it works" (deep= [0 0] (b/point buf)))
  (send ed (chord "156") (chord "124") (chord "1346"))
  (check "the chord after the prefix is another key, and does nothing" (deep= [2 5] (b/point buf)))
  # Any control can end a key: a chord and a thumb key as well as a letter.
  (name-command ed "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠛⠇⠕⠃⠁⠇⠇⠽" (chord "124") (chord "124"))
  (check "a chord after a prefix is a key of its own"
         (= (string (label-braille "bind spc+f spc+f to:") "⠀⣀") (prompt-text ed)))
  (send ed ;(type-braille "⠑⠝⠙⠤⠕⠋⠤⠃⠥") (chord "45") (typed "8"))
  (send ed (chord "124") (chord "124"))
  (check "it runs its command" (deep= [2 5] (b/point buf)))
  (send ed (chord "124") (typed "124"))
  (check "and the letter after the prefix is left as it was" (deep= [2 5] (b/point buf)))
  (name-command ed "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠛⠇⠕⠃⠁⠇⠇⠽" (chord "124") {:kind :key :name :thumb-left})
  (check "a thumb key after a prefix is a key too"
         (= (string (label-braille "bind spc+f thumb-left to:") "⠀⣀") (prompt-text ed)))
  (send ed ;(type-braille "⠃⠑⠛") (chord "45") (typed "8"))
  (send ed (chord "124") {:kind :key :name :thumb-left})
  (check "and runs its command" (deep= [0 0] (b/point buf)))
  (name-command ed "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠛⠇⠕⠃⠁⠇⠇⠽" (chord "124") (chord "234"))
  (check "a chord takes nothing from its letter: spc+f spc+s isn't spc+f s"
         (= (string (label-braille "bind spc+f spc+s to:") "⠀⣀") (prompt-text ed)))
  (send ed (chord "1356"))
  # The current binding is named; an unknown command changes nothing; spc+z cancels.
  (name-command ed "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠛⠇⠕⠃⠁⠇⠇⠽" (chord "156"))
  (check "the prompt names what the key does now"
         (= (string (label-braille "bind spc+156 (end-of-buffer) to:") "⠀⣀") (prompt-text ed)))
  (send ed ;(type-braille "⠵⠵⠵") (typed "8"))
  (check "an unknown command is refused" (and (= "no command zzz" (get-in ed [:message :text]))
                                             (= :end-of-buffer (e/global-keymap (e/chord "156")))))
  (name-command ed "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠛⠇⠕⠃⠁⠇⠇⠽" (chord "1356"))
  (check "spc+z cancels" (and (nil? (ed :waiting)) (= :cancel (e/global-keymap (e/chord "1356")))))
  (name-command ed "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠛⠇⠕⠃⠁⠇⠇⠽" (chord "156") (typed "8"))
  (check "an empty answer takes the binding away"
         (and (= "spc+156 now does nothing" (get-in ed [:message :text])) (nil? (e/global-keymap (e/chord "156")))))
  # Locally: in this buffer's mode only.
  (def code (e/add-buffer ed (b/new :name "code" :mode :janet :text "(a)\n(b)\n(c)")))
  (e/redraw ed)
  (name-command ed "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠇⠕⠉⠁⠇⠇⠽" (chord "124") (typed "234") ;(type-braille "⠑⠝⠙⠤⠕⠋⠤⠃⠥") (chord "45") (typed "8"))
  (check "bind-key-locally binds in the buffer's mode"
         (= "spc+f s now runs end-of-buffer in Janet mode" (get-in ed [:message :text])))
  (send ed (chord "124") (typed "234"))
  (check "there the key runs it" (deep= [2 3] (b/point code)))
  (send ed (chord "124") (typed "12") ;(type-braille "⠥⠝⠞") (chord "45") (typed "8"))
  (check "the rest of the prefix still works there" (= buf (e/current ed)))
  (send ed (chord "124") (typed "234"))
  (check "and elsewhere the key does what it did" (and (ed :waiting) (string/has-prefix? (label-braille "save as:") (prompt-text ed))))
  (send ed (chord "1356"))
  (put ed :buffer code) (e/redraw ed)
  (name-command ed "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠇⠕⠉⠁⠇⠇⠽" (chord "124") (typed "234") (typed "8"))
  (check "an empty answer locally gives the key back" (= "spc+f s is back to save" (get-in ed [:message :text])))
  # Put everything back for the tests that follow.
  (table/clear e/global-keymap) (merge-into e/global-keymap saved-global)
  (table/clear file-map) (merge-into file-map saved-file)
  (table/clear janet-map) (merge-into janet-map saved-janet))

(print "-- consoles")

(let [dir (string (os/getenv "TMPDIR" "/tmp") "/dot-consoles")
      active (string dir "/active")
      fake (string dir "/chvt")
      real (table/clone shell/console)]
  (sh/rm dir)
  (sh/create-dirs dir)
  (spit active "tty3\n")
  # A stand-in for chvt: it refuses console 9, and otherwise records where it went.
  (spit fake (string "#!/bin/sh\nif [ \"$1\" = 9 ]; then echo 'chvt: not allowed' >&2; exit 1; fi\necho tty$1 > " active "\n"))
  (os/chmod fake 8r755)
  (merge-into shell/console {:active active :program fake})
  (def ed (editor-with "x"))
  (check "the console showing is read" (= 3 (shell/current-console)))
  (send ed (chord "12368"))
  (check "spc+12368 goes to the next console" (= 4 (shell/current-console)))
  (send ed (chord "12367") (chord "12367") (chord "12367"))
  (check "spc+12367 goes back" (= 1 (shell/current-console)))
  (send ed (chord "12367"))
  (check "and stops at the first" (and (= 1 (shell/current-console)) (= "this is the first console" (get-in ed [:message :text]))))
  (send ed (chord "136") (typed "24") (chord "123456") ;(type-braille "⠎⠓⠑⠇⠇⠸⠌⠛⠕⠞⠕⠤⠉⠕⠝⠎⠕⠇⠑") (typed "8"))
  (check "a refusal says why" (= "can't change console: chvt: not allowed" (get-in ed [:message :text])))
  (put shell/console :active (string dir "/nothing"))
  (send ed (chord "12368"))
  (check "with no consoles it says so" (= "there are no consoles to change here" (get-in ed [:message :text])))
  (merge-into shell/console real)
  (sh/rm dir))

(print "-- mail")

(check "mail dates are read, whatever their zone"
       (and (= (mail/parse-date "2026-11-11T21:30:00Z") (mail/parse-date "2026-11-12T08:30:00+11:00"))
            (= 3600 (- (mail/parse-date "2026-11-11T21:30:00Z") (mail/parse-date "2026-11-11T21:30:00+01:00")))
            (nil? (mail/parse-date nil))))

(check "a draft is its headers, a blank line, and the words"
       (deep= @{:to @["a@x.org" "B <b@x.org>"] :cc @[] :bcc @["c@x.org"] :subject "Hello there"
                :attach @["/tmp/f.txt"] :source {:kind "reply" :id "5" :mailbox "acct/imap/My Box"}
                :body "First.\n\nSecond: with a colon."}
              (mail/parse-draft "To: a@x.org, B <b@x.org>\nCc: \nBcc: c@x.org\nSubject: Hello there\nAttach: /tmp/f.txt\nSource: reply 5 acct/imap/My Box\n\nFirst.\n\nSecond: with a colon.\n")))

(defn synced
  "Wait for a mail sync to finish and report."
  [ed]
  (var t 0)
  (while (and (mail/status :syncing) (< t 3000))
    (ev/sleep 0.01) (++ t)
    (e/run-posted ed))
  (settle ed))

(defn- have-python-module? [name]
  (= 0 (os/execute ["python3" "-c" (string "import " name)] :p {:err (sh/devnull) :out (sh/devnull)})))

(if (not (and (e/find-program "himalaya") (e/find-program "neverest") (e/find-program "pymap")
              (have-python-module? "aiosmtpd")))
  (print "skipped: needs himalaya and neverest (make mail), and pymap and aiosmtpd from pip, for a test mail server")
  (let [home (string (os/getenv "TMPDIR" "/tmp") "/dot-mail-test")
        imap-port "11143"
        smtp-port "11025"
        here (string (os/cwd) "/test/mail")
        sent (string home "/sent")
        saved (string home "/saved")]
    (sh/rm home)
    (sh/create-dirs (string home "/mail"))
    (os/setenv "DOT_HOME" home)
    (def null (sh/devnull))
    (def imap (os/spawn ["pymap" "--port" imap-port "dict" "--demo-data"] :p {:out null :err null}))
    (def smtp (os/spawn ["python3" (string here "/smtp_sink.py") smtp-port sent] :p {:out null :err null}))
    (defn seed [& args] (sh/exec-slurp "python3" (string here "/seed.py") imap-port ;args))
    (defn on-server [box] (json/decode (seed "dump" box)))
    (defn sent-mail [] (if (os/stat sent) (map |(string (slurp (string sent "/" $))) (sort (os/dir sent))) @[]))
    (defer (do (os/proc-kill imap) (os/proc-kill smtp) (os/setenv "DOT_HOME" test-home))
      # Wait for the servers, then fill the mailbox.
      (var up false)
      (for _ 0 100
        (unless up
          (ev/sleep 0.1)
          (set up (and (first (protect (:close (net/connect "127.0.0.1" imap-port))))
                       (first (protect (:close (net/connect "127.0.0.1" smtp-port))))))))
      (seed "init")
      (spit (string home "/mail/neverest.toml")
            (string "[accounts.test]\nconnections = 1\nimap.server = \"imap://127.0.0.1:" imap-port "\"\n"
                    "imap.sasl.plain.username = \"demouser\"\nimap.sasl.plain.password.raw = \"demopass\"\n"
                    "imap.collection.create = true\nimap.collection.delete = false\n"
                    "imap.item.create = true\nimap.item.delete = true\n"
                    "store.root = \"" home "/store\"\nsmtp.server = \"smtp://127.0.0.1:" smtp-port "\"\n"))
      (spit (string home "/mail/himalaya.toml")
            (string "[accounts.test]\nemail = \"demouser@example.com\"\ndisplay-name = \"Demo User\"\n"
                    "pimdir.root = \"" home "/store\"\npimdir.account = \"test\"\n"
                    "mailbox.alias.trash = \"test/imap/Trash\"\nmailbox.alias.sent = \"test/imap/Sent\"\n"))
      (s/set-global :mail/attachments-folder saved)
      (sh/exec-slurp (e/find-program "neverest") "-c" (string home "/mail/neverest.toml") "init")
      (def ed (editor-with ""))
      (check "the account is the first in himalaya.toml" (= "test" (mail/account)))
      (e/call-command ed :mail/sync)
      (synced ed)
      (check "the first sync fetches what's on the server"
             (string/has-prefix? "mail: 6 new" (get-in ed [:message :text])))
      (send ed (chord "124") (typed "134") (typed "134"))
      (def lst (e/current ed))
      (def lines (string/split "\n" (text-of ed)))
      # The test messages carry fixed dates; how they read depends on today.
      (def lunch-date (fm/date-text (mail/parse-date "2026-11-12T08:30:00+11:00")))
      (check "spc+f m m lists the inbox, newest first, unread starred"
             (and (= :mail (lst :mode))
                  (= (string "* Ada Lovelace, Lunch on Friday?, " lunch-date ", attachment") (in lines 0))
                  (string/has-prefix? "* News, Newsletter, " (in lines 1))))
      (check "spc+i says how things stand"
             (and (string/find "INBOX, 6 messages, 4 unread, synced a minute ago" (e/mode-line ed lst))))
      (send ed (typed "8"))
      (def msg (e/current ed))
      (check "return opens the message on its words, headers above"
             (and (= :mail-message (msg :mode)) (= "Hi," (line-at-cursor ed))
                  (string/has-prefix? (string "From: Ada Lovelace <ada@example.com>\nTo: Demo User <demouser@example.com>, bob@example.com\nCc: carol@example.com\nDate: " lunch-date "\nSubject: Lunch on Friday?\nAttachments: menu.txt (10 bytes)\n\nHi,\n\nAre you free") (text-of ed))))
      (check "reading it marks it read" (string/has-prefix? "Ada Lovelace, Lunch" (b/line-string lst 0)))
      (send ed (typed "1236"))
      (check "v saves its attachments" (= "menu text\n" (string (slurp (string saved "/menu.txt")))))
      (send ed (typed "1345"))
      (check "n reads the next; a web-page message becomes text"
             (string/has-suffix? "Subject: Newsletter\n\nBig news\n\nOnly HTML here." (text-of ed)))
      (send ed (typed "1234") (typed "136"))
      (check "p goes back; u marks it unread again"
             (and (= "marked unread" (get-in ed [:message :text])) (string/has-prefix? "* Ada" (b/line-string lst 0))))
      (send ed (typed "2345"))
      (check "t flags it" (string/has-prefix? "* ! Ada" (b/line-string lst 0)))
      # Replying.
      (send ed (typed "1"))
      (def draft (e/current ed))
      (check "a replies to everyone, quoting the message"
             (and (= :mail-compose (draft :mode))
                  (string/has-prefix? "To: Ada Lovelace <ada@example.com>\nCc: bob@example.com, carol@example.com\nSubject: Re: Lunch on Friday?\nSource: reply-all " (text-of ed))
                  (string/has-suffix? "\n\n\n\n> Hi,\n> \n> Are you free for lunch on Friday? The usual place.\n> Bring the notes.\n> \n> Ada" (text-of ed))
                  (= "" (line-at-cursor ed))))
      (b/insert-string draft "Yes, see you there.")
      (def attachment (string home "/notes.txt"))
      (spit attachment "the notes\n")
      (send ed (chord "345") ;(comp attachment) (typed "8"))
      (check "spc+345 attaches a file, as a header line"
             (and (string/find (string "\nAttach: " attachment "\n\nYes, see you there.") (text-of ed))
                  (= "Yes, see you there." (line-at-cursor ed))))
      (send ed (chord "2345"))
      (check "spc+t asks before sending" (ed :waiting))
      (send ed (typed "13456"))
      (check "then queues it, with no connection needed"
             (and (= "queued; it goes at the next sync" (get-in ed [:message :text]))
                  (not (index-of draft (ed :buffers))) (empty? (sent-mail))
                  (string/find "waiting to go" (e/mode-line ed lst))))
      (put ed :buffer lst) (e/redraw ed)
      (send ed (typed "234"))
      (synced ed)
      (check "s syncs, and the message goes" (string/find "1 sent" (get-in ed [:message :text])))
      (def out (first (sent-mail)))
      (check "as a reply, to everyone, with the attachment, the quote once"
             (and out (string/find "In-Reply-To: <lunch1@example.com>" out)
                  (string/find "X-Envelope-To: ada@example.com,bob@example.com,carol@example.com" out)
                  (string/find "Subject: Re: Lunch on Friday?" out)
                  (string/find "filename=notes.txt" out)
                  (string/find "Yes, see you there." out)
                  (= 1 (length (string/find-all "> Are you free" out)))))
      (check "the server has the flags you set" (find |(deep= $ @["Lunch on Friday?" @["\\Answered" "\\Flagged"]])
                                                       (map |(array (first $) (sort (last $))) (on-server "INBOX"))))
      # New mail.
      (seed "new")
      (send ed (typed "234"))
      (synced ed)
      (check "new mail comes at the next sync" (and (string/find "1 new" (get-in ed [:message :text]))
                                                    (string/has-prefix? "* Grace, Fresh arrival, " (b/line-string lst 0))))
      # Moving, searching, other mailboxes.
      (send ed (typed "134"))
      (check "m asks where to move it" (ed :waiting))
      (send ed ;(type-braille "⠁") (typed "8"))
      (check "and moves it" (and (= "moved to Archive" (get-in ed [:message :text]))
                                 (not (string/find "Fresh arrival" (text-of ed)))))
      (send ed (typed "234"))
      (synced ed)
      (check "the server follows at the next sync"
             (and (deep= @[@["Fresh arrival" @[]]] (on-server "Archive"))
                  (not (find |(= "Fresh arrival" (first $)) (on-server "INBOX")))))
      (send ed (typed "34") ;(type-braille "⠇⠥⠝⠉⠓") (typed "8"))
      (check "/ finds messages" (and (= "Ada Lovelace, Lunch on Friday?" (string/slice (b/line-string lst 0) 4 34))
                                     (= 1 (b/line-count lst)) (string/find "1 message found" (get-in ed [:message :text]))))
      (send ed (typed "1245"))
      (check "g lists the mailbox again" (> (b/line-count lst) 3))
      (send ed (typed "12"))
      (check "b asks which mailbox, starting on this one" (and (ed :waiting) (= "⠠⠠⠔⠃⠕⠭" (prompt-text ed))))
      (send ed ;(type-braille "⠁") (typed "8"))
      (check "and shows it" (and (= "Archive" (get-in lst [:mailbox :name]))
                                        (string/has-prefix? "* Grace, Fresh arrival" (text-of ed))))
      (send ed (typed "145"))
      (check "d moves a message to the trash" (and (= "moved to the trash" (get-in ed [:message :text]))
                                                    (= "no messages" (text-of ed))))
      # A new message.
      (send ed (typed "14"))
      (def fresh (e/current ed))
      (check "c starts a new message on its To line" (and (= "To: \nCc: \nSubject: \n\n" (text-of ed)) (deep= [0 4] (b/point fresh))))
      (send ed (chord "2345"))
      (check "it won't send to nobody" (string/has-prefix? "nobody to send it to" (get-in ed [:message :text])))
      (b/insert-string fresh "grace@example.com")
      (b/goto fresh [2 9]) (b/insert-string fresh "Thanks")
      (b/goto fresh [4 0]) (b/insert-string fresh "Got it.")
      (send ed (chord "124") (typed "234"))
      (check "spc+f s saves it as a draft" (and (os/stat (fresh :file)) (string/has-suffix? ".draft" (fresh :file))))
      (e/remove-buffer ed fresh)
      (e/visit ed (fresh :file))
      (check "a draft opens ready to carry on" (= :mail-compose ((e/current ed) :mode)))
      (send ed (chord "2345") (typed "13456"))
      (check "sending removes the draft" (not (os/stat (fresh :file))))
      # No connection.
      (def cfg (string home "/mail/neverest.toml"))
      (def good (slurp cfg))
      (spit cfg (string/replace imap-port "11199" good))
      (put ed :buffer lst) (e/redraw ed)
      (send ed (typed "234"))
      (synced ed)
      (check "with no connection it says so, and what's waiting"
             (and (string/has-prefix? "mail: no connection" (get-in ed [:message :text]))
                  (string/find "waiting to go" (get-in ed [:message :text]))
                  (= 1 (length (sent-mail)))))
      (check "and mail can still be read" (do (send ed (typed "12")) (send ed ;(type-braille "⠊") (typed "8") (typed "8"))
                                            (= :mail-message ((e/current ed) :mode))))
      (spit cfg good)
      (send ed (typed "234"))
      (synced ed)
      (check "back on line, it goes" (and (= 2 (length (sent-mail))) (string/find "Got it." (last (sent-mail))))))
    (s/set-global :mail/attachments-folder "~/Downloads")
    (sh/rm home)))

(defn true-line-of [buf]
  (if-let [vis (get-in buf [:document :visible])] (in vis (buf :line)) (buf :line)))

# Markdown mode: lines are kept, headings can be stepped through.
(let [ed (editor-with "# One\n\n- a\n- b\n\n```\n# not a heading\n```\n\n## Two\ntext\n")]
  (def buf (e/current ed))
  (e/set-major-mode ed buf :markdown)
  (check "markdown mode keeps lines" (= :lines (r/wrap-mode buf)))
  (send ed (chord "35"))
  (check "spc+35 goes to the next heading, not into fenced code" (= 9 (buf :line)))
  (send ed (chord "26"))
  (check "spc+26 goes back" (= 0 (buf :line))))

# The reference is written from Dot itself, and reads in the viewer.
(let [made (sh/exec-slurp "janet" "tools/reference.janet")
      ed (editor-with "")]
  (check "the reference covers commands, settings, modes and functions"
         (and (string/find "\n## `open-file`\n\nOpen a file.\n\nKeys: " made)
              (string/find "\n#### `wrap`\n" made)
              (string/find "\n### `fiction`\n" made)
              (string/find "Function: `(bind key binding &opt keymap)`." made)
              (string/find "\n#### `autoload`\n" made)))
  (check "doc/reference.md is up to date (make reference)"
         (= (string/trim made) (string/trim (slurp "doc/reference.md"))))
  (e/call-command ed :dot-reference)
  (settle ed)
  (def buf (e/current ed))
  (send ed (typed "14"))
  (check "it opens in the viewer and folds to its sections"
         (and (= :document (buf :mode)) (<= (b/line-count buf) 8))))

# A prompt longer than the display pans.
(let [ed (editor-with "abc")]
  (send ed (chord "123456") ;(type-braille "⠎⠁⠧") (chord "48") (chord "48") (chord "48"))
  (def whole (prompt-text ed))
  (send ed ;(type-braille "⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭"))
  (def end-view (prompt-text ed))
  (send ed (chord "2"))
  (check "spc+2 pans a long prompt back to its start"
         (and (not= end-view (prompt-text ed))
              (string/has-prefix? (string/slice whole 0 30) (prompt-text ed))))
  (send ed (chord "5"))
  (check "spc+5 pans forward to the end again" (= end-view (prompt-text ed)))
  (send ed (chord "2") (typed "1"))
  (check "typing shows the end" (string/has-suffix? "⠭⠁⣀" (prompt-text ed)))
  (send ed (chord "1356")))

# Braille that runs words together splits between them to fill the line.
(let [cs (seq [c :in "aaaa bbbbccccdddd eeee"] (if (= c 32) 0 1))
      breaks (array/new-filled (length cs) false)]
  (check "a run with no blanks moves whole to the next line"
         (deep= @[[0 5] [5 18] [18 22]] (r/segments cs 14)))
  (put breaks 9 true) (put breaks 13 true)
  (check "unless it may be split between its words, which fills the line"
         (deep= @[[0 13] [13 22]] (r/segments cs 14 breaks))))
(let [ed (editor-with "it is up to go by the way to go and by the river to go on by the sea" :width 20)]
  (def buf (e/current ed))
  (e/set-local buf :output-table "en-us-g2.ctb")
  (def joined (r/layout-block buf [0 0] 20))
  (e/set-local buf :split-sequences false)
  (def whole (r/layout-block buf [0 0] 20))
  (defn fill [dls] (map |(length ($ :cells)) dls))
  (when (os/getenv "DOT_SHOW") (pp (fill joined)) (pp (fill whole))
    (each d joined (print (n/utf8-encode (map cells/cell->cp (d :cells))))))
  (check "a line can start at a word joined to the one before it"
         (some |(and (not= 0 (first ($ :cells))) (> (length ($ :cells)) 0)
                     (not= [0 0] ($ :start))
                     (not (index-of ($ :start) (map |($ :start) whole))))
               joined))
  (check "and the lines are at least as full" (<= (length joined) (length whole))))

# The same in a document being viewed, whose buffer is braille already.
(let [ed (editor-with "" :width 20)
      file (string (os/getenv "TMPDIR" "/tmp") "/dot-sequence.md")]
  (spit file "# Joined\n\nIt is up to go by the way to go and by the river to go on by the sea.\n")
  (e/set-global :document/table "en-us-g2.ctb")
  (def buf (doc/view ed file))
  (def l (find-index |(> (length $) 30) (buf :lines)))
  (def split (r/layout-block buf [l l] 20))
  (e/set-local buf :split-sequences false)
  (def whole (r/layout-block buf [l l] 20))
  (check "a document's paragraph knows where its joined words begin"
         (not (empty? (get-in buf [:document :breaks l] []))))
  (check "and its display lines split there"
         (not (deep= (map |(length ($ :cells)) split) (map |(length ($ :cells)) whole))))
  (e/set-global :document/table nil)
  (os/rm file))

# Cutting lines, marking the buffer, swapping cursor and mark.
(let [ed (editor-with "one\ntwo\nthree\nfour\nfive")]
  (def buf (e/current ed))
  (b/goto buf [2 2])
  (send ed (chord "1458"))
  (check "spc+1458 cuts the line and stays where the next one now is"
         (and (= "one\ntwo\nfour\nfive" (text-of ed)) (deep= [2 0] (b/point buf))))
  (send ed (chord "1458"))
  (check "again adds the next line to the same cut"
         (and (= "one\ntwo\nfive" (text-of ed)) (= 1 (length (ed :copy-ring)))
              (= "three\nfour\n" (n/utf8-encode (first (ed :copy-ring))))))
  (send ed (chord "1457"))
  (check "spc+1457 cuts the line and goes to the one before"
         (and (= "one\ntwo" (text-of ed)) (deep= [1 0] (b/point buf))
              (= "five\n" (n/utf8-encode (first (ed :copy-ring))))))
  (send ed (chord "1457"))
  (check "again adds the line above, in buffer order"
         (and (= "one" (text-of ed)) (deep= [0 0] (b/point buf))
              (= "two\nfive\n" (n/utf8-encode (first (ed :copy-ring))))))
  (send ed (chord "1234"))
  (check "pasting puts whole lines back" (= "two\nfive\none" (text-of ed)))
  (send ed (chord "3678"))
  (check "spc+3678 marks the whole buffer"
         (and (deep= [0 0] (b/point buf)) (deep= [2 3] (buf :mark))))
  (b/goto buf [1 2])
  (send ed (chord "36"))
  (check "spc+36 sets the mark at the cursor, as before" (deep= [1 2] (buf :mark)))
  (b/goto buf [2 2])
  (send ed (chord "3") (chord "36"))
  (check "with a mark already set it still sets it" (deep= [2 1] (buf :mark)))
  (send ed (chord "36"))
  (check "again straight away swaps the cursor and the old mark, the region as it was"
         (and (deep= [1 2] (b/point buf)) (deep= [2 1] (buf :mark))))
  (send ed (chord "36"))
  (check "and back again" (and (deep= [2 1] (b/point buf)) (deep= [1 2] (buf :mark))))
  (send ed (chord "3") (chord "36") (chord "36"))
  (check "after another command it sets the mark, then swaps with the one before"
         (and (deep= [1 2] (b/point buf)) (deep= [2 0] (buf :mark))))
  (put buf :mark nil)
  (send ed (chord "6") (chord "36") (chord "36"))
  (check "with no mark before, twice just sets it" (deep= (b/point buf) (buf :mark))))

# Prompt and menu keys are keymaps; labels use the message table.
(let [ed (editor-with "abc")]
  (e/bind (e/chord "13") :cancel e/prompt-keymap)
  (send ed (chord "123456") ;(type-braille "⠎⠁⠧") (chord "13"))
  (check "a key bound to cancel in prompt-keymap cancels a prompt" (nil? (ed :waiting)))
  (put e/prompt-keymap (e/chord "13") nil)
  (send ed (chord "123456") ;(type-braille "⠎⠁⠧") (chord "13"))
  (check "and without the binding it doesn't" (truthy? (ed :waiting)))
  (send ed (chord "1356"))
  # A display's own key, bound to panning, steps through a menu.
  (e/bind [:key :left-scroll-down] :pan-forward)
  (e/start-command ed (fn [] (e/message ed (string (e/choose ed "pick" ["apple" "banana" "cherry"])))))
  (e/redraw ed)
  (send ed {:kind :key :name :left-scroll-down :space false :dots 0} (typed "8"))
  (check "a key bound to panning moves through a menu" (= "banana" (get-in ed [:message :text])))
  (put e/global-keymap [:key :left-scroll-down] nil)
  (e/bind (e/chord "13") :next e/menu-keymap)
  (e/start-command ed (fn [] (e/message ed (string (e/choose ed "pick" ["apple" "banana" "cherry"])))))
  (e/redraw ed)
  (send ed (chord "13") (chord "13") (chord "15"))
  (check "menu-keymap binds its keys" (= "cherry" (get-in ed [:message :text])))
  (put e/menu-keymap (e/chord "13") nil)
  # Labels in the table for messages, not always UEB grade 2.
  (put ed :message nil)
  (e/start-command ed (fn [] (e/read-string ed "the people")))
  (e/redraw ed)
  (def contracted (prompt-text ed))
  (send ed (chord "1356"))
  (e/set-global :message-table "en-ueb-g1.ctb")
  (e/start-command ed (fn [] (e/read-string ed "the people")))
  (e/redraw ed)
  (check "a prompt's label is in the message table"
         (and (string/has-prefix? "⠮" contracted) (string/has-prefix? "⠞⠓⠑⠀⠏⠑⠕⠏⠇⠑" (prompt-text ed))))
  (send ed (chord "1356"))
  (put e/global :message-table nil))

# Folding a document.
(let [ed (editor-with "")]
  (def buf (doc/view ed sample))
  (def shown (buf :document))
  (def total (length (shown :lines)))
  (defn hs [] (map first (sort (seq [[l m] :pairs (shown :meta) :when (= (m :kind) :heading)] [l m]))))
  (def [title leaves kinds storage orphan dressing] (hs))
  (defn line-text [l] (n/utf8-encode (b/line-at buf l)))
  (when (os/getenv "DOT_SHOW") (pp (hs)) (pp total))
  # On Kinds (level 2, with two level 4 headings under it).
  (b/goto buf [(inc kinds) 0])
  (send ed (typed "124"))
  (check "f folds the section the cursor is in, and puts the cursor on its heading"
         (and (= (true-line-of buf) kinds)
              (= (b/line-count buf) (- total (- dressing kinds 1)))))
  (check "a folded heading is marked" (string/has-suffix? "⠀⠲⠲⠲" (line-text (buf :line))))
  (check "the next line shown is the next heading at that level or above"
         (string/has-prefix? "⠠⠙⠗⠑⠎⠎" (line-text (inc (buf :line)))))
  (check "spc+i gives the line among all of them"
         (string/find (string "line " (inc kinds) " of " total) (e/mode-line ed buf)))
  (check "spc+i counts what's folded away"
         (string/find (string (- dressing kinds 1) " lines folded away") (e/mode-line ed buf)))
  (send ed (typed "124"))
  (check "again: its sub-headings only"
         (and (= (b/line-count buf) (+ 2 (- total (- dressing kinds 1))))
              (string/has-prefix? "⠠⠌⠕⠗⠁⠛⠑" (line-text (inc (buf :line))))
              (string/has-prefix? "⠠⠕⠗⠏⠓⠁⠝" (line-text (+ 2 (buf :line))))))
  (send ed (chord "35"))
  (check "spc+35 moves among the headings on show" (= (true-line-of buf) storage))
  (send ed (typed "136"))
  (check "u goes up to the heading above" (= (true-line-of buf) kinds))
  (send ed (typed "136"))
  (check "and up again" (= (true-line-of buf) leaves))
  (b/goto buf [(inc (buf :line)) 0])
  (send ed (typed "8"))
  (send ed (typed "8"))
  (check "return does the same; a third time shows everything"
         (do (b/goto buf [(buf :line) 0]) true))
  (send ed (typed "124") (typed "124") (typed "124"))
  # Whatever state the above left, unfold everything through the global cycle.
  (send ed (typed "14"))
  (check "c shows top headings only (and what comes before the first)"
         (and (= :top (shown :fold-view))
              (deep= (filter |(>= $ title) (shown :visible))
                     (filter |(= 1 (get-in shown [:meta $ :level])) (hs)))))
  (send ed (typed "14"))
  (check "again: every heading" (deep= (filter |(>= $ title) (shown :visible)) (hs)))
  # The outline still lists everything and reveals where it goes.
  (b/goto buf [0 0])
  (send ed (typed "14"))
  (check "again: everything" (and (nil? (shown :visible)) (= total (b/line-count buf))))
  (send ed (typed "14"))
  (send ed (typed "135"))
  (check "the outline lists every heading whatever is folded"
         (= (length (hs)) (b/line-count (e/current ed))))
  (b/goto (e/current ed) [(index-of storage (hs)) 0])
  (send ed (typed "8"))
  (check "going to a folded heading reveals it and the headings above it"
         (and (= buf (e/current ed)) (= (true-line-of buf) storage)
              (index-of kinds (shown :visible)) (index-of leaves (shown :visible))))
  # Places are kept in the document's own lines.
  (e/call-command ed :places/add-bookmark)
  (send ed (typed "14") (typed "14"))
  (check "unfolding keeps the cursor on its line" (and (nil? (shown :visible)) (= storage (buf :line))))
  (b/goto buf [0 0])
  (send ed (typed "14"))
  (e/call-command ed :places/bookmarks)
  (send ed (typed "8"))
  (check "a bookmark made while folded goes to the right line, revealing it"
         (and (= buf (e/current ed)) (= (true-line-of buf) storage))))

(if (> failures 0)
  (do (eprint failures " failure(s)") (os/exit 1))
  (print "all core tests passed"))
