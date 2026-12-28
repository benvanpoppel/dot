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

(import ./native)
(import spork/path)
(import spork/sh)
(import ./paths :export true)
(import ./cells)
(import ./buffer)
(import ./render)
(import ./tables)
(import ./formats)
(import ./regexp)
(import ./editor :prefix "" :export true)
(import ./modes :prefix "" :export true)

# ------------------------------------------------------------------
# Motion

(defmacro- defmotion [name docstring f]
  ~(defcommand ,name ,docstring :repeat []
     (editor/commit-composition)
     (,f (buffer/current))))

(defmotion cursor/previous-character "Move back one character." buffer/char-backward)
(defmotion cursor/next-character "Move forward one character." buffer/char-forward)
(defmotion cursor/previous-paragraph "Move to the start of this or the previous paragraph." buffer/paragraph-backward)
(defmotion cursor/next-paragraph "Move to the start of the next paragraph." buffer/paragraph-forward)

(defcommand cursor/beginning-of-buffer "Move to the start of the buffer." []
  (editor/commit-composition)
  (buffer/goto (buffer/current) [0 0]))

(defcommand cursor/end-of-buffer "Move to the end of the buffer." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def l (dec (buffer/line-count buf)))
  (buffer/goto buf [l (buffer/line-length buf l)]))

(defn- text-width
  "Cells the buffer's text gets on the line (the display less status cells)."
  []
  (def ed (editor))
  (get-in ed [:frame :width] ((editor/display) :width)))

(defn editing/route-pos
  "The position of the text under the routing key just pressed, or nil."
  []
  (def ed (editor))
  (def frame (ed :frame))
  (when (and frame (frame :positions))
    # Routing keys over status cells (on the left) do nothing.
    (def cell (- (get-in ed [:event :cell]) (get ed :text-offset 0)))
    (when (>= cell 0) (render/route->pos frame cell))))

(defcommand cursor/to-route "Move the cursor to the routed cell." []
  (editor/commit-composition)
  (when-let [p (editing/route-pos)]
    (buffer/goto (buffer/current) p)))

(defn- display-line-move
  "Move to the start of the next or previous display line. Returns false
  at either end of the buffer."
  [dir]
  (editor/commit-composition)
  (def buf (buffer/current))
  (def f (if (= dir :forward) render/next-display-line render/previous-display-line))
  (if-let [p (f buf (buffer/point buf) (text-width))]
    (do (buffer/goto buf p) true)
    false))

(defcommand view/pan-forward "Show the next display line." :repeat [] (display-line-move :forward))
(defcommand view/pan-backward "Show the previous display line." :repeat [] (display-line-move :backward))

(defcommand cursor/next-line
  "Move to the next line: the next display line when paragraphs are
  reflowed, the next line of text when lines matter (the wrap setting)." :repeat []
  (if (= :reflow (render/wrap-mode (buffer/current)))
    (display-line-move :forward)
    (do (editor/commit-composition) (buffer/line-forward (buffer/current)))))

(defcommand cursor/previous-line
  "Move to the previous line: the previous display line when paragraphs
  are reflowed, the previous line of text when lines matter." :repeat []
  (if (= :reflow (render/wrap-mode (buffer/current)))
    (display-line-move :backward)
    (do (editor/commit-composition) (buffer/line-backward (buffer/current)))))

(defn- line-ends
  "Where the line the cursor is on starts and ends, a line being what
  cursor/next-line moves by. What's typed in an input area (a shell's, a
  story's) starts after its prompt."
  []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def here (buffer/point buf))
  (def [l _] here)
  (def [start end] (if (= :reflow (render/wrap-mode buf))
                     (render/display-line-ends buf here (text-width))
                     [[l 0] [l (buffer/line-length buf l)]]))
  (def input (buf :input-start))
  [(if (and input (buffer/pos< start input) (not (buffer/pos< here input))) input start) end])

(defcommand cursor/beginning-of-line
  "Move to the start of the line: the display line when paragraphs are
  reflowed, the line of text when lines matter (the wrap setting)." []
  (buffer/goto (buffer/current) (first (line-ends))))

(defcommand cursor/end-of-line
  "Move to the end of the line: the display line when paragraphs are
  reflowed, the line of text when lines matter (the wrap setting)." []
  (buffer/goto (buffer/current) (last (line-ends))))

