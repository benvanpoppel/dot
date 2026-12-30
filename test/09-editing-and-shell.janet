# test/09-editing-and-shell.janet - tests: lines, brackets, indentation,
# shell commands, braille mode, rebinding keys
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

# Tests: joining lines, brackets, indentation, shell commands, braille mode, rebinding keys, consoles.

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
(import ../dot/repl)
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

(print "-- joining lines, brackets, indentation")


(let [ed (editor-with "one  \n   two\nthree")]
  (send (at [1 4]) (chord "357"))
  (check "spc+357 joins this line to the one before, with one space"
         (and (= "one two\nthree" (text-of)) (deep= [0 3] (buffer/point (buffer/current)))))
  (send (chord "136") (chord "357"))
  (check "with spc+u it joins the next line to this one" (= "one two three" (text-of)))
  (send (chord "357"))
  (check "on the first line it says so" (= "this is the first line" (editor/message-text)))
  (send (chord "1356") (chord "1356"))
  (check "and it undoes" (= "one  \n   two\nthree" (text-of))))

(let [ed (editor-with "(foo\n  )\n[a\n  b]\n\n  x" :mode :janet)]
  (send (at [1 0]) (chord "357"))
  (check "no space before a closing bracket" (= "(foo)\n[a\n  b]\n\n  x" (text-of)))
  (send (at [2 0]) (chord "357"))
  (check "one between words" (= "(foo)\n[a b]\n\n  x" (text-of)))
  (send (at [3 0]) (chord "357"))
  (check "none at the start of a line" (= "(foo)\n[a b]\nx" (text-of))))

(let [ed (editor-with "⠁⠃⠉\n⠀⠀⠙⠑" :kind :braille)]
  (send (at [1 0]) (chord "357"))
  (check "braille lines join with a blank cell" (= "⠁⠃⠉⠀⠙⠑" (text-of)))
  (send (chord "12356"))
  (check "brackets are for print buffers" (= "editing/insert-parentheses is for print buffers" (editor/message-text))))

(let [ed (editor-with "(print  x)" :mode :janet)]
  (send (at [0 7]) (chord "12356"))
  (check "spc+12356 puts brackets round the cursor"
         (and (= "(print () x)" (text-of)) (deep= [0 8] (buffer/point (buffer/current)))))
  (send ;(type-braille "⠁") (chord "456") (chord "3") (chord "12356"))
  (check "with a space before, after a word" (= "(print (a) x ())" (text-of)))
  (send (at [0 7]) (chord "136") (typed "12") (chord "12356"))
  (check "with a number, round that many expressions"
         (and (= "(print ((a) x) ())" (text-of)) (deep= [0 8] (buffer/point (buffer/current)))))
  (send (at [0 16]) (chord "136") (typed "12") (chord "12356"))
  (check "more than there are says so" (= "not that many expressions after the cursor" (editor/message-text))))

(let [ed (editor-with "see the cat sat")]
  (send (at [0 4]) (chord "136") (typed "12") (chord "12356"))
  (check "in text, round words" (= "see (the cat) sat" (text-of))))

(let [ed (editor-with "(defn f [x]\n  (print x\n    )\n  )" :mode :janet)]
  (send (at [1 9]) (chord "23456"))
  (check "spc+23456 moves past the closing bracket, bringing it up, and starts an indented line"
         (and (= "(defn f [x]\n  (print x)\n  \n  )" (text-of)) (deep= [2 2] (buffer/point (buffer/current)))))
  (send ;(type-braille "⠭") (chord "23456"))
  (check "again closes the next one" (and (= "(defn f [x]\n  (print x)\n  x)\n" (text-of))
                                         (deep= [3 0] (buffer/point (buffer/current)))))
  (send (chord "23456"))
  (check "with none left it says so" (= "no closing bracket after the cursor" (editor/message-text))))

(let [ed (editor-with "(foo # note\n  )" :mode :janet)]
  (send (at [0 4]) (chord "23456"))
  (check "a bracket isn't pulled up into a comment" (= "(foo # note\n  )\n" (text-of))))

