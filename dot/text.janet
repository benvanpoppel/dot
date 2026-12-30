# dot/text.janet - buffers: lines of text, the cursor, the mark, undo,
# and loading and saving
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

# Buffers.
#
# A buffer holds its canonical text as lines; each line is an array of
# Unicode code points. What the text is - print, or Unicode braille
# (U+2800-U+28FF) - is the source-format setting; how it is shown is the
# buffer's view (see formats.janet). Positions are [line col], col
# counted in code points of the canonical text.

(import ./native)
(import spork/path)
(import ./cells)
(import ./tables)
(import ./settings)
(import ./hooks)

(def auto-modes
  "Which major mode a file opens in, by its name: glob -> mode.
  \".janet\" is short for \"*.janet\"; \"Makefile\" is a whole name; `*`
  and `?` work as usual. The most specific matching glob wins. defmode's
  :files fills it in, autoload's :modes too, and init.janet may simply
  put more: (put auto-modes \".log\" :list)."
  @{})

(def interpreter-modes
  "Modes for files whose first line is #! naming an interpreter:
  [interpreter mode] pairs, filled in by defmode's :interpreters."
  @[])

(def content-modes
  "Modes for files whose content says what they are: [test mode] pairs,
  filled in by defmode's :content. A test is a string the file starts
  with (after spaces, ignoring case) or a function of the text."
  @[])

(defn- interpreter-of
  "The program a #! first line names: #!/usr/bin/env janet -> janet."
  [text]
  (when (string/has-prefix? "#!" text)
    (def line (first (string/split "\n" text)))
    (def words (filter |(not (empty? $)) (string/split " " (string/slice line 2))))
    (def prog (path/basename (or (first words) "")))
    (if (and (= prog "env") (> (length words) 1))
      (path/basename (in words 1))
      prog)))

(defn auto-mode
  "The mode auto-modes gives a file called `name`, or nil."
  [name]
  (var best nil)
  (eachp [g m] auto-modes
    (when (and (settings/glob-match? g name)
               (or (nil? best) (> (settings/glob-weight g) (settings/glob-weight (first best)))))
      (set best [g m])))
  (when best (last best)))

(defn mode-for-file
  "The major mode a file opens in, from what it says about itself: a #!
  line (the mode for its interpreter, or program mode), then content a
  mode recognises, then its name; :text otherwise. (Its own dot: line and folder settings, which
  come first, are read with its settings.)"
  [path &opt text]
  (def text (or text ""))
  (def name (path/basename path))
  (or
    (when-let [prog (interpreter-of text)]
      # janet1.43 is janet too. A script in a language with no mode of
      # its own is still a program: its lines are kept.
      (or (some (fn [[p m]] (when (string/has-prefix? p prog) m)) interpreter-modes)
          :program))
    (let [head (string/ascii-lower (string/triml (string/slice text 0 (min 512 (length text)))))]
      (some (fn [[t m]] (when (if (function? t) (t text)
                                 (string/has-prefix? (string/ascii-lower t) head))
                          m))
            content-modes))
    (auto-mode name)
    :text))

# ------------------------------------------------------------------
# What a buffer is
#
# A buffer is a table. These are all the fields Dot's own code gives
# one; an app may add its own under a name of its own.
#
# Always there (see `new`):
#   :name :mode :file :view      what it is called, its major mode, its
#                                file if any, its view (nil: the default)
#   :lines :line :col            its text, an array of lines of code
#                                points, and the cursor
#   :mark                        the mark, [line col], or nil
#   :modified :read-only
#   :locals :minor-modes         its own setting values; its minor modes
#   :undo :redo :undo-open :recording   undo history (use undo-boundary,
#                                forget-undo)
#   :composition                 cells typed and not yet back-translated
#
# Set by Dot as it goes:
#   :file-settings :folder-settings :settings-problems   from its file
#                                and folders (settings.janet)
#   :completion :completion-point   a name being completed
#   :mark-before :swapping       for region/set-mark pressed twice
#
# For a mode or app to set, and Dot to act on:
#   :on-close (fn [])            called once when the buffer is closed
#   :key-handler (fn [ev])       asked first what a key does: returns a
#                                command name or function, or nil
#   :input-start [line col]      typing before here goes to the end
#                                (a story's or a shell's input line)
#   :items :activate             a list buffer's items, one a line, and
#                                (fn [item]) for return on one
#   :directory                   the folder it is about, if not its file's
#   :whole                       it shows only some lines of something
#                                (a folded document): a table of
#                                  :lines (fn [buf])       every line
#                                  :line (fn [buf l])      which of them
#                                                          buffer line l is
#                                  :goto (fn [buf l c])    go to one,
#                                                          revealing it
#                                  :breaks (fn [buf l])    cells in buffer
#                                                          line l where a
#                                                          display line may
#                                                          start
#                                Use whole-lines, whole-line and
#                                goto-whole below.
#
# Belonging to particular modes: :document and :on-progress (documents),
# :game (stories), :mail :mailbox :search :pages (mail), :archive
# (archives), :marks (file manager), :customise-group, :janet-scan.

(defn whole-lines
  "Every line of what the buffer shows: its own lines, unless it is
  showing only some of them (a folded document)."
  [buf]
  (if-let [f (get-in buf [:whole :lines])] (f buf) (buf :lines)))

(defn whole-line
  "Which line, of all of them, buffer line `l` (default: the cursor's) is."
  [buf &opt l]
  (default l (buf :line))
  (if-let [f (get-in buf [:whole :line])] (f buf l) l))

(defn make
  "Make a buffer. :format, if given, sets its source format (:text,
  :braille); :mode is its major mode (see modes.janet), :text if not
  given."
  [&named name format mode text file read-only]
  (default mode :text)
  (default text "")
  (def lines (map |(native/utf8-decode $) (string/split "\n" text)))
  @{:name (or name "untitled")
    :mode mode
    # How it is shown: a view of its source format, or nil for the
    # format's default.
    :view nil
    :file file
    :lines (array ;lines)
    :line 0
    :col 0
    :mark nil
    :modified false
    :read-only (truthy? read-only)
    # This buffer's own setting values (see settings.janet).
    :locals (if format @{:source-format format} @{})
    # Minor modes, in lookup order. Each is a keyword in keymap/minor-modes.
    :minor-modes @[]
    # Undo: a list of change groups, newest last. See record-change.
    :undo @[]
    :redo @[]
    :undo-open false
    :recording nil
    # Cells typed but not yet back-translated (contracted input).
    :composition @[]})