# ------------------------------------------------------------------
# Jumps

(defcommand cursor/to-line "Go to a line: the numeric argument, or ask."
  [(l :number "line")]
  (buffer/goto (buffer/current) [(dec l) 0]))

(defcommand cursor/to-position
  "Go to a character position in the buffer, counting from 1: the
  numeric argument, or ask." [(pos :number "position")]
  (def buf (buffer/current))
  (var left (dec pos))
  (var l 0)
  (while (and (< l (dec (buffer/line-count buf))) (> left (buffer/line-length buf l)))
    (-= left (inc (buffer/line-length buf l)))
    (++ l))
  (buffer/goto buf [l (max 0 left)]))

(defcommand cursor/to-mark "Swap the cursor and the mark." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def m (buf :mark))
  (unless m (error "no mark set"))
  (put buf :mark (buffer/point buf))
  (buffer/goto buf m))

# ------------------------------------------------------------------
# Editing

(defcommand editing/backspace "Delete the cell being composed, or the character before the cursor." :repeat []
  (def buf (buffer/current))
  (if (empty? (buf :composition))
    (buffer/delete-backward buf)
    (array/pop (buf :composition))))

(defcommand editing/delete "Delete the character at the cursor." :repeat []
  (editor/commit-composition)
  (buffer/delete-forward (buffer/current)))

(defcommand editing/delete-blank-lines
  "On a blank line, delete the blank lines around it but one (or that one,
  if it's alone); on a line with text, delete the blank lines after it." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (defn blank? [l] (and (< -1 l (buffer/line-count buf))
                        (all |(or (= $ 32) (= $ 9) (= $ 0x2800)) (buffer/line-at buf l))))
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
    (buffer/delete-range buf [(dec first-blank) (buffer/line-length buf (dec first-blank))]
                    [last-blank (buffer/line-length buf last-blank)])
    (buffer/delete-range buf [0 0] [(min (inc last-blank) (dec (buffer/line-count buf))) 0]))
  (buffer/goto buf [(min (max 0 (dec first-blank)) (dec (buffer/line-count buf))) 0])
  (message (if (= n 1) "1 blank line deleted" (string n " blank lines deleted"))))

(defcommand editing/newline "Start a new line." :repeat []
  (editor/commit-composition)
  (buffer/insert (buffer/current) [10]))

# In braille, dots 7 and 8 alone are cells like any other. While they
# are backspace and return (require-chord-for-backspace? off), the chords
# type them instead.
(defn- chord-types-dot? [buf]
  (and (formats/braille-canonical? buf)
       (not (settings/setting buf :require-chord-for-backspace?))))

(defcommand editing/chord-7
  "Backspace; in a braille buffer where dot 7 alone is backspace
  (require-chord-for-backspace? off), type dot 7." :repeat []
  (if (chord-types-dot? (buffer/current))
    (editor/self-insert (cells/dots "7"))
    (call-command :editing/backspace)))

(defcommand editing/chord-8
  "New line; in a braille buffer where dot 8 alone is return
  (require-chord-for-backspace? off), type dot 8." :repeat []
  (if (chord-types-dot? (buffer/current))
    (editor/self-insert (cells/dots "8"))
    (call-command :editing/newline)))

# ------------------------------------------------------------------
# Lines and brackets
#
# What a mode knows of its text's structure is in modes/syntaxes (see
# modes.janet), from defmode's :syntax.

(defn- syntax-fn [buf key]
  (some |(get-in modes/syntaxes [$ key]) (settings/mode-chain (buf :mode))))

(defn- move-heading [dir]
  (def f (syntax-fn (buffer/current) :move-heading))
  (unless f (error (string (modes/title-of ((buffer/current) :mode)) " mode has no headings")))
  (f dir))

(defcommand cursor/next-heading "Move to the next heading." :repeat [] (move-heading 1))
(defcommand cursor/previous-heading "Move to this heading, or the one before." :repeat [] (move-heading -1))

(def editing/open-brackets "Opening brackets and what closes each, as code points." {40 41 91 93 123 125})   # ( ) [ ] { }
(def editing/close-brackets "Closing brackets, as code points." {41 true 93 true 125 true})
(def- quote-marks {39 true 126 true 44 true 59 true 64 true 124 true})   # ' ~ , ; @ |

