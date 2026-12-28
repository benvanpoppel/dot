# dot/document.janet - viewing documents as braille, through pandoc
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

# Viewing documents.
#
# view-file reads a document - Word, EPUB, HTML, Markdown, OpenDocument
# and whatever else pandoc reads - and shows it in a read-only braille
# buffer. (A PDF has no structure to read; its text comes from pdftotext
# as plain paragraphs.) Pandoc turns the file into a tree of elements (paragraphs,
# headings, lists...); Dot turns each element into braille lines, the
# way that element's style says.
#
#   spc+35 / spc+26  next / previous heading
#   return, or f     fold this section: folded, its sub-headings, all of it
#   c                fold the whole document: top headings, every
#                    heading, everything
#   u                up to the heading this section is under
#   o                the outline: every heading; return goes to one
#   l                the links; return goes to one
#   routing          on a link, where it goes (or go there, inside the
#                    document); on a note number, the note
#   t                show it with another translation table (also spc+b t o)
#   g                show it again, as the settings are now
#   spc+i spc+i      the heading you're under, and what this line is
#   spc+f a          save the braille as a file, which makes it editable
#
# Everything starts in cell 1. Blocks are separated by a blank line.
# Headings of levels 1 to 3 stand on a line of their own, straight above
# their text; deeper headings run into their text after two blank cells.
#
# How elements look
# -----------------
# Each element has a style: a struct of fields.
#
#   :gap             blank lines before it (and after, for blocks that
#                    hold other blocks)
#   :indent          blank cells before its first line
#   :prefix          text or braille put before it
#   :before :after   text or braille around an inline element
#   :typeform        liblouis emphasis: 1 italic, 2 underline, 4 bold,
#                    0x1000 uncontracted
#   :join            for headings: true stands straight above what
#                    follows; :run-in runs into it
#   :separator       between a run-in heading and its text; between
#                    table cells
#   :layout          tables: :rows (a row a line) or :cells (a cell a
#                    line, with its column's heading)
#   :text            the braille of a rule
#
# Text in a style is translated like the document, unless it is already
# braille (⠸⠲), which is used as it is.
#
#   (define-style :heading-1 {:prefix "⠿⠀"})          # change some fields
#   (define-style :quote {:indent 0 :prefix "⠦⠀"})
#
# Customise has the common choices (the documents group), and
# document-styles there holds the same thing as data:
# {:heading-1 {:prefix "⠿⠀"}}.
#
# For anything a style can't say, replace the element's renderer: a
# function of the rendering context and the element's pandoc content.
#
#   (define-renderer "HorizontalRule" (fn [ctx c] (emit ctx (braille "* * *") {:kind :rule})))

(import spork/sh)
(import spork/path)
(import ./native)
(import ./buffer)
(import ./cells)
(import ./json)
(import ./tables)
(import ./commands :prefix "")

# ------------------------------------------------------------------
# Settings

(defgroup documents "Viewing documents." :parent :dot)

(defsetting document/paragraphs :blank-line
  "How paragraphs are told apart: a blank line between them, two blank
  cells at the start of each, or nothing."
  :type :choice :choices [:blank-line :indent :plain] :group :documents :safe true)

(defsetting document/run-in-headings 4
  "Headings of this level and deeper run into their text instead of
  standing on a line of their own. 7 means none do."
  :type :number :group :documents :safe true :check |(<= 1 $ 7))

(defsetting document/emphasis? true
  "Whether italics, bold and underlining are shown with braille indicators."
  :type :boolean :group :documents :safe true)

(defsetting document/tables :rows
  "How tables read: rows puts a row on a line, its cells separated;
  cells puts each cell on a line after its column's heading."
  :type :choice :choices [:rows :cells] :group :documents :safe true)

(defsetting document/table nil
  "Table for translating documents; none uses your output table, or
  failing that text mode's (with your rules). A .janet table works, but
  without emphasis indicators for now."
  :type :table :nullable true :group :documents :safe true)

(defsetting document/code-table nil
  "Table for code in documents, both code blocks and code within a line.
  None uses the code-table setting for code blocks, and the document's
  own table, uncontracted, for code within a line."
  :type :table :nullable true :group :documents :safe true)

