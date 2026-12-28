# dot/charnames.janet - what a character is called, for help/describe-char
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

# Names from Unicode's own lists, as the system has them: UnicodeData.txt
# for each character and emoji/emoji-test.txt for emoji and their
# sequences (Debian and Raspberry Pi OS: the package unicode-data, in
# /usr/share/unicode), or where the setting unicode-data-path says. They
# are read only when a name is first asked for. Without them
# help/describe-char gives code points alone. Each function takes that
# folder, nil for the usual places.

(import ./native)

(def- folders
  "Where systems put Unicode's lists: Debian's unicode-data, Fedora's
  unicode-ucd and unicode-emoji, Arch's unicode-character-database and
  unicode-emoji, Homebrew and other local installs."
  ["/usr/share/unicode" "/usr/share/unicode/ucd" "/usr/share/unicode-data"
   "/usr/local/share/unicode" "/opt/homebrew/share/unicode"])

(defn- find-file [dir & names]
  (var found nil)
  # dir (the setting unicode-data-path), if given, first
  (def dirs (if dir [dir ;folders] folders))
  (loop [d :in dirs f :in names :while (nil? found)]
    (def p (string d "/" f))
    (when (os/stat p) (set found p)))
  found)

(defn available?
  "Has the system Unicode's list of names (in dir, or the usual places)?"
  [&opt dir]
  (truthy? (find-file dir "UnicodeData.txt")))

# ------------------------------------------------------------------
# One character's name

# Per file read: its text, and its ranges
(def- unicode-data @{})
(def- range-lists @{})

(defn- data-file [dir] (find-file dir "UnicodeData.txt"))

(defn- unicode-data-text [file]
  (if file
    (or (unicode-data file)
        (let [text (string "\n" (slurp file))] (put unicode-data file text) text))
    ""))

(def- hangul-l ["G" "GG" "N" "D" "DD" "R" "M" "B" "BB" "S" "SS" "" "J" "JJ" "C" "K" "T" "P" "H"])
(def- hangul-v ["A" "AE" "YA" "YAE" "EO" "E" "YEO" "YE" "O" "WA" "WAE" "OE" "YO" "U" "WEO" "WE" "WI"
                "YU" "EU" "YI" "I"])
(def- hangul-t ["" "G" "GG" "GS" "N" "NJ" "NH" "D" "L" "LG" "LM" "LB" "LS" "LT" "LP" "LH" "M"
                "B" "BS" "S" "SS" "NG" "J" "C" "K" "T" "P" "H"])

(defn- range-name
  "The name of a code point in one of UnicodeData's ranges (CJK
  ideographs, Hangul syllables ...), or nil."
  [file cp]
  (unless (range-lists file)
    (def ranges @[])
    (put range-lists file ranges)
    (def text (unicode-data-text file))
    (var at 0)
    (while (def i (string/find ", First>" text at))
      (def start (inc (last (string/find-all "\n" (string/slice text 0 i)))))
      (def [hex what] (string/split ";" (string/slice text start i)))
      (def j (string/find "\n" text i))
      (def k (string/find "\n" text (inc j)))
      (def last-hex (first (string/split ";" (string/slice text (inc j) k))))
      (array/push ranges [(scan-number hex 16) (scan-number last-hex 16) (string/slice what 1)])
      (set at k)))
  (when-let [[lo hi what] (find (fn [[lo hi]] (<= lo cp hi)) (range-lists file))]
    (cond
      (string/has-prefix? "Hangul Syllable" what)
      (let [s (- cp 0xAC00)]
        (string "HANGUL SYLLABLE " (in hangul-l (div s 588)) (in hangul-v (div (% s 588) 28))
                (in hangul-t (% s 28))))
      (string/has-prefix? "CJK Ideograph" what)
      (string/format "CJK UNIFIED IDEOGRAPH-%04X" cp)
      (string/has-prefix? "Tangut Ideograph" what)
      (string/format "TANGUT IDEOGRAPH-%04X" cp)
      (string/ascii-lower what))))

(defn char-name
  "Unicode's name for code point cp, in lower case (\"latin small letter
  e with acute\"); a control character's old name (\"line feed (lf)\");
  nil if it has none or there's no list (in dir, or the usual places)."
  [cp &opt dir]
  (def file (data-file dir))
  (def text (unicode-data-text file))
  (def i (string/find (string/format "\n%04X;" cp) text))
  (def name
    (if i
      (let [line (string/slice text (inc i) (or (string/find "\n" text (inc i)) -1))
            fields (string/split ";" line)
            name (in fields 1)]
        (cond
          # The first or last of a range (U+AC00): named as the range is
          (or (string/has-suffix? ", First>" name) (string/has-suffix? ", Last>" name))
          (range-name file cp)
          (string/has-prefix? "<" name)
          (let [old (get fields 10 "")] (if (empty? old) (string/slice name 1 -2) old))
          name))
      (when file (range-name file cp))))
  (when name (string/ascii-lower name)))

# ------------------------------------------------------------------
# Emoji, as a whole

# Per file read: emoji -> name, and the longest emoji's length
(def- emoji-tables @{})

(defn- emoji-table [dir]
  (def p (find-file dir "emoji/emoji-test.txt" "emoji-test.txt"))
  (def key (or p :none))
  (unless (emoji-tables key)
    (def emoji-names @{})
    (var longest-emoji 0)
    (when p
      (each line (string/split "\n" (slurp p))
        (unless (or (empty? line) (string/has-prefix? "#" line))
          (when-let [semi (string/find ";" line)
                     hash (string/find "#" line semi)]
            (def cps (map |(scan-number $ 16)
                          (filter |(not (empty? $)) (string/split " " (string/trim (string/slice line 0 semi))))))
            # "# (the emoji) E1.0 grinning face": the name follows the version
            (def note (string/trim (string/slice line (inc hash))))
            (def name (if-let [m (peg/match ~(* (thru (* "E" (some (range "09")) "." (some (range "09")) " ")) (<- (any 1))) note)]
                        (first m) note))
            (when (> (length cps) longest-emoji) (set longest-emoji (length cps)))
            (def k (native/utf8-encode cps))
            (unless (emoji-names k) (put emoji-names k name))))))
    (put emoji-tables key [emoji-names longest-emoji]))
  (emoji-tables key))

(defn describe
  "What is at index i of cps (code points, a line): [start end name],
  end exclusive, name nil where the system has none. An emoji, however
  many characters it takes, by its emoji name (\"thumbs up: medium skin
  tone\"), the line read from its start, longest first, so the cursor
  on a skin tone names the whole; anything else by its own name. Nil
  past the end. dir: where the lists are, nil for the usual places."
  [cps i &opt dir]
  (when (< i (length cps))
    (def [names longest-emoji] (emoji-table dir))
    (defn longest-at [s]
      (var found nil)
      (loop [e :down-to [(min (length cps) (+ s longest-emoji)) (inc s)] :while (nil? found)]
        (when-let [name (names (native/utf8-encode (array/slice cps s e)))]
          (set found [s e name])))
      found)
    (var s 0)
    (var result nil)
    (while (and (nil? result) (<= s i))
      (if-let [hit (longest-at s)]
        (do (when (> (hit 1) i) (set result hit))
          (set s (hit 1)))
        (++ s)))
    (or result [i (inc i) (char-name (in cps i) dir)])))