(defn- first-text-col
  "The column of the first character of line `l` that isn't blank."
  [buf l]
  (def line (buffer/line-at buf l))
  (or (find-index |(not (cells/blank? $)) line) (length line)))

(defn- text-end-col
  "The column just after the last character of line `l` that isn't blank."
  [buf l]
  (def line (buffer/line-at buf l))
  (var c (length line))
  (while (and (> c 0) (cells/blank? (in line (dec c)))) (-- c))
  c)

(defn editing/join-line
  "Join line `l` to the one before it, as editing/delete-indentation does: the
  line break and the blanks around it become one space - or none at
  the start or end of a line, after an opening bracket or before a
  closing one. Leaves the cursor at the join."
  [buf l]
  (when (or (< l 1) (>= l (buffer/line-count buf))) (error "no line to join"))
  (def at [(dec l) (text-end-col buf (dec l))])
  (buffer/delete-range buf at [l (first-text-col buf l)])
  (def line (buffer/line-at buf (first at)))
  (def col (last at))
  (def before (when (> col 0) (in line (dec col))))
  (def after (get line col))
  (unless (or (nil? before) (nil? after) (editing/close-brackets after) (editing/open-brackets before)
              (and (quote-marks before) (index-of :program (settings/mode-chain (buf :mode)))))
    (buffer/goto buf at)
    (buffer/insert-string buf (formats/separator buf)))
  (buffer/goto buf at))

(defcommand editing/delete-indentation
  "Join this line to the one before, leaving one space where they meet
  (none after an opening bracket or before a closing one). With a
  numeric argument, join the next line to this one." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def l (if (editor/argument) (inc (buf :line)) (buf :line)))
  (when (< l 1) (error "this is the first line"))
  (when (>= l (buffer/line-count buf)) (error "this is the last line"))
  (editing/join-line buf l))

(defn editing/line-indentation
  "The column line `l` should start in: what its mode says, else the
  same as the nearest line above with text."
  [buf l]
  (if-let [f (syntax-fn buf :indent)]
    (f buf l)
    (do (var k (dec l))
        (while (and (>= k 0) (= (first-text-col buf k) (buffer/line-length buf k))) (-- k))
        (if (>= k 0) (first-text-col buf k) 0))))

(defn editing/indent-line-to
  "Make line `l` start in column `col`, keeping the cursor on its text."
  [buf l col]
  (def have (first-text-col buf l))
  (def [cl cc] (buffer/point buf))
  (unless (= have col)
    (when (> have 0) (buffer/delete-range buf [l 0] [l have]))
    (buffer/goto buf [l 0])
    (buffer/insert-string buf (string/repeat (formats/separator buf) col)))
  (buffer/goto buf (if (= cl l) [l (max col (+ cc (- col have)))] [cl cc])))

(defcommand editing/indent-line "Indent this line as its mode says it should be." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (when-let [col (editing/line-indentation buf (buf :line))]
    (editing/indent-line-to buf (buf :line) col)))

(defn- print-only [buf what]
  (when (formats/braille-canonical? buf) (error (string what " is for print buffers"))))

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
      (while (and (nil? found) (< l (buffer/line-count buf)))
        (def line (buffer/line-at buf l))
        (while (and (nil? found) (< c (length line)))
          (def ch (in line c))
          (cond (editing/open-brackets ch) (++ depth)
                (editing/close-brackets ch) (if (= depth 0) (set found [l c]) (-- depth)))
          (++ c))
        (++ l)
        (set c 0))
      found)))

(defn- word-end [buf [l c]]
  (def line (buffer/line-at buf l))
  (var k c)
  (while (and (< k (length line)) (cells/blank? (in line k))) (++ k))
  (while (and (< k (length line)) (not (cells/blank? (in line k)))) (++ k))
  [l k])

