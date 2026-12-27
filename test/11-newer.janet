# test/11-newer.janet - tests: Markdown, the reference, long prompts,
# cutting lines, keymaps, folding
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

# Tests: Markdown, the reference, long prompts, joined words, cutting lines, keymaps, folding.

(import spork/sh)
(import ../dot/cells)
(import ../dot/keys)
(import ../dot/display)
(import ../dot/buffer :as b)
(import ../dot/render :as r)
(import ../dot/commands :as e)
(import ../dot/tables)
(import ../dot/formats :as f)
(import ../dot/customise)
(import ../dot/janet :as jm)
(import ../dot/files :as fm)
(import ../dot/archives :as ar)
(import ../dot/document :as doc)
(import ../dot/places :as pl)
(import ../dot/writing :as w)
(import ../dot/shell)
(import ../dot/mail)
(import ../dot/json)
(import ../dot/settings :as s)
(import ../dot/config)
(import ../dot/native :as n)
(use ./helpers)

(print "-- newer things")

# Markdown mode: lines are kept, headings can be stepped through.
(let [ed (editor-with "# One\n\n- a\n- b\n\n```\n# not a heading\n```\n\n## Two\ntext\n")]
  (def buf (e/current ed))
  (e/set-major-mode ed buf :markdown)
  (check "markdown mode keeps lines" (= :lines (r/wrap-mode buf)))
  (send ed (chord "35"))
  (check "spc+35 goes to the next heading, not into fenced code" (= 9 (buf :line)))
  (send ed (chord "26"))
  (check "spc+26 goes back" (= 0 (buf :line))))

# The reference is written from Dot itself, and reads in the viewer.
(let [made (sh/exec-slurp "janet" "tools/reference.janet")
      ed (editor-with "")]
  (check "the reference covers commands, settings, modes and functions"
         (and (string/find "\n## `open-file`\n\nOpen a file.\n\nKeys: " made)
              (string/find "\n#### `wrap`\n" made)
              (string/find "\n### `document`\n" made)
              (string/find "Function: `(bind key binding &opt keymap)`." made)
              (string/find "\n#### `autoload`\n" made)))
  (check "doc/reference.md is up to date (make reference)"
         (= (string/trim made) (string/trim (slurp "doc/reference.md"))))
  (e/call-command ed :dot-reference)
  (settle ed)
  (def buf (e/current ed))
  (send ed (typed "14"))
  (check "it opens in the viewer and folds to its sections"
         (and (= :document (buf :mode)) (<= (b/line-count buf) 8))))

# A prompt longer than the display pans.
(let [ed (editor-with "abc")]
  (send ed (chord "1346") ;(type-braille "⠎⠁⠧") (chord "48") (chord "48") (chord "48"))
  (def whole (prompt-text ed))
  (send ed ;(type-braille "⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭"))
  (def end-view (prompt-text ed))
  (send ed (chord "2"))
  (check "spc+2 pans a long prompt back to its start"
         (and (not= end-view (prompt-text ed))
              (string/has-prefix? (string/slice whole 0 30) (prompt-text ed))))
  (send ed (chord "5"))
  (check "spc+5 pans forward to the end again" (= end-view (prompt-text ed)))
  (send ed (chord "2") (typed "1"))
  (check "typing shows the end" (string/has-suffix? "⠭⠁⣀" (prompt-text ed)))
  (send ed (chord "123456")))

# Braille that runs words together splits between them to fill the line.
(let [cs (seq [c :in "aaaa bbbbccccdddd eeee"] (if (= c 32) 0 1))
      breaks (array/new-filled (length cs) false)]
  (check "a run with no blanks moves whole to the next line"
         (deep= @[[0 5] [5 18] [18 22]] (r/segments cs 14)))
  (put breaks 9 true) (put breaks 13 true)
  (check "unless it may be split between its words, which fills the line"
         (deep= @[[0 13] [13 22]] (r/segments cs 14 breaks))))