(defsetting document/styles {}
  "Your changes to how elements look: {element {field value}}, e.g.
  {:heading-1 {:prefix \"⠿⠀\"} :quote {:indent 4}}. See document.janet."
  :type :data :group :documents :safe true)

(defsetting document/pdftotext-program "pdftotext"
  "The pdftotext program (part of poppler), for PDFs: a name on your
  PATH, or a full path."
  :type :string :group :documents)

# ------------------------------------------------------------------
# Styles

(def styles
  "How each element looks: element -> style. See the top of this file."
  @{:paragraph {:gap 1}
    :plain {}
    :heading-1 {:gap 1 :join true}
    :heading-2 {:gap 1 :join true}
    :heading-3 {:gap 1 :join true}
    :heading-4 {:gap 1 :join true :separator "⠀⠀"}
    :heading-5 {:gap 1 :join true :separator "⠀⠀"}
    :heading-6 {:gap 1 :join true :separator "⠀⠀"}
    :title {:gap 0 :join true}
    :list {:gap 1 :indent 2}
    :bullet-item {:prefix "• "}
    :numbered-item {}
    :quote {:gap 1 :indent 2}
    :code-block {:gap 1}
    :line-block {:gap 1}
    :rule {:gap 1 :text "⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒"}
    :table {:gap 1 :separator "⠀⠸⠀"}
    :caption {}
    :definition-term {:gap 1}
    :definition {:indent 2}
    :figure {:gap 1}
    :notes {:gap 1 :prefix "Notes"}
    :note {}
    # Inline elements.
    :emphasis {:typeform 1}
    :strong {:typeform 4}
    :underline {:typeform 2}
    :code {:typeform 0x1000}
    :math {:typeform 0x1000}
    :link {}
    :image {:before "⠈⠨⠣" :after "⠈⠨⠜"}
    :note-ref {:before "⠰⠔"}})

(defn define-style
  "Change fields of an element's style: (define-style :quote {:indent 4})."
  [element fields]
  (put styles element (merge (get styles element {}) fields)))

(defn style
  "The style of `element` for a buffer: Dot's, then the documents
  settings, then your document-styles."
  [buf element]
  (def base (get styles element {}))
  (def from-settings
    (case element
      :paragraph (case (settings/setting buf :document/paragraphs)
                   :blank-line {:gap 1 :indent 0}
                   :indent {:gap 0 :indent 2}
                   {:gap 0 :indent 0})
      :table {:layout (settings/setting buf :document/tables)}
      (if (and (index-of element [:emphasis :strong :underline])
               (not (settings/setting buf :document/emphasis?)))
        {:typeform 0}
        {})))
  (merge base from-settings (get (settings/setting buf :document/styles) element {})))

# ------------------------------------------------------------------
# Braille

# Unlike buffer/braille-text?, which wants nothing but braille.
(defn- has-braille? [s] (some cells/braille-cp? (native/utf8-decode s)))

(defn- louis-in
  "native/louis-translate, showing characters the table has no braille for
  as the document buffer's show-unhandled-characters says."
  [ctx tables text & more]
  (with-dyns [:dot/unhandled (get ctx :unhandled (dyn :dot/unhandled))]
    (native/louis-translate tables text ;more)))

(defn braille
  "Braille code points for `text` in a rendering context: translated
  with the document's table, or as it is if it's braille already."
  [ctx text]
  (cond
    (or (nil? text) (empty? text)) @[]
    (has-braille? text) (native/utf8-decode text)
    (native/utf8-decode ((louis-in ctx (ctx :table) text) :braille))))

(defn- blanks [k] (array/new-filled k 0x2800))

# ------------------------------------------------------------------
# Inline elements
#
# Inline elements are flattened to runs - text with its emphasis, or
# braille to use as it is - then each stretch of text is translated in
# one go, so contractions come out as they would in running text.

(defn plain-text
  "The words of pandoc inlines or blocks, without formatting."
  [x]
  (def out @"")
  (defn walk [v]
    (cond
      (indexed? v) (each e v (walk e))
      (dictionary? v)
      (case (v :t)
        "Str" (buffer/push out (v :c))
        "Space" (buffer/push out " ")
        "SoftBreak" (buffer/push out " ")
        "LineBreak" (buffer/push out " ")
        "Code" (buffer/push out (get-in v [:c 1]))
        "Math" (buffer/push out (get-in v [:c 1]))
        "Note" nil
        (when (v :c)
          (def before (length out))
          (walk (v :c))
          # Blocks are separated by a space.
          (when (and (index-of (v :t) ["Para" "Plain" "Header"]) (> (length out) before))
            (buffer/push out " "))))
      nil))
  (walk x)
  (string/trim out))

(defn- flatten-inlines
  "Runs for pandoc inlines: {:text :tf :link} or {:cells :note :link}."
  [ctx inlines out tf link]
  (def buf (ctx :buf))
  (defn text [s &opt t] (array/push out {:text s :tf (or t tf) :link link}))
  (defn literal [s] (unless (or (nil? s) (empty? s)) (array/push out {:cells (braille ctx s) :link link})))
  (defn inside [el kids &opt t l]
    (def st (style buf el))
    (literal (st :before))
    (flatten-inlines ctx kids out (bor tf (or t (get st :typeform 0))) (or l link))
    (literal (st :after)))
  (each el inlines
    (def c (el :c))
    (case (el :t)
      "Str" (text c)
      "Space" (text " ")
      "SoftBreak" (text " ")
      "LineBreak" (text " ")
      "Emph" (inside :emphasis c)
      "Strong" (inside :strong c)
      "Underline" (inside :underline c)
      "Strikeout" (flatten-inlines ctx c out tf link)
      "Superscript" (flatten-inlines ctx c out tf link)
      "Subscript" (flatten-inlines ctx c out tf link)
      "SmallCaps" (flatten-inlines ctx c out tf link)
      "Span" (flatten-inlines ctx (in c 1) out tf link)
      "Cite" (flatten-inlines ctx (in c 1) out tf link)
      "Quoted" (let [double (= "DoubleQuote" (get-in c [0 :t]))]
                 (text (if double "“" "‘"))
                 (flatten-inlines ctx (in c 1) out tf link)
                 (text (if double "”" "’")))
      "Code" (let [st (style buf :code)]
               (literal (st :before))
               (if-let [tbl (ctx :inline-code-table)]
                 (array/push out {:cells (native/utf8-decode ((louis-in ctx tbl (in c 1)) :braille)) :link link})
                 (text (in c 1) (bor tf (get st :typeform 0))))
               (literal (st :after)))
      "Math" (let [st (style buf :math)]
               (literal (st :before))
               (text (in c 1) (bor tf (get st :typeform 0)))
               (literal (st :after)))
      "Link" (inside :link (in c 1) nil {:url (get-in c [2 0]) :text (plain-text (in c 1))})
      "Image" (let [st (style buf :image) alt (in c 1)]
                (literal (st :before))
                (if (empty? alt) (text "picture") (flatten-inlines ctx alt out tf link))
                (literal (st :after)))
      "Note" (let [notes (ctx :notes) st (style buf :note-ref)]
               (array/push notes c)
               (array/push out {:cells (array/concat (braille ctx (st :before))
                                                     (braille ctx (string (length notes)))
                                                     (braille ctx (st :after)))
                                :note (length notes)}))
      nil))
  out)

(defn inline-cells
  "Braille for pandoc inlines: {:cells code-points :spans [{:from :to
  :link or :note}]}."
  [ctx inlines]
  (def runs (flatten-inlines ctx inlines @[] 0 nil))
  (def cells @[])
  (def spans @[])
  (defn span [from to run]
    (when (< from to)
      (cond
        (run :note) (array/push spans {:from from :to to :note (run :note)})
        (run :link)
        # One link is one span, however many runs it's made of.
        (if (and (not (empty? spans)) (= (get (last spans) :link) (run :link))
                 (= ((last spans) :to) from))
          (put spans (dec (length spans)) (merge (last spans) {:to to}))
          (array/push spans {:from from :to to :link (run :link)})))))
  (var i 0)
  (while (< i (length runs))
    (def run (in runs i))
    (if (run :cells)
      (do (span (length cells) (+ (length cells) (length (run :cells))) run)
          (array/concat cells (run :cells))
          (++ i))
      # A stretch of text runs: translate together.
      (do
        (def group @[])
        (while (and (< i (length runs)) (get (in runs i) :text))
          (array/push group (in runs i))
          (++ i))
        (def text (string/join (map |($ :text) group)))
        (def forms @[])
        (def starts @[])
        (each r group
          (array/push starts (length forms))
          (def k (length (native/utf8-decode (r :text))))
          (for _ 0 k (array/push forms (r :tf))))
        (def res (louis-in ctx (ctx :table) text nil nil
                                    (when (some |(not= 0 $) forms) forms)))
        (def out (native/utf8-decode (res :braille)))
        (def op (res :output-pos))
        (def base (length cells))
        # Where a new word begins with no blank cell before it (braille
        # that runs words together), a display line may start: noted as
        # a span of no length, which emit files under the line. Its
        # :split says what the run of joined words becomes if a display
        # line ends there: its words before and after, translated again
        # as the end and the start of a line (worked out when asked).
        (def cps (native/utf8-decode text))
        (def ip (res :input-pos))
        (defn split-at [p c]
          (var memo nil)
          (fn []
            (or memo
                (let [nout (length out)]
                  (var a c)
                  (while (and (> a 0) (not= 0x2800 (in out (dec a)))) (-- a))
                  (var z c)
                  (while (and (< z nout) (not= 0x2800 (in out z))) (++ z))
                  (def pa (get ip a))
                  (def pz (if (< z nout) (get ip z) (length cps)))
                  (defn piece [from to]
                    (var t to)
                    (while (and (> t from) (<= (in cps (dec t)) 32)) (-- t))
                    (when (> t from)
                      (def fs (array/slice forms from t))
                      (native/utf8-decode ((louis-in ctx (ctx :table) (native/utf8-encode (array/slice cps from t)) nil nil
                                                         (when (some |(not= 0 $) fs) fs))
                                      :braille))))
                  (when (and pa pz (< pa p pz))
                    (def l (piece pa p))
                    (def r (piece p pz))
                    (when (and l r)
                      (set memo {:before (- c a) :after (- z c) :left l :right r})))
                  memo))))
        (for p 1 (length cps)
          (when (and (> (in cps p) 32) (<= (in cps (dec p)) 32))
            (def c (get op p))
            (when (and c (< 0 c (length out))
                       (not= 0x2800 (in out c)) (not= 0x2800 (in out (dec c))))
              (array/push spans {:from (+ base c) :to (+ base c) :break true
                                 :split (split-at p c)}))))
        # What print the cells came from, for describe-char: translated
        # again when asked, not kept cell by cell.
        (array/push spans {:from base :to (+ base (length out)) :source text
                           :forms (when (some |(not= 0 $) forms) forms)
                           :table (ctx :table) :unhandled (ctx :unhandled)})
        (eachp [k r] group
          (when (or (r :link) (r :note))
            (def a (in starts k))
            (def z (if (< (inc k) (length group)) (in starts (inc k)) (length forms)))
            (when (< a z)
              (span (+ base (get op a (length out)))
                    (+ base (if (< z (length op)) (in op z) (length out)))
                    r))))
        (array/concat cells out))))
  # Trim blank cells at either end.
  (var lead 0)
  (while (and (< lead (length cells)) (= 0x2800 (in cells lead))) (++ lead))
  (var tail (length cells))
  (while (and (> tail lead) (= 0x2800 (in cells (dec tail)))) (-- tail))
  {:cells (array/slice cells lead tail)
   :spans (map |(merge $ {:from (max 0 (- ($ :from) lead)) :to (min (- tail lead) (- ($ :to) lead))}
                       (if ($ :source) {:skip (+ (get $ :skip 0) (max 0 (- lead ($ :from))))} {}))
               spans)})