(defcommand editing/insert-parentheses
  "Put ( and ) around the cursor, with the cursor between them. With a
  numeric argument, put them around that many expressions after the
  cursor (words, where the mode has no expressions). A space is added
  before or after if they would otherwise run into a word." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (print-only buf "editing/insert-parentheses")
  (def n (editor/argument))
  (def start (buffer/point buf))
  (var end start)
  (when n
    (def step (or (syntax-fn buf :expression-end) word-end))
    (repeat n
      (def e (step buf end))
      (unless (and e (buffer/pos< end e)) (error "not that many expressions after the cursor"))
      (set end e)))
  (def space (formats/separator buf))
  (def after (get (buffer/line-at buf (first end)) (last end)))
  (def before (when (> (last start) 0) (in (buffer/line-at buf (first start)) (dec (last start)))))
  (buffer/goto buf end)
  (buffer/insert-string buf (string ")" (if (and after (not (cells/blank? after)) (not (editing/close-brackets after))) space "")))
  (buffer/goto buf start)
  (buffer/insert-string buf (string (if (and before (not (cells/blank? before)) (not (editing/open-brackets before))
                                        (not (quote-marks before)))
                                 space "")
                               "(")))

(defcommand editing/move-past-close-and-reindent
  "Move past the next closing bracket, bringing it up to the text
  before it if it was on a line of its own, then start a new, indented
  line." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (print-only buf "editing/move-past-close-and-reindent")
  (var close (next-close buf (buffer/point buf)))
  (unless close (error "no closing bracket after the cursor"))
  (def comment? (or (syntax-fn buf :comment-line?) (fn [buf l] false)))
  # A bracket alone at the start of its line joins the line before,
  # unless that would put it in a comment.
  (while (and (> (first close) 0)
              (= (last close) (first-text-col buf (first close)))
              (not (comment? buf (dec (first close)))))
    (editing/join-line buf (first close))
    (set close (buffer/point buf)))
  (buffer/goto buf [(first close) (inc (last close))])
  (buffer/insert buf [10])
  (def l (buf :line))
  (when-let [col (editing/line-indentation buf l)]
    (editing/indent-line-to buf l col))
  (buffer/goto buf [l (first-text-col buf l)]))

(defcommand editing/undo "Undo the last change." :repeat []
  (def buf (buffer/current))
  (if (empty? (buf :composition))
    (unless (buffer/undo buf) (error "nothing to undo"))
    (array/clear (buf :composition))))

(defcommand editing/redo "Redo the last change undone." :repeat []
  (editor/commit-composition)
  (unless (buffer/redo (buffer/current)) (error "nothing to redo")))

