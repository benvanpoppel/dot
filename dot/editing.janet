# dot/editing.janet - editing commands: moving, typing, lines and
# brackets, the copy ring, search and replace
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

# Dot's editing commands: moving, jumping, typing, lines and brackets,
# the mark and the copy ring, incremental search.

(import ./native :as n)
(import spork/path)
(import spork/sh)
(import ./paths :prefix "" :export true)
(import ./cells)
(import ./buffer :as b)
(import ./render :as r)
(import ./tables)
(import ./formats :as f)
(import ./regexp :as rx)
(import ./editor :prefix "" :export true)
(import ./modes :prefix "" :export true)

# ------------------------------------------------------------------
# Motion

(defmacro- defmotion [name docstring f]
  ~(defcommand ,name ,docstring :repeat [ed]
     (commit-composition ed)
     (,f (current ed))))

(defmotion previous-character "Move back one character." b/char-backward)
(defmotion next-character "Move forward one character." b/char-forward)
(defmotion previous-paragraph "Move to the start of this or the previous paragraph." b/paragraph-backward)
(defmotion next-paragraph "Move to the start of the next paragraph." b/paragraph-forward)

(defcommand beginning-of-buffer "Move to the start of the buffer." [ed]
  (commit-composition ed)
  (b/goto (current ed) [0 0]))

(defcommand end-of-buffer "Move to the end of the buffer." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (def l (dec (b/line-count buf)))
  (b/goto buf [l (b/line-length buf l)]))

(defn- text-width
  "Cells the buffer's text gets on the line (the display less status cells)."
  [ed]
  (get-in ed [:frame :width] ((ed :display) :width)))

(defn route-pos
  "The position of the text under the routing key just pressed, or nil."
  [ed]
  (def frame (ed :frame))
  (when (and frame (frame :positions))
    # Routing keys over status cells (on the left) do nothing.
    (def cell (- (get-in ed [:event :cell]) (get ed :text-offset 0)))
    (when (>= cell 0) (r/route->pos frame cell))))

(defcommand route-cursor "Move the cursor to the routed cell." [ed]
  (commit-composition ed)
  (when-let [p (route-pos ed)]
    (b/goto (current ed) p)))

(defn- display-line-move
  "Move to the start of the next or previous display line. Returns false
  at either end of the buffer."
  [ed dir]
  (commit-composition ed)
  (def buf (current ed))
  (def f (if (= dir :forward) r/next-display-line r/previous-display-line))
  (if-let [p (f buf (b/point buf) (text-width ed))]
    (do (b/goto buf p) true)
    false))

(defcommand pan-forward "Show the next display line." :repeat [ed] (display-line-move ed :forward))
(defcommand pan-backward "Show the previous display line." :repeat [ed] (display-line-move ed :backward))

(defcommand next-line
  "Move to the next line: the next display line when paragraphs are
  reflowed, the next line of text when lines matter (the wrap setting)." :repeat [ed]
  (if (= :reflow (r/wrap-mode (current ed)))
    (display-line-move ed :forward)
    (do (commit-composition ed) (b/line-forward (current ed)))))

(defcommand previous-line
  "Move to the previous line: the previous display line when paragraphs
  are reflowed, the previous line of text when lines matter." :repeat [ed]
  (if (= :reflow (r/wrap-mode (current ed)))
    (display-line-move ed :backward)
    (do (commit-composition ed) (b/line-backward (current ed)))))

(defn- line-ends
  "Where the line the cursor is on starts and ends, a line being what
  next-line moves by. What's typed in an input area (a shell's, a
  story's) starts after its prompt."
  [ed]
  (commit-composition ed)
  (def buf (current ed))
  (def here (b/point buf))
  (def [l _] here)
  (def [start end] (if (= :reflow (r/wrap-mode buf))
                     (r/display-line-ends buf here (text-width ed))
                     [[l 0] [l (b/line-length buf l)]]))
  (def input (buf :input-start))
  [(if (and input (b/pos< start input) (not (b/pos< here input))) input start) end])

(defcommand beginning-of-line
  "Move to the start of the line: the display line when paragraphs are
  reflowed, the line of text when lines matter (the wrap setting)." [ed]
  (b/goto (current ed) (first (line-ends ed))))

(defcommand end-of-line
  "Move to the end of the line: the display line when paragraphs are
  reflowed, the line of text when lines matter (the wrap setting)." [ed]
  (b/goto (current ed) (last (line-ends ed))))

# ------------------------------------------------------------------
# Jumps

