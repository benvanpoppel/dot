# test/04-translation-and-display.janet - tests: prompts, thumb keys,
# translation, the display and status cells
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

# Tests: prompts from code, thumb keys, translation, region styles and status cells, argument specs and nested prompts, Janet keys, braille files, merging.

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

(print "-- prompts from code, thumb keys")

(let [ed (editor-with "(if (prompts/y-or-n? \"sure?\") :yes :no)" :mode :janet)]
  (send (chord "456") (chord "2356"))
  (check "evaluated code can prompt" (not (nil? (editor/waiting))))
  (send (typed "13456"))
  (check "and gets the answer" (= ":yes" (editor/message-text))))

(let [q "send to someone.with.a.long.address@example.com, another.person@example.org, a.third@example.net?"
      ed (editor-with (string "(if (prompts/y-or-n? \"" q "\") :yes :no)") :mode :janet)
      pan-forward {:kind :key :name :thumb-next :space false :dots 0}
      pan-back {:kind :key :name :thumb-previous :space false :dots 0}]
  (send (chord "456") (chord "2356"))
  (def first-part (prompt-text))
  (check "a long y-or-n question shows from its start"
         (string/has-prefix? (label-braille "send to") first-part))
  (send pan-forward)
  (def second-part (prompt-text))
  (check "the keys that pan show the rest of it"
         (and (not= first-part second-part) (not (string/has-prefix? (label-braille "send") second-part))))
  (repeat 10 (send pan-forward))
  (check "as far as its end, where it asks y or n"
         (string/find (label-braille "or n") (prompt-text)))
  (repeat 10 (send pan-back))
  (check "and back to the start" (= first-part (prompt-text)))
  (send pan-forward (typed "1345"))
  (check "it can be answered wherever it's panned to" (= ":no" (editor/message-text))))

# Writing to a display slow to take each line.
(let [ed (editor-with "abc")
      frames ((editor/display) :frames)]
  (def n (length frames))
  (editor/redraw)
  (editor/redraw)
  (check "a line the display shows already isn't written again" (= n (length frames)))
  (settings/set-global :cursor-blink? false)
  (send {:kind :tick} {:kind :tick} {:kind :tick})
  (check "with cursor-blink? off, the blink writes nothing" (= n (length frames)))
  (check "and the cursor stays shown" (has78? 0))
  (settings/set-global :cursor-blink? true)
  (send {:kind :tick} {:kind :tick})
  (check "with it on, the blink is written" (> (length frames) n))
  # Lines coming faster than display-write-interval: the newest, once it's time.
  (def ch (ev/chan 10))
  (put ed :channel ch)
  (settings/set-global :display-write-interval 0.2)
  (put ed :written-at 0)
  (def m (length frames))
  (send (typed "1"))
  (check "the first change is written at once" (= (inc m) (length frames)))
  (send (typed "12") (typed "14") (typed "145"))
  (check "changes soon after wait" (= (inc m) (length frames)))
  (def due (ev/take ch))
  ((due :fn))
  (editor/redraw)
  (check "then only the newest is written"
         (and (= (+ 2 m) (length frames))
              (= (string (last frames)) (do (put ed :written nil) (put ed :written-at 0) (editor/redraw) (string (last frames))))))
  (settings/set-global :display-write-interval 0)
  (put ed :channel nil))

