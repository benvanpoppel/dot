# test/02-keys-and-prompts.janet - tests: prefixes, arguments, help,
# completion, buffers, quitting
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

# Tests: prefixes, arguments, help, completion (spc+45), buffers, reverse search, quit, leaving buffers.

(import spork/sh)
(import ../dot/cells)
(import ../dot/keys)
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

(print "-- prefixes, arguments, help")

(let [ed (editor-with "one\ntwo\n\nthree\nfour\n\nfive")]
  (send (chord "48"))
  (check "spc+48 moves to the next paragraph" (deep= [3 0] (buffer/point (buffer/current))))
  (send (chord "48") (chord "17"))
  (check "spc+17 moves back a paragraph" (deep= [3 0] (buffer/point (buffer/current))))
  (send (chord "245"))
  (check "a prefix key shows its name" (string/has-prefix? "⠚⠥⠍⠏⠀⠤" (braille-of (last ((editor/display) :frames)))))
  (send (typed "123") ;(type-braille "⠼⠑") (typed "8"))
  (check "spc+j l jumps to a line typed at a prompt" (= 4 ((buffer/current) :line)))
  (send (chord "245") (chord "123"))
  (check "a chord after a prefix is its own key, not its letter"
         (and (= 4 ((buffer/current) :line)) (nil? (editor/waiting)) (nil? (ed :prefix))
              (= "spc+j spc+l is not bound" (editor/message-text))))
  (send (chord "245") (typed "1346"))
  (check "a letter after a prefix that isn't bound says so, and isn't typed"
         (and (= "spc+j x is not bound" (editor/message-text)) (not (string/find "x" (text-of)))))
  (send (chord "245") (chord "125"))
  (check "spc+h after a prefix lists the keys under it"
         (and (= "keys" ((buffer/current) :name))
              (= "spc+j 14578 tags/goto-this-definition\nspc+j 7 tags/go-back\nspc+j a places/add-bookmark\nspc+j b places/bookmarks\nspc+j d tags/goto-definition\nspc+j l cursor/to-line\nspc+j m cursor/to-mark\nspc+j p cursor/to-position"
                 (text-of))))
  (send (typed "12345") (chord "124") (typed "134") (chord "125"))
  (check "after several prefixes, those under the last"
         (= "spc+f m b buffer/manager\nspc+f m f files/open\nspc+f m m mail/open" (text-of)))
  (send (typed "12345") (chord "124") (chord "125"))
  (check "a prefix inside a prefix is listed with its own keys"
         (and (string/find "\nspc+f m manager prefix\nspc+f m b buffer/manager\n" (text-of))
              (string/find "\nspc+f s buffer/save\n" (text-of))))
  (send (typed "12345"))
  (send (chord "156"))
  (check "so does a key on its own" (= "spc+156 is not bound" (editor/message-text)))
  (send {:kind :key :name :thumb-left :dots (d "1")})
  (check "and any control" (= "thumb-left+a is not bound" (editor/message-text)))
  (send (chord "245") (typed "123") (chord "156"))
  (check "at a prompt too, which carries on"
         (and (= "spc+156 is not bound" (editor/message-text)) (editor/waiting)))
  (send (chord "123456"))
  (put (buffer/current) :read-only true)
  (send (typed "1356") space)
  (check "where nothing can be typed, a letter is a key like any other"
         (= (string "space is not bound; " ((buffer/current) :name) " is read-only") (editor/message-text)))
  (put (buffer/current) :read-only false)
  (send (chord "136") (typed "1") (typed "245") (chord "245") (typed "123"))
  (check "or the line comes from a numeric argument" (= 6 ((buffer/current) :line)))
  (send (chord "136") (typed "1") (typed "1") (chord "245") (typed "1234"))
  (check "spc+j p jumps to a character position" (deep= [3 1] (buffer/point (buffer/current)))))

