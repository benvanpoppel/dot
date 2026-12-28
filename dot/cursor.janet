# dot/cursor.janet - moving the cursor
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
(import ./render)
(import ./editor)
(import ./modes)
(import ./buffer)
(import ./editing)
(import ./command :prefix "" :only [defcommand])
(import ./editor :prefix "" :only [editor])

# ------------------------------------------------------------------
# Motion

(defmacro- defmotion [name docstring f]
  ~(defcommand ,name ,docstring :repeat []
     (editor/commit-composition)
     (,f (buffer/current))))

(defmotion previous-character "Move back one character." text/char-backward)

(defmotion next-character "Move forward one character." text/char-forward)

(defmotion previous-paragraph "Move to the start of this or the previous paragraph." text/paragraph-backward)

(defmotion next-paragraph "Move to the start of the next paragraph." text/paragraph-forward)

(defcommand beginning-of-buffer "Move to the start of the buffer." []
  (editor/commit-composition)
  (text/goto (buffer/current) [0 0]))

(defcommand end-of-buffer "Move to the end of the buffer." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def l (dec (text/line-count buf)))
  (text/goto buf [l (text/line-length buf l)]))

(defn- text-width
  "Cells the buffer's text gets on the line (the display less status cells)."
  []
  (def ed (editor))
  (get-in ed [:frame :width] ((editor/display) :width)))

(defcommand to-route "Move the cursor to the routed cell." []
  (editor/commit-composition)
  (when-let [p (editing/route-pos)]
    (text/goto (buffer/current) p)))

(defn display-line-move
  "Move to the start of the next or previous display line. Returns false
  at either end of the buffer."
  [dir]
  (editor/commit-composition)
  (def buf (buffer/current))
  (def f (if (= dir :forward) render/next-display-line render/previous-display-line))
  (if-let [p (f buf (text/point buf) (text-width))]
    (do (text/goto buf p) true)
    false))

(defcommand next-line
  "Move to the next line: the next display line when paragraphs are
  reflowed, the next line of text when lines matter (the wrap setting)." :repeat []
  (if (= :reflow (render/wrap-mode (buffer/current)))
    (display-line-move :forward)
    (do (editor/commit-composition) (text/line-forward (buffer/current)))))

(defcommand previous-line
  "Move to the previous line: the previous display line when paragraphs
  are reflowed, the previous line of text when lines matter." :repeat []
  (if (= :reflow (render/wrap-mode (buffer/current)))
    (display-line-move :backward)
    (do (editor/commit-composition) (text/line-backward (buffer/current)))))

(defn- line-ends
  "Where the line the cursor is on starts and ends, a line being what
  cursor/next-line moves by. What's typed in an input area (a shell's, a
  story's) starts after its prompt."
  []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def here (text/point buf))
  (def [l _] here)
  (def [start end] (if (= :reflow (render/wrap-mode buf))
                     (render/display-line-ends buf here (text-width))
                     [[l 0] [l (text/line-length buf l)]]))
  (def input (buf :input-start))
  [(if (and input (text/pos< start input) (not (text/pos< here input))) input start) end])

(defcommand beginning-of-line
  "Move to the start of the line: the display line when paragraphs are
  reflowed, the line of text when lines matter (the wrap setting)." []
  (text/goto (buffer/current) (first (line-ends))))

(defcommand end-of-line
  "Move to the end of the line: the display line when paragraphs are
  reflowed, the line of text when lines matter (the wrap setting)." []
  (text/goto (buffer/current) (last (line-ends))))

# ------------------------------------------------------------------
# Jumps

(defcommand to-line "Go to a line: the numeric argument, or ask."
  [(l :number "line")]
  (text/goto (buffer/current) [(dec l) 0]))

(defcommand to-position
  "Go to a character position in the buffer, counting from 1: the
  numeric argument, or ask." [(pos :number "position")]
  (def buf (buffer/current))
  (var left (dec pos))
  (var l 0)
  (while (and (< l (dec (text/line-count buf))) (> left (text/line-length buf l)))
    (-= left (inc (text/line-length buf l)))
    (++ l))
  (text/goto buf [l (max 0 left)]))

(defcommand to-mark "Swap the cursor and the mark." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def m (buf :mark))
  (unless m (error "no mark set"))
  (put buf :mark (text/point buf))
  (text/goto buf m))

(defn- move-heading [dir]
  (def f (editing/syntax-fn (buffer/current) :move-heading))
  (unless f (error (string (modes/title-of ((buffer/current) :mode)) " mode has no headings")))
  (f dir))

(defcommand next-heading "Move to the next heading." :repeat [] (move-heading 1))

(defcommand previous-heading "Move to this heading, or the one before." :repeat [] (move-heading -1))

(defcommand next-word "Move to the next word." :repeat []
  (editor/commit-composition)
  (text/word-forward (buffer/current)))

(defcommand previous-word "Move to the previous word." :repeat []
  (editor/commit-composition)
  (text/word-backward (buffer/current)))