(let [ed (editor-with "a list (of\n    things\n  ) here")]
  (send (at [1 6]) (chord "23456"))
  (check "in text, the new line starts under the one above"
         (and (= "a list (of\n    things)\n    here" (text-of)) (deep= [2 4] (buffer/point (buffer/current))))))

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
      buf (buffer/current)
      wrong @[]]
  (for l 0 (buffer/line-count buf)
    (def want (janet/indent-for buf l))
    (def line (buffer/line-string buf l))
    (def have (- (length line) (length (string/triml line))))
    (when (and want (not= want have)) (array/push wrong [l want have])))
  (check "Janet indentation matches janet-format" (empty? wrong))
  (check "lines inside a string are left alone"
         (nil? (janet/indent-for buf (find-index |(= "  lines\")" $) (map |(buffer/line-string buf $) (range (buffer/line-count buf)))))))
  (buffer/goto buf [5 4])
  (buffer/delete-range buf [5 0] [5 4])
  (call-command :editing/indent-line)
  (check "editing/indent-line puts a line where it belongs"
         (and (= "    bar" (buffer/line-string buf 5)) (deep= [5 4] (buffer/point buf)))))

(print "-- programs stopped when Dot quits")

(let [ignores (program/spawn ["sleep" "30"])
      reads (program/spawn ["cat"] :in :pipe)
      tracked (program/track (os/spawn ["sleep" "30"] :p {:in :pipe}))
      shell (program/spawn ["sh" "-c" "sleep 31; true"])]
  (os/sleep 0.2)
  (def under (scan-number (string/trim (sh/exec-slurp "pgrep" "-P" (string (shell :pid)) "sleep"))))
  # Running, not just ended and waiting to be reaped (a zombie).
  (defn alive? [p]
    (def [ok stat] (protect (slurp (string "/proc/" (p :pid) "/stat"))))
    (and ok (not= "Z" (get (string/split " " (string/triml (last (string/split ")" stat)))) 0))))
  (def t0 (os/clock :monotonic))
  (program/stop-all 0.5)
  (def took (- (os/clock :monotonic) t0))
  (check "a program that ignores its input closing is killed"
         (and (not (alive? ignores)) (not (alive? tracked))))
  (check "one that reads it ends when it closes" (not (alive? reads)))
  (check "a shell is stopped with the program running under it"
         (and (not (alive? shell)) (not (alive? {:pid under}))))
  (check "within the grace and half a second more" (< took 1.5))
  (each p [ignores reads tracked shell] (protect (os/proc-wait p))))

(let [p (program/spawn ["true"])]
  (os/proc-wait p)
  (def t0 (os/clock :monotonic))
  (program/stop-all)
  (check "with nothing left running, quitting doesn't wait"
         (< (- (os/clock :monotonic) t0) 0.2)))

(print "-- shell commands")


