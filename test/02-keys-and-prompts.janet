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

(print "-- prefixes, arguments, help")

(let [ed (editor-with "one\ntwo\n\nthree\nfour\n\nfive")]
  (send ed (chord "48"))
  (check "spc+48 moves to the next paragraph" (deep= [3 0] (b/point (e/current ed))))
  (send ed (chord "48") (chord "17"))
  (check "spc+17 moves back a paragraph" (deep= [3 0] (b/point (e/current ed))))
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
              (= "spc+j 14578 goto-this-definition\nspc+j 7 return-from-definition\nspc+j a places/add-bookmark\nspc+j b places/bookmarks\nspc+j d goto-definition\nspc+j l jump-to-line\nspc+j m jump-to-mark\nspc+j p jump-to-position"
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
  (send ed (chord "123456"))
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
  (send ed (chord "24") (chord "24"))
  (check "spc+i gives buffer info" (string/has-prefix? "untitled, line 1 of 1" (get-in ed [:message :text])))
  (send ed (chord "125") (typed "12"))
  (check "spc+h b lists bindings in a buffer"
         (and (= "keys" ((e/current ed) :name))
              (string/find "spc+c copy" (text-of ed))
              (string/find "spc+f s save" (text-of ed))))
  (check "the bindings buffer is read-only"
         (do (send ed (typed "1")) (string/find "read-only" (get-in ed [:message :text]))))
  (send ed (chord "134"))
  (check "spc+m is kept for modes: nothing global is on it"
         (= "spc+m is not bound" (get-in ed [:message :text])))
  (send ed (chord "13478"))
  (check "spc+13478 lists applications" (= "applications" ((e/current ed) :name)))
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
  (check "spc+h w says where a command is: the braille keyboard's key first, then typing mode's"
         (= "jump-to-line is on spc+j l, alt+j l" (get-in ed [:message :text])))
  (send ed (chord "125") (typed "2456") ;(type-braille "⠊⠝⠎⠑⠗⠞⠤⠋⠊⠇⠑") (typed "8"))
  (check "including prefixes" (string/find "spc+f i" (get-in ed [:message :text])))
  (send ed (chord "125") (typed "2456") ;(type-braille "⠁⠉⠞⠊⠧⠁⠞⠑⠤⠊⠞⠑⠍") (typed "8"))
  (check "and commands with no key here" (string/find "not on any key" (get-in ed [:message :text])))
  (put ed :message nil)
  (send ed (chord "1346") ;(type-braille "⠑⠝⠙⠤⠕⠋⠤⠃⠥⠋⠋⠑⠗") (typed "8"))
  (check "running a bound command by name mentions its key, show-tips? being on"
         (and (= 3 ((e/current ed) :col))
              (= "end-of-buffer is on spc+456" (get-in ed [:message :text]))))
  (e/set-global :show-tips? false)
  (put ed :message nil)
  (b/goto (e/current ed) [0 0])
  (send ed (chord "1346") ;(type-braille "⠑⠝⠙⠤⠕⠋⠤⠃⠥⠋⠋⠑⠗") (typed "8"))
  (check "with show-tips? off, it doesn't"
         (and (= 3 ((e/current ed) :col))
              (not (string/find "is on" (get-in ed [:message :text] "")))))
  (e/set-global :show-tips? true))

(print "-- completion (spc+45)")


(let [ed (editor-with "abc")]
  (send ed (chord "1346") ;(type-braille "⠚⠥⠍⠏⠤⠞⠕⠤⠇") (chord "45"))
  (check "spc+45 completes a command name at the prompt"
         (string/has-suffix? "⠚⠥⠍⠏⠤⠞⠕⠤⠇⠊⠝⠑⣀" (prompt-text ed)))
  (send ed (typed "8"))
  (check "and the completed command runs" (not (nil? (ed :waiting))))
  (send ed (chord "123456"))
  (send ed (chord "1346") ;(type-braille "⠎⠁⠧") (chord "45"))
  (check "several matches complete to their common part"
         (string/has-suffix? "⠎⠁⠧⠑⣀" (prompt-text ed)))
  (send ed (chord "45"))
  (check "then spc+45 cycles through the others"
         (string/has-suffix? "⠎⠁⠧⠑⠤⠁⠎⣀" (prompt-text ed)))
  (send ed (chord "45"))
  (check "to the next one" (string/has-suffix? "⠎⠁⠧⠑⠤⠎⠕⠍⠑⠤⠃⠥⠋⠋⠑⠗⠎⣀" (prompt-text ed)))
  (send ed (chord "123456") (chord "1346") ;(type-braille "⠟⠟⠟") (chord "45"))
  (check "no match says so" (= "no completions" (get-in ed [:message :text])))
  (send ed (typed "7") (chord "123456")))

(let [ed (editor-with "abc")]
  (send ed (chord "1346") ;(type-braille "⠎⠁⠧") (chord "48"))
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
  (send ed (chord "123456"))
  (send ed (chord "1346") ;(type-braille "⠵⠵⠵") (chord "48"))
  (check "with nothing to offer it says so" (= "no completions" (get-in ed [:message :text])))
  (send ed (typed "7") (chord "123456"))
  (check "a prompt's label ends in a colon, a question in its question mark"
         (and (= "file:" (e/prompt-label "file")) (= "save to:" (e/prompt-label "save to: "))
              (= "send it?" (e/prompt-label "send it?"))))
  (send ed (chord "245") (typed "123"))
  (check "so a prompt reads as one" (string/has-prefix? "⠇⠔⠑⠒" (prompt-text ed)))
  (send ed (chord "123456")))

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
         (and (= "(string/triml" (text-of ed)) (deep= [0 0] (b/point (e/current ed))))))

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
  (send ed (chord "123456"))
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
         (and (= one (e/current ed)) (= "no other buffer" (get-in ed [:message :text])))))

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

(finish)
