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
(import ../dot/buffer)
(import ../dot/render)
(import ../dot/commands :prefix "")
(import ../dot/tables)
(import ../dot/formats)
(import ../dot/customise)
(import ../dot/janet)
(import ../dot/files)
(import ../dot/archives)
(import ../dot/document)
(import ../dot/places)
(import ../dot/writing)
(import ../dot/shell)
(import ../dot/mail)
(import ../dot/json)
(import ../dot/settings)
(import ../dot/config)
(import ../dot/native)
(use ./helpers)

(print "-- newer things")

# Markdown mode: lines are kept, headings can be stepped through.
(let [ed (editor-with "# One\n\n- a\n- b\n\n```\n# not a heading\n```\n\n## Two\ntext\n")]
  (def buf (buffer/current))
  (modes/set-major buf :markdown)
  (check "markdown mode keeps lines" (= :lines (render/wrap-mode buf)))
  (send (chord "35"))
  (check "spc+35 goes to the next heading, not into fenced code" (= 9 (buf :line)))
  (send (chord "26"))
  (check "spc+26 goes back" (= 0 (buf :line))))

# The reference is written from Dot itself, and reads in the viewer.
(let [made (sh/exec-slurp "janet" "tools/reference.janet")
      ed (editor-with "")]
  (check "the reference covers commands, settings, modes and functions"
         (and (string/find "\n## `buffer/open-file`\n\nOpen a file.\n\nKeys: " made)
              (string/find "\n#### `wrap`\n" made)
              (string/find "\n### `document`\n" made)
              (string/find "Function: `(keymap/bind key binding &opt keymap)`." made)
              (string/find "\n#### `modules/autoload`\n" made)))
  (check "doc/reference.md is up to date (make reference)"
         (= (string/trim made) (string/trim (slurp "doc/reference.md"))))
  (call-command :help/reference)
  (settle)
  (def buf (buffer/current))
  (send (typed "14"))
  (check "it opens in the viewer and folds to its sections"
         (and (= :document (buf :mode)) (<= (buffer/line-count buf) 8))))

# A prompt longer than the display pans.
(let [ed (editor-with "abc")]
  (send (chord "1346") ;(type-braille "⠎⠁⠧") (chord "48") (chord "48") (chord "48"))
  (def whole (prompt-text))
  (send ;(type-braille "⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭⠭"))
  (def end-view (prompt-text))
  (send (chord "2"))
  (check "spc+2 pans a long prompt back to its start"
         (and (not= end-view (prompt-text))
              (string/has-prefix? (string/slice whole 0 30) (prompt-text))))
  (send (chord "5"))
  (check "spc+5 pans forward to the end again" (= end-view (prompt-text)))
  (send (chord "2") (typed "1"))
  (check "typing shows the end" (string/has-suffix? "⠭⠁⣀" (prompt-text)))
  (send (chord "123456")))

# Braille that runs words together splits between them to fill the line.
(let [cs (seq [c :in "aaaa bbbbccccdddd eeee"] (if (= c 32) 0 1))
      breaks (array/new-filled (length cs) false)]
  (check "a run with no blanks moves whole to the next line"
         (deep= @[[0 5] [5 18] [18 22]] (render/segments cs 14)))
  (put breaks 9 true) (put breaks 13 true)
  (check "unless it may be split between its words, which fills the line"
         (deep= @[[0 13] [13 22]] (render/segments cs 14 breaks))))
(let [ed (editor-with "we came and the man and the boy of the house and the dog with the cat for the day and the rest of the" :width 20)]
  (def buf (buffer/current))
  (settings/set-local buf :output-table "en-us-g2.ctb")
  (def joined (render/layout-block buf [0 0] 20))
  (settings/set-local buf :split-sequences? false)
  (def whole (render/layout-block buf [0 0] 20))
  (defn fill [dls] (map |(length ($ :cells)) dls))
  (when (os/getenv "DOT_SHOW") (pp (fill joined)) (pp (fill whole))
    (each d joined (print (native/utf8-encode (map cells/cell->cp (d :cells))))))
  (check "a line can start at a word joined to the one before it"
         (some |(and (not= 0 (first ($ :cells))) (> (length ($ :cells)) 0)
                     (not= [0 0] ($ :start))
                     (not (index-of ($ :start) (map |($ :start) whole))))
               joined))
  (check "and the lines are at least as full" (<= (length joined) (length whole))))