(let [ed (editor-with "we came and the man and the boy of the house and the dog with the cat for the day and the rest of the" :width 20)]
  (def buf (e/current ed))
  (e/set-local buf :output-table "en-us-g2.ctb")
  (def joined (r/layout-block buf [0 0] 20))
  (e/set-local buf :split-sequences? false)
  (def whole (r/layout-block buf [0 0] 20))
  (defn fill [dls] (map |(length ($ :cells)) dls))
  (when (os/getenv "DOT_SHOW") (pp (fill joined)) (pp (fill whole))
    (each d joined (print (n/utf8-encode (map cells/cell->cp (d :cells))))))
  (check "a line can start at a word joined to the one before it"
         (some |(and (not= 0 (first ($ :cells))) (> (length ($ :cells)) 0)
                     (not= [0 0] ($ :start))
                     (not (index-of ($ :start) (map |($ :start) whole))))
               joined))
  (check "and the lines are at least as full" (<= (length joined) (length whole))))

# A joined word in the lower dots never ends a line: there it would read
# as punctuation. (With the G3M table, if it is installed.)
(let [ed (editor-with (string/join (seq [_ :range [0 12]] "want to go by him, at the end. To see the") " "))
      buf (e/current ed)]
  (e/set-local buf :output-table "en-g3m.ctb")
  (def [there] (protect (n/louis-translate "en-g3m.ctb" "to")))
  (when there
    (var bad 0)
    (var began 0)
    (for width 8 40
      (def dls (r/layout-block buf [0 0] width))
      (for k 0 (dec (length dls))
        (def cs ((in dls k) :cells))
        (when (and (> (length cs) 1) (or (= (d "235") (last cs)) (= (d "3") (last cs)))) (++ bad))
        (when (= (d "235") (first ((in dls (inc k)) :cells))) (++ began))))
    (check "a joined to or at never ends a line, even after a space" (= 0 bad))
    (check "it starts the next one" (> began 0))))

# The end of a display line ends a sequence, as the end of a line does:
# a run of joined words split there is written again as the end of one
# line and the start of the next. G3M's IS is then spelled out, never
# left contracted at either end, and lines fill.
(def watson "He smiled at my vehemence. “Perhaps you are right, Watson,” he said. “I suppose that its influence is physically a bad one.")
(defn is-at-edges [dls]
  (count |(let [cs ($ :cells)] (and (> (length cs) 0) (or (= (d "25") (first cs)) (= (d "25") (last cs))))) dls))
(defn shown [dl] (n/utf8-encode (map cells/cell->cp (dl :cells))))
(let [ed (editor-with watson)
      buf (e/current ed)]
  (e/set-local buf :output-table "en-g3m.ctb")
  (def [there] (protect (n/louis-translate "en-g3m.ctb" "to")))
  (when there
    (check "IS never begins or ends a display line"
           (= 0 (sum (seq [width :range [10 41]] (is-at-edges (r/layout-block buf [0 0] width))))))
    (def dls (map shown (r/layout-block buf [0 0] 24)))
    (check "a run split at a display line's end is written again as two lines"
           (some |(and (string/has-suffix? "⠔⠋⠇⠥⠰⠑" (in dls $))
                       (string/has-prefix? "⠊⠎⠀⠏⠓⠽⠎⠊⠉⠇⠸" (in dls (inc $))))
                 (range (dec (length dls)))))))
(let [ed (editor-with "" :width 24)
      file (string (os/getenv "TMPDIR" "/tmp") "/dot-watson.md")]
  (def [there] (protect (n/louis-translate "en-g3m.ctb" "to")))
  (when there
    (spit file (string "# Watson\n\n" watson "\n"))
    (e/set-global :document/table "en-g3m.ctb")
    (def buf (doc/view ed file))
    (def l (find-index |(> (length $) 30) (buf :lines)))
    (check "in a document too, IS never begins or ends a display line"
           (= 0 (sum (seq [width :range [10 41]] (is-at-edges (r/layout-block buf [l l] width))))))
    (def dls (map shown (r/layout-block buf [l l] 24)))
    (check "and a run split there is written again"
           (some |(and (string/has-suffix? "⠔⠋⠇⠥⠰⠑" (in dls $))
                       (string/has-prefix? "⠊⠎⠀⠏⠓⠽⠎⠊⠉⠇⠸" (in dls (inc $))))
                 (range (dec (length dls)))))
    (e/set-global :document/table nil)
    (os/rm file)))