(defcommand command/universal-argument
  "Give the next command a number: 4, or 16 if pressed twice, or type
  digits (with or without the number sign)." []
  (def ed (editor))
  (var n nil)
  (var mult 4)
  (def digit-of {"1" 1 "12" 2 "14" 3 "145" 4 "15" 5 "124" 6 "1245" 7 "125" 8 "24" 9 "245" 0})
  (var done false)
  (while (not done)
    (def ev (prompts/read-key (fn [width blink] (prompts/show-text (string "times " (or n mult)) width))))
    (def m (ev :dots))
    (def d (get digit-of (cells/dots->string m)))
    (cond
      (and (= (ev :kind) :chord) (= m (cells/dots "136")) (nil? n)) (*= mult 4)
      (prompts/cancel? ev) (command/abandon)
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

(defcommand region/narrow
  "Show only the region, until widen: every command then works within it,
  and saving still writes the whole. Narrowed already, narrow further." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (unless (buf :mark) (error "no region"))
  # Buffers whose lines Dot manages itself (a folded document, a story or
  # a conversation taking input at its end) aren't narrowed.
  (when (or (buf :whole) (buf :input-start)) (error "this buffer can't be narrowed"))
  (buffer/narrow buf (buf :mark) (buffer/point buf))
  (message "narrowed"))

(defcommand region/widen "Show the whole buffer again, after narrow-to-region." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (unless (buffer/narrowed? buf) (error "not narrowed"))
  (buffer/widen buf)
  (message "widened"))

(defn- of-text [what k n] (string what " " k " of " n))

(defcommand position/line "Say which line the cursor is on, and how many there are." []
  (def buf (buffer/current))
  (message (of-text "line" (inc (buffer/whole-line buf)) (length (buffer/whole-lines buf)))))

(defcommand position/column "Say which column the cursor is in, and how long the line is." []
  (def buf (buffer/current))
  (message (of-text "column" (inc (buf :col)) (buffer/line-length buf (buf :line)))))

(defcommand position/percent
  "Say how far into the buffer the cursor is, in characters: into the
  narrowed part, if it's narrowed." []
  (def buf (buffer/current))
  (message (of-text "character" (inc (buffer/offset-of buf (buffer/point buf))) (buffer/size buf))))

(defcommand position/whole-percent
  "Say how far into the buffer the cursor is, in characters, counting
  the whole of it, whatever it's narrowed to." []
  (def buf (buffer/current))
  (message (string (of-text "character" (inc (buffer/offset-of buf (buffer/point buf) true)) (buffer/size buf true))
                      (if (buffer/narrowed? buf) " in all" ""))))

(defcommand region/set-mark-at-route "Set the mark at the routed cell." []
  (editor/commit-composition)
  (when-let [p (editing/route-pos)]
    (put (buffer/current) :mark p)
    (message "mark set")))

(defcommand region/set-mark
  "Set the mark at the cursor. If there was a mark already, pressing
  again straight away swaps the cursor and that mark instead: the
  region is as it was, with the cursor at its other end. Each further
  press swaps them back and forth." []
  (def ed (editor))
  (editor/commit-composition)
  (def buf (buffer/current))
  (def again (= (ed :last-command) :region/set-mark))
  (cond
    # The second press: the mark this command just replaced comes back
    # as the cursor, and the cursor's place becomes the mark.
    (and again (buf :mark-before))
    (let [old (buf :mark-before)]
      (put buf :mark-before nil)
      (put buf :mark (buffer/point buf))
      (buffer/goto buf old)
      (put buf :swapping true)
      (message "cursor and mark swapped"))
    (and again (buf :swapping) (buf :mark))
    (let [here (buffer/point buf)]
      (buffer/goto buf (buf :mark))
      (put buf :mark here)
      (message "cursor and mark swapped"))
    (do (put buf :mark-before (buf :mark))
        (put buf :swapping nil)
        (put buf :mark (buffer/point buf))
        (message "mark set"))))

(defcommand region/whole-buffer
  "Make the whole buffer the region: the cursor at its start, the mark
  at its end." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def end (dec (buffer/line-count buf)))
  (put buf :mark [end (buffer/line-length buf end)])
  (buffer/goto buf [0 0])
  (message "whole buffer marked"))

(defn- region []
  (def buf (buffer/current))
  (unless (buf :mark) (error "no mark set"))
  [(buf :mark) (buffer/point buf)])

(defn- note-source
  "Remember if ring entry `cps` came from a braille buffer. Print can
  hold braille characters of its own, which a paste must leave alone,
  so the characters alone can't say."
  [cps from-braille]
  (def ed (editor))
  (when from-braille
    (unless (ed :ring-braille) (put ed :ring-braille @{}))
    (put (ed :ring-braille) cps true)))

(defn editing/ring-push
  "Put code points `cps` at the front of the copy ring, as copy does."
  [cps]
  (def ed (editor))
  (note-source cps (formats/braille-canonical? (buffer/current)))
  (array/insert (ed :copy-ring) 0 cps)
  (put ed :ring-index 0))

(defn- braille-cp? [c] (<= 0x2800 c 0x28FF))

(defn editing/read-braille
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
          (array/concat out (native/utf8-decode
                              (get (native/louis-back-translate (buffer/table-for buf :in)
                                                           (native/utf8-encode (array/slice cps s e)))
                                   :text ""))))
        (repeat (- j e) (array/push out 32))
        (set i j))
      (do (array/push out (in cps i)) (++ i))))
  out)

(defcommand editing/copy "Copy the region to the copy ring." []
  (editor/commit-composition)
  (def [a z] (region))
  (editing/ring-push (buffer/slice-range (buffer/current) a z))
  (put (buffer/current) :mark nil)
  (message "copied"))

(defcommand editing/cut "Cut the region to the copy ring." []
  (editor/commit-composition)
  (def [a z] (region))
  (def buf (buffer/current))
  (editing/ring-push (buffer/delete-range buf a z))
  (put buf :mark nil))