(let [dir (string (os/getenv "TMPDIR" "/tmp") "/dot-shell")]
  (sh/rm dir)
  (sh/create-dirs dir)
  (spit (string dir "/f.txt") "x")
  (def ed (editor-with "text"))
  (def buf (buffer/current))
  (put buf :directory dir)
  (send (chord "146"))
  (check "spc+sh asks for a command" (string/has-prefix? "⠩⠑⠇⠇⠒" (prompt-text)))
  (send ;(comp "echo hi") (typed "8"))
  (check "one line of output is a message" (= "hi" (editor/message-text)))
  (send (chord "146") ;(comp "ls") (typed "8"))
  (check "it runs in the buffer's folder" (= "f.txt" (editor/message-text)))
  (send (chord "146") ;(comp "printf 'a\\nb\\n'") (typed "8"))
  (check "more goes to *Shell Output*, which is shown"
         (and (= "*Shell Output*" ((buffer/current) :name)) (= "a\nb" (text-of)) ((buffer/current) :read-only)))
  (send (typed "12345"))
  (check "q leaves it" (= buf (buffer/current)))
  (send (chord "146") ;(comp "exit 3") (typed "8"))
  (check "a failure gives the exit code" (= "exit 3 failed, exit code 3" (editor/message-text)))
  (send (chord "146") ;(comp "ls nothere") (typed "8"))
  (check "errors are output too" (string/find "nothere" (editor/message-text)))
  (send (chord "146") ;(comp "true") (typed "8"))
  (check "no output says it's done" (= "done: true" (editor/message-text)))
  (send (chord "456") (chord "136") (chord "146") ;(comp "echo ' more'") (typed "8"))
  (check "with spc+u the output is inserted" (= "text more" (text-of)))
  (send (chord "1356"))
  (check "spc+z undoes" (= "text" (text-of)))
  (send (chord "2346"))
  (check "spc+the redoes" (= "text more" (text-of)))
  # In the background.
  (send (chord "123467"))
  (check "spc+123467 says when nothing has run" (= "no background commands have run" (editor/message-text)))
  (send (chord "12346") ;(comp "echo one; sleep 0.05; echo two") (typed "8"))
  (check "spc+and starts a command and stays where you are"
         (and (= buf (buffer/current)) (string/has-prefix? "started echo one" (editor/message-text))))
  (settle)
  (check "a message says when it's done" (string/has-prefix? "done: echo one" (editor/message-text)))
  (send (chord "12346") ;(comp "echo three; exit 2") (typed "8"))
  (settle)
  (check "or that it failed, with the exit code" (= "echo three; exit 2 failed, exit code 2" (editor/message-text)))
  (send (chord "123467"))
  (check "spc+123467 shows the output, each command after its own line"
         (and (= "*Async Shell Output*" ((buffer/current) :name))
              (= "$ echo one; sleep 0.05; echo two\none\ntwo\n$ echo three; exit 2\nthree\n" (text-of))))
  (send (typed "12345"))
  (send (chord "12346") ;(comp "sleep 30") (typed "8") (chord "123467") (typed "13"))
  (settle)
  (check "k there stops what's running" (= "stopped: sleep 30" (editor/message-text)))
  # Stopping a command you're waiting for, as the event loop would see it.
  (put ed :channel (ev/chan 8))
  (ev/spawn (ev/sleep 0.2) (ev/give (ed :channel) {:kind :chord :dots (d "123456")}))
  (def started (os/clock))
  (def stopped (protect (shell/run-and-wait "sleep 20; echo late" dir)))
  (put ed :channel nil)
  (check "spc+123456 stops a command you're waiting for, and what it started"
         (and (deep= [false "stopped"] stopped) (< (- (os/clock) started) 5)))
  (check "colour codes and carriage returns are dropped"
         (= "red plain" (shell/tidy "\e[31mred\e[0m plain\r")))
  (sh/rm dir))


(print "-- braille mode")

(let [ed (editor-with "")
      buf (buffer/current)]
  (name-command "⠃⠗⠁⠊⠇⠇⠑⠤⠍⠕⠙⠑")
  (check "braille-mode switches an empty buffer" (and (= :braille (buf :mode)) (= :braille (buffer/source-format buf))
                                                      (string/find "Braille" (modes/line buf))))
  (send ;(type-braille "⠮⠀⠅⠝⠪") (chord "7") (typed "78"))
  (check "what you type is what goes in: no contractions undone, spc+7 types dot 7"
         (= "⠮⠀⠅⠝⠪⡀⣀" (text-of)))
  (check "and what's shown is what's there" (string/has-prefix? "⠮⠀⠅⠝⠪⡀⣀" (braille-of ((ed :frame) :dots))))
  (send (typed "7") (typed "8") ;(type-braille "⠁"))
  (check "dot 7 deletes and dot 8 starts a line" (= "⠮⠀⠅⠝⠪⡀\n⠁" (text-of)))
  (send (chord "12") (typed "1236"))
  (check "there's no print view" (and (string/has-prefix? "braille mode is braille only" (editor/message-text))
                                     (= "braille" (string (formats/view-name buf)))))
  (name-command "⠞⠑⠭⠞⠤⠍⠕⠙⠑")
  (send (chord "12") (typed "1236"))
  (check "text-mode keeps the braille and allows one" (and (= :braille (buffer/source-format buf)) (= "print" (string (formats/view-name buf)))))
  (def print-buf (buffer/add (buffer/make :name "p" :text "some print")))
  (editor/redraw)
  (name-command "⠃⠗⠁⠊⠇⠇⠑⠤⠍⠕⠙⠑")
  (check "a buffer of print isn't called braille"
         (and (= :text (print-buf :mode)) (string/has-prefix? "this buffer holds print" (editor/message-text))))
  (send (chord "12") (typed "2345") (typed "12"))
  (check "its braille copy is in braille mode" (= :braille ((buffer/current) :mode)))
  (def dir (string (os/getenv "TMPDIR" "/tmp") "/dot-braille-mode"))
  (sh/rm dir) (sh/create-dirs dir)
  (spit (string dir "/a.brf") "ABC\n")
  (spit (string dir "/b.txt") "⠁⠃⠉\n")
  (check "BRF files and files of braille open in braille mode"
         (and (= :braille ((buffer/visit (string dir "/a.brf")) :mode))
              (= :braille ((buffer/visit (string dir "/b.txt")) :mode))
              (= :braille ((buffer/visit (string dir "/new.brf")) :mode))))
  (sh/rm dir))