(let [ed (editor-with "one\n\ntwo")]
  (send {:kind :key :name :thumb-right :space false :dots 0})
  (check "inner thumb keys move by line" (= 1 ((buffer/current) :line)))
  (check "scroll keys pan and move by line, unless bound to something else"
         (deep= [:view/pan-backward :view/pan-forward :cursor/previous-line :cursor/next-line]
                (tuple ;(map |(get keymap/global [:key $])
                             [:left-scroll-up :left-scroll-down :right-scroll-up :right-scroll-down]))))
  # From BRLTTY's names for the Focus 80's keys, all the way to commands.
  (let [names ["PanLeft" "PanRight" "LeftBumperUp" "LeftBumperDown" "RightBumperUp" "RightBumperDown"
               "LeftRockerUp" "LeftRockerDown" "RightRockerUp" "RightRockerDown"]
        [km _] (key/keymap-for "FreedomScientific" "focus80"
                                [;(seq [i :range [0 (length names)]] [0 (+ 40 i) (in names i)])
                                 [0 0 "Dot1"] [0 15 "Space"] [1 255 "RoutingKey"] [2 255 "NavrowKey"]])]
    (check "the Focus's pan buttons, bumpers and rockers pan and move by line"
           (deep= @[:view/pan-backward :view/pan-forward :view/pan-backward :view/pan-forward :view/pan-backward :view/pan-forward
                    :cursor/previous-line :cursor/next-line :cursor/previous-line :cursor/next-line]
                  (seq [i :range [0 (length names)]] (get keymap/global (tuple ;(get-in km [:groups 0 (+ 40 i)])))))))
  (keymap/bind [:key :thumb-left (d "14")] :cursor/end-of-buffer)
  (send {:kind :key :name :thumb-left :space false :dots (d "14")})
  (check "a thumb key with dots is a key of its own" (deep= [2 3] (buffer/point (buffer/current))))
  (put keymap/global [:key :thumb-left (d "14")] nil))

(print "-- translation")

(let [ed (editor-with "the knowledge")]
  (send (chord "12") (typed "2345") (typed "12"))
  (check "spc+b t b makes a braille copy" (and (= :braille (buffer/source-format (buffer/current)))
                                               (= "⠮⠀⠅" (text-of))))
  (send (chord "12") (typed "2345") (typed "12"))
  (check "and back again" (= "the knowledge" (text-of))))

(let [home (string (os/getenv "TMPDIR" "/tmp") "/dot-home")
      ed (editor-with "knowledge")]
  (os/setenv "DOT_HOME" home)
  (send (chord "12") (typed "2345") (typed "1") (typed "13456")
        ;(type-braille "⠺⠕⠗⠙⠀⠅⠝⠕⠺⠇⠑⠙⠛⠑⠀⠂⠤⠆⠤⠒") (typed "8"))
  (put ed :message nil)
  (editor/redraw)
  (check "spc+b t a adds a rule that overrides UEB at once"
         (string/has-prefix? "⠁⠂⠄" (line-shown)))
  (send (chord "12") (typed "2345") (typed "1") (typed "13456")
        ;(type-braille "⠝⠕⠝⠎⠑⠝⠎⠑") (typed "8"))
  (check "a bad rule is refused with liblouis's reason"
         (string/find "not defined" (editor/message-text)))
  (put ed :message nil)
  (editor/redraw)
  (check "and the good one still works" (string/has-prefix? "⠁⠂⠄" (line-shown)))
  (send (chord "12") (typed "2345") (typed "1235"))
  (check "spc+b t r saves it" (deep= @["word knowledge 1-2-3"] (tables/saved-rules :text :out)))
  (os/setenv "DOT_HOME" test-home)
  (tables/reload)
  (each f (os/dir (string home "/tables")) (os/rm (string home "/tables/" f)))
  (os/rmdir (string home "/tables")) (os/rmdir home))

(let [path (string (os/getenv "TMPDIR" "/tmp") "/dot-reload.ctb")
      ed (editor-with "ab")]
  (spit path "space \\s 0\nlowercase a 1\nlowercase b 12\n")
  (settings/set-local (buffer/current) :output-table path)
  (put ed :message nil) (editor/redraw)
  (check "a table of one's own shows" (string/has-prefix? "⠁⠃" (line-shown)))
  (spit path "space \\s 0\nlowercase a 1\nlowercase b 123\n")
  (call-command :translation/reload-tables)
  (check "translation/reload-tables says so" (= "tables reloaded" (editor/message-text)))
  (put ed :message nil) (editor/redraw)
  (check "and the changed table shows at once" (string/has-prefix? "⠁⠇" (line-shown)))
  (spit path "lowercase a 1\nnonsense b 12\n")
  (check "a table that no longer loads is reported, with liblouis's reason"
         (let [err (try (do (call-command :translation/reload-tables) "") ([err] (string err)))]
           (and (string/has-prefix? (string "bad table " path) err)
                (string/find "nonsense" err))))
  (os/rm path)
  (tables/reload))

(print "-- region styles and status cells")