# ------------------------------------------------------------------
# Undo
#
# insert and delete-range record what they changed:
#   [:insert start end cps]   cps were inserted from start to end
#   [:delete start cps]       cps were deleted at start
# The editor calls undo-boundary between commands, so one command's
# changes form one group.

(def- undo-limit 1000)

(defn undo-boundary "End the current undo step: what is done next is undone separately." [buf] (put buf :undo-open false))

(defn forget-undo
  "Drop the buffer's undo history and count it unmodified: for buffers
  whose text comes from elsewhere (a story, a program's output)."
  [buf]
  (put buf :undo @[])
  (put buf :redo @[])
  (put buf :undo-open false)
  (put buf :modified false))

(defn- record-change [buf entry]
  (if-let [rec (buf :recording)]
    (array/push rec entry)
    (do
      (unless (buf :undo-open)
        (array/push (buf :undo) @[])
        (when (> (length (buf :undo)) undo-limit) (array/remove (buf :undo) 0))
        (put buf :undo-open true)
        (array/clear (buf :redo)))
      (array/push (last (buf :undo)) entry))))

(defn table-for
  "The table list a buffer uses for :in, :out or :isearch: its setting,
  else the mode's own (with user rules). A setting for a mode doesn't
  reach the modes under it that come with tables of their own, or are
  under one that does: a table for text isn't one for code."
  [buf dir]
  (def name ({:in :input-table :out :output-table :isearch :isearch-table} dir))
  (def v (settings/setting buf name))
  (def from (when v (settings/setting-mode buf name)))
  (if (and v (or (nil? from)
                 (nil? (some |(get-in tables/base-tables [$ dir])
                             (take-until |(= $ from) (settings/mode-chain (buf :mode)))))))
    v
    (tables/table-list (buf :mode) dir)))

(defn source-format "The buffer's source format: :text, :braille..." [buf] (settings/setting buf :source-format))

# ------------------------------------------------------------------
# Positions

(defn point "The cursor's position: [line col]." [buf] [(buf :line) (buf :col)])

(defn pos< "Whether position [l1 c1] comes before [l2 c2]." [[l1 c1] [l2 c2]] (or (< l1 l2) (and (= l1 l2) (< c1 c2))))

(defn ordered "Two positions, the earlier first." [a b] (if (pos< b a) [b a] [a b]))

(defn line-count "How many lines the buffer has." [buf] (length (buf :lines)))
(defn line-at "Line `i`: an array of code points." [buf i] (get-in buf [:lines i]))
(defn line-length "How many characters line `i` has." [buf i] (length (line-at buf i)))

(defn clamp-point
  "Keep the cursor inside the buffer."
  [buf]
  (def nl (line-count buf))
  (put buf :line (max 0 (min (buf :line) (dec nl))))
  (put buf :col (max 0 (min (buf :col) (line-length buf (buf :line)))))
  buf)

(defn goto "Put the cursor at [line col], kept within the text." [buf [l c]]
  (put buf :line l)
  (put buf :col c)
  (clamp-point buf))

(defn line-string "Line `i` as a string." [buf i] (native/utf8-encode (line-at buf i)))

(defn text
  "The buffer as a string (Unicode braille for braille buffers): what
  shows, so only the narrowed part if it is narrowed."
  [buf]
  (string/join (map native/utf8-encode (buf :lines)) "\n"))

# ------------------------------------------------------------------
# Narrowing
#
# Narrowed to a region, a buffer holds only the region as its lines, so
# every command works within it as on any buffer; the rest is set aside
# in :narrowed - {:before :head :tail :after}, the lines before, the
# start of the first line, the end of the last, the lines after - with
# the undo history from before. Widening puts it back, turning the
# changes made while narrowed into changes to the whole, so undo goes
# on through both. Saving writes the whole.

(defn narrowed? "Whether the buffer shows only part of itself (narrow)." [buf] (truthy? (buf :narrowed)))

(defn- to-whole
  "Position [l c] in the narrowed part, counted in the whole buffer."
  [n [l c]]
  [(+ l (length (n :before))) (if (= l 0) (+ c (length (n :head))) c)])

(defn- joined-lines
  "Every line of the buffer, narrowed part and the rest together, as new
  arrays."
  [buf]
  (def n (buf :narrowed))
  (if (nil? n)
    (map array/slice (buf :lines))
    (do
      (def mid (map array/slice (buf :lines)))
      (put mid 0 (array/concat (array/slice (n :head)) (in mid 0)))
      (def last-i (dec (length mid)))
      (put mid last-i (array/concat (in mid last-i) (n :tail)))
      (array/concat (map array/slice (n :before)) mid (map array/slice (n :after))))))

(defn whole-text
  "The whole buffer as a string, whatever it is narrowed to: what saving
  writes."
  [buf]
  (string/join (map native/utf8-encode (joined-lines buf)) "\n"))

(defn offset-of
  "How many characters come before position [l c] (a newline counts
  one); with `whole`, counted in the whole buffer if it's narrowed."
  [buf [l c] &opt whole]
  (def n (buf :narrowed))
  (def [l c] (if (and whole n) (to-whole n [l c]) [l c]))
  (def lines (if (and whole n) (joined-lines buf) (buf :lines)))
  (var k c)
  (for i 0 l (+= k (inc (length (in lines i)))))
  k)