(print "-- rebinding keys")



(let [ed (editor-with "one\ntwo\nthree")
      buf (buffer/current)
      saved-global (table/clone keymap/global)
      file-map (keymap/global (key/chord "124"))
      saved-file (table/clone file-map)
      janet-map (keymap/modes :janet)
      saved-janet (table/clone janet-map)]
  (name-command "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠛⠇⠕⠃⠁⠇⠇⠽")
  (check "keymap/bind-globally asks for a key" (and (editor/waiting) (string/has-prefix? "⠃⠔⠙⠀⠅⠑⠽⠒" (prompt-text))))
  (send (chord "156"))
  (check "then for a command, naming the key" (= (string (label-braille "bind spc+156 to:") "⠀⣀") (prompt-text)))
  (send ;(type-braille "⠑⠝⠙⠤⠕⠋⠤⠃⠥") (chord "45") (typed "8"))
  (check "and says what it did" (= "spc+156 now runs cursor/end-of-buffer" (editor/message-text)))
  (send (chord "156"))
  (check "the key runs the command" (deep= [2 5] (buffer/point buf)))
  # A key after a prefix.
  (name-command "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠛⠇⠕⠃⠁⠇⠇⠽" (chord "124"))
  (check "a prefix waits for the next press" (and (editor/waiting) (= (label-braille "bind key: spc+f -") (prompt-text))))
  (send (typed "1346") ;(type-braille "⠃⠑⠛⠊⠝⠝⠊⠝⠛⠤⠕⠋⠤⠃⠥") (chord "45") (typed "8"))
  (check "and the whole key is bound" (= "spc+f x now runs cursor/beginning-of-buffer" (editor/message-text)))
  (send (chord "124") (typed "1346"))
  (check "it works" (deep= [0 0] (buffer/point buf)))
  (send (chord "156") (chord "124") (chord "2578"))
  (check "the chord after the prefix is another key, and does nothing" (deep= [2 5] (buffer/point buf)))
  # Any control can end a key: a chord and a thumb key as well as a letter.
  (name-command "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠛⠇⠕⠃⠁⠇⠇⠽" (chord "124") (chord "124"))
  (check "a chord after a prefix is a key of its own"
         (= (string (label-braille "bind spc+f spc+f to:") "⠀⣀") (prompt-text)))
  (send ;(type-braille "⠑⠝⠙⠤⠕⠋⠤⠃⠥") (chord "45") (typed "8"))
  (send (chord "124") (chord "124"))
  (check "it runs its command" (deep= [2 5] (buffer/point buf)))
  (send (chord "124") (typed "124"))
  (check "and the letter after the prefix is left as it was" (deep= [2 5] (buffer/point buf)))
  (name-command "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠛⠇⠕⠃⠁⠇⠇⠽" (chord "124") {:kind :key :name :thumb-left})
  (check "a thumb key after a prefix is a key too"
         (= (string (label-braille "bind spc+f thumb-left to:") "⠀⣀") (prompt-text)))
  (send ;(type-braille "⠃⠑⠛⠊⠝⠝⠊⠝⠛⠤⠕⠋⠤⠃⠥") (chord "45") (typed "8"))
  (send (chord "124") {:kind :key :name :thumb-left})
  (check "and runs its command" (deep= [0 0] (buffer/point buf)))
  (name-command "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠛⠇⠕⠃⠁⠇⠇⠽" (chord "124") (chord "234"))
  (check "a chord takes nothing from its letter: spc+f spc+s isn't spc+f s"
         (= (string (label-braille "bind spc+f spc+s to:") "⠀⣀") (prompt-text)))
  (send (chord "123456"))
  # The current binding is named; an unknown command changes nothing; spc+123456 cancels.
  (name-command "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠛⠇⠕⠃⠁⠇⠇⠽" (chord "156"))
  (check "the prompt names what the key does now"
         (string/has-suffix? (string (label-braille "(cursor/end-of-buffer) to:") "⠀⣀") (prompt-text)))
  (send ;(type-braille "⠵⠵⠵") (typed "8"))
  (check "an unknown command is refused" (and (= "no command zzz" (editor/message-text))
                                             (= :cursor/end-of-buffer (keymap/global (key/chord "156")))))
  (name-command "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠛⠇⠕⠃⠁⠇⠇⠽" (chord "123456"))
  (check "spc+123456 cancels" (and (nil? (editor/waiting)) (= :command/back-out (keymap/global (key/chord "123456")))))
  (name-command "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠛⠇⠕⠃⠁⠇⠇⠽" (chord "156") (typed "8"))
  (check "an empty answer takes the binding away"
         (and (= "spc+156 now does nothing" (editor/message-text)) (nil? (keymap/global (key/chord "156")))))
  # Locally: in this buffer's mode only.
  (def code (buffer/add (buffer/make :name "code" :mode :janet :text "(a)\n(b)\n(c)")))
  (editor/redraw)
  (name-command "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠇⠕⠉⠁⠇⠇⠽" (chord "124") (typed "234") ;(type-braille "⠑⠝⠙⠤⠕⠋⠤⠃⠥") (chord "45") (typed "8"))
  (check "keymap/bind-locally binds in the buffer's mode"
         (= "spc+f s now runs cursor/end-of-buffer in Janet mode" (editor/message-text)))
  (send (chord "124") (typed "234"))
  (check "there the key runs it" (deep= [2 3] (buffer/point code)))
  (send (chord "124") (typed "12") ;(type-braille "⠥⠝⠞") (chord "45") (typed "8"))
  (check "the rest of the prefix still works there" (= buf (buffer/current)))
  (send (chord "124") (typed "234"))
  (check "and elsewhere the key does what it did" (and (editor/waiting) (string/has-prefix? (label-braille "save as:") (prompt-text))))
  (send (chord "123456"))
  (put ed :buffer code) (editor/redraw)
  (name-command "⠃⠊⠝⠙⠤⠅⠑⠽⠤⠇⠕⠉⠁⠇⠇⠽" (chord "124") (typed "234") (typed "8"))
  (check "an empty answer locally gives the key back" (= "spc+f s is back to buffer/save" (editor/message-text)))
  # Put everything back for the tests that follow.
  (table/clear keymap/global) (merge-into keymap/global saved-global)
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
  (send (chord "12368"))
  (check "spc+12368 goes to the next console" (= 4 (shell/current-console)))
  (send (chord "12367") (chord "12367") (chord "12367"))
  (check "spc+12367 goes back" (= 1 (shell/current-console)))
  (send (chord "12367"))
  (check "and stops at the first" (and (= 1 (shell/current-console)) (= "this is the first console" (editor/message-text))))
  (send (chord "136") (typed "24") (chord "1346") ;(type-braille "⠎⠓⠑⠇⠇⠸⠌⠛⠕⠞⠕⠤⠉⠕⠝⠎⠕⠇⠑") (typed "8"))
  (check "a refusal says why" (= "can't change console: chvt: not allowed" (editor/message-text)))
  (put shell/console :active (string dir "/nothing"))
  (send (chord "12368"))
  (check "with no consoles it says so" (= "there are no consoles to change here" (editor/message-text)))
  (merge-into shell/console real)
  (sh/rm dir))