(let [ed (editor-with "abcdef")]
  (send (chord "6") (chord "36") (chord "6") (chord "6") (chord "6"))
  (check "spc+36 sets the mark at the cursor" (deep= [0 1] ((buffer/current) :mark)))
  (check "block style: the whole region has dots 7-8" (and (has78? 1) (has78? 2) (has78? 3)))
  (send (chord "12") (typed "134"))
  (put ed :message nil) (editor/redraw)
  (check "spc+b m: mark style marks only the mark's cell"
         (and (has78? 1) (not (has78? 2)) (not (has78? 3))))
  (settings/set-local (buffer/current) :mark-blink 2)
  (put ed :ticks 2) (editor/redraw)
  (check "the mark can blink at its own rate (off)" (not (has78? 1)))
  (put ed :ticks 4) (editor/redraw)
  (check "(and on)" (has78? 1)))

(let [ed (editor-with "abc")]
  (send (chord "12") (typed "234"))
  (put ed :message nil) (editor/redraw)
  (def f (frame-dots))
  (check "spc+b s turns status cells on, at the right: m, r, time"
         (and (= 0 (in f 30)) (= 0 (in f 31)) (= 0 (in f 33)) (= (d "3456") (in f 35))))
  (send ;(type-braille "⠭⠀"))
  (def f2 (frame-dots))
  (check "the modified cell shows m" (= (d "134") (in f2 31)))
  (settings/set-local (buffer/current) :status-cells [:modified])
  (settings/set-local (buffer/current) :status-side :left)
  (editor/redraw)
  (def f3 (frame-dots))
  (check "status cells can go on the left"
         (and (= (d "134") (in f3 0)) (= 0 (in f3 1)) (= (d "1346") (band 0x3F (in f3 2)))))
  (send (route 2))
  (check "routing keys allow for left status cells" (= 0 ((buffer/current) :col)))
  (send (route 0))
  (check "and do nothing over them" (= 0 ((buffer/current) :col)))
  (put settings/global :status-cells nil))

(print "-- routing past the text")

(let [ed (editor-with "hello the")
      buf (buffer/current)]
  (editor/redraw)
  (send (route 7))
  (check "the cell just past the text goes to the end, past a contraction"
         (= [0 9] (buffer/point buf)))
  (buffer/goto buf [0 0])
  (editor/redraw)
  (send (route 30))
  (check "and so does one further on" (= [0 9] (buffer/point buf)))
  (buffer/goto buf [0 0])
  (editor/redraw)
  (send (route 30 true))
  (check "spc+routing sets the mark there" (deep= [0 9] (buf :mark))))

(let [ed (editor-with "hello ")
      buf (buffer/current)]
  (editor/redraw)
  (send (route 20))
  (check "it goes past a trailing space" (= [0 6] (buffer/point buf))))

(let [ed (editor-with "one\ntwo")
      buf (buffer/current)]
  (editor/redraw)
  (send (route 30))
  (check "in a paragraph, to the end of its last line" (= [1 3] (buffer/point buf))))

(let [ed (editor-with "aaaa bbbb cccc" :width 8)
      buf (buffer/current)]
  (editor/redraw)
  (send (route 7))
  (check "on a display line that wraps, to its last cell, staying on it"
         (= [0 4] (buffer/point buf))))

(let [ed (editor-with "ab")
      buf (buffer/current)]
  (buffer/goto buf [0 2])
  (editor/redraw)
  (send (typed "14"))
  (send (route 30))
  (check "with input pending, it's committed and the cursor stays after it"
         (and (= "abcan" (text-of)) (= [0 5] (buffer/point buf)))))

(print "-- argument specs and nested prompts")

