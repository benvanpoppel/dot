# dot/formats.janet - source formats, and the views that show them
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

# Source formats and views.
#
# Every buffer has a canonical side - what is visited, edited and saved -
# in its source format (the source-format setting): :text for print text,
# :braille for Unicode braille. A buffer can be shown in more than one
# view; each view derives cells from the canonical side, with position
# maps both ways, so the cursor (always kept in canonical columns) and
# routing keys work in any view.
#
# A format names the canonical side (:print or :braille) and the
# :separator that joins canonical lines when a paragraph is laid out as
# one (a space for print, a blank cell for braille).
#
# A view is a table:
#
#   :render  (fn [buf text cursor]) -> {:cells @[...]
#                                        :input-pos @[cell -> char]}
#            the cells for a stretch of canonical text (one line, or a
#            paragraph's lines joined by the separator), with the index
#            in `text` each cell comes from. `cursor` is the cursor's
#            index in `text`, or nil; a view may use it (to expand the
#            word under the cursor, say).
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
# Layout (render.janet) decides which text goes into one render - a line,
# or a whole paragraph, by the wrap setting - and wraps the cells to the
# display. Markup formats will supply their own blocks to it.

(import ./native)
(import ./cells)
(import ./text)
(import ./settings)
(import ./tables)

# ------------------------------------------------------------------
# Cached translation

(def- cache @{})
(def- cache-limit 4000)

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
  (cached [:fwd tlist text cursor modes (dyn :dot/unhandled)]
          (fn []
            (def r (native/louis-translate tlist text cursor modes))
            {:cells (seq [d :in (r :dots)] d)
             :input-pos (r :input-pos)
             :output-pos (r :output-pos)})))

(defn back-translate
  "Unicode braille to print with liblouis, cached:
  {:cps :input-pos (print char -> cell) :output-pos (cell -> print char)}."
  [tlist braille]
  (cached [:back tlist braille]
          (fn []
            (def r (native/louis-back-translate tlist braille))
            {:cps (native/utf8-decode (r :text))
             :input-pos (r :input-pos)
             :output-pos (r :output-pos)})))

(def- print-cells-cache @{})

(defn- print-cells
  "The cells for print character `cp` in a braille buffer: computer
  braille, by the code table, so print pasted in reads exactly."
  [tlist cp]
  (def k [(tables/state :generation) tlist cp])
  (or (print-cells-cache k)
      (let [cs (seq [d :in (get (native/louis-translate tlist (native/utf8-encode [cp])) :dots)] d)]
        (when (> (length print-cells-cache) 4000) (table/clear print-cells-cache))
        (put print-cells-cache k cs)
        cs)))

(defn- identity-render
  "Braille shown as it is. Print in it (pasted from a print buffer) is
  shown in computer braille, each character in its own cells."
  [buf text]
  (def cps (native/utf8-decode text))
  (def cs @[])
  (def ip @[])
  (eachp [i cp] cps
    (if-let [c (cells/cp->cell cp)]
      (do (array/push cs c) (array/push ip i))
      (each c (if (= cp 32) [0] (print-cells (settings/setting buf :code-table) cp))
        (array/push cs c)
        (array/push ip i))))
  {:cells cs :input-pos ip})

(defn- clamp-index [arr i] (if (empty? arr) 0 (in arr (max 0 (min i (dec (length arr)))))))

(defn uncontracted-at
  "Translate `text`, with the word holding character `cursor` written
  uncontracted (liblouis's own mode for this gives computer braille).
  The word is translated again without contractions and spliced in,
  maps and all."
  [tlist text cursor]
  (def full (translate tlist text))
  (def cps (native/utf8-decode text))
  (defn space? [i] (index-of (in cps i) [32 9]))
  (var ws (min cursor (length cps)))
  (var we ws)
  (while (and (> ws 0) (not (space? (dec ws)))) (-- ws))
  (while (and (< we (length cps)) (not (space? we))) (++ we))
  (def ip (full :input-pos))
  (def k0 (find-index |(<= ws $ (dec we)) ip))
  (var k1 nil)
  (when k0
    (set k1 k0)
    (while (and (< k1 (length ip)) (<= ws (in ip k1) (dec we))) (++ k1)))
  (if (or (= ws we) (nil? k0))
    full
    (let [word (translate tlist (native/utf8-encode (array/slice cps ws we)) nil [:no-contractions])]
      {:cells (array/concat (array/slice (full :cells) 0 k0) (word :cells)
                            (array/slice (full :cells) k1))
       :input-pos (array/concat (array/slice ip 0 k0) (map |(+ ws $) (word :input-pos))
                                (array/slice ip k1))})))

# ------------------------------------------------------------------
# Formats

(def formats
  "Source formats: name -> {:canonical :print|:braille :views {...}
  :default-view name :doc}."
  @{})

(defn define "Define a source format; see the top of the file for what `spec` holds." [name spec] (put formats name spec) name)

(defn- contracted
  "Print `text` through table list `tl`, the word at `cursor` spelled out
  if route-style says so."
  [buf tl text cursor]
  (cond
    (not (and cursor (= (settings/setting buf :route-style) :expand)))
    (translate tl text)
    # janet-braille expands the word uncontracted itself.
    (native/janet-table? tl) (translate tl text cursor [:compbrl-at-cursor])
    (uncontracted-at tl text cursor)))