(defn size
  "How many characters the buffer has; with `whole`, the whole of it if
  it's narrowed."
  [buf &opt whole]
  (def lines (if whole (joined-lines buf) (buf :lines)))
  (+ (sum (map length lines)) (dec (length lines))))

(defn widen
  "Show the whole buffer again. Changes made while narrowed join the undo
  history from before."
  [buf]
  (when-let [n (buf :narrowed)]
    (def conv |(to-whole n $))
    (def p (conv [(buf :line) (buf :col)]))
    (def m (when-let [mk (buf :mark)] (conv mk)))
    (def moved (map (fn [group]
                      (map (fn [e]
                             (match e
                               [:insert s en cps] [:insert (conv s) (conv en) cps]
                               [:delete s cps] [:delete (conv s) cps]))
                           group))
                    (buf :undo)))
    (put buf :lines (joined-lines buf))
    (put buf :narrowed nil)
    # Redo from before still holds if nothing was changed while narrowed.
    (put buf :redo (if (empty? moved) (n :redo) @[]))
    (put buf :undo (array/concat (n :undo) moved))
    (put buf :undo-open false)
    (goto buf p)
    (put buf :mark m))
  buf)

(defn narrow
  "Show only the text between positions `a` and `b`; narrowed already,
  narrow further."
  [buf a b]
  (def [[l1 c1] [l2 c2]] (ordered a b))
  (if-let [n (buf :narrowed)]
    (let [wa (to-whole n [l1 c1]) wb (to-whole n [l2 c2])]
      (widen buf)
      (narrow buf wa wb))
    (do
      (def lines (buf :lines))
      (def [pl pc] [(buf :line) (buf :col)])
      (def mid
        (if (= l1 l2)
          @[(array/slice (in lines l1) c1 c2)]
          (array/concat @[(array/slice (in lines l1) c1)]
                        (map array/slice (array/slice lines (inc l1) l2))
                        @[(array/slice (in lines l2) 0 c2)])))
      (put buf :narrowed @{:before (array/slice lines 0 l1)
                           :head (array/slice (in lines l1) 0 c1)
                           :tail (array/slice (in lines l2) c2)
                           :after (array/slice lines (inc l2))
                           :undo (buf :undo) :redo (buf :redo)})
      (put buf :lines mid)
      (put buf :undo @[])
      (put buf :redo @[])
      (put buf :undo-open false)
      (put buf :mark nil)
      # The cursor stays where it was if that's in the region.
      (goto buf (if (and (not (pos< [pl pc] [l1 c1])) (not (pos< [l2 c2] [pl pc])))
                  [(- pl l1) (if (= pl l1) (- pc c1) pc)]
                  [0 0]))))
  buf)