(let [ed (editor-with "abcdefghijklmnopqrstuvwxyz")]
  (send (chord "136") (chord "6"))
  (check "spc+u repeats the next command 4 times" (= 4 ((buffer/current) :col)))
  (send (chord "136") (chord "136") (chord "6"))
  (check "spc+u twice makes 16" (= 20 ((buffer/current) :col)))
  (send (chord "6"))
  (check "the argument is used once" (= 21 ((buffer/current) :col)))
  (send (chord "136") (typed "3456") (typed "14") (chord "3"))
  (check "spc+u takes typed digits, with the number sign" (= 18 ((buffer/current) :col)))
  (send (chord "136") (typed "1") (typed "2") (typed "7") (chord "3"))
  (check "dot 7 deletes a digit" (= 17 ((buffer/current) :col))))

(let [ed (editor-with "abc")]
  (send (chord "125") (typed "13") (chord "14"))
  (check "spc+h k describes a key" (string/has-prefix? "editing/copy:" (editor/message-text)))
  (send (chord "125") (typed "13") (chord "124") (typed "234"))
  (check "including keys under a prefix" (string/has-prefix? "buffer/save:" (editor/message-text)))
  (send (chord "125") (typed "13") (chord "12") (typed "2345") (typed "134"))
  (check "and under nested prefixes" (string/has-prefix? "translation/set-message-table (table-name):" (editor/message-text)))
  (send (chord "24") (chord "24"))
  (check "spc+i gives buffer info" (string/has-prefix? "untitled, line 1 of 1" (editor/message-text)))
  (send (chord "125") (typed "12"))
  (check "spc+h b lists bindings in a buffer"
         (and (= "keys" ((buffer/current) :name))
              (string/find "spc+c editing/copy" (text-of))
              (string/find "spc+f s buffer/save" (text-of))))
  (check "the bindings buffer is read-only"
         (do (send (typed "1")) (string/find "read-only" (editor/message-text))))
  (send (chord "134"))
  (check "spc+m is kept for modes: nothing global is on it"
         (= "spc+m is not bound" (editor/message-text)))
  (send (chord "13478"))
  (check "spc+13478 lists applications" (= "applications" ((buffer/current) :name)))
  (send (chord "4") (chord "4") (chord "4") (typed "8"))
  (check "return in the menu runs one (messages)"
         (and (= "messages" ((buffer/current) :name)) (string/find "untitled, line" (text-of))))
  (send (chord "125") (typed "1") ;(type-braille "⠏⠁⠎⠞⠑") (typed "8"))
  (check "spc+h a lists matching commands" (and (= "apropos" ((buffer/current) :name))
                                                (string/find "editing/paste-older" (text-of))))
  (send (chord "125") (typed "134"))
  (check "spc+h m describes the mode" (string/find "output table: en-us-comp8" (text-of)))
  (send (chord "125") (typed "124") ;(comp "prompts/read-number") (typed "8"))
  (check "spc+h f shows a function's documentation"
         (string/find "numeric argument" (text-of))))

(let [ed (editor-with "abc")]
  (def km @{})
  (put keymap/minor-modes :test km)
  (keymap/bind (key/chord "1256") :cursor/end-of-buffer km)
  (array/push ((buffer/current) :minor-modes) :test)
  (send (chord "1256"))
  (check "minor mode keymaps are searched first" (= 3 ((buffer/current) :col)))
  (put keymap/minor-modes :test nil))

(let [ed (editor-with "abc")]
  (send (chord "125") (typed "2456") ;(type-braille "⠚⠥⠍⠏⠤⠞⠕⠤⠇⠊⠝⠑") (typed "8"))
  (check "spc+h w says where a command is: the braille keyboard's key first, then typing mode's"
         (= "cursor/to-line is on spc+j l, alt+j l" (editor/message-text)))
  (send (chord "125") (typed "2456") ;(type-braille "⠊⠝⠎⠑⠗⠞⠤⠋⠊⠇⠑") (typed "8"))
  (check "including prefixes" (string/find "spc+f i" (editor/message-text)))
  (send (chord "125") (typed "2456") ;(type-braille "⠁⠉⠞⠊⠧⠁⠞⠑⠤⠊⠞⠑⠍") (typed "8"))
  (check "and commands with no key here" (string/find "not on any key" (editor/message-text)))
  (put ed :message nil)
  (send (chord "1346") ;(type-braille "⠑⠝⠙⠤⠕⠋⠤⠃⠥⠋⠋⠑⠗") (typed "8"))
  (check "running a bound command by name mentions its key, show-tips? being on"
         (and (= 3 ((buffer/current) :col))
              (= "cursor/end-of-buffer is on spc+456" (editor/message-text))))
  (settings/set-global :show-tips? false)
  (put ed :message nil)
  (buffer/goto (buffer/current) [0 0])
  (send (chord "1346") ;(type-braille "⠑⠝⠙⠤⠕⠋⠤⠃⠥⠋⠋⠑⠗") (typed "8"))
  (check "with show-tips? off, it doesn't"
         (and (= 3 ((buffer/current) :col))
              (not (string/find "is on" (get-in ed [:message :text] "")))))
  (settings/set-global :show-tips? true))