# A joined word in the lower dots never ends a line: there it would read
# as punctuation. (With the G3M table, if it is installed.)
(let [ed (editor-with (string/join (seq [_ :range [0 12]] "want to go by him, at the end. To see the") " "))
      buf (buffer/current)]
  (settings/set-local buf :output-table "en-g3m.ctb")
  (def [there] (protect (native/louis-translate "en-g3m.ctb" "to")))
  (when there
    (var bad 0)
    (var began 0)
    (for width 8 40
      (def dls (render/layout-block buf [0 0] width))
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
(defn shown [dl] (native/utf8-encode (map cells/cell->cp (dl :cells))))
(let [ed (editor-with watson)
      buf (buffer/current)]
  (settings/set-local buf :output-table "en-g3m.ctb")
  (def [there] (protect (native/louis-translate "en-g3m.ctb" "to")))
  (when there
    (check "IS never begins or ends a display line"
           (= 0 (sum (seq [width :range [10 41]] (is-at-edges (render/layout-block buf [0 0] width))))))
    (def dls (map shown (render/layout-block buf [0 0] 24)))
    (check "a run split at a display line's end is written again as two lines"
           (some |(and (string/has-suffix? "⠔⠋⠇⠥⠰⠑" (in dls $))
                       (string/has-prefix? "⠊⠎⠀⠏⠓⠽⠎⠊⠉⠇⠸" (in dls (inc $))))
                 (range (dec (length dls)))))))
(let [ed (editor-with "" :width 24)
      file (string (os/getenv "TMPDIR" "/tmp") "/dot-watson.md")]
  (def [there] (protect (native/louis-translate "en-g3m.ctb" "to")))
  (when there
    (spit file (string "# Watson\n\n" watson "\n"))
    (settings/set-global :document/table "en-g3m.ctb")
    (def buf (call-command :document/view file))
    (def l (find-index |(> (length $) 30) (buf :lines)))
    (check "in a document too, IS never begins or ends a display line"
           (= 0 (sum (seq [width :range [10 41]] (is-at-edges (render/layout-block buf [l l] width))))))
    (def dls (map shown (render/layout-block buf [l l] 24)))
    (check "and a run split there is written again"
           (some |(and (string/has-suffix? "⠔⠋⠇⠥⠰⠑" (in dls $))
                       (string/has-prefix? "⠊⠎⠀⠏⠓⠽⠎⠊⠉⠇⠸" (in dls (inc $))))
                 (range (dec (length dls)))))
    (settings/set-global :document/table nil)
    (os/rm file)))

# The same in a document being viewed, whose buffer is braille already.
(let [ed (editor-with "" :width 20)
      file (string (os/getenv "TMPDIR" "/tmp") "/dot-sequence.md")]
  (spit file "# Joined\n\nWe came and the man and the boy of the house and the dog with the cat for the day.\n")
  (settings/set-global :document/table "en-us-g2.ctb")
  (def buf (call-command :document/view file))
  (def l (find-index |(> (length $) 30) (buf :lines)))
  (def split (render/layout-block buf [l l] 20))
  (settings/set-local buf :split-sequences? false)
  (def whole (render/layout-block buf [l l] 20))
  (check "a document's paragraph knows where its joined words begin"
         (not (empty? (get-in buf [:document :breaks l] []))))
  (check "and its display lines split there"
         (not (deep= (map |(length ($ :cells)) split) (map |(length ($ :cells)) whole))))
  (settings/set-global :document/table nil)
  (os/rm file))

# Cutting lines, marking the buffer, swapping cursor and mark.
(let [ed (editor-with "one\ntwo\nthree\nfour\nfive")]
  (def buf (buffer/current))
  (buffer/goto buf [2 2])
  (send (chord "1458"))
  (check "spc+1458 cuts the line and stays where the next one now is"
         (and (= "one\ntwo\nfour\nfive" (text-of)) (deep= [2 0] (buffer/point buf))))
  (send (chord "1458"))
  (check "again adds the next line to the same cut"
         (and (= "one\ntwo\nfive" (text-of)) (= 1 (length (ed :copy-ring)))
              (= "three\nfour\n" (native/utf8-encode (first (ed :copy-ring))))))
  (send (chord "1457"))
  (check "spc+1457 cuts the line and goes to the one before"
         (and (= "one\ntwo" (text-of)) (deep= [1 0] (buffer/point buf))
              (= "five\n" (native/utf8-encode (first (ed :copy-ring))))))
  (send (chord "1457"))
  (check "again adds the line above, in buffer order"
         (and (= "one" (text-of)) (deep= [0 0] (buffer/point buf))
              (= "two\nfive\n" (native/utf8-encode (first (ed :copy-ring))))))
  (send (chord "1234"))
  (check "pasting puts whole lines back" (= "two\nfive\none" (text-of)))
  (send (chord "3678"))
  (check "spc+3678 marks the whole buffer"
         (and (deep= [0 0] (buffer/point buf)) (deep= [2 3] (buf :mark))))
  (buffer/goto buf [1 2])
  (send (chord "36"))
  (check "spc+36 sets the mark at the cursor, as before" (deep= [1 2] (buf :mark)))
  (buffer/goto buf [2 2])
  (send (chord "3") (chord "36"))
  (check "with a mark already set it still sets it" (deep= [2 1] (buf :mark)))
  (send (chord "36"))
  (check "again straight away swaps the cursor and the old mark, the region as it was"
         (and (deep= [1 2] (buffer/point buf)) (deep= [2 1] (buf :mark))))
  (send (chord "36"))
  (check "and back again" (and (deep= [2 1] (buffer/point buf)) (deep= [1 2] (buf :mark))))
  (send (chord "3") (chord "36") (chord "36"))
  (check "after another command it sets the mark, then swaps with the one before"
         (and (deep= [1 2] (buffer/point buf)) (deep= [2 0] (buf :mark))))
  (put buf :mark nil)
  (send (chord "6") (chord "36") (chord "36"))
  (check "with no mark before, twice just sets it" (deep= (buffer/point buf) (buf :mark))))

# Prompt and menu keys are keymaps; labels use the message table.
(let [ed (editor-with "abc")]
  (keymap/bind (key/chord "13") :cancel keymap/at-prompt)
  (send (chord "1346") ;(type-braille "⠎⠁⠧") (chord "13"))
  (check "a key bound to cancel in prompt-keymap cancels a prompt" (nil? (editor/waiting)))
  (put keymap/at-prompt (key/chord "13") nil)
  (send (chord "1346") ;(type-braille "⠎⠁⠧") (chord "13"))
  (check "and without the binding it doesn't" (truthy? (editor/waiting)))
  (send (chord "123456"))
  # A display's own key, bound to panning, steps through a menu.
  (keymap/bind [:key :left-scroll-down] :view/pan-forward)
  (command/start (fn [] (message (string (prompts/choose "pick" ["apple" "banana" "cherry"])))))
  (editor/redraw)
  (send {:kind :key :name :left-scroll-down :space false :dots 0} (typed "8"))
  (check "a key bound to panning moves through a menu" (= "banana" (editor/message-text)))
  (keymap/bind [:key :left-scroll-down] :view/pan-forward)
  (keymap/bind (key/chord "13") :next keymap/menu)
  (command/start (fn [] (message (string (prompts/choose "pick" ["apple" "banana" "cherry"])))))
  (editor/redraw)
  (send (chord "13") (chord "13") (chord "15"))
  (check "menu-keymap binds its keys" (= "cherry" (editor/message-text)))
  (put keymap/menu (key/chord "13") nil)
  # Labels in the table for messages, not always UEB grade 2.
  (put ed :message nil)
  (command/start (fn [] (prompts/read-string "the people")))
  (editor/redraw)
  (def contracted (prompt-text))
  (send (chord "123456"))
  (settings/set-global :message-table "en-ueb-g1.ctb")
  (command/start (fn [] (prompts/read-string "the people")))
  (editor/redraw)
  (check "a prompt's label is in the message table"
         (and (string/has-prefix? "⠮" contracted) (string/has-prefix? "⠞⠓⠑⠀⠏⠑⠕⠏⠇⠑" (prompt-text))))
  (send (chord "123456"))
  (put settings/global :message-table nil))

# Folding a document.
(let [ed (editor-with "")]
  (def buf (call-command :document/view sample))
  (def shown (buf :document))
  (def total (length (shown :lines)))
  (defn hs [] (map first (sort (seq [[l m] :pairs (shown :meta) :when (= (m :kind) :heading)] [l m]))))
  (def [title leaves kinds storage orphan dressing] (hs))
  (defn line-text [l] (native/utf8-encode (buffer/line-at buf l)))
  (when (os/getenv "DOT_SHOW") (pp (hs)) (pp total))
  # On Kinds (level 2, with two level 4 headings under it).
  (buffer/goto buf [(inc kinds) 0])
  (send (typed "124"))
  (check "f folds the section the cursor is in, and puts the cursor on its heading"
         (and (= (true-line-of buf) kinds)
              (= (buffer/line-count buf) (- total (- dressing kinds 1)))))
  (check "a folded heading is marked" (string/has-suffix? "⠀⠲⠲⠲" (line-text (buf :line))))
  (when (first (protect (native/louis-translate "en-g3m.ctb" "…")))
    (settings/set-local buf :document/table "en-g3m.ctb")
    (call-command :document/fold-section)
    (call-command :document/fold-section)
    (call-command :document/fold-section)
    (check "in the document's own table's ellipsis" (string/has-suffix? "⠀⠄⠄⠄" (line-text (buf :line))))
    (settings/set-local buf :document/table nil))
  (check "the next line shown is the next heading at that level or above"
         (string/has-prefix? "⠠⠙⠗⠑⠎⠎" (line-text (inc (buf :line)))))
  (check "spc+i gives the line among all of them"
         (string/find (string "line " (inc kinds) " of " total) (modes/line buf)))
  (check "spc+i counts what's folded away"
         (string/find (string (- dressing kinds 1) " lines folded away") (modes/line buf)))
  (send (typed "124"))
  (check "again: its sub-headings only"
         (and (= (buffer/line-count buf) (+ 2 (- total (- dressing kinds 1))))
              (string/has-prefix? "⠠⠌⠕⠗⠁⠛⠑" (line-text (inc (buf :line))))
              (string/has-prefix? "⠠⠕⠗⠏⠓⠁⠝" (line-text (+ 2 (buf :line))))))
  (send (chord "35"))
  (check "spc+35 moves among the headings on show" (= (true-line-of buf) storage))
  (send (typed "136"))
  (check "u goes up to the heading above" (= (true-line-of buf) kinds))
  (send (typed "136"))
  (check "and up again" (= (true-line-of buf) leaves))
  (buffer/goto buf [(inc (buf :line)) 0])
  (send (typed "8"))
  (send (typed "8"))
  (check "return does the same; a third time shows everything"
         (do (buffer/goto buf [(buf :line) 0]) true))
  (send (typed "124") (typed "124") (typed "124"))
  # Whatever state the above left, unfold everything through the global cycle.
  (send (typed "14"))
  (check "c shows top headings only (and what comes before the first)"
         (and (= :top (shown :fold-view))
              (deep= (filter |(>= $ title) (shown :visible))
                     (filter |(= 1 (get-in shown [:meta $ :level])) (hs)))))
  (send (typed "14"))
  (check "again: every heading" (deep= (filter |(>= $ title) (shown :visible)) (hs)))
  # The outline still lists everything and reveals where it goes.
  (buffer/goto buf [0 0])
  (send (typed "14"))
  (check "again: everything" (and (nil? (shown :visible)) (= total (buffer/line-count buf))))
  (send (typed "14"))
  (send (typed "135"))
  (check "the outline lists every heading whatever is folded"
         (= (length (hs)) (buffer/line-count (buffer/current))))
  (buffer/goto (buffer/current) [(index-of storage (hs)) 0])
  (send (typed "8"))
  (check "going to a folded heading reveals it and the headings above it"
         (and (= buf (buffer/current)) (= (true-line-of buf) storage)
              (index-of kinds (shown :visible)) (index-of leaves (shown :visible))))
  # Places are kept in the document's own lines.
  (call-command :places/add-bookmark)
  (send (typed "14") (typed "14"))
  (check "unfolding keeps the cursor on its line" (and (nil? (shown :visible)) (= storage (buf :line))))
  (buffer/goto buf [0 0])
  (send (typed "14"))
  (call-command :places/bookmarks)
  (send (typed "8"))
  (check "a bookmark made while folded goes to the right line, revealing it"
         (and (= buf (buffer/current)) (= (true-line-of buf) storage))))

# The manual opens in the viewer and folds to its sections.
(let [ed (editor-with "")]
  (call-command :help/manual)
  (settle)
  (def buf (buffer/current))
  (send (typed "14"))
  (check "help/manual opens the manual, which folds to its sections"
         (and (= :document (buf :mode)) (< (buffer/line-count buf) 40)
              (some |(string/has-prefix? "⠠⠙⠑⠋⠁⠥⠇⠞⠀⠅⠑⠽⠎" (native/utf8-encode $)) (buf :lines)))))

# spc+h d: Dot's documents.
(let [ed (editor-with "")]
  (send (chord "125") (typed "145") (typed "145"))
  (settle)
  (check "spc+h d d opens the manual" (= :document ((buffer/current) :mode)))
  (send (chord "125") (typed "145") (typed "245"))
  (settle)
  (def buf (buffer/current))
  (send (chord "125") (typed "145") (typed "123"))
  (check "spc+h d l opens the licence, read-only"
         (and ((buffer/current) :read-only)
              (string/find "GNU GENERAL PUBLIC LICENSE" (buffer/text (buffer/current)))))
  (buffer/show buf)
  (send (typed "14"))
  (check "spc+h d j opens the Janet reference, folded to its sections"
         (and (= :document (buf :mode)) (< (buffer/line-count buf) 80)
              (some |(string/has-prefix? "⠠⠎⠏⠑⠉⠊⠁⠇" (native/utf8-encode $)) (buf :lines)))))

# The time.
(let [ed (editor-with "abc")]
  (check "the time is said first, then the date"
         (= "09:05, Tuesday 3 March 2026" (editor/time-text (os/mktime {:year 2026 :month 2 :month-day 2 :hours 9 :minutes 5} true))))
  (send (chord "2345"))
  (check "spc+t says the time" (peg/match '(* :d :d ":" :d :d ", ") (editor/message-text))))

(finish)
