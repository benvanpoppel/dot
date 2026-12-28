# dot/search.janet - searching and replacing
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
(import ./command)
(import ./settings)
(import ./text)
(import ./formats)
(import ./render)
(import ./regexp)
(import ./editor)
(import ./buffer)
(import ./prompts)
(import ./editing)
(import ./command :prefix "" :only [defcommand])
(import ./editor :prefix "" :only [editor message])

# ------------------------------------------------------------------
# Incremental search

(defn- isearch-query [buf qcells]
  (def braille (native/cells->braille qcells))
  (if (= :braille ((formats/view-of buf) :search))
    (native/utf8-decode braille)
    (native/utf8-decode (get (native/louis-back-translate (text/table-for buf :isearch) braille) :text))))

(defn- search-space
  "What isearch searches in `buf`'s view: the canonical text, or text
  derived from it (print back-translated from braille, say), with maps
  between its positions and canonical ones."
  [buf]
  (def derive ((formats/view-of buf) :derive))
  (if (nil? derive)
    {:buf buf :to-canon identity :from-canon identity}
    (let [ds (seq [i :range [0 (text/line-count buf)]] (derive buf i))
          at (fn [arr c] (if (empty? arr) 0 (in arr (max 0 (min c (dec (length arr)))))))]
      {:buf @{:lines (map |($ :cps) ds)}
       :to-canon (fn [[l c]] [l (if (>= c (length (get-in ds [l :cps])))
                                  (text/line-length buf l)
                                  (at (get-in ds [l :to-col]) c))])
       :from-canon (fn [[l c]] [l (if (>= c (text/line-length buf l))
                                    (length (get-in ds [l :cps]))
                                    (at (get-in ds [l :from-col]) c))])})))

(defn- isearch-start
  "Start an incremental search, :forward or :backward."
  [dir]
  (def ed (editor))
  (editor/commit-composition)
  (def buf (buffer/current))
  (def start (text/point buf))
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
        (text/search-forward sbuf query (if (and (= kind :next) match-at)
                                       [(first from) (inc (last from))]
                                       from))
        (text/search-backward sbuf query (if (and (= kind :extend) match-at)
                                        [(first from) (+ (last from) (length query))]
                                        from))))
    (cond
      (empty? q) (do (set failing false) (set match-at nil) (text/goto buf start))
      hit (do (set match-at hit) (set failing false) (text/goto buf ((space :to-canon) hit)))
      (set failing true)))
  (defn finish []
    (put ed :modal nil)
    (unless (= start (text/point buf)) (put buf :mark start)))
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
                     (do (put ed :modal nil) (text/goto buf start))
                     (and (= k :chord) (= m (cells/dots "234")))
                     (do (set direction :forward) (search :next))
                     (and (= k :chord) (= m (cells/dots "1235")))
                     (do (set direction :backward) (search :next))
                     (and (= k :chord) (= m (cells/dots "12345")))
                     (message (string "search: " (native/utf8-encode (isearch-query buf q))))
                     # Anything else ends the search and then does its own job.
                     (do (finish) (put ed :replay ev))))}))

(defcommand incremental "Search forward incrementally." [] (isearch-start :forward))

(defcommand incremental-backward "Search backward incrementally." [] (isearch-start :backward))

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
    (prompts/read-field lbl :tables (text/table-for buf :in) :history history)))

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
  (def start (text/point buf))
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
      (text/goto buf ((space :to-canon) hit))
      (unless again (put buf :mark start))
      (put ed :re-search-hit {:buf buf :pos (text/point buf)}))
    (message (string "not found: " (ed :last-regexp)))))

(defcommand regexp-forward
  "Go to the start of the next match of a regexp, typed in computer
  braille. Nothing typed uses the last one again." [(pattern :regexp "search regexp")]
  (re-search :forward pattern))

(defcommand regexp-backward
  "Go to the start of the previous match of a regexp, typed in computer
  braille. Nothing typed uses the last one again." [(pattern :regexp "search back regexp")]
  (re-search :backward pattern))

(defn- replace-all
  "Replace every match in the buffer, or with spc+u first in the region,
  as one change to undo. The cursor stays where it was."
  [re parts]
  (def buf (buffer/current))
  (when (buf :read-only) (error (string (buf :name) " is read-only")))
  (def end [(dec (text/line-count buf)) (text/line-length buf (dec (text/line-count buf)))])
  (def [a0 z] (if (editor/argument) (text/ordered ;(editing/region)) [[0 0] end]))
  # Only what's being typed can change where there's an input area.
  (def a (if-let [s (buf :input-start)] (if (text/pos< a0 s) s a0) a0))
  (var [cl cc] (text/point buf))
  (var total 0)
  (text/undo-boundary buf)
  # From the bottom up, so the lines still to do stay where they are.
  (var l (first z))
  (while (>= l (first a))
    (def lo (if (= l (first a)) (last a) 0))
    (def hi (if (= l (first z)) (last z) (text/line-length buf l)))
    (when (<= lo hi)
      (when-let [r (regexp/replace-in-line re parts (text/line-at buf l) lo hi)]
        (text/delete-range buf [l (r :from)] [l (r :to)])
        (text/goto buf [l (r :from)])
        (text/insert buf (r :text))
        (+= total (r :count))
        (when (< l cl) (+= cl (count |(= $ 10) (r :text))))))
    (-- l))
  (text/goto buf [cl cc])
  (text/undo-boundary buf)
  (message (case total
                0 "nothing to replace"
                1 "1 replacement"
                (string total " replacements"))))

(defcommand replace
  "Replace every occurrence of a plain string in the buffer (spc+u
  first: in the region). It is one change to undo."
  [(from :replace-from "replace") (to :replace-to "with")]
  (when (empty? from) (error "nothing to replace"))
  (replace-all (regexp/literal from) (regexp/literal-template to)))

(defcommand replace-regexp
  "Replace every match of a regexp in the buffer (spc+u first: in the
  region), both typed in computer braille. In the replacement, \\0 is the
  match and \\1 to \\9 its groups. It is one change to undo."
  [(pattern :regexp "replace regexp") (to :regexp-replacement "with")]
  (when (formats/braille-canonical? (buffer/current))
    (error "regexps replace print, and this buffer is braille: use search/replace"))
  (def re (use-regexp pattern))
  (replace-all re (regexp/template re to)))
