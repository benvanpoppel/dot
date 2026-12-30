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
# into display-width lines at word boundaries (see `fill`), and the one
# that holds the cursor is shown. Dots 7-8 mark the cursor (blinking) and the
# region (steady).

(import ./native)
(import ./cells)
(import ./text)
(import ./settings)
(import ./formats)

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

(defn fill
  "Display lines of at most `width` cells, as [cells positions] pairs,
  from `cells` and their `positions`. A line breaks after a blank cell
  where it can, or at a mark (`marks`, true where a word begins with no
  blank before it, in braille that runs words together). There the run
  of joined words is split in two, and `split` (fn [i]) -> nil or
  {:start :end :left :right} says what it becomes: the run is cells
  start to end, and its words before i and from i are written again as
  the end and the start of a line, {:cells :positions} each. So the end
  of a display line ends a sequence, as the end of a line does: G3M's IS
  there is spelled out, not joined (influence is ⠔⠋⠇⠥⠰⠑ | ⠊⠎⠀⠏⠓...).
  Each line is filled as far as it goes; a long word with nowhere to
  break is cut at the width."
  [cells positions width &opt marks split]
  (def out @[])
  (var w (array ;cells))
  (var p (array ;positions))
  # Each cell's index in `cells`, nil for one written again.
  (var o (seq [i :range [0 (length cells)]] i))
  (defn mark? [i] (and marks (get o i) (get marks (in o i))))
  (defn chain-start [i]
    (var k i)
    (while (and (> k 0) (not= 0 (in w (dec k)))) (-- k))
    k)
  (defn whole? [a z]
    # Cells a to z of the line are still the original ones, in order.
    (and (get o a) (get o (dec z)) (= (- (in o (dec z)) (in o a)) (- z a 1))))
  (while (> (length w) width)
    (def n (length w))
    # The fullest line ending at a blank.
    (var e width)
    (while (and (> e 0) (not= 0 (in w (dec e)))) (-- e))
    (var best (when (> e 0) @{:len e :at e}))
    # A fuller one splitting a run of joined words, nearest the width first.
    (var i (min (+ width 4) (dec n)))
    (while (and (> i 0) (> i (if best (best :len) 0)))
      (when (mark? i)
        (if-let [sp (and split (split (in o i)))]
          (let [a (chain-start i)
                z (+ a (- (sp :end) (sp :start)))]
            (when (and (= (get o a) (sp :start)) (<= z n) (whole? a z))
              (def len (+ a (length (get-in sp [:left :cells]))))
              (when (and (<= len width) (> len (if best (best :len) 0)))
                (set best @{:len len :at i :split sp :a a :z z})
                (break))))
          (when (<= i width)
            (set best @{:len i :at i})
            (break))))
      (-- i))
    (cond
      (nil? best)
      (do (array/push out [(array/slice w 0 width) (array/slice p 0 width)])
        (set w (array/slice w width)) (set p (array/slice p width)) (set o (array/slice o width)))
      (best :split)
      (let [{:split sp :a a :z z} best
            {:left l :right r} sp]
        (array/push out [(array/concat (array/slice w 0 a) (l :cells))
                         (array/concat (array/slice p 0 a) (l :positions))])
        (set w (array/concat (array ;(r :cells)) (array/slice w z)))
        (set p (array/concat (array ;(r :positions)) (array/slice p z)))
        (set o (array/concat (array/new-filled (length (r :cells)) nil) (array/slice o z))))
      (let [at (best :at)]
        (array/push out [(array/slice w 0 at) (array/slice p 0 at)])
        (set w (array/slice w at)) (set p (array/slice p at)) (set o (array/slice o at)))))
  (when (or (empty? out) (not (empty? w))) (array/push out [w p]))
  out)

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
  (def v (settings/setting buf :wrap))
  (if (= v :auto) (if (formats/braille-canonical? buf) :lines :reflow) v))

