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

(import ../dot/buffer :as b)

(import ../dot/buffer :as b)
(import ../dot/commands :as e)
(import ../dot/native :as n)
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

(def M (require "../dot/manuals"))
(defn private [s] ((M s) :value))
(def info-topic (private 'info-topic))
(def man-page (private 'man-page))

(defn here [ed] ((e/current ed) :node))
(defn line [ed] (n/utf8-encode (b/line-at (e/current ed) ((e/current ed) :line))))

(let [ed (editor-with "")]
  (info-topic ed "salad")
  (def buf (e/current ed))
  (check "info shows a manual's first node, in Info mode" (and (= :info (buf :mode)) (= "Top" (here ed))))
  (check "a filled paragraph is one line"
         (string/find "mostly raw, and dressed." (b/text buf)))
  (check "titles' underlines are gone" (not (string/find "*****" (b/text buf))))
  (check "spc+i names the manual and node" (string/find "(salad) Top" (do (send ed (chord "24") (chord "24")) (get-in ed [:message :text]))))
  (b/goto buf [0 0])
  (send ed (typed "1345"))
  (check "n goes to the next reference" (string/has-prefix? "*note Tossing::" (string/slice (line ed) (last (b/point buf)))))
  (send ed (typed "1345") (typed "1345"))
  (check "menu entries are references" (string/has-prefix? "* Mixing" (line ed)))
  (send ed (typed "8"))
  (check "return follows one, to the node named after the label" (= "Tossing" (here ed)))
  (send ed (typed "7"))
  (check "backspace comes back, to where you were" (and (= "Top" (here ed)) (string/has-prefix? "* Mixing" (line ed))))
  (send ed (typed "124"))
  (check "f goes to the next node" (= "Leaves" (here ed)))
  (send ed (typed "12"))
  (check "b to the previous" (= "Top" (here ed)))
  (send ed (typed "124") (typed "136"))
  (check "u goes up" (= "Top" (here ed)))
  (info-topic ed "toss")
  (check "a topic in the directory finds its node" (= "Tossing" (here ed)))
  (info-topic ed "")
  (check "the directory is made from what each manual says of itself"
         (and (= "dir" ((e/current ed) :manual)) (string/find "* toss: (salad)Tossing." (b/text (e/current ed)))))
  (check "with headings for its sections" (not (empty? ((e/current ed) :headings))))
  (check "a manual that isn't there says so"
         (= "no info manual or node for nosuchsalad" (try (info-topic ed "nosuchsalad") ([err] err)))))

(if (os/stat "/usr/bin/man")
  (let [ed (editor-with "")]
    (man-page ed "ls")
    (def buf (e/current ed))
    (check "man shows a page, one line a paragraph"
           (and (= :man (buf :mode)) (= "man ls" (buf :name))
                (find |(and (string/has-prefix? "List information about the FILEs" $) (string/find "--sort is specified." $))
                      (string/split "\n" (b/text buf)))))
    (check "without man's indent" (string/find "\nNAME\nls - list directory contents\n" (b/text buf)))
    (b/goto buf [0 0])
    (send ed (chord "35"))
    (check "spc+35 goes to the next heading" (= "NAME" (line ed)))
    (send ed (chord "35"))
    (check "and the next" (= "SYNOPSIS" (line ed)))
    (b/goto buf [(dec (b/line-count buf)) 0])
    (send ed (typed "1234"))
    (check "p goes back to a reference to another page" (string/find "(1)" (line ed)))
    (def target (let [c (last (b/point buf)) t (string/slice (line ed) c)] (first (peg/match ~(<- (to "(")) t))))
    (send ed (typed "8"))
    (check "return shows it" (= (string "man 1 " target) ((e/current ed) :name)))
    (check "a page that isn't there says so"
           (string/has-prefix? "No manual entry" (try (man-page ed "nosuchsalad") ([err] err)))))
  (print "(no man here: man not tested)"))

(each f (os/dir dir) (os/rm (string dir "/" f)))
(os/rmdir dir)
(finish)
