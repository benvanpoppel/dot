# dot/position.janet - saying where the cursor is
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

(import ./text)
(import ./buffer)
(import ./command :prefix "" :only [defcommand])
(import ./editor :prefix "" :only [message])

(defn- of-text [what k n] (string what " " k " of " n))

(defcommand line "Say which line the cursor is on, and how many there are." []
  (def buf (buffer/current))
  (message (of-text "line" (inc (text/whole-line buf)) (length (text/whole-lines buf)))))

(defcommand column "Say which column the cursor is in, and how long the line is." []
  (def buf (buffer/current))
  (message (of-text "column" (inc (buf :col)) (text/line-length buf (buf :line)))))

(defcommand percent
  "Say how far into the buffer the cursor is, in characters: into the
  narrowed part, if it's narrowed." []
  (def buf (buffer/current))
  (message (of-text "character" (inc (text/offset-of buf (text/point buf))) (text/size buf))))

(defcommand whole-percent
  "Say how far into the buffer the cursor is, in characters, counting
  the whole of it, whatever it's narrowed to." []
  (def buf (buffer/current))
  (message (string (of-text "character" (inc (text/offset-of buf (text/point buf) true)) (text/size buf true))
                      (if (text/narrowed? buf) " in all" ""))))