# ------------------------------------------------------------------
# Blocks

(defn gap
  "Ask for at least `k` blank lines before the next line."
  [ctx k]
  (put ctx :gap (max (ctx :gap) (or k 0))))

(defn emit
  "Add a line: braille code points, with what the line is ({:kind ...})
  and the links and notes in it."
  [ctx cells meta &opt spans]
  (def lines (ctx :lines))
  # Blank lines asked for, but none at the top, and none after a heading
  # that stands straight above its text.
  (unless (or (empty? lines) (ctx :joined))
    (for _ 0 (ctx :gap) (array/push lines @[]) (array/push (ctx :meta) {:kind :blank})))
  (put ctx :gap 0)
  (put ctx :joined false)
  (def head (array/concat (blanks (+ (ctx :indent) (get ctx :first-indent 0)))
                          (or (ctx :prefix) @[])))
  (put ctx :prefix nil)
  (put ctx :first-indent 0)
  (def l (length lines))
  (each s (or spans [])
    (cond
      (s :source)
      (when (< (s :from) (s :to))
        (unless (get-in ctx [:sources l]) (put-in ctx [:sources l] @[]))
        (array/push (get-in ctx [:sources l]) (merge s {:from (+ (s :from) (length head)) :to (+ (s :to) (length head))})))
      (s :break)
      (do (unless (get-in ctx [:breaks l]) (put-in ctx [:breaks l] @[]))
          (array/push (get-in ctx [:breaks l]) (+ (s :from) (length head)))
          (when (s :split)
            (unless (get-in ctx [:splits l]) (put-in ctx [:splits l] @{}))
            (put-in ctx [:splits l (+ (s :from) (length head))] (s :split))))
      (array/push (ctx :spans) (merge s {:line l :from (+ (s :from) (length head)) :to (+ (s :to) (length head))}))))
  (array/push lines (array/concat head cells))
  (array/push (ctx :meta) meta))

(var render-blocks "(render-blocks ctx blocks) renders pandoc blocks into the context, each by its renderer." nil)

(defn- flush-heading
  "Put out a run-in heading that found no text to run into."
  [ctx]
  (when-let [h (ctx :run-in)]
    (put ctx :run-in nil)
    (gap ctx (h :gap))
    (emit ctx (h :cells) (h :meta) (h :spans))))

(defn- paragraph [ctx inlines el]
  (def st (style (ctx :buf) el))
  (def {:cells cells :spans spans} (inline-cells ctx inlines))
  (if-let [h (ctx :run-in)]
    # A heading runs into this paragraph.
    (let [sep (braille ctx (h :separator))
          shift (+ (length (h :cells)) (length sep))]
      (put ctx :run-in nil)
      (gap ctx (h :gap))
      (emit ctx (array/concat @[] (h :cells) sep cells) (h :meta)
            (array/concat @[] (h :spans) (map |(merge $ {:from (+ ($ :from) shift) :to (+ ($ :to) shift)}) spans))))
    (unless (empty? cells)
      (gap ctx (st :gap))
      (put ctx :first-indent (get st :indent 0))
      (when (st :prefix) (put ctx :prefix (array/concat (or (ctx :prefix) @[]) (braille ctx (st :prefix)))))
      (emit ctx cells {:kind el} spans))))

(defn- heading [ctx level id inlines &opt el]
  (def el (or el (keyword "heading-" (min level 6))))
  (def st (style (ctx :buf) el))
  (def {:cells cells :spans spans} (inline-cells ctx inlines))
  (def cells (array/concat (braille ctx (st :prefix)) cells))
  (def shift (length (braille ctx (st :prefix))))
  (def spans (map |(merge $ {:from (+ ($ :from) shift) :to (+ ($ :to) shift)}) spans))
  (def meta {:kind :heading :level level :id id :title (plain-text inlines) :cells cells})
  (unless (empty? cells)
    (if (and (>= level (settings/setting (ctx :buf) :document/run-in-headings)) (not= el :title))
      (put ctx :run-in {:cells cells :meta meta :spans spans :gap (st :gap)
                        :separator (get st :separator "⠀⠀")})
      (do (gap ctx (st :gap))
          (emit ctx cells meta spans)
          (when (st :join) (put ctx :joined true))))))

(defn- with-indent [ctx k f]
  (def old (ctx :indent))
  (put ctx :indent (+ old k))
  (f)
  (put ctx :indent old))

(defn- list-items [ctx items prefix-of]
  (def st (style (ctx :buf) :list))
  # Lists inside lists are indented; the outermost starts in cell 1.
  (def depth (get ctx :list-depth 0))
  (gap ctx (if (= depth 0) (st :gap) 0))
  (put ctx :list-depth (inc depth))
  (with-indent ctx (if (= depth 0) 0 (get st :indent 2))
    (fn []
      (eachp [i item] items
        (put ctx :prefix (prefix-of i))
        (render-blocks ctx item)
        # An empty item still shows its marker.
        (when (ctx :prefix) (emit ctx @[] {:kind :list-item})))))
  (put ctx :list-depth depth)
  (gap ctx (if (= depth 0) (st :gap) 0)))

(defn- roman [k]
  (var n k)
  (def out @"")
  (each [v s] [[1000 "m"] [900 "cm"] [500 "d"] [400 "cd"] [100 "c"] [90 "xc"]
               [50 "l"] [40 "xl"] [10 "x"] [9 "ix"] [5 "v"] [4 "iv"] [1 "i"]]
    (while (>= n v) (buffer/push out s) (-= n v)))
  (string out))

(defn- alpha [k] (string/from-bytes (+ 97 (% (dec k) 26))))

(defn- number-text [k kind delim]
  (def body (case kind
              "LowerAlpha" (alpha k)
              "UpperAlpha" (string/ascii-upper (alpha k))
              "LowerRoman" (roman k)
              "UpperRoman" (string/ascii-upper (roman k))
              (string k)))
  (case delim
    "OneParen" (string body ")")
    "TwoParens" (string "(" body ")")
    (string body ".")))

(defn- cell-braille
  "The blocks of a table cell (or anything else) as one run of braille."
  [ctx blocks]
  (def sub (merge-into @{} ctx))
  (merge-into sub @{:lines @[] :meta @[] :spans @[] :breaks @{} :splits @{} :sources @{} :gap 0 :indent 0 :prefix nil
                    :joined false :run-in nil :first-indent 0 :list-depth 0})
  (render-blocks sub blocks)
  (def out @[])
  (each l (sub :lines)
    (unless (empty? l)
      (unless (empty? out) (array/push out 0x2800))
      (array/concat out l)))
  out)

(defn- table-rows [rows] (map |(map (fn [cell] (in cell 4)) (in $ 1)) rows))