# Small utilities.
(let [dir (string (os/getenv "TMPDIR" "/tmp") "/dot-utils")
      ed (editor-with "")]
  (sh/rm dir)
  (os/mkdir dir)
  (def file (string dir "/notes.txt"))
  (spit file "one\ntwo\nthree\n")
  (call-command :buffer/open-file file)
  (def buf (buffer/current))
  (buffer/goto buf [1 2])
  (buffer/insert-string buf "XX")
  (spit file "one\ntwo\nthree\nfour\n")
  (command/start (fn [] (call-command :buffer/revert)))
  (check "buffer/revert asks before throwing away changes" (editor/waiting))
  (send (typed "13456"))
  (check "then reads the file again, keeping the cursor's place"
         (and (= "one\ntwo\nthree\nfour\n" (text-of)) # The cursor was after XX, past what line 2 now has.
              (deep= [1 3] (buffer/point (buffer/current)))
              (not ((buffer/current) :modified)) (= 1 (length (filter |(= ($ :file) file) (editor/buffers))))))
  (call-command :buffer/copy-file-name)
  (check "buffer/copy-file-name puts the path in the copy ring"
         (= (os/realpath file) (native/utf8-encode (first (ed :copy-ring)))))
  # Two files with changes: save-some-buffers asks about each.
  (buffer/insert-string (buffer/current) "A")
  (def other (string dir "/other.txt"))
  (spit other "x")
  (call-command :buffer/open-file other)
  (buffer/insert-string (buffer/current) "B")
  (command/start (fn [] (call-command :buffer/save-some)))
  (send (typed "13456") (typed "1345"))
  (check "buffer/save-some saves those you say y to, and leaves the rest"
         (and (= 1 (length (filter |(string/find "A" $) [(slurp file) (slurp other)])))
              (= "1 file saved" (editor/message-text))))
  (command/start (fn [] (call-command :buffer/rename)))
  (send ;(type-braille "⠀⠼⠃") (typed "8"))
  (check "buffer/rename renames it" (string/has-suffix? " 2" ((buffer/current) :name)))
  (sh/rm dir))