(defn- cut-line
  "Cut the cursor's line of text, its line break with it, to the copy
  ring, and go to the line before (`dir` -1) or the one that followed
  (1). Lines cut one after another with the same command are one entry
  in the ring, in the order they were in the buffer."
  [dir name]
  (def ed (editor))
  (editor/commit-composition)
  (def buf (buffer/current))
  (def l (buf :line))
  (def end (dec (buffer/line-count buf)))
  (def gone
    (cond
      (< l end) (buffer/delete-range buf [l 0] [(inc l) 0])
      # The last line: its break is the one before it.
      (> l 0) (let [cps (buffer/delete-range buf [(dec l) (buffer/line-length buf (dec l))] [l (buffer/line-length buf l)])]
                (array/concat (array/slice cps 1) @[10]))
      (array/concat (buffer/delete-range buf [0 0] [0 (buffer/line-length buf 0)]) @[10])))
  (put buf :mark nil)
  (def ring (ed :copy-ring))
  (if (and (= (ed :last-command) name) (not (empty? ring)))
    (let [before (first ring)
          joined (if (> dir 0) (array/concat (array/slice before) gone)
                               (array/concat gone before))]
      (note-source joined (or (get-in ed [:ring-braille before])
                                 (formats/braille-canonical? buf)))
      (put ring 0 joined)
      (put ed :ring-index 0))
    (editing/ring-push gone))
  (def last-line (dec (buffer/line-count buf)))
  (buffer/goto buf [(max 0 (min last-line (if (< dir 0) (dec l) l))) 0]))

(defcommand editing/cut-line-up
  "Cut this line to the copy ring and go to the line before it. Again
  straight away adds that line to the same cut." []
  (cut-line -1 :editing/cut-line-up))

(defcommand editing/cut-line-down
  "Cut this line to the copy ring and go to the line after it. Again
  straight away adds that line to the same cut." []
  (cut-line 1 :editing/cut-line-down))

(def- paste-commands [:editing/paste :editing/paste-older :editing/paste-newer])

(defn- paste-at-pointer []
  (def ed (editor))
  (editor/commit-composition)
  (def ring (ed :copy-ring))
  (when (empty? ring) (error "copy ring is empty"))
  (def buf (buffer/current))
  # Straight after a paste, replace what was pasted.
  (when (and (index-of (ed :last-command) paste-commands) (ed :last-paste))
    (def [a z] (ed :last-paste))
    (buffer/delete-range buf a z))
  (def start (buffer/point buf))
  (def entry (in ring (ed :ring-index)))
  # Braille going into print is read as print, unless spc+u asks for
  # the characters as they are.
  (buffer/insert buf (if (and (get-in ed [:ring-braille entry])
                         (not (formats/braille-canonical? buf))
                         (not (editor/argument)))
                  (editing/read-braille buf entry)
                  entry))
  (put ed :last-paste [start (buffer/point buf)]))

(defn- rotate [step]
  (def ed (editor))
  (def n (length (ed :copy-ring)))
  (when (= n 0) (error "copy ring is empty"))
  (put ed :ring-index (% (+ (ed :ring-index) step n) n)))

(defcommand editing/paste
  "Paste the copy ring entry at the pointer. Braille copied from a
  braille buffer is read as print when pasted into a print buffer, with
  that buffer's input table; spc+u first pastes the characters as they
  are." []
  (def ed (editor))
  # A plain paste never replaces: it adds another copy.
  (put ed :last-command nil)
  (paste-at-pointer))

(defcommand editing/paste-older "Move the ring pointer to an older entry and paste it." []
  (rotate 1)
  (paste-at-pointer))

(defcommand editing/paste-newer "Move the ring pointer to a newer entry and paste it." []
  (rotate -1)
  (paste-at-pointer))

# ------------------------------------------------------------------
# Incremental search

(defn- isearch-query [buf qcells]
  (def braille (native/cells->braille qcells))
  (if (= :braille ((formats/view-of buf) :search))
    (native/utf8-decode braille)
    (native/utf8-decode (get (native/louis-back-translate (buffer/table-for buf :isearch) braille) :text))))