(def renderers
  "How each pandoc block is shown: its type -> (fn [ctx content])."
  @{})

(defn define-renderer
  "Show pandoc blocks of type `name` (\"Para\", \"Table\"...) with (f ctx content)."
  [name f]
  (put renderers name f))

(define-renderer "Para" (fn [ctx c] (paragraph ctx c :paragraph)))
(define-renderer "Plain" (fn [ctx c] (paragraph ctx c :plain)))
(define-renderer "Header" (fn [ctx c] (heading ctx (in c 0) (get-in c [1 0]) (in c 2))))
(define-renderer "Div" (fn [ctx c] (render-blocks ctx (in c 1))))
(define-renderer "RawBlock" (fn [ctx c] nil))

(define-renderer "BlockQuote"
  (fn [ctx c]
    (def st (style (ctx :buf) :quote))
    (gap ctx (st :gap))
    (with-indent ctx (get st :indent 0)
      (fn []
        (when (st :prefix) (put ctx :prefix (braille ctx (st :prefix))))
        (render-blocks ctx c)))
    (gap ctx (st :gap))))

(define-renderer "BulletList"
  (fn [ctx c]
    (def mark (braille ctx (get (style (ctx :buf) :bullet-item) :prefix "")))
    (list-items ctx c (fn [i] (array/slice mark)))))

(define-renderer "OrderedList"
  (fn [ctx c]
    (def [start kind delim] (in c 0))
    (def st (style (ctx :buf) :numbered-item))
    (list-items ctx (in c 1)
                (fn [i] (array/concat (braille ctx (st :prefix))
                                      (braille ctx (number-text (+ start i) (kind :t) (delim :t)))
                                      @[0x2800])))))

# A list whose items carry the labels they were printed with (tagged
# PDFs): [[label blocks] ...]. Bullets become Dot's own bullet.
(define-renderer "LabelledList"
  (fn [ctx c]
    (def mark (braille ctx (get (style (ctx :buf) :bullet-item) :prefix "")))
    (list-items ctx (map last c)
                (fn [i]
                  (def lbl (first (in c i)))
                  (cond
                    (empty? lbl) @[]
                    (peg/match ~(some (range "az" "AZ" "09")) lbl)
                    (array/concat (braille ctx lbl) @[0x2800])
                    (array/slice mark))))))

(define-renderer "DefinitionList"
  (fn [ctx c]
    (each [term defs] c
      (paragraph ctx term :definition-term)
      (with-indent ctx (get (style (ctx :buf) :definition) :indent 0)
        (fn [] (each d defs (render-blocks ctx d)))))
    (gap ctx 1)))

(define-renderer "CodeBlock"
  (fn [ctx c]
    (def st (style (ctx :buf) :code-block))
    (gap ctx (st :gap))
    (each line (string/split "\n" (in c 1))
      (def cells (native/utf8-decode ((louis-in ctx (ctx :code-table) line) :braille)))
      (emit ctx cells {:kind :code}
            [{:from 0 :to (length cells) :source line :table (ctx :code-table) :unhandled (ctx :unhandled)}]))
    (gap ctx (st :gap))))

(define-renderer "LineBlock"
  (fn [ctx c]
    (def st (style (ctx :buf) :line-block))
    (gap ctx (st :gap))
    (each line c
      (def {:cells cells :spans spans} (inline-cells ctx line))
      (emit ctx cells {:kind :line} spans))
    (gap ctx (st :gap))))

(define-renderer "HorizontalRule"
  (fn [ctx c]
    (def st (style (ctx :buf) :rule))
    (gap ctx (st :gap))
    (emit ctx (braille ctx (st :text)) {:kind :rule})
    (gap ctx (st :gap))))

(define-renderer "Figure"
  (fn [ctx c]
    (def st (style (ctx :buf) :figure))
    (gap ctx (st :gap))
    (render-blocks ctx (in c 2))
    # A picture's caption is often just its description again.
    (def caption (get-in c [1 1] []))
    (unless (= (plain-text caption) (plain-text (in c 2))) (render-blocks ctx caption))
    (gap ctx (st :gap))))

(define-renderer "Table"
  (fn [ctx c]
    (def st (style (ctx :buf) :table))
    (def [_ caption _ head bodies foot] c)
    (def head-rows (table-rows (in head 1)))
    (def body-rows (array/concat @[] ;(map |(array/concat (table-rows (in $ 2)) (table-rows (in $ 3))) bodies)
                                 (table-rows (in foot 1))))
    (def sep (braille ctx (get st :separator "⠀⠸⠀")))
    (gap ctx (st :gap))
    (def cap (cell-braille ctx (get caption 1 [])))
    (unless (empty? cap) (emit ctx cap {:kind :caption}))
    (var k 0)
    (defn row-line [row header]
      (def out @[])
      (each cell row
        (unless (empty? out) (array/concat out sep))
        (array/concat out (cell-braille ctx cell)))
      (++ k)
      (emit ctx out {:kind :table-row :row k :header header}))
    (if (= :cells (st :layout))
      (let [heads (map |(cell-braille ctx $) (get head-rows 0 []))
            colon (braille ctx ":")]
        (each row body-rows
          (++ k)
          (gap ctx 1)
          (eachp [i cell] row
            (def h (get heads i @[]))
            (emit ctx (array/concat @[] h (if (empty? h) @[] (array/concat @[] colon @[0x2800]))
                                    (cell-braille ctx cell))
                  {:kind :table-row :row k :column (inc i)}))))
      (do (each row head-rows (row-line row true))
          (each row body-rows (row-line row false))))
    (gap ctx (st :gap))))

(set render-blocks
  (fn render-blocks [ctx blocks]
    (each blk blocks
      # A run-in heading runs only into text.
      (unless (index-of (blk :t) ["Para" "Plain"]) (flush-heading ctx))
      (when-let [r (get renderers (blk :t))]
        (r ctx (blk :c))))
    (flush-heading ctx)))

(defn table-for
  "The table a document buffer is translated with: its document/table
  setting, else your output table, else text mode's own (with your
  rules)."
  [buf]
  (or (settings/setting buf :document/table) (settings/setting buf :output-table) (tables/table-list :text :out)))

(defn- start-render [buf tree]
  (def ctx @{:buf buf
             :table (table-for buf)
             :code-table (or (settings/setting buf :document/code-table) (settings/setting buf :code-table))
             # Code within a line has a table of its own only if you set one.
             :inline-code-table (settings/setting buf :document/code-table)
             :unhandled (settings/setting buf :show-unhandled-characters)
             :lines @[] :meta @[] :spans @[] :breaks @{} :splits @{} :sources @{} :notes @[]
             :gap 0 :indent 0 :first-indent 0 :joined false})
  (when-let [title (get-in tree [:meta :title])]
    (when (= "MetaInlines" (title :t)) (heading ctx 1 nil (title :c) :title)))
  ctx)

(defn- render-top
  "Render top-level blocks from index `from` until `enough?` says stop.
  Returns the index reached."
  [ctx blocks from enough?]
  (var i from)
  (while (and (< i (length blocks)) (not (enough? i)))
    (def blk (in blocks i))
    (unless (index-of (blk :t) ["Para" "Plain"]) (flush-heading ctx))
    (when-let [r (get renderers (blk :t))] (r ctx (blk :c)))
    (++ i))
  i)