# ------------------------------------------------------------------
# Editing

(defn insert
  "Insert code points at the cursor; 10 (newline) splits the line."
  [buf cps]
  (when (buf :read-only) (error (string (buf :name) " is read-only")))
  # A buffer with an input area (a game, a shell) takes typing only
  # there: typing elsewhere goes to the end.
  (when-let [s (buf :input-start)]
    (when (pos< [(buf :line) (buf :col)] s)
      (put buf :line (dec (length (buf :lines))))
      (put buf :col (length (last (buf :lines))))))
  (def start [(buf :line) (buf :col)])
  (each cp cps
    (def l (buf :line))
    (def c (buf :col))
    (def line (line-at buf l))
    # Keep the mark pointing at the same text.
    (when-let [[ml mc] (buf :mark)]
      (cond
        (and (= ml l) (> mc c))
        (put buf :mark (if (= cp 10) [(inc l) (- mc c)] [l (inc mc)]))
        (and (> ml l) (= cp 10))
        (put buf :mark [(inc ml) mc])))
    (if (= cp 10)
      (do
        (def rest (array/slice line c))
        (array/remove line c (- (length line) c))
        (array/insert (buf :lines) (inc l) rest)
        (put buf :line (inc l))
        (put buf :col 0))
      (do
        (array/insert line c cp)
        (put buf :col (inc c)))))
  (unless (empty? cps)
    (record-change buf [:insert start [(buf :line) (buf :col)] (array/slice cps)]))
  (put buf :modified true)
  buf)

(defn goto-whole
  "Go to [line col] counted among all the lines, revealing it if it is
  out of sight."
  [buf [l c]]
  (if-let [f (get-in buf [:whole :goto])] (f buf l c) (goto buf [l c])))

(defn insert-string "Insert the string `s` at the cursor." [buf s] (insert buf (native/utf8-decode s)))

(defn slice-range
  "Code points between two positions, newlines as 10."
  [buf a b]
  (def [[l1 c1] [l2 c2]] (ordered a b))
  (if (= l1 l2)
    (array/slice (line-at buf l1) c1 c2)
    (do
      (def out (array/slice (line-at buf l1) c1))
      (for l (inc l1) l2
        (array/push out 10)
        (array/concat out (line-at buf l)))
      (array/push out 10)
      (array/concat out (array/slice (line-at buf l2) 0 c2))
      out)))

(defn delete-range
  "Delete between two positions; returns the deleted code points and
  leaves the cursor at the start of the range."
  [buf a b]
  (when (buf :read-only) (error (string (buf :name) " is read-only")))
  (def [[l1 c1] [l2 c2]] (ordered a b))
  (when-let [s (buf :input-start)]
    (when (pos< [l1 c1] s)
      # Backspacing past the start of what you're typing, or changing
      # what's before it.
      (error (if (= s [l2 c2]) "start of input" "read-only text"))))
  (def removed (slice-range buf a b))
  (def head (array/slice (line-at buf l1) 0 c1))
  (def tail (array/slice (line-at buf l2) c2))
  (array/remove (buf :lines) l1 (inc (- l2 l1)))
  (array/insert (buf :lines) l1 (array/concat head tail))
  (goto buf [l1 c1])
  # Keep the mark pointing at the same text.
  (when-let [m (buf :mark)]
    (def [ml mc] m)
    (put buf :mark
         (cond
           (not (pos< [l1 c1] m)) m
           (not (pos< [l2 c2] m)) [l1 c1]
           (= ml l2) [l1 (+ c1 (- mc c2))]
           [(- ml (- l2 l1)) mc])))
  (unless (empty? removed) (record-change buf [:delete [l1 c1] removed]))
  (put buf :modified true)
  removed)