(let [ed (editor-with "one\ntwo\nthree")]
  (call-command :cursor/to-line 3)
  (check "call-command passes arguments without prompting"
         (and (= 2 ((buffer/current) :line)) (nil? (editor/waiting))))
  (put command/arg-readers :colour (fn [p] (prompts/read-string p nil (fn [_] ["red" "green"]))))
  (defcommand pick "Pick a colour." [(c :colour "colour")] (message c))
  (send (chord "1346") ;(type-braille "⠏⠊⠉⠅") (typed "8")
        (typed "1245") (chord "45") (typed "8"))
  (check "new argument kinds can be added" (= "green" (editor/message-text)))
  (send (chord "125") (typed "14") ;(type-braille "⠏⠊⠉⠅") (typed "8"))
  (check "help shows argument names, in the help buffer, staying up"
         (and (string/has-prefix? "test/pick (c): Pick" (text-of)) (= :help ((buffer/current) :mode))))
  (send (typed "12345"))
  (check "q in help closes it" (nil? (find |(= ($ :name) "help") (editor/buffers))))
  (send (chord "125") (typed "14") ;(type-braille "⠏⠊⠉⠅") (typed "8"))
  (send (typed "7"))
  (check "dot 7 in help puts it to the back, still there"
         (and (not= "help" ((buffer/current) :name)) (find |(= ($ :name) "help") (editor/buffers))))
  (send (chord "125") (typed "14") ;(type-braille "⠏⠊⠉⠅") (typed "8"))
  (send {:kind :key :name :escape :space false :dots 0})
  (check "a keyboard's Escape does too" (not= "help" ((buffer/current) :name)))
  (send (chord "125") (typed "14") ;(type-braille "⠏⠊⠉⠅") (typed "8"))
  (send {:kind :char :text "q"})
  (check "and its q closes it" (nil? (find |(= ($ :name) "help") (editor/buffers)))))

(let [ed (editor-with "abc")]
  (send (chord "124") (typed "135") (chord "24") (chord "24"))
  (check "a command runs on top of a prompt"
         (string/has-prefix? "untitled, line 1" (editor/message-text)))
  (check "and the prompt carries on" (not (nil? (editor/waiting))))
  (send (chord "1346") ;(type-braille "⠃⠥⠋⠋⠑⠗⠤⠊⠝⠋⠕") (typed "8"))
  (check "even one that prompts itself (recursive prompt)"
         (and (string/has-prefix? "untitled" (editor/message-text)) (not (nil? (editor/waiting)))))
  (send (chord "123456"))
  (check "spc+123456 leaves the outer prompt" (nil? (editor/waiting))))

(print "-- Janet keys, braille files, merging")

(let [ed (editor-with "(+ 1 2)" :mode :janet)]
  (send (chord "456") (chord "15"))
  (check "spc+e in a Janet buffer evaluates and inserts" (= "(+ 1 2)\n3\n" (text-of)))
  (send (typed "8"))
  (check "dot 8 is a plain new line" (= "(+ 1 2)\n3\n\n" (text-of))))

(let [path (string (os/getenv "TMPDIR" "/tmp") "/dot-braille.txt")]
  (spit path "⠓⠑⠇⠇⠕\n⣿⠁")
  (def buf (buffer/load-file path))
  (check "Unicode braille files open as braille buffers" (= :braille (buffer/source-format buf)))
  (buffer/insert-string buf "⠁")
  (buffer/save-file buf)
  (check "and save as Unicode braille" (= "⠁⠓⠑⠇⠇⠕\n⣿⠁" (string (slurp path))))
  (os/rm path))

(let [home (string (os/getenv "TMPDIR" "/tmp") "/dot-merge")
      ed (editor-with "knowledge")]
  (os/setenv "DOT_HOME" home)
  (tables/add-rule :text :out "word knowledge 1-2-3")
  (send (chord "12") (typed "2345") (typed "245") (typed "13456") ;(type-braille "⠽⠑⠎") (typed "8"))
  (def merged (tables/merged-file :text :out))
  (check "spc+b t j merges into a standalone table"
         (and (os/stat merged)
              (not (string/find "\ninclude" (slurp merged)))))
  (put ed :message nil) (editor/redraw)
  (check "which keeps the rule" (string/has-prefix? "⠁⠂⠄" (line-shown)))
  (os/setenv "DOT_HOME" test-home)
  (tables/reload)
  (each f (os/dir (string home "/tables")) (os/rm (string home "/tables/" f)))
  (os/rmdir (string home "/tables")) (os/rmdir home))