(defn- input-render
  "A line of an input area. Print typed there is kept as print, and
  shown through the input table; in a braille buffer, braille typed is
  shown as it is, and print a run at a time, so words join as they do in
  a print buffer. What comes before `from`, a prompt, isn't input, and
  is shown as the rest of the buffer is. `units` (fn [cps]) ->
  [start end] pairs splits a run of print into sentences, so that a key
  typed translates only its own again."
  [buf text cursor from units shown mixed]
  (def cps (native/utf8-decode text))
  (def n (length cps))
  (def tl (text/table-for buf :in))
  (def cs @[])
  (def ip @[])
  (defn add [r at]
    (array/concat cs (r :cells))
    (array/concat ip (map |(+ at $) (r :input-pos))))
  (defn piece [a z] (native/utf8-encode (array/slice cps a z)))
  (def first-in (min from n))
  (when (> first-in 0) (add (shown (piece 0 first-in)) 0))
  (defn braille? [i] (and mixed (truthy? (cells/cp->cell (in cps i)))))
  (var a first-in)
  (while (< a n)
    (def b (braille? a))
    (var z a)
    (while (and (< z n) (= b (braille? z))) (++ z))
    (if b
      (add (identity-render buf (piece a z)) a)
      (each [s e] (units (array/slice cps a z))
        (def [s e] [(+ a s) (+ a e)])
        (add (contracted buf tl (piece s e)
                         (when (and cursor (<= s cursor) (or (< cursor e) (= e n))) (- cursor s)))
             s)))
    (set a z))
  {:cells cs :input-pos ip})

(define :text
  {:doc "Print text, shown through liblouis."
   :canonical :print
   :separator " "
   :default-view :braille
   :views
   @{:braille {:doc "contracted or uncontracted braille, by the output table"
               :render (fn [buf text cursor]
                         (contracted buf (text/table-for buf :out) text cursor))
               :input :compose
               :search :print}
     :print {:doc "the print text itself, in computer braille"
             :render (fn [buf text cursor] (translate (settings/setting buf :code-table) text))
             :input :code
             :search :print}}})

(define :braille
  {:doc "Unicode braille, shown as it is."
   :canonical :braille
   :separator "\u2800"
   :default-view :braille
   :views
   @{:braille {:doc "the braille itself"
               :render (fn [buf text cursor] (identity-render buf text))
               :input :cells
               :search :braille}
     :print {:doc "print back-translated from the braille, in computer braille"
             :render (fn [buf text cursor]
                       (def bt (back-translate (text/table-for buf :in) text))
                       (def ft (translate (settings/setting buf :code-table) (native/utf8-encode (bt :cps))))
                       # Compose the maps: display cell -> print char -> braille cell.
                       {:cells (ft :cells)
                        :input-pos (map |(clamp-index (bt :input-pos) $) (ft :input-pos))})
             :input nil
             :search :print
             :derive (fn [buf i]
                       (def bt (back-translate (text/table-for buf :in)
                                               (native/utf8-encode (text/line-at buf i))))
                       {:cps (bt :cps) :to-col (bt :input-pos) :from-col (bt :output-pos)})}}})

# ------------------------------------------------------------------
# Buffers' formats and views

# The source-format setting offers every format defined.
(put-in settings/all-settings [:source-format :choices] (fn [] (sort (keys formats))))

(defn format-of
  "The format table for a buffer."
  [buf]
  (def name (settings/setting buf :source-format))
  (or (formats name) (error (string "no source format " name))))

(defn view-name
  "The view a buffer is shown in: its :view, if its format has it, else
  the format's default."
  [buf]
  (def f (format-of buf))
  (def v (buf :view))
  (if (get-in f [:views v]) v (f :default-view)))

(defn view-of "The buffer's current view of its format." [buf] (get-in (format-of buf) [:views (view-name buf)]))

(defn braille-canonical? "Whether the buffer's text is braille (not print shown as braille)." [buf] (= :braille ((format-of buf) :canonical)))

(defn render-text
  "Cells for canonical `text` in the buffer's view: {:cells :input-pos}."
  [buf text &opt cursor]
  (with-dyns [:dot/unhandled (settings/setting buf :show-unhandled-characters)]
    ((get (view-of buf) :render) buf text cursor)))

(defn input-line?
  "Whether line `l` is in an input area (of a conversation, a story)
  that is shown its own way: in a braille buffer, or in a contracted
  view of print whose output table isn't its input table."
  [buf l]
  (def s (buf :input-start))
  (and s (>= l (first s))
       (case ((view-of buf) :input)
         :cells true
         :compose (not= (text/table-for buf :in) (text/table-for buf :out)))))

(defn render-input
  "As render-text, for `text` in the input area, input from index `from`
  of it; `units` splits print into sentences (render/sentence-units)."
  [buf text cursor from units]
  (with-dyns [:dot/unhandled (settings/setting buf :show-unhandled-characters)]
    (def v (view-of buf))
    (input-render buf text cursor from units |((v :render) buf $ nil) (= :cells (v :input)))))

(defn separator "What joins the lines of a paragraph when it is reflowed." [buf] (get (format-of buf) :separator " "))
