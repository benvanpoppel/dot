# dot/render.janet - rendering a buffer line onto the display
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

# Rendering a buffer line onto the display.
#
# The cells for the cursor's line (from the buffer's view) are broken
# into display-width segments at word boundaries, and the segment that
# holds the cursor is shown. Dots 7-8 mark the cursor (blinking) and the
# region (steady).

(import ./native :as n)
(import ./cells)
(import ./buffer :as b)
(import ./settings :as s)
(import ./formats :as f)

(defn segments
  "Break `n` cells into display segments of at most `width`, breaking
  after a blank cell when possible. `breaks`, if given, marks other
  cells a segment may start at (breaks i is true): where a new word
  begins with no blank before it. Returns an array of [start end]."
  [cells width &opt breaks]
  (def n (length cells))
  (def out @[])
  (var s 0)
  (while (< s n)
    (if (<= (- n s) width)
      (do (array/push out [s n]) (set s n))
      (do
        (var e (+ s width))
        (while (and (> e s) (not= 0 (in cells (dec e))) (not (get breaks e))) (-- e))
        (when (= e s) (set e (+ s width)))
        (array/push out [s e])
        (set s e))))
  (if (empty? out) (array/push out [0 0]))
  out)

(defn segment-for
  "The segment that shows cell `c`. A cursor just past a full last
  segment gets an empty segment of its own."
  [segs c width]
  (var found nil)
  (each [s e] segs
    (when (and (nil? found) (<= s c) (< c e)) (set found [s e])))
  (or found
      (let [[s e] (last segs)]
        (if (and (= c e) (>= (- e s) width)) [e e] [s e]))))

# ------------------------------------------------------------------
# Layout
#
# The buffer's text is laid out in blocks: with the wrap setting at
# :lines, every line is a block of its own; at :reflow, a paragraph
# (lines up to a blank line) is one block, its lines joined by the
# format's separator. A block is rendered by the buffer's view, then
# wrapped into display lines at word boundaries. Every cell keeps the
# canonical position [line col] it came from, so cursor, mark, region
# and routing all work through any layout.

(defn wrap-mode
  "The buffer's wrapping: :lines or :reflow."
  [buf]
  (def v (s/setting buf :wrap))
  (if (= v :auto) (if (f/braille-canonical? buf) :lines :reflow) v))

(def- blank-line? b/blank-line?)

(def- max-block-lines
  "The most lines of text reflowed as one block. A longer paragraph is
  laid out in chunks of this many lines, counted from its start, so a
  book without blank lines stays quick to edit."
  24)