# A computer keyboard's events, as Linux sends them (struct input_event):
# a timeval, then type, code and value.
(import ../dot/keyboard)
(let [[r w] (os/pipe)
      size (if (index-of (os/arch) [:x64 :aarch64 :riscv64 :ppc64 :sparc]) 24 16)
      event (fn [type code value]
              (def b (buffer/new-filled size 0))
              (def off (- size 8))
              (put b off (band type 255)) (put b (+ off 2) (band code 255))
              (put b (+ off 4) (band value 255))
              b)]
  (:write w (event 1 33 1))                       # f pressed
  (:write w (event 0 0 0))                        # a sync, not a key
  (:write w (event 1 57 1))                       # space pressed
  (:write w (event 1 33 0))                       # f let go
  (:write w (event 1 33 2))                       # f repeating
  (:close w)
  (def es (seq [_ :range [0 5] :let [e (keyboard/read-key r)] :while e] e))
  (check "a keyboard's events are read as named keys, presses and releases, sync events skipped"
         (deep= @[[:f true false] [:space true false] [:f false false] [:f true true]]
                (map |[($ :key) ($ :press) ($ :repeat)] es))))

# Keys that came together, and events lost
(let [[r w] (os/pipe)
      size (if (index-of (os/arch) [:x64 :aarch64 :riscv64 :ppc64 :sparc]) 24 16)
      event (fn [type code value]
              (def b (buffer/new-filled size 0))
              (def off (- size 8))
              (put b off type) (put b (+ off 2) code) (put b (+ off 4) value)
              b)
      held @{}
      asm (key/keyboard-assembler (fn [] :perkins))
      dots (fn [] (def out @[])
             (while (def ks (keyboard/read-keys r held (fn [_] [36])))
               (each k ks (when-let [e (asm k)] (array/push out (e :dots)))))
             out)]
  (each e [[1 33 1] [0 0 0]                       # f
           [1 36 1] [1 33 0] [0 0 0]              # j goes down as f comes up
           [1 36 0] [0 0 0]
           [1 32 1] [0 0 0]                       # d, whose letting go is lost
           [0 3 0] [1 31 1] [0 0 0]               # and j is really down
           [1 36 0] [0 0 0]]
    (:write w (event ;e)))
  (:close w)
  (check "keyboard: a chord begun as the last is let go is its own, and a lost release is made up"
         (deep= @[(d "1") (d "4") (d "2") (d "4")] (dots)))
  (check "keyboard: nothing is left held" (empty? held)))

# An error flashes every dot, then says what it was.
(let [ed (editor-with "said> ")
      buf (buffer/current)
      frames ((editor/display) :frames)
      full (buffer/new-filled 40 0xFF)]
  (settings/set-global :error-flash 0.1)
  (put buf :input-start [0 6])
  (buffer/goto buf [0 6])
  (send (typed "7"))
  (check "an error flashes every dot of every cell" (deep= full (last frames)))
  (ev/sleep 0.15)
  (editor/redraw)
  (check "then the message shows" (and (not (deep= full (last frames)))
                                       (= "start of input" (editor/message-text))))
  (send (chord "12345678"))
  (check "a key that does nothing flashes too"
         (and (deep= full (last frames)) (string/find "is not bound" (editor/message-text))))
  (ev/sleep 0.15)
  (settings/set-global :error-flash 0)
  (send (typed "7"))
  (check "with error-flash 0, no flash" (not (deep= full (last frames))))
  (put settings/global :error-flash nil))

(finish)

# A computer keyboard in Perkins mode (key/keyboard-assembler)
(let [asm (key/keyboard-assembler (fn [] :perkins))
      feed (fn [& evs] (seq [[k press rep] :in evs :let [r (asm {:key k :press press :repeat rep})] :when r] r))]
  (check "keyboard: keys held together are one chord, made when the last is let go"
         (deep= @[{:kind :dots :dots (d "12")}]
                (feed [:f true] [:d true] [:f false] [:d false])))
  (check "keyboard: with space, a space chord"
         (deep= @[{:kind :chord :dots (d "4")}]
                (feed [:space true] [:j true] [:j false] [:space false])))
  (check "keyboard: all eight dots at once (a and ; are 7 and 8)"
         (deep= @[{:kind :dots :dots (d "12345678")}]
                (feed [:f true] [:d true] [:s true] [:j true] [:k true] [:l true] [:a true] [:semicolon true]
                      [:f false] [:d false] [:s false] [:j false] [:k false] [:l false] [:a false] [:semicolon false])))
  (check "keyboard: space alone is a plain space"
         (deep= @[{:kind :dots :dots 0}] (feed [:space true] [:space false])))
  (check "keyboard: its own keys are named keys; holding one down doesn't repeat it"
         (deep= @[{:kind :key :name :up :space false :dots 0} {:kind :key :name :page-down :space false :dots 0}]
                (feed [:up true] [:up true true] [:up false] [:pagedown true] [:pagedown false])))
  (check "keyboard: other keys are left alone in Perkins mode"
         (empty? (feed [:x true] [:x false] [:leftalt true] [:leftalt false])))
  (check "keyboard: Caps Lock is a key of its own in Perkins mode too"
         (deep= @[{:kind :key :name :capslock :space false :dots 0}] (feed [:capslock true] [:capslock false]))))