(print "-- completion (spc+45)")


(let [ed (editor-with "abc")]
  (send (chord "1346") ;(type-braille "⠞⠕⠤⠇") (chord "45"))
  (check "spc+45 completes a command name at the prompt"
         (string/has-suffix? "⠞⠕⠤⠇⠊⠝⠑⣀" (prompt-text)))
  (send (typed "8"))
  (check "and the completed command runs" (not (nil? (editor/waiting))))
  (send (chord "123456"))
  (send (chord "1346") ;(type-braille "⠎⠁⠧") (chord "45"))
  (check "several matches complete to their common part"
         (string/has-suffix? "⠎⠁⠧⠑⣀" (prompt-text)))
  (send (chord "45"))
  (check "then spc+45 cycles through the others"
         (string/has-suffix? "⠎⠁⠧⠑⠤⠁⠎⣀" (prompt-text)))
  (send (chord "45"))
  (check "to the next one" (string/has-suffix? "⠎⠁⠧⠑⠤⠁⠞⠞⠁⠉⠓⠍⠑⠝⠞⠎⣀" (prompt-text)))
  (send (chord "123456") (chord "1346") ;(type-braille "⠟⠟⠟") (chord "45"))
  (check "no match says so" (= "no completions" (editor/message-text)))
  (send (typed "7") (chord "123456")))

(let [ed (editor-with "abc")]
  (send (chord "1346") ;(type-braille "⠎⠁⠧") (chord "48"))
  (check "spc+48 at a prompt shows the first completion" (string/has-suffix? "⠎⠁⠧⠑⣀" (prompt-text)))
  (send (chord "48"))
  (check "and the next" (string/has-suffix? "⠎⠁⠧⠑⠤⠁⠎⣀" (prompt-text)))
  (send (chord "17"))
  (check "spc+17 goes back" (string/has-suffix? "⠎⠁⠧⠑⣀" (prompt-text)))
  (send (chord "17"))
  (check "and round to the last" (string/has-suffix? "⠎⠁⠧⠑⠤⠎⠕⠍⠑⣀" (prompt-text)))
  (send (typed "7") (typed "7") (chord "45") (chord "48"))
  (check "after spc+45, spc+48 steps from what's there"
         (string/has-suffix? "⠎⠁⠧⠑⠤⠎⠕⠍⠑⣀" (prompt-text)))
  (send (chord "123456"))
  (send (chord "1346") ;(type-braille "⠵⠵⠵") (chord "48"))
  (check "with nothing to offer it says so" (= "no completions" (editor/message-text)))
  (send (typed "7") (chord "123456"))
  (check "a prompt's label ends in a colon, a question in its question mark"
         (and (= "file:" (prompts/label-text "file")) (= "save to:" (prompts/label-text "save to: "))
              (= "send it?" (prompts/label-text "send it?"))))
  (send (chord "245") (typed "123"))
  (check "so a prompt reads as one" (string/has-prefix? "⠇⠔⠑⠒" (prompt-text)))
  (send (chord "123456")))

(let [ed (editor-with "(string/tri" :mode :janet)]
  (send (chord "456") (chord "45"))
  (check "spc+45 in a Janet buffer completes as far as it can" (= "(string/trim" (text-of)))
  (send (chord "48"))
  (check "then spc+48 shows the next completion" (= "(string/triml" (text-of)))
  (send (chord "48"))
  (check "and the next" (= "(string/trimr" (text-of)))
  (send (chord "17"))
  (check "spc+17 the one before" (= "(string/triml" (text-of)))
  (send (chord "3") (chord "17"))
  (check "after anything else, spc+17 is whatever else it's bound to"
         (and (= "(string/triml" (text-of)) (deep= [0 0] (buffer/point (buffer/current))))))

