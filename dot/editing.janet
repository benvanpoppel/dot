# dot/editing.janet - editing text: typing, deleting, indenting, undo,
# copy and paste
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

(import ./native)
(import ./cells)
(import ./settings)
(import ./text)
(import ./formats)
(import ./render)
(import ./editor)
(import ./modes)
(import ./buffer)
(import ./command :prefix "" :only [call-command defcommand])
(import ./editor :prefix "" :only [editor message])

(defn route-pos
  "The position of the text under the routing key just pressed, or nil."
  []
  (def ed (editor))
  (def frame (ed :frame))
  (when (and frame (frame :positions))
    # Routing keys over status cells (on the left) do nothing.
    (def cell (- (get-in ed [:event :cell]) (get ed :text-offset 0)))
    (when (>= cell 0) (render/route->pos frame cell))))

# ------------------------------------------------------------------
# Editing

(defcommand backspace "Delete the cell being composed, or the character before the cursor." :repeat []
  (def buf (buffer/current))
  (if (empty? (buf :composition))
    (text/delete-backward buf)
    (array/pop (buf :composition))))

(defcommand delete "Delete the character at the cursor." :repeat []
  (editor/commit-composition)
  (text/delete-forward (buffer/current)))

(defcommand delete-blank-lines
  "On a blank line, delete the blank lines around it but one (or that one,
  if it's alone); on a line with text, delete the blank lines after it." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (defn blank? [l] (and (< -1 l (text/line-count buf))
                        (all |(or (= $ 32) (= $ 9) (= $ 0x2800)) (text/line-at buf l))))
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
    (text/delete-range buf [(dec first-blank) (text/line-length buf (dec first-blank))]
                    [last-blank (text/line-length buf last-blank)])
    (text/delete-range buf [0 0] [(min (inc last-blank) (dec (text/line-count buf))) 0]))
  (text/goto buf [(min (max 0 (dec first-blank)) (dec (text/line-count buf))) 0])
  (message (if (= n 1) "1 blank line deleted" (string n " blank lines deleted"))))

(defcommand newline "Start a new line." :repeat []
  (editor/commit-composition)
  (text/insert (buffer/current) [10]))

# In braille, dots 7 and 8 alone are cells like any other. While they
# are backspace and return (require-chord-for-backspace? off), the chords
# type them instead.
(defn- chord-types-dot? [buf]
  (and (formats/braille-canonical? buf)
       (not (settings/setting buf :require-chord-for-backspace?))))

(defcommand chord-7
  "Backspace; in a braille buffer where dot 7 alone is backspace
  (require-chord-for-backspace? off), type dot 7." :repeat []
  (if (chord-types-dot? (buffer/current))
    (editor/self-insert (cells/dots "7"))
    (call-command :editing/backspace)))