(defcommand jump-to-line "Go to a line: the numeric argument, or ask."
  [ed (l :number "line")]
  (b/goto (current ed) [(dec l) 0]))

(defcommand jump-to-position
  "Go to a character position in the buffer, counting from 1: the
  numeric argument, or ask." [ed (pos :number "position")]
  (def buf (current ed))
  (var left (dec pos))
  (var l 0)
  (while (and (< l (dec (b/line-count buf))) (> left (b/line-length buf l)))
    (-= left (inc (b/line-length buf l)))
    (++ l))
  (b/goto buf [l (max 0 left)]))

(defcommand jump-to-mark "Swap the cursor and the mark." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (def m (buf :mark))
  (unless m (error "no mark set"))
  (put buf :mark (b/point buf))
  (b/goto buf m))

# ------------------------------------------------------------------
# Editing

(defcommand backspace "Delete the cell being composed, or the character before the cursor." :repeat [ed]
  (def buf (current ed))
  (if (empty? (buf :composition))
    (b/delete-backward buf)
    (array/pop (buf :composition))))

(defcommand delete "Delete the character at the cursor." :repeat [ed]
  (commit-composition ed)
  (b/delete-forward (current ed)))

(defcommand delete-blank-lines
  "On a blank line, delete the blank lines around it but one (or that one,
  if it's alone); on a line with text, delete the blank lines after it." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (defn blank? [l] (and (< -1 l (b/line-count buf))
                        (all |(or (= $ 32) (= $ 9) (= $ 0x2800)) (b/line-at buf l))))
  (def here (buf :line))
  (def [first-blank last-blank]
    (if (blank? here)
      (do (var a here) (while (blank? (dec a)) (-- a))
          (var z here) (while (blank? (inc z)) (++ z))
          # One kept, unless it was alone.
          (if (= a z) [a z] [(inc a) z]))
      (do (var z here) (while (blank? (inc z)) (++ z))
          [(inc here) z])))
  (when (> first-blank last-blank) (error "no blank lines here"))
  (def n (inc (- last-blank first-blank)))
  # From the end of the line before them to the end of the last.
  (if (> first-blank 0)
    (b/delete-range buf [(dec first-blank) (b/line-length buf (dec first-blank))]
                    [last-blank (b/line-length buf last-blank)])
    (b/delete-range buf [0 0] [(min (inc last-blank) (dec (b/line-count buf))) 0]))
  (b/goto buf [(min (max 0 (dec first-blank)) (dec (b/line-count buf))) 0])
  (message ed (if (= n 1) "1 blank line deleted" (string n " blank lines deleted"))))

(defcommand newline "Start a new line." :repeat [ed]
  (commit-composition ed)
  (b/insert (current ed) [10]))

# In braille, dots 7 and 8 alone are cells like any other. While they
# are backspace and return (require-chord-for-backspace off), the chords
# type them instead.
(defn- chord-types-dot? [buf]
  (and (f/braille-canonical? buf)
       (not (setting buf :require-chord-for-backspace))))

(defcommand chord-7
  "Backspace; in a braille buffer where dot 7 alone is backspace
  (require-chord-for-backspace off), type dot 7." :repeat [ed]
  (if (chord-types-dot? (current ed))
    (self-insert ed (cells/dots "7"))
    (call-command ed :backspace)))

(defcommand chord-8
  "New line; in a braille buffer where dot 8 alone is return
  (require-chord-for-backspace off), type dot 8." :repeat [ed]
  (if (chord-types-dot? (current ed))
    (self-insert ed (cells/dots "8"))
    (call-command ed :newline)))

# ------------------------------------------------------------------
# Lines and brackets
#
# What a mode knows of its text's structure is in mode-syntax (see
# modes.janet), from defmode's :syntax.

(defn- syntax-fn [buf key]
  (some |(get-in mode-syntax [$ key]) (mode-chain (buf :mode))))

(defn- move-heading [ed dir]
  (def f (syntax-fn (current ed) :move-heading))
  (unless f (error (string (mode-title ((current ed) :mode)) " mode has no headings")))
  (f ed dir))

(defcommand next-heading "Move to the next heading." :repeat [ed] (move-heading ed 1))
(defcommand previous-heading "Move to this heading, or the one before." :repeat [ed] (move-heading ed -1))

(def open-brackets "Opening brackets and what closes each, as code points." {40 41 91 93 123 125})   # ( ) [ ] { }
(def close-brackets "Closing brackets, as code points." {41 true 93 true 125 true})
(def- quote-marks {39 true 126 true 44 true 59 true 64 true 124 true})   # ' ~ , ; @ |

