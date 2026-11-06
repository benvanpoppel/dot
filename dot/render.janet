# Rendering a buffer line onto the display.
#
# The braille for the cursor's line is computed (and cached), broken
# into display-width segments at word boundaries, and the segment that
# holds the cursor is shown. Dots 7-8 mark the cursor (blinking) and the
# region (steady).

(import ./native :as n)
(import ./cells)
(import ./buffer :as b)
(import ./tables)

# ------------------------------------------------------------------
# Translation with a small cache

(def- cache @{})
(def cache-limit 2000)

(defn- translate-print [tlist text cursor modes]
  # The generation changes whenever liblouis reloads tables.
  (def key [(tables/state :generation) tlist text cursor modes])
  (or (get cache key)
      (do
        (when (> (length cache) cache-limit) (table/clear cache))
        (def r (n/louis-translate tlist text cursor modes))
        (def v {:cells (seq [d :in (r :dots)] d)
                :input-pos (r :input-pos)
                :output-pos (r :output-pos)})
        (put cache key v)
        v)))

(defn line-braille
  "Braille for line `i` of `buf`. Returns
  {:cells @[patterns] :input-pos @[cell -> col] :output-pos @[col -> cell]}.
  `cursor-col` matters only when the buffer expands the word under the
  cursor to computer braille."
  [buf i &opt cursor-col]
  (def line (b/line-at buf i))
  (if (= (buf :kind) :braille)
    (let [idx (range (length line))]
      {:cells (map |(or (cells/cp->cell $) 0) line)
       :input-pos idx
       :output-pos idx})
    (let [expand (and cursor-col (= (buf :route-style) :expand))]
      (translate-print (b/table-for buf :out) (n/utf8-encode line)
                       (when expand cursor-col)
                       (when expand [:compbrl-at-cursor])))))

(defn col->cell
  "Cell index for a column (the end of the line maps past the last cell)."
  [br col]
  (def op (br :output-pos))
  (if (< col (length op)) (in op col) (length (br :cells))))

(defn cell->col
  "Column for a cell: the first print character of the contraction."
  [br cell line-len]
  (def ip (br :input-pos))
  (if (< cell (length ip)) (in ip cell) line-len))

# ------------------------------------------------------------------
# Line breaking

(defn segments
  "Break `n` cells into display segments of at most `width`, breaking
  after a blank cell when possible. Returns an array of [start end]."
  [cells width]
  (def n (length cells))
  (def out @[])
  (var s 0)
  (while (< s n)
    (if (<= (- n s) width)
      (do (array/push out [s n]) (set s n))
      (do
        (var e (+ s width))
        (while (and (> e s) (not= 0 (in cells (dec e)))) (-- e))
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
# Frames

(defn- region-cells
  "Cell range [from to) of the region on line `i`, or nil."
  [buf i br]
  (when-let [m (buf :mark)]
    (def [[l1 c1] [l2 c2]] (b/ordered m (b/point buf)))
    (when (<= l1 i l2)
      (def n (length (br :cells)))
      [(if (= i l1) (col->cell br c1) 0)
       (if (= i l2) (col->cell br c2) n)])))

(def defaults
  "Display preferences. :region-style is :block (the whole region in
  dots 7-8) or :mark (only the mark's cell)."
  @{:region-style :block})

(defn render-buffer
  "Render the cursor's line of `buf` into `width` cells.
  `blink-on` shows the cursor; `mark-on` shows the mark in :mark style
  (it may blink at its own rate, or be steady). Returns {:dots buffer
  :segment [s e] :braille br :comp n} where the extra fields let routing
  keys find the column under a cell."
  [buf width blink-on &opt mark-on]
  (default mark-on true)
  (def i (buf :line))
  (def col (buf :col))
  (def br (line-braille buf i col))
  (def comp (buf :composition))
  (def ccell (col->cell br col))
  # Show any pending contracted input in place, at the cursor.
  (def shown (array/concat (array/slice (br :cells) 0 ccell)
                           comp
                           (array/slice (br :cells) ccell)))
  (def cursor (+ ccell (length comp)))
  (def segs (segments shown width))
  (def [s e] (segment-for segs cursor width))
  (def dots (buffer/new-filled width 0))
  (for k s e (put dots (- k s) (in shown k)))
  (def shift |(if (>= $ ccell) (+ $ (length comp)) $))
  (defn mark-cell [k]
    (when (and (<= s k) (< k (+ s width)))
      (put dots (- k s) (bor (in dots (- k s)) cells/dots-7-8))))
  (case (get buf :region-style (defaults :region-style))
    # Region: the whole of it in steady dots 7-8.
    :block (when-let [[rf rt] (region-cells buf i br)]
             (for k (max s (shift rf)) (min e (shift rt)) (mark-cell k)))
    # Mark: only its own cell.
    :mark (when-let [[ml mc] (buf :mark)]
            (when (and mark-on (= ml i)) (mark-cell (shift (col->cell br mc))))))
  # Cursor: blinking dots 7-8.
  (when (and blink-on (< (- cursor s) width))
    (def k (- cursor s))
    (put dots k (bor (in dots k) cells/dots-7-8)))
  {:dots dots :segment [s e] :braille br :ccell ccell :comp (length comp)
   :segments segs})

(defn route->col
  "Column under display cell `cell` for a frame made by render-buffer,
  or nil if the cell is inside pending composition."
  [buf frame cell]
  (def [s e] (frame :segment))
  (def k (+ s cell))
  (def ccell (frame :ccell))
  (def comp (frame :comp))
  (cond
    (and (>= k ccell) (< k (+ ccell comp))) nil
    (cell->col (frame :braille) (if (>= k ccell) (- k comp) k)
               (b/line-length buf (buf :line)))))

(defn render-text
  "Translate a print string for display (messages, prompts)."
  [text width &opt tlist]
  (default tlist "en-ueb-g2.ctb")
  (def br (n/louis-translate tlist text))
  (def dots (buffer/new-filled width 0))
  (def cs (br :dots))
  (for k 0 (min width (length cs)) (put dots k (in cs k)))
  dots)