(let [ed (editor-with "")]
  (call-command :editing/insert-date)
  (check "editing/insert-date puts today's date in"
         (string/find (string ((os/date nil true) :year)) (text-of)))
  (check "with the day's name first" (peg/match '(* (+ "Monday" "Tuesday" "Wednesday" "Thursday" "Friday" "Saturday" "Sunday") " ") (text-of))))

(let [ed (editor-with "a\n\n\n\nb\n\nc" :mode :program)]
  (def buf (buffer/current))
  (buffer/goto buf [2 0])
  (call-command :editing/delete-blank-lines)
  (check "on a blank line, the blank lines around it go, but one" (= "a\n\nb\n\nc" (text-of)))
  (buffer/goto buf [1 0])
  (call-command :editing/delete-blank-lines)
  (check "one alone goes" (= "a\nb\n\nc" (text-of)))
  (buffer/goto buf [1 0])
  (call-command :editing/delete-blank-lines)
  (check "on a line with text, those after it go" (= "a\nb\nc" (text-of)))
  (buffer/goto buf [0 0])
  (put ed :message nil)
  (check "with none, it says so"
         (= "no blank lines here" (last (protect (call-command :editing/delete-blank-lines)))))
  (call-command :editing/undo)
  (check "and undo puts back what it took" (string/find "\n\n" (text-of))))

# describe-function knows special forms too.
(let [ed (editor-with "")]
  (call-command :help/describe-function "if")
  (check "help/describe-function describes a special form, from the Janet reference"
         (and (string/has-prefix? "if, a special form" (text-of))
              (string/find "(if condition when-true when-false?)" (text-of))
              (not (string/find "(splice" (text-of)))))
  (call-command :help/describe-function "fn")
  (check "including one whose section has code with # comments in it"
         (string/find "Extra arguments are ignored" (text-of)))
  (check "and the completer offers them" (index-of "upscope" (eval/completer nil)))
  (check "functions are as before"
         (do (call-command :help/describe-function "map") (string/has-prefix? "map\n" (text-of)))))

# Evaluating Janet: what's printed, errors, and the ways in.
(let [ed (editor-with "(do (print \"hi\") 42)" :mode :janet)]
  (def buf (buffer/current))
  (buffer/goto buf [0 (buffer/line-length buf 0)])
  (call-command :eval/last-form)
  (check "what a form prints is shown before its value" (= "hi => 42" (editor/message-text)))
  (call-command :eval/print-last-form)
  (check "and inserted before it" (string/find "\nhi\n42\n" (text-of)))
  (buffer/goto buf [0 0])
  (buffer/insert-string buf "(def from-region 7) ")
  (put buf :mark [0 0])
  (buffer/goto buf [0 19])
  (call-command :eval/region)
  (check "eval/region evaluates the region" (= 7 (get-in eval/env ['from-region :value])))
  (with-editor (editor-with "(def whole-buffer 1)\n(print \"hi\")" :mode :janet)
    (def ed2 (editor))
    (call-command :eval/this-buffer)
    (check "eval/this-buffer evaluates the whole buffer"
           (and (= 1 (get-in eval/env ['whole-buffer :value]))
                (string/find "it printed hi" (get-in ed2 [:message :text])))))
  (command/start (fn [] (call-command :eval/expression)))
  (send ;(comp "(+ 1 2)") (typed "8"))
  (check "eval/expression evaluates what you type" (= "3" (editor/message-text)))
  (command/start (fn [] (call-command :eval/expression)))
  (send ;(comp "(error \"boom\")") (typed "8"))
  (check "an error is said, with where to look" (string/find "error: boom; eval/backtrace" (editor/message-text)))
  (call-command :eval/backtrace)
  (check "and eval/backtrace shows its stack trace" (string/find "boom" (text-of))))

(defn- text-of-buf [buf] (buffer/text buf))
(defn- set-input-text [buf text]
  (def end [(dec (buffer/line-count buf)) (buffer/line-length buf (dec (buffer/line-count buf)))])
  (buffer/delete-range buf (buf :input-start) end)
  (buffer/goto buf (buf :input-start))
  (buffer/insert-string buf text))
(let [ed (editor-with "")]
  (call-command :repl/show)
  (def buf (buffer/current))
  (defn type-in [text] (send ;(comp text) (typed "8")))
  (type-in "(+ 1 2)")
  (check "the REPL evaluates what's typed, and shows its value" (= "(+ 1 2)\n=> 3\n" (text-of)))
  (type-in "(do (print \"x\")")
  (check "an unfinished form gets a new line" (string/has-suffix? "(do (print \"x\")\n" (text-of)))
  (type-in " :done)")
  (check "and is evaluated when it's whole, its printing first"
         (string/has-suffix? "\nx\n=> :done\n" (text-of)))
  (type-in "(error \"bad\")")
  (check "an error is shown in place" (string/has-suffix? "error: bad\n" (text-of)))
  (send (chord "134") (typed "1234"))
  (check "spc+m p brings back the last thing typed" (string/has-suffix? "(error \"bad\")" (text-of)))
  (send (chord "134") (typed "1234") (chord "134") (typed "1345"))
  (check "spc+m n goes forward again" (string/has-suffix? "\n(error \"bad\")" (text-of)))
  (buffer/goto buf [0 0])
  (def [ok _] (protect (buffer/insert-string buf "z")))
  (check "what's above stays as it was" (string/has-prefix? "(+ 1 2)\n=> 3" (text-of)))
  (def [ok err] (protect (call-command :eval/this-buffer)))
  (check "eval/this-buffer refuses in the REPL" (and (not ok) (string/find "this is the REPL" err)))
  # From another buffer, into the REPL, keeping what was being typed there.
  (set-input-text buf "(half")
  (def src (buffer/add (buffer/make :name "code.janet" :text "(def sent 5)\n(print \"sent\")\n(* sent 2)" :mode :janet)))
  (call-command :repl/eval-buffer)
  (check "repl/eval-buffer says the value where you are" (= "sent => 10" (editor/message-text)))
  (check "and you stay there" (= src (buffer/current)))
  (check "the REPL notes what came, then what it printed and its value"
         (string/has-suffix? "# code.janet, 3 lines\nsent\n=> 10\n(half" (text-of-buf buf)))
  (put src :mark [2 0])
  (buffer/goto src [2 10])
  (call-command :repl/eval-region)
  (check "repl/eval-region sends the region" (= "10" (editor/message-text)))
  (settings/set-for-mode :interaction :input-table "en-ueb-g2.ctb")
  (check "a table for all interaction buffers leaves the REPL in computer braille"
         (= "en-us-comp8-ext.utb" (buffer/table-for buf :in)))
  (settings/set-for-mode :janet :input-table "en-us-comp8.ctb")
  (check "one for Janet code is the REPL's too" (= "en-us-comp8.ctb" (buffer/table-for buf :in)))
  (settings/set-for-mode :janet-repl :input-table "en-us-comp6.ctb")
  (check "unless it has its own" (= "en-us-comp6.ctb" (buffer/table-for buf :in)))
  (settings/set-local buf :input-table "en-gb-comp8.ctb")
  (check "or this buffer does" (= "en-gb-comp8.ctb" (buffer/table-for buf :in)))
  (settings/kill-local buf :input-table)
  (each m [:interaction :janet :janet-repl] (put (settings/mode-settings m) :input-table nil)))

(finish)