(defn- first-text-col
  "The column of the first character of line `l` that isn't blank."
  [buf l]
  (def line (b/line-at buf l))
  (or (find-index |(not (cells/blank? $)) line) (length line)))

(defn- text-end-col
  "The column just after the last character of line `l` that isn't blank."
  [buf l]
  (def line (b/line-at buf l))
  (var c (length line))
  (while (and (> c 0) (cells/blank? (in line (dec c)))) (-- c))
  c)

(defn join-line
  "Join line `l` to the one before it, as delete-indentation does: the
  line break and the blanks around it become one space - or none at
  the start or end of a line, after an opening bracket or before a
  closing one. Leaves the cursor at the join."
  [buf l]
  (when (or (< l 1) (>= l (b/line-count buf))) (error "no line to join"))
  (def at [(dec l) (text-end-col buf (dec l))])
  (b/delete-range buf at [l (first-text-col buf l)])
  (def line (b/line-at buf (first at)))
  (def col (last at))
  (def before (when (> col 0) (in line (dec col))))
  (def after (get line col))
  (unless (or (nil? before) (nil? after) (close-brackets after) (open-brackets before)
              (and (quote-marks before) (index-of :program (mode-chain (buf :mode)))))
    (b/goto buf at)
    (b/insert-string buf (f/separator buf)))
  (b/goto buf at))

(defcommand delete-indentation
  "Join this line to the one before, leaving one space where they meet
  (none after an opening bracket or before a closing one). With a
  numeric argument, join the next line to this one." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (def l (if (ed :arg) (inc (buf :line)) (buf :line)))
  (when (< l 1) (error "this is the first line"))
  (when (>= l (b/line-count buf)) (error "this is the last line"))
  (join-line buf l))

(defn line-indentation
  "The column line `l` should start in: what its mode says, else the
  same as the nearest line above with text."
  [buf l]
  (if-let [f (syntax-fn buf :indent)]
    (f buf l)
    (do (var k (dec l))
        (while (and (>= k 0) (= (first-text-col buf k) (b/line-length buf k))) (-- k))
        (if (>= k 0) (first-text-col buf k) 0))))

(defn indent-line-to
  "Make line `l` start in column `col`, keeping the cursor on its text."
  [buf l col]
  (def have (first-text-col buf l))
  (def [cl cc] (b/point buf))
  (unless (= have col)
    (when (> have 0) (b/delete-range buf [l 0] [l have]))
    (b/goto buf [l 0])
    (b/insert-string buf (string/repeat (f/separator buf) col)))
  (b/goto buf (if (= cl l) [l (max col (+ cc (- col have)))] [cl cc])))

(defcommand indent-line "Indent this line as its mode says it should be." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (when-let [col (line-indentation buf (buf :line))]
    (indent-line-to buf (buf :line) col)))

(defn- print-only [buf what]
  (when (f/braille-canonical? buf) (error (string what " is for print buffers"))))

(defn- next-close
  "Where the bracket closing the text around `pos` is: the mode's
  answer, else the first closing bracket after `pos` that nothing
  before it opened."
  [buf pos]
  (if-let [f (syntax-fn buf :close)]
    (f buf pos)
    (do
      (var depth 0)
      (var found nil)
      (var [l c] pos)
      (while (and (nil? found) (< l (b/line-count buf)))
        (def line (b/line-at buf l))
        (while (and (nil? found) (< c (length line)))
          (def ch (in line c))
          (cond (open-brackets ch) (++ depth)
                (close-brackets ch) (if (= depth 0) (set found [l c]) (-- depth)))
          (++ c))
        (++ l)
        (set c 0))
      found)))

(defn- word-end [buf [l c]]
  (def line (b/line-at buf l))
  (var k c)
  (while (and (< k (length line)) (cells/blank? (in line k))) (++ k))
  (while (and (< k (length line)) (not (cells/blank? (in line k)))) (++ k))
  [l k])