(def- blank-line? text/blank-line?)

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
      (while (and (< z (dec (text/line-count buf))) (not (apart? (inc z)))) (++ z))
      # Chunks of a long paragraph, fixed from its start.
      (def start (+ a (* max-block-lines (div (- l a) max-block-lines))))
      [start (min z (+ start max-block-lines -1))])))

(defn- pos<= [p q] (not (text/pos< q p)))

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
  (if (formats/braille-canonical? buf)
    (formats/render-text buf text cursor)
    (let [cps (native/utf8-decode text)
          cells @[]
          ip @[]]
      (each [a z] (sentence-units cps)
        (def c (when (and cursor (<= a cursor) (or (< cursor z) (= z (length cps)))) (- cursor a)))
        (def r (formats/render-text buf (native/utf8-encode (array/slice cps a z)) c))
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

(defn- print-split
  "For `fill`, in print rendered through the buffer's view: the run of
  joined words holding cell i, its words before i and from i rendered
  again each as a line of its own. `cps` is the block's print, `ip` each
  cell's character in it, `pos-of` a character's position, `render`
  (fn [text from]) the view, for a piece of the print starting at `from`."
  [cs ip cps pos-of render]
  (def n (length cs))
  (fn [i]
    (var a i)
    (while (and (> a 0) (not= 0 (in cs (dec a)))) (-- a))
    (var z i)
    (while (and (< z n) (not= 0 (in cs z))) (++ z))
    (def pa (get ip a))
    (def pb (get ip i))
    (def pz (if (< z n) (get ip z) (length cps)))
    (when (and pa pb pz (< pa pb pz))
      (defn piece [from to]
        (var t to)
        (while (and (> t from) (<= (in cps (dec t)) 32)) (-- t))
        (when (> t from)
          (def r (render (native/utf8-encode (array/slice cps from t)) from))
          {:cells (r :cells) :positions (map |(pos-of (+ from $)) (r :input-pos))}))
      (def l (piece pa pb))
      (def r (piece pb pz))
      (when (and l r) {:start a :end z :left l :right r}))))

(defn- braille-split
  "For `fill`, in a braille buffer whose lines say how their runs of
  joined words split (a document being viewed: its :whole :split).
  The pieces' cells take the positions of the cells they stand for."
  [buf l positions]
  (when-let [f (get-in buf [:whole :split])]
    (fn [i]
      (when-let [sp (f buf l i)]
        (def a (- i (sp :before)))
        (def z (+ i (sp :after)))
        (defn piece [cps from to]
          (def cs (keep cells/cp->cell cps))
          {:cells cs
           :positions (seq [k :range [0 (length cs)]] (in positions (min (+ from k) (dec to))))})
        {:start a :end z
         :left (piece (sp :left) a i)
         :right (piece (sp :right) i z)}))))

(defn layout-block
  "Display lines for block [a z], wrapped to `width`: an array of
  {:cells @[...] :positions @[[line col] per cell] :start pos}.
  `cursor`, a position in the block, is passed on to the view."
  [buf [a z] width &opt cursor]
  (def charpos @[])
  (def parts @[])
  (for l a (inc z)
    (def line (text/line-at buf l))
    (for c 0 (length line) (array/push charpos [l c]))
    (array/push parts (native/utf8-encode line))
    (when (< l z) (array/push charpos [l (length line)])))
  (def text (string/join parts (formats/separator buf)))
  (def cursor-index (when cursor (index-of cursor charpos (length charpos))))
  # Print typed in an input area is contracted, though the buffer is braille.
  (def input? (formats/input-line? buf a))
  (def input-from (let [s (buf :input-start)] (if (and input? (= a (first s))) (last s) 0)))
  (def r (if input?
           (formats/render-input buf text cursor-index input-from sentence-units)
           (render-units buf text cursor-index)))
  (def block-end [z (text/line-length buf z)])
  (var positions (map |(get charpos $ block-end) (r :input-pos)))
  (var cs (r :cells))
  # With indent-display number, a kept line shows from its first
  # character; the number is shown beside it (indent-number).
  (when (and (= a z) (= :number (settings/setting buf :indent-display)) (= :lines (wrap-mode buf)))
    (def lead (length (take-while |(or (= $ 32) (= $ 9)) (text/line-at buf a))))
    (when (> lead 0)
      (def k (length (take-while |(< (last $) lead) positions)))
      (set cs (array/slice cs k))
      (set positions (array/slice positions k))))
  (if (empty? cs)
    @[{:cells @[] :positions @[] :start [a 0]}]
    (let [split-ok (settings/setting buf :split-sequences?)
          print? (or input? (not (formats/braille-canonical? buf)))
          marks (when split-ok
                  (cond
                    print? (word-breaks cs (r :input-pos) (native/utf8-decode text))
                    # Braille made from print elsewhere (a document being
                    # viewed) says itself where words begin.
                    (and (get-in buf [:whole :breaks]) (= a z))
                    (when-let [at ((get-in buf [:whole :breaks]) buf a)]
                      (def marks (array/new-filled (length cs) false))
                      (each i at (when (< 0 i (length cs)) (put marks i true)))
                      marks)))
          split (when marks
                  (if print?
                    (print-split cs (r :input-pos) (native/utf8-decode text)
                                 |(get charpos $ block-end)
                                 (fn [piece from]
                                   (if input?
                                     (formats/render-input buf piece nil (max 0 (- input-from from)) sentence-units)
                                     (formats/render-text buf piece))))
                    (braille-split buf a positions)))]
      (map (fn [[cells ps]] {:cells cells :positions ps :start (first ps)})
           (fill cs positions width marks split)))))

(defn indent-number
  "How far line `l` is indented, in columns (a tab to the next multiple
  of 8), when indent-display shows it as a number there; else nil."
  [buf l]
  (when (and (= :number (settings/setting buf :indent-display)) (= :lines (wrap-mode buf)))
    (var col 0)
    (each c (text/line-at buf l)
      (case c 32 (++ col) 9 (set col (* 8 (inc (div col 8)))) (break)))
    col))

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
   :cell (cell-of (in dls k) pos [z (text/line-length buf z)])})