# Typing mode
(let [asm (key/keyboard-assembler (fn [] :typing))
      feed (fn [& evs] (seq [[k press rep] :in evs :let [r (asm {:key k :press press :repeat rep})] :when r] r))]
  (check "typing: keys type their characters as they go down, Shift for capitals and symbols"
         (deep= @[{:kind :char :text "h"} {:kind :char :text "I"} {:kind :char :text "!"} {:kind :char :text " "}]
                (feed [:h true] [:h false] [:leftshift true] [:i true] [:i false] [:1 true] [:1 false]
                      [:leftshift false] [:space true] [:space false])))
  (check "typing: a held key repeats"
         (= 3 (length (feed [:a true] [:a true true] [:a true true] [:a false]))))
  (check "typing: with Alt, Ctrl or the Windows key, a key with modifiers"
         (deep= @[[:alt :f] [:ctrl :alt :x] [:meta :e]]
                (map key/of-event (feed [:leftalt true] [:f true] [:f false] [:leftctrl true] [:x true] [:x false]
                                     [:leftctrl false] [:leftalt false] [:leftmeta true] [:e true] [:e false] [:leftmeta false]))))
  (check "typing: the Windows key alone, and the application key, are the menu key"
         (deep= @[[:key :menu] [:key :menu]]
                (map key/of-event (feed [:leftmeta true] [:leftmeta false] [:compose true] [:compose false]))))
  (check "typing: the arrows and the rest are named keys, as in Perkins mode"
         (deep= @[[:key :up] [:key :capslock]] (map key/of-event (feed [:up true] [:up false] [:capslock true])))))

(let [ed (editor-with "")
      buf (buffer/current)
      ch (fn [t] {:kind :char :text t})]
  (send (ch "h") (ch "i") (ch " ") (ch "x"))
  (check "typing: characters go into a print buffer as they are" (= "hi x" (text-of)))
  (send {:kind :key :name :f :mods [:alt]} (ch "s"))
  (check "typing: Alt+f then s is spc+f s, save (here, asking for a file name)"
         (truthy? (or (editor/modal) (editor/waiting))))
  (send (chord "123456"))
  (send {:kind :key :name :a :mods [:alt]})
  (check "typing: Alt+a marks the whole buffer" (truthy? ((buffer/current) :mark)))
  (send {:kind :key :name :menu :space false :dots 0})
  (send (ch "c") (ch "u") (ch "t"))
  (check "typing: the menu key asks for a command by name, and characters type at the prompt"
         (and (or (editor/modal) (editor/waiting))
              (do (editor/redraw) (string/find (label-braille "cut") (braille-of (last ((editor/display) :frames)))))))
  (send (chord "123456"))
  (send {:kind :key :name :menu :space false :dots 0} (ch "e") (ch "x") (ch "e")
        {:kind :key :name :tab :space false :dots 0})
  (editor/redraw)
  (check "typing: Tab completes at a prompt (exe: execute)"
         (string/find "⠑⠭⠑⠉⠥⠞⠑⣀" (braille-of (last ((editor/display) :frames)))))
  (send (chord "123456")))

(let [ed (editor-with "")
      ch (fn [t] {:kind :char :text t})]
  (key/set-keyboard-mode :typing)
  (call-command :braille-mode)
  (send (ch "a"))
  (check "typing into a braille buffer asks first" (truthy? (or (editor/modal) (editor/waiting))))
  (send (typed "1345"))
  (check "no: the keyboard goes to Perkins mode, nothing typed"
         (and (= :perkins (key/keyboard-mode)) (= "" (text-of))))
  (key/set-keyboard-mode :typing)
  (send (ch "a"))
  (send (typed "13456"))
  (check "yes: text mode, and an empty braille buffer becomes print, typed into"
         (and (= :text ((buffer/current) :mode)) (= "a" (text-of)))))

