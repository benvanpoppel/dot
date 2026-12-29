# dot/paths.janet - file paths, and Dot's own folder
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

# File paths: the few things Dot wants that spork/path doesn't have as
# they are. For the rest (path/join, path/basename...) use spork/path.

(import spork/path)
(import ./hooks)

(hooks/later native native/utf8-encode)
(hooks/later text text/line-at)

(defn dot-home
  "Where your Dot files are: $DOT_HOME, else ~/.dot.d."
  []
  (or (os/getenv "DOT_HOME") (string (os/getenv "HOME" ".") "/.dot.d")))

(defn expand-home
  "Turn a leading ~ into the home folder."
  [p]
  (if (string/has-prefix? "~" p)
    (string (os/getenv "HOME" "") (string/slice p 1))
    p))

(defn absolute
  "A path as an absolute one: ~ expanded, the current folder put before
  a relative one, and . and .. worked out."
  [p]
  (def full (path/abspath (expand-home p)))
  # No trailing slash, except on the root.
  (if (and (> (length full) 1) (string/has-suffix? "/" full)) (string/slice full 0 -2) full))

(defn folder-of
  "The folder a path is in, without a trailing slash: /a/b for /a/b/c,
  / for /a, . for a bare name."
  [p]
  (def d (path/dirname p))
  (cond (= d "/") "/"
        (= d "./") "."
        (string/slice d 0 -2)))

(defn extension
  "A file name's extension, in lower case and without the dot: docx for
  Notes.DOCX; the empty string if it has none."
  [p]
  (def e (path/ext (path/basename p)))
  (if (and e (not= e (path/basename p))) (string/ascii-lower (string/slice e 1)) ""))

(defn stem
  "A path without its file name's extension: /a/notes for /a/notes.txt."
  [p]
  (def e (path/ext (path/basename p)))
  (if (and e (not= e (path/basename p))) (string/slice p 0 (- (length p) (length e))) p))

(defn typed
  "The path meant by what was typed after a folder already there: a
  second start (// or /~/) begins again from the root or the home
  folder, so the folder needn't be deleted first."
  [text]
  (var s (string/trim text))
  (when-let [i (last (string/find-all "//" s))] (set s (string/slice s (inc i))))
  (when-let [i (last (string/find-all "/~/" s))] (set s (string/slice s (inc i))))
  (expand-home s))

(defn completer
  "Paths that extend `text`; folders end in /. A leading ~ is kept."
  [text]
  (def slash (last (string/find-all "/" text)))
  (def dir-part (if slash (string/slice text 0 (inc slash)) ""))
  # What was typed may start again part way (// or /~/): look where
  # that leads, but offer the text as it was typed, carried on.
  (def real (typed dir-part))
  (def dir (if (empty? real) "." real))
  (def entries (or (try (os/dir dir) ([_] nil)) @[]))
  (def full |(string (if (= dir ".") "" real) $))
  (map |(string dir-part $ (if (= :directory (os/stat (full $) :mode)) "/" ""))
       (filter |(or (string/has-prefix? "." (string/slice text (length dir-part)))
                    (not (string/has-prefix? "." $)))
               entries)))

(defn short-home
  "A path with the home folder written ~."
  [p]
  (def home (os/getenv "HOME" ""))
  (cond (empty? home) p
        (= p home) "~"
        (string/has-prefix? (string home "/") p) (string "~" (string/slice p (length home)))
        p))

(def dot-root
  "The folder Dot itself is in."
  (let [here (os/realpath (dyn :current-file))]
    (folder-of (folder-of here))))

(defn janet-command
  "The command line that runs Janet `script` with `args` as a program
  of its own: the dot command's --janet when Dot runs as that, else
  janet."
  [script & args]
  [;(or (dyn :dot/janet-command) [(or (dyn :executable) "janet")]) script ;args])

(defn doc-file
  "Where Dot's document `name` is: in doc/ beside its source, in its
  repository or where make install puts it. Nil if it isn't there."
  [name]
  (find os/stat [(string dot-root "/doc/" name)]))

(defn at-cursor
  "The file name under or just before the cursor in `buf`, or nil: the
  run of characters around it that aren't blanks, quotes or brackets,
  less any punctuation ending it."
  [buf]
  (def line (text/line-at buf (buf :line)))
  (def stops (string/bytes " \t\"'`()[]{}<>,;"))
  (def ok? |(not (index-of $ stops)))
  (var a (min (buf :col) (length line)))
  (var z a)
  (while (and (> a 0) (ok? (in line (dec a)))) (-- a))
  (while (and (< z (length line)) (ok? (in line z))) (++ z))
  (def text (string/trimr (native/utf8-encode (array/slice line a z)) ".:!?"))
  (unless (empty? text) text))

(defn place-named
  "[path line col] for text naming a file, maybe with :line and
  :column after it as compilers, tests and grep write them
  (dot/tags.janet:12:5); line and col count from 0 and may be nil. A
  path not starting / or ~ is from `folder`. Nil if no such file."
  [folder text]
  (def parts (string/split ":" text))
  (defn whole [p] (if (or (string/has-prefix? "/" p) (string/has-prefix? "~" p))
                    (absolute p)
                    (absolute (string folder "/" p))))
  (defn number-at [i] (when-let [v (scan-number (get parts i ""))]
                        (when (and (= v (math/floor v)) (>= v 1)) (dec v))))
  (var found nil)
  (loop [k :down-to [(length parts) 1] :until found]
    (def p (whole (string/join (array/slice parts 0 k) ":")))
    (when (and (not (empty? (get parts 0))) (os/stat p))
      (def line (number-at k))
      (set found [p line (when line (number-at (inc k)))])))
  found)
