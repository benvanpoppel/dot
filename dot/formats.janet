# Source formats and views.
#
# Every buffer has a canonical side - what is visited, edited and saved -
# in its source format (the source-format setting): :text for print text,
# :braille for Unicode braille. A buffer can be shown in more than one
# view; each view derives cells from the canonical side, with position
# maps both ways, so the cursor (always kept in canonical columns) and
# routing keys work in any view.
#
# A view is a table:
#
#   :line    (fn [buf i cursor-col]) -> {:cells @[...]
#                                         :input-pos @[cell -> col]
#                                         :output-pos @[col -> cell]}
#            the cells for canonical line i, with its maps
#   :input   how typed cells become canonical text:
#              :compose  contracted input, back-translated per word
#              :code     computer braille, a character per cell
#              :cells    inserted as braille cells
#              nil       the view can't be typed into
#   :search  :print or :braille - what isearch matches against
#   :derive  (fn [buf i]) -> {:cps @[...] :to-col @[derived -> col]
#                              :from-col @[col -> derived]},
#            when isearch matches derived text rather than the canonical
#            text itself
#
# Today a view maps canonical lines to display lines one to one. Markup
# formats (HTML, Pandoc JSON) will need a layout step where a source
# block becomes several display lines; that is to be designed with the
# first of them.

(import ./native :as n)
(import ./cells)
(import ./buffer :as b)
(import ./settings :as s)
(import ./tables)

# ------------------------------------------------------------------
# Cached translation

(def- cache @{})
(def cache-limit 4000)

(defn- cached [key f]
  # The generation changes whenever liblouis reloads tables.
  (def k [(tables/state :generation) ;key])
  (or (get cache k)
      (do (when (> (length cache) cache-limit) (table/clear cache))
          (def v (f))
          (put cache k v)
          v)))

(defn translate
  "Print text to cells with liblouis, cached: {:cells :input-pos :output-pos}."
  [tlist text &opt cursor modes]
  (cached [:fwd tlist text cursor modes]
          (fn []
            (def r (n/louis-translate tlist text cursor modes))
            {:cells (seq [d :in (r :dots)] d)
             :input-pos (r :input-pos)
             :output-pos (r :output-pos)})))

(defn back-translate
  "Unicode braille to print with liblouis, cached:
  {:cps :input-pos (print char -> cell) :output-pos (cell -> print char)}."
  [tlist braille]
  (cached [:back tlist braille]
          (fn []
            (def r (n/louis-back-translate tlist braille))
            {:cps (n/utf8-decode (r :text))
             :input-pos (r :input-pos)
             :output-pos (r :output-pos)})))

(defn- identity-line [line]
  (def idx (range (length line)))
  {:cells (map |(or (cells/cp->cell $) 0) line) :input-pos idx :output-pos idx})

(defn- clamp-index [arr i] (if (empty? arr) 0 (in arr (max 0 (min i (dec (length arr)))))))

# ------------------------------------------------------------------
# Formats

(def formats
  "Source formats: name -> {:canonical :print|:braille :views {...}
  :default-view name :doc}."
  @{})

(defn define-format [name spec] (put formats name spec) name)

(define-format :text
  {:doc "Print text, shown through liblouis."
   :canonical :print
   :default-view :braille
   :views
   @{:braille {:doc "contracted or uncontracted braille, by the output table"
               :line (fn [buf i col]
                       (def text (n/utf8-encode (b/line-at buf i)))
                       (def expand (and col (= (s/setting buf :route-style) :expand)))
                       (translate (b/table-for buf :out) text
                                  (when expand col) (when expand [:compbrl-at-cursor])))
               :input :compose
               :search :print}
     :print {:doc "the print text itself, in computer braille"
             :line (fn [buf i col]
                     (translate (s/setting buf :code-table) (n/utf8-encode (b/line-at buf i))))
             :input :code
             :search :print}}})

(define-format :braille
  {:doc "Unicode braille, shown as it is."
   :canonical :braille
   :default-view :braille
   :views
   @{:braille {:doc "the braille itself"
               :line (fn [buf i col] (identity-line (b/line-at buf i)))
               :input :cells
               :search :braille}
     :print {:doc "print back-translated from the braille, in computer braille"
             :line (fn [buf i col]
                     (def braille (n/utf8-encode (b/line-at buf i)))
                     (def bt (back-translate (b/table-for buf :in) braille))
                     (def ft (translate (s/setting buf :code-table) (n/utf8-encode (bt :cps))))
                     # Compose the maps: display cell -> print char -> braille cell.
                     {:cells (ft :cells)
                      :input-pos (map |(clamp-index (bt :input-pos) $) (ft :input-pos))
                      :output-pos (map |(clamp-index (ft :output-pos) $) (bt :output-pos))})
             :input nil
             :search :print
             :derive (fn [buf i]
                       (def bt (back-translate (b/table-for buf :in)
                                               (n/utf8-encode (b/line-at buf i))))
                       {:cps (bt :cps) :to-col (bt :input-pos) :from-col (bt :output-pos)})}}})

# ------------------------------------------------------------------
# Buffers' formats and views

(defn format-of
  "The format table for a buffer."
  [buf]
  (def name (s/setting buf :source-format))
  (or (formats name) (error (string "no source format " name))))

(defn view-name
  "The view a buffer is shown in: its :view, if its format has it, else
  the format's default."
  [buf]
  (def f (format-of buf))
  (def v (buf :view))
  (if (get-in f [:views v]) v (f :default-view)))

(defn view-of [buf] (get-in (format-of buf) [:views (view-name buf)]))

(defn braille-canonical? [buf] (= :braille ((format-of buf) :canonical)))

(defn line-cells
  "The cells for canonical line i in the buffer's view, with maps."
  [buf i &opt cursor-col]
  ((get (view-of buf) :line) buf i cursor-col))

(defn dots78-keys?
  "True if dots 7 and 8 alone are backspace and return in `buf`."
  [buf]
  (def v (s/setting buf :dots78-keys))
  (if (= v :auto) (not (braille-canonical? buf)) v))
