# dot/cells.janet - dot patterns, Unicode braille and BRF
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

# Dot patterns, Unicode braille and BRF (North American ASCII braille).
#
# A dot pattern is an integer: bit 0 = dot 1 ... bit 7 = dot 8.

(def dots-7-8 "Dots 7 and 8 together, as a dot pattern: the cursor and region mark." 0xC0)

(defn dots
  "Dot pattern from a string of dot numbers: (dots \"145\") -> 0x19."
  [s]
  (var m 0)
  (each c s
    (def d (- c (chr "0")))
    (assert (<= 1 d 8) (string "bad dot number in " s))
    (set m (bor m (blshift 1 (dec d)))))
  m)

(defn dots->string
  "Dot numbers for a pattern: 0x19 -> \"145\"; 0 -> \"0\"."
  [m]
  (def out @"")
  (for d 0 8
    (when (not= 0 (band m (blshift 1 d)))
      (buffer/push out (string (inc d)))))
  (if (empty? out) "0" (string out)))

(defn cell->cp "Unicode braille code point for a pattern." [m] (+ 0x2800 (band m 0xFF)))
(defn cp->cell "Pattern for a Unicode braille code point, or nil." [cp]
  (when (<= 0x2800 cp 0x28FF) (- cp 0x2800)))
(defn braille-cp? "Whether code point `cp` is a Unicode braille pattern." [cp] (<= 0x2800 cp 0x28FF))
(defn blank? "True for print space or blank braille cell." [cp]
  (or (= cp 32) (= cp 9) (= cp 0x2800)))

# North American braille ASCII: index = 6-dot pattern, value = character.
(def- brf-chars " A1B'K2L@CIF/MSP\"E3H9O6R^DJG>NTQ,*5<-U8V.%[$+X!&;:4\\0Z7(_?W]#Y)=")

(def- brf-to-dots
  (do
    (def t @{})
    (for i 0 64
      (def c (in brf-chars i))
      (put t c i)
      # Lower case letters are accepted too.
      (when (<= (chr "A") c (chr "Z")) (put t (+ c 32) i)))
    t))

(defn brf->cell "Pattern for a BRF character (unknown -> blank)." [c]
  (get brf-to-dots c 0))

(defn cell->brf "BRF character for a pattern (dots 7 and 8 are dropped)." [m]
  (in brf-chars (band m 0x3F)))