(defn- search-space
  "What isearch searches in `buf`'s view: the canonical text, or text
  derived from it (print back-translated from braille, say), with maps
  between its positions and canonical ones."
  [buf]
  (def derive ((formats/view-of buf) :derive))
  (if (nil? derive)
    {:buf buf :to-canon identity :from-canon identity}
    (let [ds (seq [i :range [0 (buffer/line-count buf)]] (derive buf i))
          at (fn [arr c] (if (empty? arr) 0 (in arr (max 0 (min c (dec (length arr)))))))]
      {:buf @{:lines (map |($ :cps) ds)}
       :to-canon (fn [[l c]] [l (if (>= c (length (get-in ds [l :cps])))
                                  (buffer/line-length buf l)
                                  (at (get-in ds [l :to-col]) c))])
       :from-canon (fn [[l c]] [l (if (>= c (buffer/line-length buf l))
                                    (length (get-in ds [l :cps]))
                                    (at (get-in ds [l :from-col]) c))])})))

(defn- isearch-start
  "Start an incremental search, :forward or :backward."
  [dir]
  (def ed (editor))
  (editor/commit-composition)
  (def buf (buffer/current))
  (def start (buffer/point buf))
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
        (buffer/search-forward sbuf query (if (and (= kind :next) match-at)
                                       [(first from) (inc (last from))]
                                       from))
        (buffer/search-backward sbuf query (if (and (= kind :extend) match-at)
                                        [(first from) (+ (last from) (length query))]
                                        from))))
    (cond
      (empty? q) (do (set failing false) (set match-at nil) (buffer/goto buf start))
      hit (do (set match-at hit) (set failing false) (buffer/goto buf ((space :to-canon) hit)))
      (set failing true)))
  (defn finish []
    (put ed :modal nil)
    (unless (= start (buffer/point buf)) (put buf :mark start)))
  (put ed :modal
       @{:render (fn [width blink]
                   (def ed (editor))
                   # A status cell at the left: s or r while searching,
                   # all six dots when the search is failing.
                   (def f (render/render-buffer buf (dec width) blink))
                   (put ed :frame nil)
                   (def dots (buffer/new-filled width 0))
                   (put dots 0 (cond failing (cells/dots "123456")
                                     (= direction :forward) (cells/dots "234")
                                     (cells/dots "1235")))
                   (for k 0 (dec width) (put dots (inc k) (in (f :dots) k)))
                   dots)
         :handle (fn [ev]
                   (def ed (editor))
                   (def m (ev :dots))
                   (def k (ev :kind))
                   (cond
                     (and (= k :dots) (= m (cells/dots "7")))
                     (do (array/pop q) (set match-at nil) (search :extend))
                     (and (= k :dots) (= m (cells/dots "8"))) (finish)
                     (= k :dots) (do (array/push q m) (search :extend))
                     (prompts/cancel? ev)
                     (do (put ed :modal nil) (buffer/goto buf start))
                     (and (= k :chord) (= m (cells/dots "234")))
                     (do (set direction :forward) (search :next))
                     (and (= k :chord) (= m (cells/dots "1235")))
                     (do (set direction :backward) (search :next))
                     (and (= k :chord) (= m (cells/dots "12345")))
                     (message (string "search: " (native/utf8-encode (isearch-query buf q))))
                     # Anything else ends the search and then does its own job.
                     (do (finish) (put ed :replay ev))))}))

(defcommand search/incremental "Search forward incrementally." [] (isearch-start :forward))
(defcommand search/incremental-backward "Search backward incrementally." [] (isearch-start :backward))

# ------------------------------------------------------------------
# Searching by regexp, and replacing
#
# Regexps and their replacements are typed in computer braille, so that
# every character is exact, and match within a line (see regexp.janet).
# Plain strings are typed as you usually type in the buffer: through its
# input table, or as the cells themselves in a braille buffer.

(defn- read-plain [lbl history]
  (def buf (buffer/current))
  (if (formats/braille-canonical? buf)
    (native/cells->braille (prompts/read-cells lbl))
    (prompts/read-field lbl :tables (buffer/table-for buf :in) :history history)))

(merge-into command/arg-readers
  @{:regexp (fn [p] (prompts/read-field p :tables (settings/current :code-table) :history :regexp))
    :regexp-replacement (fn [p] (prompts/read-field p :tables (settings/current :code-table)
                                               :history :regexp-replacement))
    :replace-from (fn [p] (read-plain p :replace-from))
    :replace-to (fn [p] (read-plain p :replace-to))})