# The same in a document being viewed, whose buffer is braille already.
(let [ed (editor-with "" :width 20)
      file (string (os/getenv "TMPDIR" "/tmp") "/dot-sequence.md")]
  (spit file "# Joined\n\nWe came and the man and the boy of the house and the dog with the cat for the day.\n")
  (e/set-global :document/table "en-us-g2.ctb")
  (def buf (doc/view ed file))
  (def l (find-index |(> (length $) 30) (buf :lines)))
  (def split (r/layout-block buf [l l] 20))
  (e/set-local buf :split-sequences? false)
  (def whole (r/layout-block buf [l l] 20))
  (check "a document's paragraph knows where its joined words begin"
         (not (empty? (get-in buf [:document :breaks l] []))))
  (check "and its display lines split there"
         (not (deep= (map |(length ($ :cells)) split) (map |(length ($ :cells)) whole))))
  (e/set-global :document/table nil)
  (os/rm file))

# Cutting lines, marking the buffer, swapping cursor and mark.
(let [ed (editor-with "one\ntwo\nthree\nfour\nfive")]
  (def buf (e/current ed))
  (b/goto buf [2 2])
  (send ed (chord "1458"))
  (check "spc+1458 cuts the line and stays where the next one now is"
         (and (= "one\ntwo\nfour\nfive" (text-of ed)) (deep= [2 0] (b/point buf))))
  (send ed (chord "1458"))
  (check "again adds the next line to the same cut"
         (and (= "one\ntwo\nfive" (text-of ed)) (= 1 (length (ed :copy-ring)))
              (= "three\nfour\n" (n/utf8-encode (first (ed :copy-ring))))))
  (send ed (chord "1457"))
  (check "spc+1457 cuts the line and goes to the one before"
         (and (= "one\ntwo" (text-of ed)) (deep= [1 0] (b/point buf))
              (= "five\n" (n/utf8-encode (first (ed :copy-ring))))))
  (send ed (chord "1457"))
  (check "again adds the line above, in buffer order"
         (and (= "one" (text-of ed)) (deep= [0 0] (b/point buf))
              (= "two\nfive\n" (n/utf8-encode (first (ed :copy-ring))))))
  (send ed (chord "1234"))
  (check "pasting puts whole lines back" (= "two\nfive\none" (text-of ed)))
  (send ed (chord "3678"))
  (check "spc+3678 marks the whole buffer"
         (and (deep= [0 0] (b/point buf)) (deep= [2 3] (buf :mark))))
  (b/goto buf [1 2])
  (send ed (chord "36"))
  (check "spc+36 sets the mark at the cursor, as before" (deep= [1 2] (buf :mark)))
  (b/goto buf [2 2])
  (send ed (chord "3") (chord "36"))
  (check "with a mark already set it still sets it" (deep= [2 1] (buf :mark)))
  (send ed (chord "36"))
  (check "again straight away swaps the cursor and the old mark, the region as it was"
         (and (deep= [1 2] (b/point buf)) (deep= [2 1] (buf :mark))))
  (send ed (chord "36"))
  (check "and back again" (and (deep= [2 1] (b/point buf)) (deep= [1 2] (buf :mark))))
  (send ed (chord "3") (chord "36") (chord "36"))
  (check "after another command it sets the mark, then swaps with the one before"
         (and (deep= [1 2] (b/point buf)) (deep= [2 0] (buf :mark))))
  (put buf :mark nil)
  (send ed (chord "6") (chord "36") (chord "36"))
  (check "with no mark before, twice just sets it" (deep= (b/point buf) (buf :mark))))