(defn delete-forward
  "Delete one code point after the cursor (joining lines at the end)."
  [buf]
  (def l (buf :line))
  (def c (buf :col))
  (cond
    (< c (line-length buf l)) (delete-range buf [l c] [l (inc c)])
    (< l (dec (line-count buf))) (delete-range buf [l c] [(inc l) 0])
    @[]))

(defn- apply-inverse [buf entry]
  (match entry
    [:insert start end _] (delete-range buf start end)
    [:delete start cps] (do (goto buf start) (insert buf cps))))

(defn- replay [buf from to]
  (def group (array/pop (buf from)))
  (when group
    (put buf :recording @[])
    (each e (reverse group) (apply-inverse buf e))
    (array/push (buf to) (buf :recording))
    (put buf :recording nil)
    (put buf :undo-open false)
    true))

(defn undo "Undo the last change group; false if there is none." [buf]
  (put buf :undo-open false)
  (replay buf :undo :redo))

(defn redo "Redo the last undone group; false if there is none." [buf]
  (replay buf :redo :undo))

(defn delete-backward
  "Delete one code point before the cursor (joining lines at column 0)."
  [buf]
  (def l (buf :line))
  (def c (buf :col))
  (cond
    (> c 0) (delete-range buf [l (dec c)] [l c])
    (> l 0) (delete-range buf [(dec l) (line-length buf (dec l))] [l 0])
    @[]))

# ------------------------------------------------------------------
# Motion

(defn- blank-at? [line i] (cells/blank? (in line i)))

(defn word-forward "Move the cursor to the start of the next word." [buf]
  (var [l c] (point buf))
  (def line (line-at buf l))
  (if (>= c (length line))
    (when (< l (dec (line-count buf))) (goto buf [(inc l) 0]))
    (do
      (while (and (< c (length line)) (not (blank-at? line c))) (++ c))
      (while (and (< c (length line)) (blank-at? line c)) (++ c))
      (goto buf [l c]))))

(defn word-backward "Move the cursor to the start of this word, or the one before." [buf]
  (var [l c] (point buf))
  (if (= c 0)
    (when (> l 0) (goto buf [(dec l) (line-length buf (dec l))]))
    (do
      (def line (line-at buf l))
      (while (and (> c 0) (blank-at? line (dec c))) (-- c))
      (while (and (> c 0) (not (blank-at? line (dec c)))) (-- c))
      (goto buf [l c]))))

(defn char-forward "Move the cursor on a character, to the next line at the end of one." [buf]
  (def [l c] (point buf))
  (if (< c (line-length buf l))
    (goto buf [l (inc c)])
    (when (< l (dec (line-count buf))) (goto buf [(inc l) 0]))))

(defn char-backward "Move the cursor back a character, to the line before at the start of one." [buf]
  (def [l c] (point buf))
  (if (> c 0)
    (goto buf [l (dec c)])
    (when (> l 0) (goto buf [(dec l) (line-length buf (dec l))]))))

(defn line-forward "Move the cursor down a line." [buf]
  (when (< (buf :line) (dec (line-count buf)))
    (goto buf [(inc (buf :line)) 0])))

(defn line-backward "Move the cursor up a line." [buf]
  (when (> (buf :line) 0)
    (goto buf [(dec (buf :line)) 0])))

(defn blank-line? "Whether line `l` is empty or only spaces." [buf l] (all cells/blank? (line-at buf l)))

(defn paragraph-forward
  "Move to the start of the next paragraph (lines separated by blank
  lines), or the end of the buffer."
  [buf]
  (var l (buf :line))
  (def n (line-count buf))
  (while (and (< l n) (not (blank-line? buf l))) (++ l))
  (while (and (< l n) (blank-line? buf l)) (++ l))
  (if (< l n)
    (goto buf [l 0])
    (goto buf [(dec n) (line-length buf (dec n))])))

(defn paragraph-backward
  "Move to the start of this paragraph, or of the previous one if
  already there."
  [buf]
  (var l (buf :line))
  (when (= 0 (buf :col)) (-- l))
  (while (and (> l 0) (blank-line? buf l)) (-- l))
  (while (and (> l 0) (not (blank-line? buf (dec l)))) (-- l))
  (goto buf [(max l 0) 0]))

