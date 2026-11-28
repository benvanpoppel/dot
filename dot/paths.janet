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