(defn block-of
  "The block holding line `l`: [first last] line numbers. A buffer's
  :line-alone? (fn [buf l]), if it has one, keeps lines it says so out
  of any paragraph even when paragraphs reflow (a message's headers)."
  [buf l]
  (def alone? (or (buf :line-alone?) (fn [_ _] false)))
  (defn apart? [i] (or (blank-line? buf i) (alone? buf i)))
  (if (or (= (wrap-mode buf) :lines) (apart? l))
    [l l]
    (do
      (var a l)
      (var z l)
      (while (and (> a 0) (not (apart? (dec a)))) (-- a))
      (while (and (< z (dec (b/line-count buf))) (not (apart? (inc z)))) (++ z))
      # Chunks of a long paragraph, fixed from its start.
      (def start (+ a (* max-block-lines (div (- l a) max-block-lines))))
      [start (min z (+ start max-block-lines -1))])))

(defn- pos<= [p q] (not (b/pos< q p)))

(defn sentence-units
  "Code point ranges [start end] splitting print `text` after each
  sentence: a lower-case letter, [.!?], perhaps closing quotes or
  brackets, spaces, then a capital (or an opening quote or bracket and a
  capital). Each range keeps the spaces after it."
  [cps]
  (def n (length cps))
  (defn ch [i] (if (< -1 i n) (in cps i) 0))
  (defn upper? [c] (or (<= 65 c 90) (and (>= c 0xC0) (<= c 0xDE))))
  (def closers [41 93 125 34 39 0x201D 0x2019])
  (def openers [40 91 123 34 39 0x201C 0x2018])
  (def out @[])
  (var start 0)
  (var i 0)
  (while (< i n)
    (if (index-of (ch i) [46 33 63])
      (do
        (var j (inc i))
        (while (index-of (ch j) closers) (++ j))
        (var k j)
        (while (= (ch k) 32) (++ k))
        (def next-start (if (index-of (ch k) openers) (ch (inc k)) (ch k)))
        (defn lower? [c] (or (<= 97 c 122) (and (>= c 0xDF) (<= c 0xFF))))
        # Only after a word ending in lower case: a capitals passage
        # ("ADVENTURE I. A SCANDAL") must stay in one piece.
        (if (and (> k j) (< k n) (upper? next-start) (lower? (ch (dec i))))
          (do (array/push out [start k]) (set start k) (set i k))
          (set i (inc i))))
      (++ i)))
  (when (< start n) (array/push out [start n]))
  out)

(defn- render-units
  "Render a block's text through the buffer's view a sentence at a time
  (print only), so an edit retranslates just its sentence and the rest
  comes from the translation cache. Returns {:cells :input-pos} for the
  whole text."
  [buf text cursor]
  (if (f/braille-canonical? buf)
    (f/render-text buf text cursor)
    (let [cps (n/utf8-decode text)
          cells @[]
          ip @[]]
      (each [a z] (sentence-units cps)
        (def c (when (and cursor (<= a cursor) (or (< cursor z) (= z (length cps)))) (- cursor a)))
        (def r (f/render-text buf (n/utf8-encode (array/slice cps a z)) c))
        (array/concat cells (r :cells))
        (array/concat ip (map |(+ a $) (r :input-pos))))
      {:cells cells :input-pos ip})))

(defn- word-breaks
  "Where a display line may start inside a run of cells with no blanks:
  at each cell that begins a new word of the print `cps`, by the cells'
  positions in it. Braille that runs words together (grade 3's
  sequencing, \"to\" and \"by\" joined to the next word) can then be
  split between words to fill the display, not moved whole to the next
  line. An array, true at such cells."
  [cs input-pos cps]
  (def out (array/new-filled (length cs) false))
  (defn space? [i] (let [c (get cps i)] (and c (<= c 32))))
  (for i 1 (length cs)
    (def p (get input-pos i))
    (def q (get input-pos (dec i)))
    (when (and p q (> p q) (not= 0 (in cs i)) (not= 0 (in cs (dec i)))
               (not (space? p))
               # A space somewhere between the two cells' characters.
               (some space? (range (inc q) p)))
      (put out i true)))
  out)

(defn- keep-low-words
  "Break marks `marks`, less those straight after a word written all in
  the lower dots and joined to the next. Left at the end of a line it
  would read as punctuation (G3M's TO, 235, as an exclamation mark, AT,
  3, as an apostrophe; IS, ARE and others as colons, full stops...),
  whether or not it's joined to the word before too. So it goes to the next line with the word
  it's joined to. Returns a new array."
  [cs marks]
  (def out (array ;marks))
  # Where the word being looked at began: a mark, or after a blank.
  (var start 0)
  (for i 0 (length cs)
    (when (get marks i)
      (when (and (> i start)
                 (all |(= 0 (band $ 2r11001001)) (array/slice cs start i)))
        (put out i false))
      (set start i))
    (when (= 0 (in cs i)) (set start (inc i))))
  out)

(defn layout-block
  "Display lines for block [a z], wrapped to `width`: an array of
  {:cells @[...] :positions @[[line col] per cell] :start pos}.
  `cursor`, a position in the block, is passed on to the view."
  [buf [a z] width &opt cursor]
  (def charpos @[])
  (def parts @[])
  (for l a (inc z)
    (def line (b/line-at buf l))
    (for c 0 (length line) (array/push charpos [l c]))
    (array/push parts (n/utf8-encode line))
    (when (< l z) (array/push charpos [l (length line)])))
  (def text (string/join parts (f/separator buf)))
  (def cursor-index (when cursor (index-of cursor charpos (length charpos))))
  (def r (render-units buf text cursor-index))
  (def block-end [z (b/line-length buf z)])
  (def positions (map |(get charpos $ block-end) (r :input-pos)))
  (def cs (r :cells))
  (if (empty? cs)
    @[{:cells @[] :positions @[] :start [a 0]}]
    (map (fn [[s e]] {:cells (array/slice cs s e)
                      :positions (array/slice positions s e)
                      :start (in positions s)})
         (segments cs width
                   (when (s/setting buf :split-sequences)
                   (when-let [marks
                              (cond
                                (not (f/braille-canonical? buf))
                                (word-breaks cs (r :input-pos) (n/utf8-decode text))
                                # Braille made from print elsewhere (a document
                                # being viewed) says itself where words begin.
                                (and (get-in buf [:whole :breaks]) (= a z))
                                (when-let [at ((get-in buf [:whole :breaks]) buf a)]
                                  (def marks (array/new-filled (length cs) false))
                                  (each i at (when (< 0 i (length cs)) (put marks i true)))
                                  marks))]
                     (keep-low-words cs marks)))))))

(defn- cell-of
  "Cell of display line `dl` showing position `pos`: the cell for it, or
  for the contraction it is inside; past the end of the block, after
  the last cell."
  [dl pos block-end]
  (def ps (dl :positions))
  (def i (find-index |(pos<= pos $) ps))
  (cond
    (and i (deep= (in ps i) pos)) i
    i (max 0 (dec i))
    (deep= pos block-end) (length ps)
    (max 0 (dec (length ps)))))

(defn locate
  "Where position `pos` is shown: {:block [a z] :lines display-lines
  :k index :cell cell}. Pass `cursor` to render the block for the cursor."
  [buf pos width &opt cursor]
  (def block (block-of buf (first pos)))
  (def dls (layout-block buf block width cursor))
  (var k 0)
  (for i 0 (length dls)
    (when (pos<= ((in dls i) :start) pos) (set k i)))
  (def [_ z] block)
  {:block block :lines dls :k k
   :cell (cell-of (in dls k) pos [z (b/line-length buf z)])})

(defn next-display-line
  "Start of the display line after the one showing `pos`, or nil."
  [buf pos width]
  (def loc (locate buf pos width))
  (def [_ z] (loc :block))
  (cond
    (< (inc (loc :k)) (length (loc :lines))) ((in (loc :lines) (inc (loc :k))) :start)
    (< (inc z) (b/line-count buf)) [(inc z) 0]
    nil))

(defn previous-display-line
  "Start of the display line before the one showing `pos`, or nil."
  [buf pos width]
  (def loc (locate buf pos width))
  (def [a _] (loc :block))
  (cond
    (> (loc :k) 0) ((in (loc :lines) (dec (loc :k))) :start)
    (> a 0) ((last (layout-block buf (block-of buf (dec a)) width)) :start)
    nil))

(defn display-line-ends
  "Where the display line showing `pos` starts and ends: [start end]. The
  end of one that wraps is the space it breaks at (or its last character,
  broken within a word); of the last of a block, the end of its text."
  [buf pos width]
  (def loc (locate buf pos width))
  (def [_ z] (loc :block))
  (def lines (loc :lines))
  (def k (loc :k))
  [((in lines k) :start)
   (if (< (inc k) (length lines))
     (let [[l c] ((in lines (inc k)) :start)]
       (if (> c 0) [l (dec c)] [(dec l) (b/line-length buf (dec l))]))
     [z (b/line-length buf z)])])

# ------------------------------------------------------------------
# Frames

(defn render-buffer
  "Render the display line holding the cursor into `width` cells.
  `blink-on` shows the cursor; `mark-on` shows the mark in :mark style
  (it may blink at its own rate, or be steady). Returns {:dots buffer
  :positions @[pos per cell] :width width}; :positions is how routing
  keys find the text under a cell (nil over pending input)."
  [buf width blink-on &opt mark-on]
  (default mark-on true)
  (def point (b/point buf))
  (def loc (locate buf point width point))
  (def dl (in (loc :lines) (loc :k)))
  (def ccell (loc :cell))
  (def comp (buf :composition))
  # Show any pending contracted input in place, at the cursor.
  (def shown (array/concat (array/slice (dl :cells) 0 ccell) comp
                           (array/slice (dl :cells) ccell)))
  (def shown-pos (array/concat (array/slice (dl :positions) 0 ccell)
                               (map (fn [_] nil) comp)
                               (array/slice (dl :positions) ccell)))
  (def cursor (+ ccell (length comp)))
  (def [s e] (segment-for (segments shown width) cursor width))
  (def dots (buffer/new-filled width 0))
  (for k s e (put dots (- k s) (in shown k)))
  (defn mark-cell [k]
    (when (and (<= s k) (< k (+ s width)))
      (put dots (- k s) (bor (in dots (- k s)) cells/dots-7-8))))
  (when-let [m (buf :mark)]
    (case (s/setting buf :region-style)
      # Region: the whole of it in steady dots 7-8.
      :block (let [[rf rt] (b/ordered m point)]
               (for k s e
                 (when-let [p (in shown-pos k)]
                   (when (and (pos<= rf p) (b/pos< p rt)) (mark-cell k)))))
      # Mark: only its own cell.
      :mark (when mark-on
              (def mloc (locate buf m width))
              (when (and (deep= (mloc :block) (loc :block)) (= (mloc :k) (loc :k)))
                (mark-cell (let [c (mloc :cell)] (if (>= c ccell) (+ c (length comp)) c)))))))
  # Cursor: blinking dots 7-8.
  (when (and blink-on (< (- cursor s) width))
    (def k (- cursor s))
    (put dots k (bor (in dots k) cells/dots-7-8)))
  # Where a routing key past the text goes: the end of the block on its
  # last display line, else the last cell shown. Nowhere while input is
  # pending, as the text is about to move.
  (def past (when (empty? comp)
              (if (and (>= e (length shown))
                       (= (loc :k) (dec (length (loc :lines)))))
                (let [[_ z] (loc :block)] [z (b/line-length buf z)])
                (get shown-pos (dec e)))))
  {:dots dots :positions (array/slice shown-pos s e) :past past :width width})

(defn route->pos
  "The position under display cell `cell` of a frame from render-buffer:
  past the text, where the text ends. nil over pending input."
  [frame cell]
  (def ps (frame :positions))
  (if (< cell (length ps)) (in ps cell) (frame :past)))

(defn text-segments
  "The display segments of a print string: [start end] cell ranges,
  broken at words, `width` cells at most."
  [text width &opt tlist]
  (segments (get (n/louis-translate (or tlist "en-ueb-g2.ctb") text) :dots) width))

(defn render-text
  "Translate a print string for display (messages, prompts): the
  segment-th display segment of it, broken at words (the first if not
  given)."
  [text width &opt tlist segment]
  (default tlist "en-ueb-g2.ctb")
  (def cs (get (n/louis-translate tlist text) :dots))
  (def segs (segments cs width))
  (def [a z] (in segs (max 0 (min (or segment 0) (dec (length segs))))))
  (def dots (buffer/new-filled width 0))
  (for k a z (put dots (- k a) (in cs k)))
  dots)