# ------------------------------------------------------------------
# Search

(defn- fold [cp] (if (<= 65 cp 90) (+ cp 32) cp))

(defn- match-at? [line c nd]
  (var ok (<= (+ c (length nd)) (length line)))
  (var k 0)
  (while (and ok (< k (length nd)))
    (unless (= (fold (in line (+ c k))) (in nd k)) (set ok false))
    (++ k))
  ok)

(defn search-backward
  "Find code points `needle` starting before `from`; returns [line col]
  or nil. Matching as in search-forward."
  [buf needle from]
  (def nd (map fold needle))
  (when (> (length nd) 0)
    (var found nil)
    (var l (first from))
    (var c (dec (last from)))
    (while (and (nil? found) (>= l 0))
      (def line (line-at buf l))
      (while (and (nil? found) (>= c 0))
        (if (match-at? line c nd) (set found [l c]) (-- c)))
      (-- l)
      (when (>= l 0) (set c (line-length buf l))))
    found))

(defn search-forward
  "Find code points `needle` at or after `from`; returns [line col] or nil.
  Print text is matched case-insensitively for ASCII."
  [buf needle from]
  (def nd (map fold needle))
  (def nlen (length nd))
  (when (> nlen 0)
    (var found nil)
    (var l (first from))
    (var start (last from))
    (while (and (nil? found) (< l (line-count buf)))
      (def line (line-at buf l))
      (var c start)
      (while (and (nil? found) (<= (+ c nlen) (length line)))
        (var ok true)
        (var k 0)
        (while (and ok (< k nlen))
          (unless (= (fold (in line (+ c k))) (in nd k)) (set ok false))
          (++ k))
        (if ok (set found [l c]) (++ c)))
      (++ l)
      (set start 0))
    found))

# ------------------------------------------------------------------
# Files

(defn- brf-file? [path] (string/has-suffix? ".brf" (string/ascii-lower path)))

(defn braille-text?
  "True if every character other than spaces and newlines is a braille
  pattern (and there is at least one)."
  [s]
  (var any false)
  (var ok true)
  (each cp (native/utf8-decode s)
    (cond
      (cells/braille-cp? cp) (set any true)
      (index-of cp [10 13 32 9]) nil
      (set ok false)))
  (and any ok))

(defn- load-file-contents
  [path]
  (def raw (if (os/stat path) (slurp path) ""))
  (def name (path/basename path))
  (cond
    (braille-text? raw)
    [:braille (make :name name :mode :braille :file path :text (string/replace-all "\r" "" raw))]
    (brf-file? path)
    (let [s (string/replace-all "\r" "" raw)
          lines (map (fn [ln] (native/utf8-encode (map |(cells/cell->cp (cells/brf->cell $)) ln)))
                     (string/split "\n" s))]
      [:braille (make :name name :mode :braille :file path :text (string/join lines "\n"))])
    (let [mode (mode-for-file path raw)
          mode (if-let [f (hooks/wiring :mode-wanted)] (f mode) mode)]
      [:text (make :name name :mode mode :file path :text raw)])))

(defn load-file
  "Read a file into a new buffer. .brf files and files of Unicode
  braille become braille buffers in braille mode; .janet files open in
  Janet mode;
  anything else is print text. Folder and file settings are read too;
  any problems with them are in the buffer's :settings-problems."
  [path]
  (def [detected buf] (load-file-contents path))
  (put buf :settings-problems
       (settings/load-file-settings buf path (if (os/stat path) (slurp path) "")))
  # What the file looks like decides the format, unless its file or
  # folder settings say otherwise.
  (unless (index-of (settings/setting-source buf :source-format) ["file" "folder"])
    (settings/set-local buf :source-format detected))
  buf)

(defn save-file
  "Write the buffer to its file (or `path`). Braille buffers saved as
  .brf become braille ASCII; others are written as UTF-8."
  [buf &opt path]
  (def p (or path (buf :file)))
  (assert p "buffer has no file")
  # The whole of it, however it's narrowed.
  (def out
    (if (and (= (source-format buf) :braille) (brf-file? p))
      (string/join
        (map (fn [line] (string/from-bytes ;(map |(cells/cell->brf (or (cells/cp->cell $) 0)) line)))
             (joined-lines buf))
        "\n")
      (whole-text buf)))
  (spit p out)
  (put buf :file p)
  (put buf :modified false)
  p)