(defn- finish-render
  "The end of the document: notes, numbered. A routing key on a note's
  number in the text reads it without going there."
  [ctx]
  (flush-heading ctx)
  (def buf (ctx :buf))
  (def notes (array/slice (ctx :notes)))
  (unless (empty? notes)
    (def st (style buf :notes))
    (gap ctx (st :gap))
    (emit ctx (braille ctx (st :prefix)) {:kind :heading :level 1 :title "Notes" :cells (braille ctx (st :prefix))})
    (put ctx :joined true)
    (eachp [i note] notes
      (put ctx :prefix (array/concat (braille ctx (string (inc i))) @[0x2800]))
      (render-blocks ctx note)))
  (when (empty? (ctx :lines)) (emit ctx @[] {:kind :blank}))
  (put ctx :note-texts (map plain-text notes)))

(defn render
  "Braille for a pandoc document (its JSON, read): {:lines :meta :spans
  :notes}. Each line is an array of braille code points; :meta says what
  each line is; :spans are the links and notes, by line and cell."
  [buf tree]
  (def ctx (start-render buf tree))
  (render-top ctx (get tree :blocks []) 0 (fn [_] false))
  (finish-render ctx)
  {:lines (ctx :lines) :meta (ctx :meta) :spans (ctx :spans) :sources (ctx :sources) :notes (ctx :note-texts)})

# ------------------------------------------------------------------
# Reading files

(defn text-tree
  "A document tree for plain text with no markup, such as pdftotext
  gives: lines up to a blank line (or a new page) are a paragraph, and
  a word hyphenated across lines is joined."
  [text]
  (def blocks @[])
  (def para @"")
  (defn end-para []
    (unless (empty? para)
      (array/push blocks @{:t "Para" :c @[@{:t "Str" :c (string para)}]})
      (buffer/clear para)))
  (each line (string/split "\n" (string/replace-all "\f" "\n\n" text))
    (def l (string/trim line))
    (cond
      (empty? l) (end-para)
      (empty? para) (buffer/push para l)
      # exam- / ple -> example, when the next line starts in lower case.
      (and (string/has-suffix? "-" para) (> (length para) 1)
           (let [before (in para (- (length para) 2)) c (in l 0)]
             (and (<= 97 c 122) (or (<= 97 before 122) (<= 65 before 90)))))
      (do (buffer/popn para 1) (buffer/push para l))
      (buffer/push para " " l)))
  (end-para)
  @{:blocks blocks})

# ------------------------------------------------------------------
# Tagged PDFs
#
# A PDF made with accessibility in mind carries a structure tree:
# headings, paragraphs, lists, tables. Poppler prints it
# (pdfinfo -struct-text), indented two spaces a level:
#
#   H1 (block):
#      /SpaceBefore 0.48        an attribute: ignored
#     "Leaves"                  text
#   L (block):
#     LI (block)
#       Lbl (block)
#         "1."
#       LBody (block)
#         P (block):
#           "Wash"

(defn- parse-structure
  "The structure poppler printed, as nested {:name :kids}; a kid is a
  node or a string of text."
  [text]
  (def root @{:name "Document" :kids @[]})
  (def stack @[[-1 root]])
  (var open-text nil)                 # a quoted text running over lines
  (each raw (string/split "\n" text)
    (def line (string/trim raw))
    (def indent (- (length raw) (length (string/triml raw))))
    (cond
      open-text
      (if (string/has-suffix? "\"" line)
        (do (buffer/push open-text " " (string/slice line 0 -2))
            (array/push ((last (last stack)) :kids) (string open-text))
            (set open-text nil))
        (buffer/push open-text " " line))
      (empty? line) nil
      (string/has-prefix? "/" line) nil
      (string/has-prefix? "Object " line) nil
      (string/has-prefix? "\"" line)
      (do
        (while (and (> (length stack) 1) (>= (first (last stack)) indent)) (array/pop stack))
        (if (and (> (length line) 1) (string/has-suffix? "\"" line))
          (array/push ((last (last stack)) :kids) (string/slice line 1 -2))
          (set open-text (buffer (string/slice line 1)))))
      (do
        (def name (first (peg/match ~(<- (some (range "az" "AZ" "09"))) line)))
        (when name
          (while (and (> (length stack) 1) (>= (first (last stack)) indent)) (array/pop stack))
          (def node @{:name name :kids @[]})
          (array/push ((last (last stack)) :kids) node)
          (array/push stack [indent node])))))
  root)

(def- structure-inline
  {"Span" true "Link" true "Quote" true "Em" true "Strong" true "Code" true "Reference" true
   "Annot" true "Formula" true "Sub" true "Ruby" true "Warichu" true "BibEntry" true
   "Figure" true "Form" true})

(defn- structure-inlines
  "Pandoc inlines for the text and inline elements among `kids`."
  [kids]
  (def out @[])
  (each k kids
    (cond
      (string? k) (array/push out @{:t "Str" :c (string/replace-all "\n" " " k)})
      (= (k :name) "Em") (array/push out @{:t "Emph" :c (structure-inlines (k :kids))})
      (= (k :name) "Strong") (array/push out @{:t "Strong" :c (structure-inlines (k :kids))})
      (= (k :name) "Figure") (array/push out @{:t "Image" :c @[nil (structure-inlines (filter |(not= "" $) (k :kids))) @["" ""]]})
      (array/concat out (structure-inlines (k :kids)))))
  out)

(defn- structure-text [node]
  (if (string? node) node (string/join (map structure-text (node :kids)))))

(var- structure-blocks nil)

(defn- structure-block [node]
  (def name (node :name))
  (def kids (node :kids))
  (def level (when-let [m (peg/match ~(* "H" (<- (range "16")) -1) name)] (scan-number (first m))))
  (cond
    level @[@{:t "Header" :c @[level @["" @[] @[]] (structure-inlines kids)]}]
    (= name "H") @[@{:t "Header" :c @[1 @["" @[] @[]] (structure-inlines kids)]}]
    (= name "BlockQuote") @[@{:t "BlockQuote" :c (structure-blocks kids)}]
    (= name "L")
    # Items keep the labels they were printed with.
    @[@{:t "LabelledList"
        :c (seq [li :in kids :when (and (table? li) (= (li :name) "LI"))]
             (let [lbl (find |(and (table? $) (= ($ :name) "Lbl")) (li :kids))
                   body (filter |(not= $ lbl) (li :kids))]
               (def blocks (structure-blocks (if (and (= 1 (length body)) (table? (first body))
                                                      (= ((first body) :name) "LBody"))
                                               ((first body) :kids)
                                               body)))
               # An item that is one paragraph sits tight under the last.
               (when (and (= 1 (length blocks)) (= "Para" ((first blocks) :t)))
                 (put (first blocks) :t "Plain"))
               [(if lbl (string/trim (structure-text lbl)) "") blocks]))}]
    # A note: its number, then its text.
    (= name "Note")
    (let [lbl (find |(and (table? $) (= ($ :name) "Lbl")) kids)
          body (string/trim (string/join (map structure-text (filter |(not= $ lbl) kids))))]
      @[@{:t "Para" :c @[@{:t "Str" :c (string (if lbl (string (string/trim (structure-text lbl)) " ") "") body)}]}])
    (= name "Table")
    (let [rows @[]
          caption @[]]
      (defn gather [ks]
        (each k ks
          (when (table? k)
            (case (k :name)
              "TR" (array/push rows k)
              "Caption" (array/concat caption (structure-blocks (k :kids)))
              (gather (k :kids))))))
      (gather kids)
      (defn cells [tr]
        @[nil (seq [c :in (tr :kids) :when (and (table? c) (index-of (c :name) ["TH" "TD"]))]
                @[nil nil 1 1 (structure-blocks (c :kids))])])
      (defn heading-row? [tr]
        (def cs (filter table? (tr :kids)))
        (and (not (empty? cs)) (all |(= ($ :name) "TH") cs)))
      (def n-head (if (and (> (length rows) 1) (heading-row? (first rows))) 1 0))
      @[@{:t "Table"
          :c @[nil @[nil caption] @[]
               @[nil (map cells (array/slice rows 0 n-head))]
               @[@[nil 0 @[] (map cells (array/slice rows n-head))]]
               @[nil @[]]]}])
    (structure-inline name) @[@{:t "Para" :c (structure-inlines @[node])}]
    # A paragraph-like element holds text; anything else holds blocks.
    (or (index-of name ["P" "Caption" "Lbl" "TOCI"])
        (all |(or (string? $) (structure-inline ($ :name))) kids))
    (if (some |(and (table? $) (not (structure-inline ($ :name)))) kids)
      (structure-blocks kids)
      @[@{:t "Para" :c (structure-inlines kids)}])
    (structure-blocks kids)))