(defcommand insert-parentheses
  "Put ( and ) around the cursor, with the cursor between them. With a
  numeric argument, put them around that many expressions after the
  cursor (words, where the mode has no expressions). A space is added
  before or after if they would otherwise run into a word." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (print-only buf "insert-parentheses")
  (def n (ed :arg))
  (def start (b/point buf))
  (var end start)
  (when n
    (def step (or (syntax-fn buf :expression-end) word-end))
    (repeat n
      (def e (step buf end))
      (unless (and e (b/pos< end e)) (error "not that many expressions after the cursor"))
      (set end e)))
  (def space (f/separator buf))
  (def after (get (b/line-at buf (first end)) (last end)))
  (def before (when (> (last start) 0) (in (b/line-at buf (first start)) (dec (last start)))))
  (b/goto buf end)
  (b/insert-string buf (string ")" (if (and after (not (cells/blank? after)) (not (close-brackets after))) space "")))
  (b/goto buf start)
  (b/insert-string buf (string (if (and before (not (cells/blank? before)) (not (open-brackets before))
                                        (not (quote-marks before)))
                                 space "")
                               "(")))

(defcommand move-past-close-and-reindent
  "Move past the next closing bracket, bringing it up to the text
  before it if it was on a line of its own, then start a new, indented
  line." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (print-only buf "move-past-close-and-reindent")
  (var close (next-close buf (b/point buf)))
  (unless close (error "no closing bracket after the cursor"))
  (def comment? (or (syntax-fn buf :comment-line?) (fn [buf l] false)))
  # A bracket alone at the start of its line joins the line before,
  # unless that would put it in a comment.
  (while (and (> (first close) 0)
              (= (last close) (first-text-col buf (first close)))
              (not (comment? buf (dec (first close)))))
    (join-line buf (first close))
    (set close (b/point buf)))
  (b/goto buf [(first close) (inc (last close))])
  (b/insert buf [10])
  (def l (buf :line))
  (when-let [col (line-indentation buf l)]
    (indent-line-to buf l col))
  (b/goto buf [l (first-text-col buf l)]))

(defcommand undo "Undo the last change." :repeat [ed]
  (def buf (current ed))
  (if (empty? (buf :composition))
    (unless (b/undo buf) (error "nothing to undo"))
    (array/clear (buf :composition))))

(defcommand redo "Redo the last change undone." :repeat [ed]
  (commit-composition ed)
  (unless (b/redo (current ed)) (error "nothing to redo")))

(defcommand universal-argument
  "Give the next command a number: 4, or 16 if pressed twice, or type
  digits (with or without the number sign)." [ed]
  (var n nil)
  (var mult 4)
  (def digit-of {"1" 1 "12" 2 "14" 3 "145" 4 "15" 5 "124" 6 "1245" 7 "125" 8 "24" 9 "245" 0})
  (var done false)
  (while (not done)
    (def ev (read-key ed (fn [ed width blink] (show-text ed (string "times " (or n mult)) width))))
    (def m (ev :dots))
    (def d (get digit-of (cells/dots->string m)))
    (cond
      (and (= (ev :kind) :chord) (= m (cells/dots "136")) (nil? n)) (*= mult 4)
      (cancel? ev) (cancelled)
      (and (= (ev :kind) :dots) (= m (cells/dots "3456"))) nil   # number sign
      (and (= (ev :kind) :dots) (= m (cells/dots "7")) n)
      (set n (if (< n 10) nil (div n 10)))
      (and (= (ev :kind) :dots) d) (set n (+ (* 10 (or n 0)) d))
      (do (put ed :replay ev) (set done true))))
  (put ed :arg (or n mult))
  (put ed :keep-arg true))

# ------------------------------------------------------------------
# Mark, region and copy ring
#
# The ring has a pointer. spc+p pastes the entry at the pointer;
# spc+12347 and spc+12348 move it to older or newer entries and paste
# that instead, replacing what was just pasted if the previous command
# was a paste.

(defcommand narrow-to-region
  "Show only the region, until widen: every command then works within it,
  and saving still writes the whole. Narrowed already, narrow further." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (unless (buf :mark) (error "no region"))
  # Buffers whose lines Dot manages itself (a folded document, a story or
  # a conversation taking input at its end) aren't narrowed.
  (when (or (buf :whole) (buf :input-start)) (error "this buffer can't be narrowed"))
  (b/narrow buf (buf :mark) (b/point buf))
  (message ed "narrowed"))

(defcommand widen "Show the whole buffer again, after narrow-to-region." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (unless (b/narrowed? buf) (error "not narrowed"))
  (b/widen buf)
  (message ed "widened"))

(defn- of-text [what k n] (string what " " k " of " n))

(defcommand info-line "Say which line the cursor is on, and how many there are." [ed]
  (def buf (current ed))
  (message ed (of-text "line" (inc (b/whole-line buf)) (length (b/whole-lines buf)))))

(defcommand info-column "Say which column the cursor is in, and how long the line is." [ed]
  (def buf (current ed))
  (message ed (of-text "column" (inc (buf :col)) (b/line-length buf (buf :line)))))

