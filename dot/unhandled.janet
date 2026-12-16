# dot/unhandled.janet - characters a liblouis table has no braille for,
# shown as show-unhandled-characters says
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

# liblouis writes a character it has no braille for as an escape, '\x'
# and the code in hex, unless its table says otherwise with the
# undefined opcode. Dot adds a table of its own to the list,
# dot/tables/dot-undefined.uti, whose undefined is the full cell: a full
# cell from a character above U+007F (not a braille character) is then
# one the table couldn't translate, its position maps say which, and
# this writes it as show-unhandled-characters says: the full cell, nothing, or the compact form, a whole emoji with
# its skin tone or a flag as one. janet-braille does the same itself,
# given the setting as a mode; this keeps liblouis tables from needing
# it.

# ------------------------------------------------------------------
# One character as typed (as janet-braille's braille/unicode has it)

(defn- joins-previous?
  "Does cp belong to the character before it: a variation selector, a
  skin tone, the keycap's U+20E3, a tag character?"
  [cp]
  (or (<= 0xFE00 cp 0xFE0F) (<= 0xE0100 cp 0xE01EF)
      (<= 0x1F3FB cp 0x1F3FF) (= cp 0x20E3) (<= 0xE0020 cp 0xE007F)))

(defn- regional? [cp] (<= 0x1F1E6 cp 0x1F1FF))

(defn invisible?
  "Does cp only change the character before it, or have nothing of its
  own to show: a selector, a skin tone, a joiner, a zero-width space or
  no-break, a soft hyphen? A table may leave these out on purpose."
  [cp]
  (or (joins-previous? cp) (index-of cp [0x200B 0x200C 0x200D 0x2060 0xFEFF 0x00AD])))

(defn cluster-end
  "Where the character starting at index i of cps ends, as a reader
  takes it: an emoji with its skin tone or selector, people joined by
  U+200D, a flag's two letters or its tag characters. Exclusive."
  [cps i]
  (def n (length cps))
  (var e (inc i))
  (when (and (regional? (in cps i)) (< e n) (regional? (in cps e)))
    (++ e))
  (var more true)
  (while (and more (< e n))
    (def cp (in cps e))
    (cond
      (joins-previous? cp) (++ e)
      (and (= cp 0x200D) (< (inc e) n)) (+= e 2)
      (set more false)))
  e)

(defn compact
  "The compact form of code points cps, as cells: each ⢥ and then its
  value in three bytes, a cell each (byte | U+2800, a zero byte blank)."
  [cps]
  (def out @[])
  (each cp cps
    (array/push out 0xA5)
    (each shift [16 8 0] (array/push out (band (brshift cp shift) 0xFF))))
  out)

# ------------------------------------------------------------------
# Rewriting liblouis's output

(defn- replacement [mode cps]
  (case mode
    :omit @[]
    :compact (compact cps)
    (if (all invisible? cps) @[] @[0xFF])))

(defn fill
  "liblouis's result r for cps (the text's code points), translated with
  dot-undefined.uti in the list: each character it had no braille for
  (a full cell from a character above U+007F, not itself braille), with
  the rest of its emoji or flag, written as mode says (:mark, :omit,
  :compact) where it stood. :dots, :braille and the position maps
  rewritten, :cursor moved with them (cursor, the code point it was
  asked for). r as it is if there is none."
  [r cps mode &opt cursor]
  (def n (length cps))
  (def old-dots (r :dots))
  (def old-ip (r :input-pos))
  (def unhandled (array/new-filled n false))
  (for k 0 (length old-dots)
    (def src (get old-ip k 0))
    (when (and (= 0xFF (in old-dots k)) (< src n))
      (def cp (in cps src))
      (when (and (> cp 127) (not (<= 0x2800 cp 0x28FF))) (put unhandled src true))))
  # Spans of them, an emoji with what joins it as one
  (def span-of (array/new-filled n nil))
  (def spans @[])
  (var i 0)
  (while (< i n)
    (if (unhandled i)
      (let [e (cluster-end cps i)
            e (do (var k (inc i)) (while (and (< k e) (unhandled k)) (++ k)) k)
            sp [i e]]
        (array/push spans sp)
        (for k i e (put span-of k sp))
        (set i e))
      (++ i)))
  (if (empty? spans)
    r
    (do
      (def cells @[])
      (def ip @[])
      (def done @{})
      # A span's cells give way to its replacement, written once, where
      # its first cell was
      (for k 0 (length old-dots)
        (def src (get old-ip k 0))
        (if-let [sp (get span-of src)]
          (unless (done sp)
            (put done sp true)
            (each c (replacement mode (array/slice cps (sp 0) (sp 1)))
              (array/push cells c) (array/push ip (sp 0))))
          (do (array/push cells (in old-dots k)) (array/push ip src))))
      # Each print character -> its first cell, or the next one's
      (def op (array/new-filled n nil))
      (for k 0 (length ip)
        (def src (in ip k))
        (when (and (< src n) (nil? (in op src))) (put op src k)))
      (var next (length cells))
      (loop [k :down-to [(dec n) 0]]
        (if (nil? (in op k)) (put op k next) (set next (in op k))))
      (def res @{:dots (buffer/from-bytes ;cells)
                 :braille (string/from-bytes ;(mapcat |(let [cp (+ 0x2800 $)]
                                                         [(bor 0xE0 (brshift cp 12))
                                                          (bor 0x80 (band (brshift cp 6) 0x3F))
                                                          (bor 0x80 (band cp 0x3F))])
                                                      cells))
                 :input-pos ip :output-pos op})
      (when (and cursor (r :cursor))
        (put res :cursor (get op (min cursor (dec n)) (length cells))))
      res)))
