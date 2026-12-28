# dot/manuals.janet - what the man page and info readers share
#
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

# man.janet shows manual pages and info.janet reads info manuals. Both
# are read-only, and alike: return follows the reference under the
# cursor, n and p go to the next and previous reference, spc+35 and
# spc+26 to the next and previous heading, backspace back. What they
# share is here.

(import spork/sh)
(import ./native)
(import ./buffer)
(import ./cells)
(import ./commands :prefix "")

(defn line-text [buf l] (native/utf8-encode (buffer/line-at buf l)))

(defn word-here
  "The name under the cursor: letters, digits and _ . : + -, with a
  (section) after it if there is one."
  [buf]
  (def cps (buffer/line-at buf (buf :line)))
  (def c (min (last (buffer/point buf)) (length cps)))
  (defn name-char? [cp] (or (<= 97 cp 122) (<= 65 cp 90) (<= 48 cp 57) (index-of cp [95 46 58 43 45])))
  (var from c)
  (while (and (> from 0) (name-char? (in cps (dec from)))) (-- from))
  (var to c)
  (while (and (< to (length cps)) (name-char? (in cps to))) (++ to))
  (string/trim (native/utf8-encode (array/slice cps from to)) ".:-"))

(defn move-to-line
  "Go to the next (dir 1) or previous line after this one for which
  (keep? l) is true, or say `none`."
  [buf dir keep? none]
  (var l (+ (buf :line) dir))
  (while (and (>= l 0) (< l (buffer/line-count buf)) (not (keep? l))) (+= l dir))
  (if (and (>= l 0) (< l (buffer/line-count buf)))
    (buffer/goto buf [l 0])
    (error none)))

(defn show-page
  "Show `text` in the read-only buffer `name` in `mode`, replacing what
  it had, and give it `fields`."
  [name mode text fields]
  (def old (find |(= ($ :name) name) (editor/buffers)))
  (def buf (buffer/make :name name :mode mode :read-only true :text text))
  (when old (buffer/remove old))
  (merge-into buf fields)
  (buffer/add buf)
  buf)

# ------------------------------------------------------------------
# References: [start end target] in a line, by a peg capturing each with
# its position.

(defn refs-in
  "Each reference `grammar` finds in `text`: [from to target]."
  [grammar text]
  (or (peg/match ~(any (+ (/ (* ($) ,grammar ($)) ,(fn [a t z] [a z t])) 1)) text) @[]))

(defn ref-at
  "The reference on line `l` under column `c`, else the first on the line."
  [refs-of buf]
  (def rs (refs-of (line-text buf (buf :line))))
  (def c (last (buffer/point buf)))
  (or (find (fn [[a z]] (and (<= a c) (< c z))) rs) (first rs)))

(defn move-ref
  "Go to the next (dir 1) or previous reference."
  [buf refs-of dir]
  (def [l0 c0] (buffer/point buf))
  (defn on-line [l] (map first (refs-of (line-text buf l))))
  (def here (if (> dir 0) (find |(> $ c0) (on-line l0)) (last (filter |(< $ c0) (on-line l0)))))
  (if here
    (buffer/goto buf [l0 here])
    (do
      (var l (+ l0 dir))
      (while (and (>= l 0) (< l (buffer/line-count buf)) (empty? (on-line l))) (+= l dir))
      (unless (and (>= l 0) (< l (buffer/line-count buf)))
        (error (if (> dir 0) "no more references" "no reference before this")))
      (buffer/goto buf [l (if (> dir 0) (first (on-line l)) (last (on-line l)))]))))

# Byte columns are what the pegs give; the buffer counts characters. They
# agree for ASCII, which references are; a line with other characters
# before a reference is found by line, not column.
(defn byte->char [text i] (length (native/utf8-decode (string/slice text 0 (min i (length text))))))

(def heading-syntax
  "The syntax both modes have: spc+35 and spc+26 go to the next and
  previous heading."
  {:move-heading (fn [dir]
                   (def buf (buffer/current))
                   (def hs (or (buf :headings) []))
                   (move-to-line buf dir |(index-of $ hs)
                                 (if (> dir 0) "no more headings" "no heading before this")))})