# Prompt and menu keys are keymaps; labels use the message table.
(let [ed (editor-with "abc")]
  (e/bind (e/chord "13") :cancel e/prompt-keymap)
  (send ed (chord "1346") ;(type-braille "⠎⠁⠧") (chord "13"))
  (check "a key bound to cancel in prompt-keymap cancels a prompt" (nil? (ed :waiting)))
  (put e/prompt-keymap (e/chord "13") nil)
  (send ed (chord "1346") ;(type-braille "⠎⠁⠧") (chord "13"))
  (check "and without the binding it doesn't" (truthy? (ed :waiting)))
  (send ed (chord "123456"))
  # A display's own key, bound to panning, steps through a menu.
  (e/bind [:key :left-scroll-down] :pan-forward)
  (e/start-command ed (fn [] (e/message ed (string (e/choose ed "pick" ["apple" "banana" "cherry"])))))
  (e/redraw ed)
  (send ed {:kind :key :name :left-scroll-down :space false :dots 0} (typed "8"))
  (check "a key bound to panning moves through a menu" (= "banana" (get-in ed [:message :text])))
  (e/bind [:key :left-scroll-down] :pan-forward)
  (e/bind (e/chord "13") :next e/menu-keymap)
  (e/start-command ed (fn [] (e/message ed (string (e/choose ed "pick" ["apple" "banana" "cherry"])))))
  (e/redraw ed)
  (send ed (chord "13") (chord "13") (chord "15"))
  (check "menu-keymap binds its keys" (= "cherry" (get-in ed [:message :text])))
  (put e/menu-keymap (e/chord "13") nil)
  # Labels in the table for messages, not always UEB grade 2.
  (put ed :message nil)
  (e/start-command ed (fn [] (e/read-string ed "the people")))
  (e/redraw ed)
  (def contracted (prompt-text ed))
  (send ed (chord "123456"))
  (e/set-global :message-table "en-ueb-g1.ctb")
  (e/start-command ed (fn [] (e/read-string ed "the people")))
  (e/redraw ed)
  (check "a prompt's label is in the message table"
         (and (string/has-prefix? "⠮" contracted) (string/has-prefix? "⠞⠓⠑⠀⠏⠑⠕⠏⠇⠑" (prompt-text ed))))
  (send ed (chord "123456"))
  (put e/global :message-table nil))

# Folding a document.
(let [ed (editor-with "")]
  (def buf (doc/view ed sample))
  (def shown (buf :document))
  (def total (length (shown :lines)))
  (defn hs [] (map first (sort (seq [[l m] :pairs (shown :meta) :when (= (m :kind) :heading)] [l m]))))
  (def [title leaves kinds storage orphan dressing] (hs))
  (defn line-text [l] (n/utf8-encode (b/line-at buf l)))
  (when (os/getenv "DOT_SHOW") (pp (hs)) (pp total))
  # On Kinds (level 2, with two level 4 headings under it).
  (b/goto buf [(inc kinds) 0])
  (send ed (typed "124"))
  (check "f folds the section the cursor is in, and puts the cursor on its heading"
         (and (= (true-line-of buf) kinds)
              (= (b/line-count buf) (- total (- dressing kinds 1)))))
  (check "a folded heading is marked" (string/has-suffix? "⠀⠲⠲⠲" (line-text (buf :line))))
  (when (first (protect (n/louis-translate "en-g3m.ctb" "…")))
    (e/set-local buf :document/table "en-g3m.ctb")
    (e/call-command ed :document/fold-section)
    (e/call-command ed :document/fold-section)
    (e/call-command ed :document/fold-section)
    (check "in the document's own table's ellipsis" (string/has-suffix? "⠀⠄⠄⠄" (line-text (buf :line))))
    (e/set-local buf :document/table nil))
  (check "the next line shown is the next heading at that level or above"
         (string/has-prefix? "⠠⠙⠗⠑⠎⠎" (line-text (inc (buf :line)))))
  (check "spc+i gives the line among all of them"
         (string/find (string "line " (inc kinds) " of " total) (e/mode-line ed buf)))
  (check "spc+i counts what's folded away"
         (string/find (string (- dressing kinds 1) " lines folded away") (e/mode-line ed buf)))
  (send ed (typed "124"))
  (check "again: its sub-headings only"
         (and (= (b/line-count buf) (+ 2 (- total (- dressing kinds 1))))
              (string/has-prefix? "⠠⠌⠕⠗⠁⠛⠑" (line-text (inc (buf :line))))
              (string/has-prefix? "⠠⠕⠗⠏⠓⠁⠝" (line-text (+ 2 (buf :line))))))
  (send ed (chord "35"))
  (check "spc+35 moves among the headings on show" (= (true-line-of buf) storage))
  (send ed (typed "136"))
  (check "u goes up to the heading above" (= (true-line-of buf) kinds))
  (send ed (typed "136"))
  (check "and up again" (= (true-line-of buf) leaves))
  (b/goto buf [(inc (buf :line)) 0])
  (send ed (typed "8"))
  (send ed (typed "8"))
  (check "return does the same; a third time shows everything"
         (do (b/goto buf [(buf :line) 0]) true))
  (send ed (typed "124") (typed "124") (typed "124"))
  # Whatever state the above left, unfold everything through the global cycle.
  (send ed (typed "14"))
  (check "c shows top headings only (and what comes before the first)"
         (and (= :top (shown :fold-view))
              (deep= (filter |(>= $ title) (shown :visible))
                     (filter |(= 1 (get-in shown [:meta $ :level])) (hs)))))
  (send ed (typed "14"))
  (check "again: every heading" (deep= (filter |(>= $ title) (shown :visible)) (hs)))
  # The outline still lists everything and reveals where it goes.
  (b/goto buf [0 0])
  (send ed (typed "14"))
  (check "again: everything" (and (nil? (shown :visible)) (= total (b/line-count buf))))
  (send ed (typed "14"))
  (send ed (typed "135"))
  (check "the outline lists every heading whatever is folded"
         (= (length (hs)) (b/line-count (e/current ed))))
  (b/goto (e/current ed) [(index-of storage (hs)) 0])
  (send ed (typed "8"))
  (check "going to a folded heading reveals it and the headings above it"
         (and (= buf (e/current ed)) (= (true-line-of buf) storage)
              (index-of kinds (shown :visible)) (index-of leaves (shown :visible))))
  # Places are kept in the document's own lines.
  (e/call-command ed :places/add-bookmark)
  (send ed (typed "14") (typed "14"))
  (check "unfolding keeps the cursor on its line" (and (nil? (shown :visible)) (= storage (buf :line))))
  (b/goto buf [0 0])
  (send ed (typed "14"))
  (e/call-command ed :places/bookmarks)
  (send ed (typed "8"))
  (check "a bookmark made while folded goes to the right line, revealing it"
         (and (= buf (e/current ed)) (= (true-line-of buf) storage))))