(defcommand info-position
  "Say how far into the buffer the cursor is, in characters: into the
  narrowed part, if it's narrowed." [ed]
  (def buf (current ed))
  (message ed (of-text "character" (inc (b/offset-of buf (b/point buf))) (b/size buf))))

(defcommand info-whole-position
  "Say how far into the buffer the cursor is, in characters, counting
  the whole of it, whatever it's narrowed to." [ed]
  (def buf (current ed))
  (message ed (string (of-text "character" (inc (b/offset-of buf (b/point buf) true)) (b/size buf true))
                      (if (b/narrowed? buf) " in all" ""))))

(defcommand set-mark-at-route "Set the mark at the routed cell." [ed]
  (commit-composition ed)
  (when-let [p (route-pos ed)]
    (put (current ed) :mark p)
    (message ed "mark set")))

(defcommand set-mark
  "Set the mark at the cursor. If there was a mark already, pressing
  again straight away swaps the cursor and that mark instead: the
  region is as it was, with the cursor at its other end. Each further
  press swaps them back and forth." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (def again (= (ed :last-command) :set-mark))
  (cond
    # The second press: the mark this command just replaced comes back
    # as the cursor, and the cursor's place becomes the mark.
    (and again (buf :mark-before))
    (let [old (buf :mark-before)]
      (put buf :mark-before nil)
      (put buf :mark (b/point buf))
      (b/goto buf old)
      (put buf :swapping true)
      (message ed "cursor and mark swapped"))
    (and again (buf :swapping) (buf :mark))
    (let [here (b/point buf)]
      (b/goto buf (buf :mark))
      (put buf :mark here)
      (message ed "cursor and mark swapped"))
    (do (put buf :mark-before (buf :mark))
        (put buf :swapping nil)
        (put buf :mark (b/point buf))
        (message ed "mark set"))))

(defcommand mark-whole-buffer
  "Make the whole buffer the region: the cursor at its start, the mark
  at its end." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (def end (dec (b/line-count buf)))
  (put buf :mark [end (b/line-length buf end)])
  (b/goto buf [0 0])
  (message ed "whole buffer marked"))

(defn- region [ed]
  (def buf (current ed))
  (unless (buf :mark) (error "no mark set"))
  [(buf :mark) (b/point buf)])

(defn- note-source
  "Remember if ring entry `cps` came from a braille buffer. Print can
  hold braille characters of its own, which a paste must leave alone,
  so the characters alone can't say."
  [ed cps from-braille]
  (when from-braille
    (unless (ed :ring-braille) (put ed :ring-braille @{}))
    (put (ed :ring-braille) cps true)))

(defn ring-push
  "Put code points `cps` at the front of the copy ring, as copy does."
  [ed cps]
  (note-source ed cps (f/braille-canonical? (current ed)))
  (array/insert (ed :copy-ring) 0 cps)
  (put ed :ring-index 0))

(defn- braille-cp? [c] (<= 0x2800 c 0x28FF))

(defn read-braille
  "Code points `cps` with each run of braille read as print with `buf`'s
  input table. Blanks at a run's ends are kept as spaces, whatever the
  table does with them; line breaks are kept."
  [buf cps]
  (def out @[])
  (def n (length cps))
  (var i 0)
  (while (< i n)
    (if (braille-cp? (in cps i))
      (do
        (var j i)
        (while (and (< j n) (braille-cp? (in cps j))) (++ j))
        (var s i)
        (var e j)
        (while (and (< s e) (= 0x2800 (in cps s))) (++ s))
        (while (and (< s e) (= 0x2800 (in cps (dec e)))) (-- e))
        (repeat (- s i) (array/push out 32))
        (when (< s e)
          (array/concat out (n/utf8-decode
                              (get (n/louis-back-translate (b/table-for buf :in)
                                                           (n/utf8-encode (array/slice cps s e)))
                                   :text ""))))
        (repeat (- j e) (array/push out 32))
        (set i j))
      (do (array/push out (in cps i)) (++ i))))
  out)

(defcommand copy "Copy the region to the copy ring." [ed]
  (commit-composition ed)
  (def [a z] (region ed))
  (ring-push ed (b/slice-range (current ed) a z))
  (put (current ed) :mark nil)
  (message ed "copied"))

(defcommand cut "Cut the region to the copy ring." [ed]
  (commit-composition ed)
  (def [a z] (region ed))
  (def buf (current ed))
  (ring-push ed (b/delete-range buf a z))
  (put buf :mark nil))