(set structure-blocks
  (fn structure-blocks [kids]
    (def out @[])
    (def loose @[])                   # text and inline elements between blocks
    (defn flush []
      (unless (empty? loose)
        (array/push out @{:t "Para" :c (structure-inlines (array/slice loose))})
        (array/clear loose)))
    (each k kids
      (if (or (string? k) (structure-inline (k :name)))
        (array/push loose k)
        (do (flush)
            (each blk (structure-block k)
              # Lists that follow one another are one list.
              (if (and (= "LabelledList" (blk :t)) (not (empty? out))
                       (= "LabelledList" ((last out) :t)))
                (array/concat ((last out) :c) (blk :c))
                (array/push out blk))))))
    (flush)
    out))

(defn structure-tree
  "A document tree from the structure of a tagged PDF, as poppler's
  pdfinfo -struct-text prints it. Its :characters is how much text the
  structure holds."
  [text]
  (def root (parse-structure text))
  @{:blocks (structure-blocks (root :kids))
    :characters (length (string/replace-all " " "" (structure-text root)))})

(defn- program-beside
  "The path of program `name` beside program `other`, or just its name."
  [name other]
  (if (string/find "/" other) (path/join (paths/folder-of other) name) name))

(defn- read-pdf
  "The tree of a PDF: from its structure if it's tagged and the tags
  hold most of its text; otherwise its text as plain paragraphs."
  [buf path]
  (def pdftotext (settings/setting buf :document/pdftotext-program))
  (def plain (program/run [pdftotext "-enc" "UTF-8" path "-"] "to view PDFs"))
  (def [ok structure] (protect (program/run [(program-beside "pdfinfo" pdftotext) "-struct-text" path] "")))
  (def tagged (when ok (structure-tree structure)))
  (if (and tagged
           (> (tagged :characters)
              (* 0.5 (length (string/replace-all "\n" "" (string/replace-all " " "" plain))))))
    tagged
    (text-tree plain)))

(defn read
  "The tree of a document: pandoc's, or for a PDF (which pandoc can't
  read) what read-pdf makes of it."
  [buf path]
  (if (string/has-suffix? ".pdf" (string/ascii-lower path))
    (read-pdf buf path)
    (json/decode (program/run [(settings/setting buf :pandoc-program) "-t" "json" path] "to view documents"))))

# ------------------------------------------------------------------
# Lines shown and lines there
#
# The document keeps every line it was rendered to (:lines, with :meta
# and :spans alongside, numbered the same way). The buffer shows them
# all, or, when sections are folded, only some: then (shown :visible)
# lists which, in order, and (shown :hidden) says for each line whether
# it is out of sight. Everything about the document's structure is kept
# in terms of all the lines; these turn that into what's on show and back.

(defn- doc-buffer []
  (def buf (buffer/current))
  (unless (buf :document) (error "this isn't a document"))
  buf)

(defn- true-line
  "Which of all the document's lines buffer line `l` is."
  [buf l]
  (if-let [vis (get-in buf [:document :visible])] (get vis l (last vis)) l))

(defn source-at
  "Of `sources` (a line's translated stretches, as render files them),
  the print cell `c` was translated from: [code-points index], the index
  being the character the cell begins; nil if no stretch has the cell (a
  blank, a bullet)."
  [sources c]
  (when-let [s (find |(and (<= ($ :from) c) (< c ($ :to))) (or sources []))]
    (def res (with-dyns [:dot/unhandled (get s :unhandled (dyn :dot/unhandled))]
               (native/louis-translate (s :table) (s :source) nil nil (s :forms))))
    (def cps (native/utf8-decode (s :source)))
    (when-let [i (get (res :input-pos) (+ (- c (s :from)) (get s :skip 0)))]
      (when (< i (length cps)) [cps i]))))

(defn print-at
  "The print buffer line `l`'s cell `c` was translated from, as
  source-at gives it."
  [buf l c]
  (def tl (if-let [vis (get-in buf [:document :visible])] (get vis l (last vis)) l))
  (source-at (get-in buf [:document :sources tl]) c))

(defn- shown-line
  "Which buffer line shows document line `l`, or nil if it's folded away."
  [buf l]
  (if-let [vis (get-in buf [:document :visible])]
    (do # visible is sorted: a binary search.
        (var lo 0)
        (var hi (dec (length vis)))
        (var found nil)
        (while (and (nil? found) (<= lo hi))
          (def mid (div (+ lo hi) 2))
          (def v (in vis mid))
          (cond (= v l) (set found mid)
                (< v l) (set lo (inc mid))
                (set hi (dec mid))))
        found)
    l))

(defn- cursor-line [buf] (true-line buf (buf :line)))

(defn- headings
  "The document's headings, in order: [line meta]."
  [buf]
  (sort (seq [[l m] :pairs (get-in buf [:document :meta]) :when (= (m :kind) :heading)] [l m])))

# ------------------------------------------------------------------
# Folding
#
# A heading's section runs to the next heading of its level or higher.
# Folding hides lines; nothing is changed or thrown away.
#
#   return, or f   this section: folded, then its sub-headings only,
#                  then all of it
#   c              the whole document: top headings only, then every
#                  heading, then everything
#   u              up to the heading this one is under
#
# A heading with something folded away under it ends in the :folded
# style's :after: an ellipsis, as the document's table writes one (⠲⠲⠲ in
# UEB, ⠄⠄⠄ in G3M), unless you change it.

(put styles :folded {:after " …"})

(defn- outline-of
  "The shape of the document: for each heading {:line :level :end
  :parent}, where :end is the line after its section and :parent the
  index of the heading it is under (or nil)."
  [buf]
  (def hs (headings buf))
  (def total (length (get-in buf [:document :lines])))
  (def out (seq [[l m] :in hs] @{:line l :level (m :level)}))
  (eachp [i h] out
    (def stop (find |(<= ((in out $) :level) (h :level)) (range (inc i) (length out))))
    (put h :end (if stop ((in out stop) :line) total))
    (var p (dec i))
    (while (and (>= p 0) (>= ((in out p) :level) (h :level))) (-- p))
    (put h :parent (when (>= p 0) p)))
  out)