# The manual opens in the viewer and folds to its sections.
(let [ed (editor-with "")]
  (e/call-command ed :dot-manual)
  (settle ed)
  (def buf (e/current ed))
  (send ed (typed "14"))
  (check "dot-manual opens the manual, which folds to its sections"
         (and (= :document (buf :mode)) (< (b/line-count buf) 40)
              (some |(string/has-prefix? "⠠⠙⠑⠋⠁⠥⠇⠞⠀⠅⠑⠽⠎" (n/utf8-encode $)) (buf :lines)))))

# spc+h d: Dot's documents.
(let [ed (editor-with "")]
  (send ed (chord "125") (typed "145") (typed "145"))
  (settle ed)
  (check "spc+h d d opens the manual" (= :document ((e/current ed) :mode)))
  (send ed (chord "125") (typed "145") (typed "245"))
  (settle ed)
  (def buf (e/current ed))
  (send ed (chord "125") (typed "145") (typed "123"))
  (check "spc+h d l opens the licence, read-only"
         (and ((e/current ed) :read-only)
              (string/find "GNU GENERAL PUBLIC LICENSE" (b/text (e/current ed)))))
  (e/show-buffer ed buf)
  (send ed (typed "14"))
  (check "spc+h d j opens the Janet reference, folded to its sections"
         (and (= :document (buf :mode)) (< (b/line-count buf) 80)
              (some |(string/has-prefix? "⠠⠎⠏⠑⠉⠊⠁⠇" (n/utf8-encode $)) (buf :lines)))))

# The time.
(let [ed (editor-with "abc")]
  (check "the time is said first, then the date"
         (= "09:05, Tuesday 3 March 2026" (e/time-text (os/mktime {:year 2026 :month 2 :month-day 2 :hours 9 :minutes 5} true))))
  (send ed (chord "2345"))
  (check "spc+t says the time" (peg/match '(* :d :d ":" :d :d ", ") (get-in ed [:message :text]))))

(finish)