(let [dir (string (os/getenv "TMPDIR" "/tmp") "/dot-here")]
  (sh/rm dir)
  (sh/create-dirs (string dir "/notes"))
  (spit (string dir "/notes/todo.txt") "milk")
  (def ed (editor-with ""))
  (put (buffer/current) :directory dir)
  (send (chord "124") (typed "135"))
  (check "a file prompt starts from the buffer's folder"
         (string/has-suffix? (string (get (native/louis-translate "en-us-comp8-ext.utb" (string dir "/")) :braille) "⣀")
                             (prompt-text)))
  (send ;(comp "no") (chord "45") (chord "45") (typed "8"))
  (check "so a name in it is all that's typed" (= "milk" (text-of)))
  (put ed :buffer (first (editor/buffers)))
  (send (chord "124") (typed "135") ;(comp (string dir "/notes/to")) (chord "45"))
  (check "a path from the root can be typed straight after it, and completes"
         (string/has-suffix? (string (get (native/louis-translate "en-us-comp8-ext.utb" (string "/" dir "/notes/todo.txt")) :braille) "⣀")
                             (prompt-text)))
  (send (typed "8"))
  (check "and opens" (and (= "milk" (text-of)) (= (string dir "/notes/todo.txt") ((buffer/current) :file))))
  (put ed :buffer (first (editor/buffers)))
  (check "a second start is where the path begins"
         (and (= "/etc/hosts" (paths/typed "~/notes//etc/hosts"))
              (= (string (os/getenv "HOME") "/x") (paths/typed "/a/b/~/x"))
              (= "/a/b" (paths/typed " /a/b "))))
  (send (chord "124") (typed "135") (typed "8"))
  (check "return on the folder alone opens the file manager there"
         (and (= :files ((buffer/current) :mode)) (= dir ((buffer/current) :directory))))
  (send (chord "124") (typed "135") (chord "1") (chord "1"))
  (check "file prompts remember what you gave them"
         (string/has-suffix? (string (get (native/louis-translate "en-us-comp8-ext.utb" "notes/todo.txt") :braille) "⣀") (prompt-text)))
  (send (chord "123456"))
  (sh/rm dir))

(let [ed (editor-with "first")]
  (buffer/add (buffer/make :name "shopping list" :text "eggs"))
  (send (chord "124") (typed "12") ;(type-braille "⠎⠓") (chord "45") (typed "8"))
  (check "buffer names complete" (= "eggs" (text-of))))

(let [dir (string (os/getenv "TMPDIR" "/tmp") "/dot-complete")]
  (os/mkdir dir) (os/mkdir (string dir "/notes"))
  (spit (string dir "/notes/todo.txt") "milk")
  (def ed (editor-with ""))
  (def typed-path (get (native/louis-translate "en-us-comp8-ext.utb" (string dir "/no")) :braille))
  (send (chord "124") (typed "135") ;(type-braille typed-path) (chord "45") (chord "45") (typed "8"))
  (check "file paths complete a folder, then a file in it" (= "milk" (text-of)))
  (os/rm (string dir "/notes/todo.txt")) (os/rmdir (string dir "/notes")) (os/rmdir dir))

(let [ed (editor-with "")]
  (send (chord "12") (typed "2345") (typed "135")
        ;(type-braille (get (native/louis-translate "en-us-comp8-ext.utb" "en-ueb-g") :braille))
        (chord "45") (chord "45") (typed "8"))
  (check "table names complete from liblouis's list"
         (string/has-prefix? "output table en-ueb-g" (editor/message-text))))

(let [ed (editor-with "(string/asc" :mode :janet)]
  (send (chord "456") (chord "45"))
  (check "spc+45 completes a Janet name in a Janet buffer" (= "(string/ascii-" (text-of)))
  (send (chord "45"))
  (check "and cycles" (= "(string/ascii-lower" (text-of)))
  (send (chord "45"))
  (check "through the choices" (= "(string/ascii-upper" (text-of))))