(defn- cut-line
  "Cut the cursor's line of text, its line break with it, to the copy
  ring, and go to the line before (`dir` -1) or the one that followed
  (1). Lines cut one after another with the same command are one entry
  in the ring, in the order they were in the buffer."
  [ed dir name]
  (commit-composition ed)
  (def buf (current ed))
  (def l (buf :line))
  (def end (dec (b/line-count buf)))
  (def gone
    (cond
      (< l end) (b/delete-range buf [l 0] [(inc l) 0])
      # The last line: its break is the one before it.
      (> l 0) (let [cps (b/delete-range buf [(dec l) (b/line-length buf (dec l))] [l (b/line-length buf l)])]
                (array/concat (array/slice cps 1) @[10]))
      (array/concat (b/delete-range buf [0 0] [0 (b/line-length buf 0)]) @[10])))
  (put buf :mark nil)
  (def ring (ed :copy-ring))
  (if (and (= (ed :last-command) name) (not (empty? ring)))
    (let [before (first ring)
          joined (if (> dir 0) (array/concat (array/slice before) gone)
                               (array/concat gone before))]
      (note-source ed joined (or (get-in ed [:ring-braille before])
                                 (f/braille-canonical? buf)))
      (put ring 0 joined)
      (put ed :ring-index 0))
    (ring-push ed gone))
  (def last-line (dec (b/line-count buf)))
  (b/goto buf [(max 0 (min last-line (if (< dir 0) (dec l) l))) 0]))

(defcommand cut-line-up
  "Cut this line to the copy ring and go to the line before it. Again
  straight away adds that line to the same cut." [ed]
  (cut-line ed -1 :cut-line-up))

(defcommand cut-line-down
  "Cut this line to the copy ring and go to the line after it. Again
  straight away adds that line to the same cut." [ed]
  (cut-line ed 1 :cut-line-down))

(def- paste-commands [:paste :paste-older :paste-newer])

(defn- paste-at-pointer [ed]
  (commit-composition ed)
  (def ring (ed :copy-ring))
  (when (empty? ring) (error "copy ring is empty"))
  (def buf (current ed))
  # Straight after a paste, replace what was pasted.
  (when (and (index-of (ed :last-command) paste-commands) (ed :last-paste))
    (def [a z] (ed :last-paste))
    (b/delete-range buf a z))
  (def start (b/point buf))
  (def entry (in ring (ed :ring-index)))
  # Braille going into print is read as print, unless spc+u asks for
  # the characters as they are.
  (b/insert buf (if (and (get-in ed [:ring-braille entry])
                         (not (f/braille-canonical? buf))
                         (not (ed :arg)))
                  (read-braille buf entry)
                  entry))
  (put ed :last-paste [start (b/point buf)]))

(defn- rotate [ed step]
  (def n (length (ed :copy-ring)))
  (when (= n 0) (error "copy ring is empty"))
  (put ed :ring-index (% (+ (ed :ring-index) step n) n)))

(defcommand paste
  "Paste the copy ring entry at the pointer. Braille copied from a
  braille buffer is read as print when pasted into a print buffer, with
  that buffer's input table; spc+u first pastes the characters as they
  are." [ed]
  # A plain paste never replaces: it adds another copy.
  (put ed :last-command nil)
  (paste-at-pointer ed))

(defcommand paste-older "Move the ring pointer to an older entry and paste it." [ed]
  (rotate ed 1)
  (paste-at-pointer ed))

(defcommand paste-newer "Move the ring pointer to a newer entry and paste it." [ed]
  (rotate ed -1)
  (paste-at-pointer ed))

# ------------------------------------------------------------------
# Incremental search

(defn- isearch-query [buf qcells]
  (def braille (n/cells->braille qcells))
  (if (= :braille ((f/view-of buf) :search))
    (n/utf8-decode braille)
    (n/utf8-decode (get (n/louis-back-translate (b/table-for buf :isearch) braille) :text))))

(defn- search-space
  "What isearch searches in `buf`'s view: the canonical text, or text
  derived from it (print back-translated from braille, say), with maps
  between its positions and canonical ones."
  [buf]
  (def derive ((f/view-of buf) :derive))
  (if (nil? derive)
    {:buf buf :to-canon identity :from-canon identity}
    (let [ds (seq [i :range [0 (b/line-count buf)]] (derive buf i))
          at (fn [arr c] (if (empty? arr) 0 (in arr (max 0 (min c (dec (length arr)))))))]
      {:buf @{:lines (map |($ :cps) ds)}
       :to-canon (fn [[l c]] [l (if (>= c (length (get-in ds [l :cps])))
                                  (b/line-length buf l)
                                  (at (get-in ds [l :to-col]) c))])
       :from-canon (fn [[l c]] [l (if (>= c (b/line-length buf l))
                                    (length (get-in ds [l :cps]))
                                    (at (get-in ds [l :from-col]) c))])})))