(defn- refresh-view
  "Make the buffer show the lines that aren't hidden, keeping the cursor
  on the document line it was on (or the nearest shown above it)."
  [buf &opt keep]
  (def shown (buf :document))
  (def keep (or keep (cursor-line buf)))
  (def col (buf :col))
  (def all (shown :lines))
  (def hidden (shown :hidden))
  (if (or (nil? hidden) (not (some truthy? hidden)))
    (do (put shown :hidden nil)
        (put shown :visible nil)
        (put buf :lines all))
    (do
      (def vis @[])
      (for i 0 (length all) (unless (in hidden i) (array/push vis i)))
      (put shown :visible vis)
      # A heading with lines folded away under it says so.
      (def mark (braille @{:table (table-for buf)} (get (style buf :folded) :after "")))
      (def folded @{})
      (each h (outline-of buf)
        (when (some |(in hidden $) (range (inc (h :line)) (h :end))) (put folded (h :line) true)))
      (put buf :lines (map |(if (folded $) (array/concat (array/slice (in all $)) mark) (in all $)) vis))))
  # Back to where the cursor was, or the last shown line before it.
  (var l keep)
  (while (and (> l 0) (nil? (shown-line buf l))) (-- l))
  (def at (or (shown-line buf l) 0))
  (buffer/goto buf [at (if (= l keep) (min col (buffer/line-length buf at)) 0)]))

(defn- hidden-lines [buf]
  (def shown (buf :document))
  (when (shown :loading) (error "still loading; fold when it's all here"))
  (unless (shown :hidden)
    (put shown :hidden (array/new-filled (length (shown :lines)) false)))
  (shown :hidden))

(defn reveal
  "Bring document line `l` into view, with the headings it is under."
  [buf l]
  (when-let [hidden (get-in buf [:document :hidden])]
    (put hidden l false)
    (def outline (outline-of buf))
    (var i (last (filter |(<= ((in outline $) :line) l) (range (length outline)))))
    (while i
      (put hidden ((in outline i) :line) false)
      (set i ((in outline i) :parent)))
    (refresh-view buf l)))

(defn- goto-line
  "Put the cursor on document line `l`, revealing it if it's folded away."
  [buf l &opt col]
  (when (nil? (shown-line buf l)) (reveal buf l))
  (def at (or (shown-line buf l) 0))
  (buffer/goto buf [at (min (or col 0) (buffer/line-length buf at))]))

(defn- heading-here
  "The index, in the outline, of the heading the cursor is on or under."
  [buf outline]
  (def here (cursor-line buf))
  (last (filter |(<= ((in outline $) :line) here) (range (length outline)))))

(defcommand document/fold-section
  "Fold or unfold the section the cursor is in: folded, then its
  sub-headings only, then all of it." []
  (def buf (doc-buffer))
  (def hidden (hidden-lines buf))
  (def outline (outline-of buf))
  (def i (or (heading-here buf outline) (error "no heading above here to fold")))
  (def h (in outline i))
  (def body (range (inc (h :line)) (h :end)))
  (when (empty? body) (error "nothing under this heading"))
  (def kids (filter |(= ((in outline $) :parent) i) (range (length outline))))
  (def said
    (cond
      # All on show: fold it.
      (not (some |(in hidden $) body))
      (do (each l body (put hidden l true)) "folded")
      # All folded: its sub-headings, if it has any.
      (and (all |(in hidden $) body) (not (empty? kids)))
      (do (each k kids (put hidden ((in outline k) :line) false)) "sub-headings")
      (do (each l body (put hidden l false)) "unfolded")))
  (refresh-view buf (h :line))
  (message said))

(defcommand document/fold-all
  "Fold the whole document: top headings only, then every heading, then
  everything." []
  (def buf (doc-buffer))
  (def shown (buf :document))
  (def hidden (hidden-lines buf))
  (def outline (outline-of buf))
  (when (empty? outline) (error "no headings to fold by"))
  (def first-heading ((first outline) :line))
  (def top (min ;(map |($ :level) outline)))
  (def next-view (case (shown :fold-view) :top :headings :headings :all :top))
  (put shown :fold-view next-view)
  (def heading-lines (tabseq [h :in outline] (h :line) (h :level)))
  (for l 0 (length hidden)
    (put hidden l
         (case next-view
           :all false
           # What comes before the first heading always shows.
           :top (and (>= l first-heading) (not= (heading-lines l) top))
           :headings (and (>= l first-heading) (nil? (heading-lines l))))))
  (refresh-view buf)
  (message (case next-view :top "top headings" :headings "every heading" "everything")))

(def- slice-seconds 0.03)

(defn view-tree
  "Show a document as braille, in a new read-only buffer called `name`:
  `tree` is the document as pandoc's JSON has it (read), or a function of
  the new buffer that gives it. A long document appears at once and
  fills in behind you. Options: :source, what it was made from (a file,
  a web address), so showing the same again replaces it; :table, the
  table for this showing; :mode, a major mode whose parent is document."
  [name tree &named source table mode]
  (def ed (editor))
  (def path source)
  (def buf (buffer/make :name name :format :braille :mode (or mode :document) :read-only true))
  (modes/set-major buf (or mode :document))
  (when table (settings/set-local buf :document/table table))
  # A book is a big tree; collecting garbage less often while it's
  # read and rendered makes that several times quicker.
  (def gc (gcinterval))
  (gcsetinterval (max gc 0x8000000))
  (defer (gcsetinterval gc)
    (def tree (if (function? tree) (tree buf) tree))
    (def blocks (get tree :blocks []))
    (def ctx (start-render buf tree))
    (def shown @{:lines (ctx :lines) :meta (ctx :meta) :spans (ctx :spans) :notes @[]
                 :source path :loading true})
    # (buf :on-progress), if set, hears as lines arrive and when all have.
    (defn progress [] (when-let [f (buf :on-progress)] (f buf)))
    (defn finish []
      (finish-render ctx)
      (array/concat (shown :notes) (ctx :note-texts))
      (put shown :loading nil)
      (progress))
    # The first screenfuls now; the rest in slices between your keys,
    # when there's an event loop to share.
    (def background (truthy? (ed :channel)))
    (def start (os/clock))
    (var at (render-top ctx blocks 0
                        (fn [i] (and background (> (- (os/clock) start) 0.25)))))
    (if (>= at (length blocks))
      (finish)
      (ev/spawn
        (def gc (gcinterval))
        (gcsetinterval (max gc 0x8000000))
        (try
          (do
            (while (and (< at (length blocks)) (shown :loading) (not (buf :closed)))
              (def t (os/clock))
              (set at (render-top ctx blocks at (fn [i] (> (- (os/clock) t) slice-seconds))))
              (put shown :progress (/ at (length blocks)))
              (progress)
              (ev/sleep 0.002))
            (unless (buf :closed) (finish) (editor/post (fn [] nil))))
          ([err] (put shown :loading nil)
                 (editor/post (fn [] (message (string "stopped part way through " name ": " err))))))
        (gcsetinterval gc)
        (gccollect)))
    (when (empty? (ctx :lines)) (array/push (ctx :lines) @[]) (array/push (ctx :meta) {:kind :blank}))
    (put buf :lines (ctx :lines))
    (put buf :document shown)
    (put buf :on-close (fn [] (put buf :closed true)))
    # For remembering places: what counts is the document's own lines,
    # however many are folded away at the moment.
    (put shown :breaks (ctx :breaks))
    (put shown :splits (ctx :splits))
    (put shown :sources (ctx :sources))
    (put buf :print-at print-at)
    # Where display lines may start inside a line's runs of joined words.
    (put buf :whole
         {:lines (fn [buf] (get-in buf [:document :lines]))
          :line (fn [buf l] (true-line buf l))
          :goto (fn [buf l c] (goto-line buf l c))
          # Where display lines may start inside runs of joined words.
          :breaks (fn [buf l] (get-in buf [:document :breaks (true-line buf l)]))
          # What a run of joined words becomes split at cell i of line l.
          :split (fn [buf l i]
                   (when-let [f (get-in buf [:document :splits (true-line buf l) i])] (f)))}))
  (when-let [old (and path (find |(and ($ :document) (= (get-in $ [:document :source]) path)) (editor/buffers)))]
    (buffer/remove old))
  (buffer/add buf)
  (hooks/run-hooks :after-visit buf)
  buf)