(defcommand chord-8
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

(defn syntax-fn [buf key]
  (some |(get-in modes/syntaxes [$ key]) (settings/mode-chain (buf :mode))))

(def open-brackets "Opening brackets and what closes each, as code points." {40 41 91 93 123 125})

   # ( ) [ ] { }
(def close-brackets "Closing brackets, as code points." {41 true 93 true 125 true})

(def- quote-marks {39 true 126 true 44 true 59 true 64 true 124 true})

   # ' ~ , ; @ |

(defn- first-text-col
  "The column of the first character of line `l` that isn't blank."
  [buf l]
  (def line (text/line-at buf l))
  (or (find-index |(not (cells/blank? $)) line) (length line)))

(defn- text-end-col
  "The column just after the last character of line `l` that isn't blank."
  [buf l]
  (def line (text/line-at buf l))
  (var c (length line))
  (while (and (> c 0) (cells/blank? (in line (dec c)))) (-- c))
  c)

(defn join-line
  "Join line `l` to the one before it, as editing/delete-indentation does: the
  line break and the blanks around it become one space - or none at
  the start or end of a line, after an opening bracket or before a
  closing one. Leaves the cursor at the join."
  [buf l]
  (when (or (< l 1) (>= l (text/line-count buf))) (error "no line to join"))
  (def at [(dec l) (text-end-col buf (dec l))])
  (text/delete-range buf at [l (first-text-col buf l)])
  (def line (text/line-at buf (first at)))
  (def col (last at))
  (def before (when (> col 0) (in line (dec col))))
  (def after (get line col))
  (unless (or (nil? before) (nil? after) (close-brackets after) (open-brackets before)
              (and (quote-marks before) (index-of :program (settings/mode-chain (buf :mode)))))
    (text/goto buf at)
    (text/insert-string buf (formats/separator buf)))
  (text/goto buf at))

(defcommand delete-indentation
  "Join this line to the one before, leaving one space where they meet
  (none after an opening bracket or before a closing one). With a
  numeric argument, join the next line to this one." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def l (if (editor/argument) (inc (buf :line)) (buf :line)))
  (when (< l 1) (error "this is the first line"))
  (when (>= l (text/line-count buf)) (error "this is the last line"))
  (join-line buf l))

(defn line-indentation
  "The column line `l` should start in: what its mode says, else the
  same as the nearest line above with text."
  [buf l]
  (if-let [f (syntax-fn buf :indent)]
    (f buf l)
    (do (var k (dec l))
        (while (and (>= k 0) (= (first-text-col buf k) (text/line-length buf k))) (-- k))
        (if (>= k 0) (first-text-col buf k) 0))))

(defn indent-line-to
  "Make line `l` start in column `col`, keeping the cursor on its text."
  [buf l col]
  (def have (first-text-col buf l))
  (def [cl cc] (text/point buf))
  (unless (= have col)
    (when (> have 0) (text/delete-range buf [l 0] [l have]))
    (text/goto buf [l 0])
    (text/insert-string buf (string/repeat (formats/separator buf) col)))
  (text/goto buf (if (= cl l) [l (max col (+ cc (- col have)))] [cl cc])))

(defcommand indent-line "Indent this line as its mode says it should be." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (when-let [col (line-indentation buf (buf :line))]
    (indent-line-to buf (buf :line) col)))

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
      (while (and (nil? found) (< l (text/line-count buf)))
        (def line (text/line-at buf l))
        (while (and (nil? found) (< c (length line)))
          (def ch (in line c))
          (cond (open-brackets ch) (++ depth)
                (close-brackets ch) (if (= depth 0) (set found [l c]) (-- depth)))
          (++ c))
        (++ l)
        (set c 0))
      found)))

(defn- word-end [buf [l c]]
  (def line (text/line-at buf l))
  (var k c)
  (while (and (< k (length line)) (cells/blank? (in line k))) (++ k))
  (while (and (< k (length line)) (not (cells/blank? (in line k)))) (++ k))
  [l k])

(defcommand insert-parentheses
  "Put ( and ) around the cursor, with the cursor between them. With a
  numeric argument, put them around that many expressions after the
  cursor (words, where the mode has no expressions). A space is added
  before or after if they would otherwise run into a word." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (print-only buf "editing/insert-parentheses")
  (def n (editor/argument))
  (def start (text/point buf))
  (var end start)
  (when n
    (def step (or (syntax-fn buf :expression-end) word-end))
    (repeat n
      (def e (step buf end))
      (unless (and e (text/pos< end e)) (error "not that many expressions after the cursor"))
      (set end e)))
  (def space (formats/separator buf))
  (def after (get (text/line-at buf (first end)) (last end)))
  (def before (when (> (last start) 0) (in (text/line-at buf (first start)) (dec (last start)))))
  (text/goto buf end)
  (text/insert-string buf (string ")" (if (and after (not (cells/blank? after)) (not (close-brackets after))) space "")))
  (text/goto buf start)
  (text/insert-string buf (string (if (and before (not (cells/blank? before)) (not (open-brackets before))
                                        (not (quote-marks before)))
                                 space "")
                               "(")))

(defcommand move-past-close-and-reindent
  "Move past the next closing bracket, bringing it up to the text
  before it if it was on a line of its own, then start a new, indented
  line." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (print-only buf "editing/move-past-close-and-reindent")
  (var close (next-close buf (text/point buf)))
  (unless close (error "no closing bracket after the cursor"))
  (def comment? (or (syntax-fn buf :comment-line?) (fn [buf l] false)))
  # A bracket alone at the start of its line joins the line before,
  # unless that would put it in a comment.
  (while (and (> (first close) 0)
              (= (last close) (first-text-col buf (first close)))
              (not (comment? buf (dec (first close)))))
    (join-line buf (first close))
    (set close (text/point buf)))
  (text/goto buf [(first close) (inc (last close))])
  (text/insert buf [10])
  (def l (buf :line))
  (when-let [col (line-indentation buf l)]
    (indent-line-to buf l col))
  (text/goto buf [l (first-text-col buf l)]))