(defn- isearch-start
  "Start an incremental search, :forward or :backward."
  [ed dir]
  (commit-composition ed)
  (def buf (current ed))
  (def start (b/point buf))
  # Positions below are in the search space's coordinates.
  (def space (search-space buf))
  (def sbuf (space :buf))
  (def sstart ((space :from-canon) start))
  (def q @[])
  (var match-at nil)
  (var failing false)
  (var direction dir)
  (defn search [kind]
    # kind :extend  - query changed; the current match may still do
    #      :next    - find the next match in `direction`
    (def query (isearch-query buf q))
    (def from (or match-at sstart))
    (def hit
      (cond
        (empty? q) nil
        (= direction :forward)
        (b/search-forward sbuf query (if (and (= kind :next) match-at)
                                       [(first from) (inc (last from))]
                                       from))
        (b/search-backward sbuf query (if (and (= kind :extend) match-at)
                                        [(first from) (+ (last from) (length query))]
                                        from))))
    (cond
      (empty? q) (do (set failing false) (set match-at nil) (b/goto buf start))
      hit (do (set match-at hit) (set failing false) (b/goto buf ((space :to-canon) hit)))
      (set failing true)))
  (defn finish []
    (put ed :modal nil)
    (unless (= start (b/point buf)) (put buf :mark start)))
  (put ed :modal
       @{:render (fn [ed width blink]
                   # A status cell at the left: s or r while searching,
                   # all six dots when the search is failing.
                   (def f (r/render-buffer buf (dec width) blink))
                   (put ed :frame nil)
                   (def dots (buffer/new-filled width 0))
                   (put dots 0 (cond failing (cells/dots "123456")
                                     (= direction :forward) (cells/dots "234")
                                     (cells/dots "1235")))
                   (for k 0 (dec width) (put dots (inc k) (in (f :dots) k)))
                   dots)
         :handle (fn [ed ev]
                   (def m (ev :dots))
                   (def k (ev :kind))
                   (cond
                     (and (= k :dots) (= m (cells/dots "7")))
                     (do (array/pop q) (set match-at nil) (search :extend))
                     (and (= k :dots) (= m (cells/dots "8"))) (finish)
                     (= k :dots) (do (array/push q m) (search :extend))
                     (cancel? ev)
                     (do (put ed :modal nil) (b/goto buf start))
                     (and (= k :chord) (= m (cells/dots "234")))
                     (do (set direction :forward) (search :next))
                     (and (= k :chord) (= m (cells/dots "1235")))
                     (do (set direction :backward) (search :next))
                     (and (= k :chord) (= m (cells/dots "12345")))
                     (message ed (string "search: " (n/utf8-encode (isearch-query buf q))))
                     # Anything else ends the search and then does its own job.
                     (do (finish) (put ed :replay ev))))}))

(defcommand isearch "Search forward incrementally." [ed] (isearch-start ed :forward))
(defcommand reverse-isearch "Search backward incrementally." [ed] (isearch-start ed :backward))

# ------------------------------------------------------------------
# Searching by regexp, and replacing
#
# Regexps and their replacements are typed in computer braille, so that
# every character is exact, and match within a line (see regexp.janet).
# Plain strings are typed as you usually type in the buffer: through its
# input table, or as the cells themselves in a braille buffer.

(defn- read-plain [ed lbl history]
  (def buf (current ed))
  (if (f/braille-canonical? buf)
    (n/cells->braille (read-cells ed lbl))
    (read-field ed lbl :tables (b/table-for buf :in) :history history)))

(merge-into arg-readers
  @{:regexp (fn [ed p] (read-field ed p :tables (ed-setting ed :code-table) :history :regexp))
    :regexp-replacement (fn [ed p] (read-field ed p :tables (ed-setting ed :code-table)
                                               :history :regexp-replacement))
    :replace-from (fn [ed p] (read-plain ed p :replace-from))
    :replace-to (fn [ed p] (read-plain ed p :replace-to))})

(defn- use-regexp
  "The compiled regexp for what was typed; nothing typed means the last
  one used."
  [ed pattern]
  (def text (if (empty? pattern)
              (or (ed :last-regexp) (error "no regexp to use again"))
              pattern))
  (def re (rx/regexp text))
  (put ed :last-regexp text)
  re)