# An input area (a conversation, a game): typed print is kept as print,
# without asking, and shown through the input table; braille typed there
# stays as typed
(let [ed (editor-with "")
      type-in (fn [t] (send ;(map |{:kind :char :text (string/from-bytes $)} t)))
      shown (fn [] (def buf (buffer/current))
              (native/cells->braille (mapcat |($ :cells) (render/layout-block buf [(buf :line) (buf :line)] 40))))]
  (key/set-keyboard-mode :typing)
  (call-command :braille-mode)
  (def buf (buffer/current))
  (put buf :input-start [0 0])
  # Not the output table
  (settings/set-local buf :input-table "en-ueb-g1.ctb")
  (defn as [text] ((native/louis-translate "en-ueb-g1.ctb" text) :braille))
  (type-in "the cat")
  (check "input area: typed print stays print, nothing asked"
         (and (= "the cat" (text-of)) (nil? (editor/waiting)) (= :braille (buf :mode))))
  (check "input area: it's shown through the input table, the words together" (= (as "the cat") (shown)))
  (type-in " ")
  (send (typed "145") (typed "15"))
  (check "input area: braille typed after it stays braille, shown as it is"
         (and (= "the cat ⠙⠑" (text-of)) (= (string (as "the cat ") "⠙⠑") (shown))))
  (check "input area: and both are read as print" (= "the cat de" (native/utf8-encode (editing/read-braille buf (first (buf :lines))))))
  (send {:kind :key :name :backspace :space false :dots 0} {:kind :key :name :backspace :space false :dots 0}
        {:kind :key :name :backspace :space false :dots 0} {:kind :key :name :backspace :space false :dots 0})
  (check "input area: Backspace deletes a letter of print" (= "the ca" (text-of)))
  # A prompt before the input, and lines above it, are not input
  (put buf :lines @[(native/utf8-decode "⠁ the") (native/utf8-decode "⠒⠀the")])
  (put buf :input-start [1 2])
  (buffer/goto buf [1 5])
  (check "input area: a prompt before it is shown as it was" (= (string "⠒⠀" (as "the")) (shown)))
  (buffer/goto buf [0 0])
  (check "input area: so are the lines above" (= "⠁⠀⠞⠓⠑" (shown))))

(let [ed (editor-with "")]
  (key/set-keyboard-mode :typing)
  (send {:kind :key :name :capslock :space false :dots 0})
  (check "Caps Lock: typing mode to Perkins, saying so"
         (and (= :perkins (key/keyboard-mode)) (= "Perkins" (editor/message-text))))
  (send {:kind :key :name :capslock :space false :dots 0})
  (check "and back" (and (= :typing (key/keyboard-mode)) (= "typing" (editor/message-text)))))

(let [ed (editor-with "one\ntwo")
      buf (buffer/current)
      key (fn [name] {:kind :key :name name :space false :dots 0})]
  # lines that matter, so End is the end of the line of text
  (settings/set-local buf :wrap :lines)
  (at [0 0])
  (send (key :down) (key :end))
  (check "keyboard: the arrows and End move" (deep= [1 3] (buffer/point buf)))
  (send (key :home) (key :right) (key :up))
  (check "keyboard: Home, then right, then up (to the line's start, as Dot moves by line)"
         (deep= [0 0] (buffer/point buf)))
  (send (key :end) (key :backspace) (key :enter))
  (check "keyboard: Backspace deletes, Enter starts a new line" (= "on\n\ntwo" (text-of)))
  (def r (run-in-command |(call-command :goto-line)))
  (send (key :escape))
  (check "keyboard: Escape cancels a prompt" (nil? (editor/modal))))

# Which console Dot is on, and which is showing: the keyboard is Dot's
# only while its own console shows
(let [mine (keyboard/own-console) now (keyboard/active-console)]
  (check "keyboard: Dot's console is a text console's name, or nil off one"
         (or (nil? mine) (peg/match ~(* "tty" (some (range "09")) -1) mine)))
  (check "keyboard: the console showing is a name, or nil where Linux won't say"
         (or (nil? now) (string/has-prefix? "tty" now))))
