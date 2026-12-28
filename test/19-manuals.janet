# test/19-manuals.janet - tests: man pages and info manuals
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

# Tests: man pages and info manuals.

(import ../dot/buffer)

(import ../dot/buffer)
(import ../dot/commands :prefix "")
(import ../dot/native)
(use ./helpers)

(print "-- manuals")

# A small manual of our own, found first by INFOPATH.
(def dir (string (os/getenv "TMPDIR" "/tmp") "/dot-info-test"))
(os/mkdir dir)
(spit (string dir "/salad.info")
      (string "This is salad.info.\n\nINFO-DIR-SECTION Food\nSTART-INFO-DIR-ENTRY\n"
              "* Salad: (salad).        Making salads.\n"
              "* toss: (salad)Tossing.  How to toss one.\nEND-INFO-DIR-ENTRY\n"
              "\x1f\nFile: salad.info,  Node: Top,  Next: Leaves,  Up: (dir)\n\n"
              "Salad\n*****\n\nThis manual is about salad, which is a dish of leaves and other things that are mostly\n"
              "raw, and dressed.  See *note Tossing:: for the last step.\n\n"
              "* Menu:\n\n* Leaves::       What to put in.\n* Mixing: Tossing.  Then toss.\n"
              "\x1f\nFile: salad.info,  Node: Leaves,  Next: Tossing,  Prev: Top,  Up: Top\n\n"
              "1 Leaves\n========\n\nLettuce, rocket.\n"
              "\x1f\nFile: salad.info,  Node: Tossing,  Prev: Leaves,  Up: Top\n\n"
              "2 Tossing\n=========\n\nGently.\n\x1f\nTag Table:\n\x1f\nEnd Tag Table\n"))
(os/setenv "INFOPATH" dir)

(defn private [module s] (((require (string "../dot/" module)) s) :value))
(def info-topic (private "info" 'info-topic))
(def man-page (private "man" 'man-page))

(defn here [] ((buffer/current) :node))
(defn line [] (native/utf8-encode (buffer/line-at (buffer/current) ((buffer/current) :line))))

(let [ed (editor-with "")]
  (info-topic "salad")
  (def buf (buffer/current))
  (check "info shows a manual's first node, in Info mode" (and (= :info (buf :mode)) (= "Top" (here))))
  (check "a filled paragraph is one line"
         (string/find "mostly raw, and dressed." (buffer/text buf)))
  (check "titles' underlines are gone" (not (string/find "*****" (buffer/text buf))))
  (check "spc+i names the manual and node" (string/find "(salad) Top" (do (send (chord "24") (chord "24")) (editor/message-text))))
  (buffer/goto buf [0 0])
  (send (typed "1345"))
  (check "n goes to the next reference" (string/has-prefix? "*note Tossing::" (string/slice (line) (last (buffer/point buf)))))
  (send (typed "1345") (typed "1345"))
  (check "menu entries are references" (string/has-prefix? "* Mixing" (line)))
  (send (typed "8"))
  (check "return follows one, to the node named after the label" (= "Tossing" (here)))
  (send (typed "7"))
  (check "backspace comes back, to where you were" (and (= "Top" (here)) (string/has-prefix? "* Mixing" (line))))
  (send (typed "124"))
  (check "f goes to the next node" (= "Leaves" (here)))
  (send (typed "12"))
  (check "b to the previous" (= "Top" (here)))
  (send (typed "124") (typed "136"))
  (check "u goes up" (= "Top" (here)))
  (info-topic "toss")
  (check "a topic in the directory finds its node" (= "Tossing" (here)))
  (info-topic "")
  (check "the directory is made from what each manual says of itself"
         (and (= "dir" ((buffer/current) :manual)) (string/find "* toss: (salad)Tossing." (buffer/text (buffer/current)))))
  (check "with headings for its sections" (not (empty? ((buffer/current) :headings))))
  (check "a manual that isn't there says so"
         (= "no info manual or node for nosuchsalad" (try (info-topic "nosuchsalad") ([err] err)))))

(if (os/stat "/usr/bin/man")
  (let [ed (editor-with "")]
    (man-page "ls")
    (def buf (buffer/current))
    (check "man shows a page, one line a paragraph"
           (and (= :man (buf :mode)) (= "man ls" (buf :name))
                (find |(and (string/has-prefix? "List information about the FILEs" $) (string/find "--sort is specified." $))
                      (string/split "\n" (buffer/text buf)))))
    (check "without man's indent" (string/find "\nNAME\nls - list directory contents\n" (buffer/text buf)))
    (buffer/goto buf [0 0])
    (send (chord "35"))
    (check "spc+35 goes to the next heading" (= "NAME" (line)))
    (send (chord "35"))
    (check "and the next" (= "SYNOPSIS" (line)))
    (buffer/goto buf [(dec (buffer/line-count buf)) 0])
    (send (typed "1234"))
    (check "p goes back to a reference to another page" (string/find "(1)" (line)))
    (def target (let [c (last (buffer/point buf)) t (string/slice (line) c)] (first (peg/match ~(<- (to "(")) t))))
    (send (typed "8"))
    (check "return shows it" (= (string "man 1 " target) ((buffer/current) :name)))
    (check "a page that isn't there says so"
           (string/has-prefix? "No manual entry" (try (man-page "nosuchsalad") ([err] err)))))
  (print "(no man here: man not tested)"))

(each f (os/dir dir) (os/rm (string dir "/" f)))
(os/rmdir dir)
(finish)