(defn view
  "Show the document in file `path` as braille, in a new read-only
  buffer. A long document appears at once and fills in behind you.
  `table`, if given, is the table for this showing of it."
  [path &opt table]
  (def path (paths/expand-home path))
  (unless (os/stat path) (error (string "no file " path)))
  (view-tree (path/basename path) (fn [buf] (read buf path)) :source path :table table))


(defcommand document/view
  "Show a document (Word, EPUB, HTML, Markdown...) as braille to read." [(path :file "view file")]
  (view path))


# ------------------------------------------------------------------
# Getting about

# next-heading and previous-heading (in commands.janet) ask the mode:
# here, among the headings on show.
(def- document-syntax
     {:move-heading
      (fn [dir]
        (def buf (doc-buffer))
        (def here [(cursor-line buf) (buf :col)])
        (def on-show (filter |(shown-line buf (first $)) (headings buf)))
        (if-let [[l _] (if (> dir 0)
                         (find |(> (first $) (first here)) on-show)
                         (last (filter |(buffer/pos< [(first $) 0] here) on-show)))]
          (goto-line buf l)
          (error (if (> dir 0) "no more headings" "no heading before this"))))})

(defcommand document/up-heading "Move to the heading this section is under." :repeat []
  (def buf (doc-buffer))
  (def outline (outline-of buf))
  (def i (or (heading-here buf outline) (error "no heading above here")))
  (def h (in outline i))
  # From inside a section, its own heading; from a heading, the one above it.
  (cond (not= (h :line) (cursor-line buf)) (goto-line buf (h :line))
        (h :parent) (goto-line buf ((in outline (h :parent)) :line))
        (error "this is a top heading")))

(defcommand document/outline "List the document's headings; return goes to one." []
  (def buf (doc-buffer))
  (def hs (headings buf))
  (when (empty? hs) (error "no headings"))
  (def here (cursor-line buf))
  (def at (last (filter |(<= (first $) here) hs)))
  (list/open "outline" hs
               (fn [_] "")
               (fn [[l _]]
                 (buffer/show buf)
                 (goto-line buf l))
               # The headings in the document's own braille, deeper ones
               # indented.
               :braille (fn [[_ m]]
                          (array/concat (blanks (* 2 (dec (m :level))))
                                        (or (m :cells) (braille @{:table (tables/table-list :text :out)} (m :title)))))
               # Start on the heading you were under.
               :at (when at (index-of at hs))))

(defcommand document/links "List the document's links; return goes to one." []
  (def buf (doc-buffer))
  (def links (filter |($ :link) (get-in buf [:document :spans])))
  (when (empty? links) (error "no links"))
  (list/open "links" links
               (fn [s] (string (get-in s [:link :text]) ": " (get-in s [:link :url])))
               (fn [s]
                 (buffer/show buf)
                 (goto-line buf (s :line) (s :from)))))

(defcommand document/route
  "On a link, say where it goes (or go there, inside the document); on a
  note's number, read the note; elsewhere, move the cursor." []
  (def buf (buffer/current))
  (when-let [[vl c] (editing/route-pos)]
    (def l (true-line buf vl))
    (def s (find |(and (= ($ :line) l) (<= ($ :from) c) (< c ($ :to)))
                 (get-in buf [:document :spans] [])))
    (cond
      (and s (s :note)) (message (string "note " (s :note) ": " (get-in buf [:document :notes (dec (s :note))])))
      (and s (s :link))
      (let [url (get-in s [:link :url])
            target (when (string/has-prefix? "#" url)
                     (find |(= (get (last $) :id) (string/slice url 1)) (headings buf)))]
        (cond
          target (goto-line buf (first target))
          # A buffer can say what following a link means (a web page
          # opens it); otherwise it's only said.
          (buf :follow-link) ((buf :follow-link) buf url)
          (message url)))
      (buffer/goto buf [vl c]))))

(def- kind-names
  {:paragraph "paragraph" :plain "text" :heading "heading" :list-item "list item"
   :code "code" :line "line" :rule "rule" :table-row "table row" :caption "caption"
   :definition-term "term" :blank "blank line"})

(defn- where [buf]
  (when-let [shown (buf :document)]
    (def hs (headings buf))
    (def here (cursor-line buf))
    (def at (last (filter |(<= (first $) here) hs)))
    (def m (get-in shown [:meta here] {}))
    (string/join
      (filter truthy?
              [(when at
                 (string "under " (get (last at) :title) ", heading " (inc (index-of at hs)) " of " (length hs)
                         ", level " (get (last at) :level)))
               (case (m :kind)
                 :heading nil
                 :table-row (string "table row " (m :row) (if (m :header) ", headings" "")
                                    (if (m :column) (string ", column " (m :column)) ""))
                 (get kind-names (m :kind)))
               (when (shown :visible)
                 (string (- (length (shown :lines)) (length (shown :visible))) " lines folded away"))
               (when (shown :loading)
                 (string "still loading, " (math/floor (* 100 (get shown :progress 0))) " percent"))])
      ", ")))

(defn- reshow
  "Show a document again, with `table`: from its file, or as its
  buffer's :reshow says (a web page is fetched again)."
  [buf table]
  (if-let [f (buf :reshow)]
    (f buf table)
    (view (get-in buf [:document :source]) table)))

(defcommand document/redisplay
  "Show this document again from its file, as the settings are now:
  after changing how elements look, or if the file has changed." []
  (def buf (doc-buffer))
  (reshow buf (get-in buf [:locals :document/table])))

(defcommand document/set-table
  "Show this document with another translation table (spc+u first: use
  it for every document from now on); empty for the usual one."
  [(table-name :table "document table")]
  (def buf (doc-buffer))
  (when (editor/argument) (settings/set-global :document/table table-name))
  (def shown (reshow buf table-name))
  (message (string "shown with " (table-for shown))))

(defmode document "A document shown as braille to read."
  :parent :text :title "Document"
  :files [".docx" ".odt" ".epub" ".rtf" ".fb2" ".pdf"]
  :open view
  :info where
  :syntax document-syntax
  :settings {:wrap :lines}
  :bindings {(key/chord "35") :next-heading
             (key/chord "26") :previous-heading
             [:dots (cells/dots "8")] :document/fold-section    # return
             (key/chord "8") :document/fold-section
             (key/letter "124") :document/fold-section          # f
             (key/letter "14") :document/fold-all          # c
             (key/letter "136") :document/up-heading            # u
             (key/letter "135") :document/outline      # o
             (key/letter "123") :document/links        # l
             (key/letter "2345") :document/set-table   # t
             (key/letter "1245") :document/redisplay   # g
             [:route] :document/route})

# spc+b t o sets the output table everywhere else; in a document it
# sets the document's table, and shows the document again with it.
(keymap/bind-sequence (keymap/modes :document)
               [(key/chord "12") (key/letter "2345") (key/letter "135")]
               :document/set-table)

# What's saved is the whole document, whatever is folded away.
(hooks/add-hook :before-save
  (fn [buf]
    (when-let [shown (buf :document)]
      (when (shown :hidden)
        (put shown :hidden nil)
        (put shown :fold-view nil)
        (refresh-view buf)))))

# Saving the braille makes it an ordinary braille file to edit.
(hooks/add-hook :after-save
  (fn [buf]
    (when (buf :document)
      (put buf :document nil)
      (put buf :whole nil)
      (put buf :read-only false)
      (put buf :name (path/basename (buf :file)))
      (modes/set-major buf :text)
      (message (string "saved " (buf :file) "; it's now a braille file you can edit")))))
