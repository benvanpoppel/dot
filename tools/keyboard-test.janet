#!/usr/bin/env janet
# tools/keyboard-test.janet - shows which keys a keyboard reports held
# together, to see whether it can type braille chords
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

# Typing braille on a computer keyboard means pressing up to seven or
# nine keys at once (f d s j k l and space, with a and ; for dots 7 and
# 8). Many keyboards report only six at a time, and some miss particular
# combinations. Press chords, and after each this says which keys were
# down together at most, and how many. Escape twice quits.
#
#   janet tools/keyboard-test.janet              the keyboards there are
#   janet tools/keyboard-test.janet keychron     test the one named so
#   janet tools/keyboard-test.janet keychron out.txt   also to out.txt
#
# The keyboard is taken for the test alone while it runs, so what you
# type doesn't reach the console. Needs membership of the input group.

(import ../dot/keyboard)

(def- dots {:f 1 :d 2 :s 3 :j 4 :k 5 :l 6 :a 7 :semicolon 8})

(defn- describe
  "Keys held together, in braille's order: the dots, then space, then
  the rest."
  [held]
  (def ds (sort (filter identity (map dots held))))
  (def rest (sort (map string (filter |(and (not (dots $)) (not= $ :space)) held))))
  (string/join (filter |(not (empty? $))
                       [(if (empty? ds) "" (string "dots " (string/join (map string ds))))
                        (if (index-of :space held) "space" "")
                        (string/join rest " ")])
               ", "))

(defn main [_ &opt part out-file]
  (def lines @[])
  (defn say [line]
    (print line)
    (flush)
    (array/push lines line)
    (when out-file (spit out-file (string line "\n") :a)))
  (when out-file (spit out-file ""))
  (if (nil? part)
    (do
      (say "keyboards (run again with part of one's name):")
      (each k (keyboard/keyboards) (say (string "  " (k :name) "  " (k :path)))))
    (let [k (keyboard/find-keyboard part)]
      (unless k
        (say (string "no keyboard named like " part "; run with no name to list them"))
        (os/exit 1))
      (say (string "testing " (k :name) "; press chords, Escape twice to quit"))
      (def s (keyboard/open (k :path) true))
      (def held @{})
      (var most @[])
      (var escapes 0)
      (defer (keyboard/release s)
        (while true
          (def e (keyboard/read-key s))
          (unless e (say "the keyboard has gone") (break))
          (unless (e :repeat)
            (if (e :press)
              (do
                (put held (e :key) true)
                (when (> (length held) (length most)) (set most (keys held))))
              (put held (e :key) nil))
            (when (and (not (e :press)) (empty? held))
              (if (deep= most @[:escape])
                (do (++ escapes) (when (= escapes 2) (break)))
                (do (set escapes 0)
                    (say (string (length most) " together: " (describe most)))))
              (set most @[]))))))))