(defcommand undo "Undo the last change." :repeat []
  (def buf (buffer/current))
  (if (empty? (buf :composition))
    (unless (text/undo buf) (error "nothing to undo"))
    (array/clear (buf :composition))))

(defcommand redo "Redo the last change undone." :repeat []
  (editor/commit-composition)
  (unless (text/redo (buffer/current)) (error "nothing to redo")))

(defn region []
  (def buf (buffer/current))
  (unless (buf :mark) (error "no mark set"))
  [(buf :mark) (text/point buf)])

(defn- note-source
  "Remember if ring entry `cps` came from a braille buffer. Print can
  hold braille characters of its own, which a paste must leave alone,
  so the characters alone can't say."
  [cps from-braille]
  (def ed (editor))
  (when from-braille
    (unless (ed :ring-braille) (put ed :ring-braille @{}))
    (put (ed :ring-braille) cps true)))

(defn ring-push
  "Put code points `cps` at the front of the copy ring, as copy does."
  [cps]
  (def ed (editor))
  (note-source cps (formats/braille-canonical? (buffer/current)))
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
          (array/concat out (native/utf8-decode
                              (get (native/louis-back-translate (text/table-for buf :in)
                                                           (native/utf8-encode (array/slice cps s e)))
                                   :text ""))))
        (repeat (- j e) (array/push out 32))
        (set i j))
      (do (array/push out (in cps i)) (++ i))))
  out)

(defcommand copy "Copy the region to the copy ring." []
  (editor/commit-composition)
  (def [a z] (region))
  (ring-push (text/slice-range (buffer/current) a z))
  (put (buffer/current) :mark nil)
  (message "copied"))

(defcommand cut "Cut the region to the copy ring." []
  (editor/commit-composition)
  (def [a z] (region))
  (def buf (buffer/current))
  (ring-push (text/delete-range buf a z))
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
  (def end (dec (text/line-count buf)))
  (def gone
    (cond
      (< l end) (text/delete-range buf [l 0] [(inc l) 0])
      # The last line: its break is the one before it.
      (> l 0) (let [cps (text/delete-range buf [(dec l) (text/line-length buf (dec l))] [l (text/line-length buf l)])]
                (array/concat (array/slice cps 1) @[10]))
      (array/concat (text/delete-range buf [0 0] [0 (text/line-length buf 0)]) @[10])))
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
    (ring-push gone))
  (def last-line (dec (text/line-count buf)))
  (text/goto buf [(max 0 (min last-line (if (< dir 0) (dec l) l))) 0]))

(defcommand cut-line-up
  "Cut this line to the copy ring and go to the line before it. Again
  straight away adds that line to the same cut." []
  (cut-line -1 :editing/cut-line-up))

(defcommand cut-line-down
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
    (text/delete-range buf a z))
  (def start (text/point buf))
  (def entry (in ring (ed :ring-index)))
  # Braille going into print is read as print, unless spc+u asks for
  # the characters as they are.
  (text/insert buf (if (and (get-in ed [:ring-braille entry])
                         (not (formats/braille-canonical? buf))
                         (not (editor/argument)))
                  (read-braille buf entry)
                  entry))
  (put ed :last-paste [start (text/point buf)]))

(defn- rotate [step]
  (def ed (editor))
  (def n (length (ed :copy-ring)))
  (when (= n 0) (error "copy ring is empty"))
  (put ed :ring-index (% (+ (ed :ring-index) step n) n)))

(defcommand paste
  "Paste the copy ring entry at the pointer. Braille copied from a
  braille buffer is read as print when pasted into a print buffer, with
  that buffer's input table; spc+u first pastes the characters as they
  are." []
  (def ed (editor))
  # A plain paste never replaces: it adds another copy.
  (put ed :last-command nil)
  (paste-at-pointer))

(defcommand paste-older "Move the ring pointer to an older entry and paste it." []
  (rotate 1)
  (paste-at-pointer))

(defcommand paste-newer "Move the ring pointer to a newer entry and paste it." []
  (rotate -1)
  (paste-at-pointer))

(defcommand insert-date
  "Put today's date at the cursor; with spc+u first, the time too. In a
  braille buffer it goes in as braille, in your output table." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def text (editor/date-text (editor/argument)))
  (if (formats/braille-canonical? buf)
    (text/insert buf (native/utf8-decode (get (native/louis-translate (text/table-for buf :out) text) :braille)))
    (text/insert-string buf text)))