(defn- use-regexp
  "The compiled regexp for what was typed; nothing typed means the last
  one used."
  [pattern]
  (def ed (editor))
  (def text (if (empty? pattern)
              (or (ed :last-regexp) (error "no regexp to use again"))
              pattern))
  (def re (regexp/regexp text))
  (put ed :last-regexp text)
  re)

(defn- re-search
  "Go to the start of the next match, as isearch does, leaving the mark
  where a run of searches began."
  [dir pattern]
  (def ed (editor))
  (def re (use-regexp pattern))
  (def buf (buffer/current))
  (when (and (formats/braille-canonical? buf) (= :braille ((formats/view-of buf) :search)))
    (error "regexps search print: spc+b v shows this buffer as print"))
  (def start (buffer/point buf))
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
        (when-let [m (regexp/find-match re (in lines l) from)] (set hit [l (m :start)]))
        (++ l)))
    (do (var l sl)
      (while (and (nil? hit) (>= l 0))
        (def before (if (= l sl) sc (inc (length (in lines l)))))
        (when-let [m (regexp/find-last-match re (in lines l) before)] (set hit [l (m :start)]))
        (-- l))))
  (if hit
    (do
      (buffer/goto buf ((space :to-canon) hit))
      (unless again (put buf :mark start))
      (put ed :re-search-hit {:buf buf :pos (buffer/point buf)}))
    (message (string "not found: " (ed :last-regexp)))))

(defcommand search/regexp-forward
  "Go to the start of the next match of a regexp, typed in computer
  braille. Nothing typed uses the last one again." [(pattern :regexp "search regexp")]
  (re-search :forward pattern))

(defcommand search/regexp-backward
  "Go to the start of the previous match of a regexp, typed in computer
  braille. Nothing typed uses the last one again." [(pattern :regexp "search back regexp")]
  (re-search :backward pattern))

(defn- replace-all
  "Replace every match in the buffer, or with spc+u first in the region,
  as one change to undo. The cursor stays where it was."
  [re parts]
  (def buf (buffer/current))
  (when (buf :read-only) (error (string (buf :name) " is read-only")))
  (def end [(dec (buffer/line-count buf)) (buffer/line-length buf (dec (buffer/line-count buf)))])
  (def [a0 z] (if (editor/argument) (buffer/ordered ;(region)) [[0 0] end]))
  # Only what's being typed can change where there's an input area.
  (def a (if-let [s (buf :input-start)] (if (buffer/pos< a0 s) s a0) a0))
  (var [cl cc] (buffer/point buf))
  (var total 0)
  (buffer/undo-boundary buf)
  # From the bottom up, so the lines still to do stay where they are.
  (var l (first z))
  (while (>= l (first a))
    (def lo (if (= l (first a)) (last a) 0))
    (def hi (if (= l (first z)) (last z) (buffer/line-length buf l)))
    (when (<= lo hi)
      (when-let [r (regexp/replace-in-line re parts (buffer/line-at buf l) lo hi)]
        (buffer/delete-range buf [l (r :from)] [l (r :to)])
        (buffer/goto buf [l (r :from)])
        (buffer/insert buf (r :text))
        (+= total (r :count))
        (when (< l cl) (+= cl (count |(= $ 10) (r :text))))))
    (-- l))
  (buffer/goto buf [cl cc])
  (buffer/undo-boundary buf)
  (message (case total
                0 "nothing to replace"
                1 "1 replacement"
                (string total " replacements"))))

(defcommand search/replace
  "Replace every occurrence of a plain string in the buffer (spc+u
  first: in the region). It is one change to undo."
  [(from :replace-from "replace") (to :replace-to "with")]
  (when (empty? from) (error "nothing to replace"))
  (replace-all (regexp/literal from) (regexp/literal-template to)))

(defcommand search/replace-regexp
  "Replace every match of a regexp in the buffer (spc+u first: in the
  region), both typed in computer braille. In the replacement, \\0 is the
  match and \\1 to \\9 its groups. It is one change to undo."
  [(pattern :regexp "replace regexp") (to :regexp-replacement "with")]
  (when (formats/braille-canonical? (buffer/current))
    (error "regexps replace print, and this buffer is braille: use search/replace"))
  (def re (use-regexp pattern))
  (replace-all re (regexp/template re to)))