(defn- re-search
  "Go to the start of the next match, as isearch does, leaving the mark
  where a run of searches began."
  [ed dir pattern]
  (def re (use-regexp ed pattern))
  (def buf (current ed))
  (when (and (f/braille-canonical? buf) (= :braille ((f/view-of buf) :search)))
    (error "regexps search print: spc+b v shows this buffer as print"))
  (def start (b/point buf))
  (def space (search-space buf))
  (def lines (get-in space [:buf :lines]))
  (def [sl sc] ((space :from-canon) start))
  # Straight after a match, the next one must start beyond it.
  (def last-hit (ed :re-search-hit))
  (def again (and last-hit (= (last-hit :buf) buf) (= (last-hit :pos) start)))
  (var hit nil)
  (if (= dir :forward)
    (do (var l sl)
      (while (and (nil? hit) (< l (length lines)))
        (def from (if (= l sl) (if again (inc sc) sc) 0))
        (when-let [m (rx/find-match re (in lines l) from)] (set hit [l (m :start)]))
        (++ l)))
    (do (var l sl)
      (while (and (nil? hit) (>= l 0))
        (def before (if (= l sl) sc (inc (length (in lines l)))))
        (when-let [m (rx/find-last-match re (in lines l) before)] (set hit [l (m :start)]))
        (-- l))))
  (if hit
    (do
      (b/goto buf ((space :to-canon) hit))
      (unless again (put buf :mark start))
      (put ed :re-search-hit {:buf buf :pos (b/point buf)}))
    (message ed (string "not found: " (ed :last-regexp)))))

(defcommand re-search-forward
  "Go to the start of the next match of a regexp, typed in computer
  braille. Nothing typed uses the last one again." [ed (pattern :regexp "search regexp")]
  (re-search ed :forward pattern))

(defcommand re-search-backward
  "Go to the start of the previous match of a regexp, typed in computer
  braille. Nothing typed uses the last one again." [ed (pattern :regexp "search back regexp")]
  (re-search ed :backward pattern))

(defn- replace-all
  "Replace every match in the buffer, or with spc+u first in the region,
  as one change to undo. The cursor stays where it was."
  [ed re parts]
  (def buf (current ed))
  (when (buf :read-only) (error (string (buf :name) " is read-only")))
  (def end [(dec (b/line-count buf)) (b/line-length buf (dec (b/line-count buf)))])
  (def [a0 z] (if (ed :arg) (b/ordered ;(region ed)) [[0 0] end]))
  # Only what's being typed can change where there's an input area.
  (def a (if-let [s (buf :input-start)] (if (b/pos< a0 s) s a0) a0))
  (var [cl cc] (b/point buf))
  (var total 0)
  (b/undo-boundary buf)
  # From the bottom up, so the lines still to do stay where they are.
  (var l (first z))
  (while (>= l (first a))
    (def lo (if (= l (first a)) (last a) 0))
    (def hi (if (= l (first z)) (last z) (b/line-length buf l)))
    (when (<= lo hi)
      (when-let [r (rx/replace-in-line re parts (b/line-at buf l) lo hi)]
        (b/delete-range buf [l (r :from)] [l (r :to)])
        (b/goto buf [l (r :from)])
        (b/insert buf (r :text))
        (+= total (r :count))
        (when (< l cl) (+= cl (count |(= $ 10) (r :text))))))
    (-- l))
  (b/goto buf [cl cc])
  (b/undo-boundary buf)
  (message ed (case total
                0 "nothing to replace"
                1 "1 replacement"
                (string total " replacements"))))

(defcommand replace-string
  "Replace every occurrence of a plain string in the buffer (spc+u
  first: in the region). It is one change to undo."
  [ed (from :replace-from "replace") (to :replace-to "with")]
  (when (empty? from) (error "nothing to replace"))
  (replace-all ed (rx/literal from) (rx/literal-template to)))

(defcommand replace-regexp
  "Replace every match of a regexp in the buffer (spc+u first: in the
  region), both typed in computer braille. In the replacement, \\0 is the
  match and \\1 to \\9 its groups. It is one change to undo."
  [ed (pattern :regexp "replace regexp") (to :regexp-replacement "with")]
  (when (f/braille-canonical? (current ed))
    (error "regexps replace print, and this buffer is braille: use replace-string"))
  (def re (use-regexp ed pattern))
  (replace-all ed re (rx/template re to)))