(defn next-display-line
  "Start of the display line after the one showing `pos`, or nil."
  [buf pos width]
  (def loc (locate buf pos width))
  (def [_ z] (loc :block))
  (cond
    (< (inc (loc :k)) (length (loc :lines))) ((in (loc :lines) (inc (loc :k))) :start)
    (< (inc z) (text/line-count buf)) [(inc z) 0]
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
       (if (> c 0) [l (dec c)] [(dec l) (text/line-length buf (dec l))]))
     [z (text/line-length buf z)])])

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
  (def point (text/point buf))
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
    (case (settings/setting buf :region-style)
      # Region: the whole of it in steady dots 7-8.
      :block (let [[rf rt] (text/ordered m point)]
               (for k s e
                 (when-let [p (in shown-pos k)]
                   (when (and (pos<= rf p) (text/pos< p rt)) (mark-cell k)))))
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
                (let [[_ z] (loc :block)] [z (text/line-length buf z)])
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
  (segments (get (native/louis-translate (or tlist "en-ueb-g2.ctb") text) :dots) width))

(defn render-text
  "Translate a print string for display (messages, prompts): the
  segment-th display segment of it, broken at words (the first if not
  given)."
  [text width &opt tlist segment]
  (default tlist "en-ueb-g2.ctb")
  (def cs (get (native/louis-translate tlist text) :dots))
  (def segs (segments cs width))
  (def [a z] (in segs (max 0 (min (or segment 0) (dec (length segs))))))
  (def dots (buffer/new-filled width 0))
  (for k a z (put dots (- k a) (in cs k)))
  dots)
