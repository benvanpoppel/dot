# dot/json.janet - reading and writing JSON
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

# JSON, for talking to programs that speak it (interactive fiction
# interpreters through RemGlk, pandoc). Reading and writing are spork's.
#
#   (decode text)        objects become tables with keyword keys, arrays
#                        become arrays; null leaves its key out
#   (decode text :null)  the same, with null as :null
#   (encode value)       tables and structs become objects, arrays and
#                        tuples arrays
#   (splitter)           a function taking chunks of a stream and returning
#                        the complete top-level values seen so far, as text

(import spork/json)

(defn decode
  "Read one JSON value from `text`. null leaves its key out of an
  object, unless `null` is :null, which keeps it as that keyword."
  [text &opt null]
  (json/decode text true (not= null :null)))

(defn encode
  "JSON text for `v`."
  [v]
  (string (json/encode v)))

(defn splitter
  "A function that takes chunks of a stream of JSON values and returns
  an array of the complete values (as text) the chunks have finished."
  []
  (def pending @"")
  (var depth 0)
  (var in-string false)
  (var escaped false)
  (var start nil)
  (var scanned 0)
  (fn [chunk]
    (buffer/push pending chunk)
    (def out @[])
    (var i scanned)
    (def n (length pending))
    (while (< i n)
      (def c (in pending i))
      (cond
        in-string (cond escaped (set escaped false)
                        (= c 92) (set escaped true)
                        (= c 34) (set in-string false))
        (= c 34) (set in-string true)
        (or (= c 123) (= c 91)) (do (when (= depth 0) (set start i)) (++ depth))
        (or (= c 125) (= c 93))
        (do (-- depth)
            (when (= depth 0)
              (array/push out (string/slice pending start (inc i)))
              (set start nil))))
      (++ i))
    # Drop what's been handed out.
    (def keep (or start (if (= depth 0) n 0)))
    (def rest (buffer/slice pending keep))
    (buffer/clear pending)
    (buffer/push pending rest)
    (set start (when start 0))
    (set scanned (length pending))
    out))