(let [ed (editor-with "")]
  (send (chord "125") (typed "124")
        ;(type-braille (get (native/louis-translate "en-us-comp8-ext.utb" "prompts/read-num") :braille))
        (chord "45") (typed "8"))
  (check "spc+h f completes function names" (string/find "numeric argument" (text-of))))

(print "-- buffers, reverse search, quit")

(let [ed (editor-with "first")]
  (buffer/add (buffer/make :name "second" :text "second"))
  (send (chord "56"))
  (check "spc+56 shows the next buffer" (= "first" (text-of)))
  (send (chord "23"))
  (check "spc+23 shows the previous buffer" (= "second" (text-of)))
  (send (chord "124") (typed "134") (typed "12"))
  (check "spc+f m b lists buffers" (and (= "buffers" ((buffer/current) :name))
                                        (= "untitled\nsecond" (text-of))))
  (send (typed "8"))
  (check "and return shows one" (= "first" (text-of)))
  (send ;(type-braille "⠭⠀"))
  (put (buffer/current) :file "/nonexistent")
  (send (chord "124") (typed "13"))
  (check "closing a modified buffer asks y or n" (not (nil? (editor/waiting))))
  (send (typed "1345"))
  (check "n keeps it" (and (nil? (editor/waiting)) (= "it first" (text-of))))
  (send (chord "124") (typed "13") (typed "13456"))
  (check "y closes it" (= "second" (text-of))))

(print "-- leaving buffers")

(let [ed (editor-with "one")]
  (def one (buffer/current))
  (def two (buffer/add (buffer/make :name "two" :text "two")))
  (def three (buffer/add (buffer/make :name "three" :text "three")))
  (editor/redraw)
  # Look at one, then three, then close three: back to one, not two.
  (send (chord "124") (typed "12") ;(type-braille "⠥⠝⠞") (chord "45") (typed "8"))
  (check "switched to the first buffer" (= one (buffer/current)))
  (put ed :buffer three) (editor/redraw)
  (send (chord "124") (typed "13"))
  (check "closing a buffer goes back to the one you were looking at before" (= one (buffer/current)))
  (send (chord "124") (typed "12345"))
  (check "spc+f q leaves a buffer without closing it" (and (= two (buffer/current)) (index-of one (editor/buffers))))
  (send (chord "124") (typed "12345"))
  (check "and goes to the back: leaving the next doesn't return to it yet" (= one (buffer/current)))
  (def list (buffer/add (buffer/make :name "list" :text "a\nb" :read-only true)))
  (editor/redraw)
  (send (typed "12345"))
  (check "q leaves a read-only buffer" (and (= one (buffer/current)) (index-of list (editor/buffers))))
  (send (typed "12345"))
  (check "but is a letter where you can type"
         (and (= one (buffer/current)) (= 1 (length (one :composition)))))
  (buffer/remove two) (buffer/remove list)
  (send (chord "124") (typed "12345"))
  (check "with no other buffer, there's nowhere to go"
         (and (= one (buffer/current)) (= "no other buffer" (editor/message-text)))))

(let [ed (editor-with "a")]
  (buffer/add (buffer/make :name "b" :text "b"))
  (buffer/add (buffer/make :name "c" :text "c"))
  (buffer/add (buffer/make :name "d" :text "d"))
  (editor/redraw)
  (defn now [] (text-of))
  (send (chord "23"))
  (check "spc+23 goes to the buffer you looked at before" (= "c" (now)))
  (send (chord "23"))
  (check "again goes further back, not to and fro" (= "b" (now)))
  (send (chord "56"))
  (check "spc+56 undoes it" (= "c" (now)))
  (send (chord "56"))
  (check "and again" (= "d" (now)))
  (send (chord "23") (chord "23") (chord "23") (chord "23"))
  (check "going back far enough comes round" (= "d" (now))))

(let [ed (editor-with "text")]
  (def text (buffer/current))
  (buffer/add (buffer/make :name "other" :text "other"))
  (editor/redraw)
  (send (chord "124") (typed "134") (typed "12") (typed "8"))
  (check "a list that led somewhere goes to the back" (= text (buffer/current)))
  (send (chord "124") (typed "13"))
  (check "so closing where it led returns to what you had before it" (= "other" ((buffer/current) :name))))

(finish)
