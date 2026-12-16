# dot/prompts.janet - prompts: asking for something in the middle of a
# command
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

# Prompts: asking the reader for something in the middle of a command.
#
# A prompt (read-key, read-string, choose, y-or-n? ...) suspends the
# command's fiber until the reader answers, so commands can ask
# questions in the middle of their work.

(import ./native :as n)
(import ./cells)
(import ./buffer :as b)
(import ./render :as r)
(import ./formats :as f)
(import ./session :prefix "" :export true)

# ------------------------------------------------------------------
# Prompts
#
# These can only be called from a command (they suspend its fiber).

(defed read-key
  "Wait for the next key event, showing `render` (a function of
  [ed width blink] returning dots) meanwhile."
  [ed render]
  (yield {:render render}))

(def prompt-keymap
  "What keys do at a prompt: key -> :cancel, :delete, :accept,
  :complete, :previous-history or :next-history. Other keys type, step
  through completions (completion-keymap), pan, or run their usual
  command. (bind (chord \"13\") :cancel prompt-keymap) changes one."
  @{[:chord (cells/dots "123456")] :cancel          # spc+123456
    [:dots (cells/dots "7")] :delete
    [:chord (cells/dots "7")] :delete
    [:dots (cells/dots "8")] :accept
    [:chord (cells/dots "8")] :accept
    [:chord (cells/dots "45")] :complete
    [:chord (cells/dots "1")] :previous-history
    [:chord (cells/dots "4")] :next-history
    # A computer keyboard's own keys (the keyboard setting)
    [:key :escape] :cancel
    [:key :backspace] :delete
    [:key :enter] :accept
    [:key :tab] :complete
    [:key :up] :previous-history
    [:key :down] :next-history})

(def menu-keymap
  "What keys do in a menu: key -> :next, :previous, :accept, :finish
  (accept, or in a menu of ticks, done) or :cancel. Keys bound to moving
  by line or panning step through a menu too, whatever they are on this
  display."
  @{[:chord (cells/dots "4")] :next
    [:chord (cells/dots "1")] :previous
    [:dots (cells/dots "8")] :accept
    [:chord (cells/dots "8")] :finish
    [:chord (cells/dots "15")] :finish              # spc+e
    [:chord (cells/dots "123456")] :cancel
    # A computer keyboard's own keys (the keyboard setting)
    [:key :enter] :accept
    [:key :escape] :cancel})

(defn- keymap-action [km ev] (when (event-key ev) (get km (event-key ev))))

(defn cancel?
  "Whether `ev` is the key that cancels, as prompt-keymap has it."
  [ev]
  (= :cancel (keymap-action prompt-keymap ev)))

(defed show-text
  "A print string as a display line, in the table for messages: for
  what a command shows while it waits for a key."
  [ed text width &opt segment]
  (r/render-text text width (ed-setting ed :message-table) segment))

(defn cancelled
  "Abandon the current command quietly."
  []
  (error :cancelled))

(defn prompt-label
  "A prompt's label as shown: ending in a colon, unless it's a question."
  [lbl]
  (def l (string/trim lbl))
  (if (or (string/has-suffix? ":" l) (string/has-suffix? "?" l)) l (string l ":")))

(defn- input-cells [lbl cells tables]
  (def head (n/louis-translate tables (prompt-label lbl)))
  (array/concat (seq [d :in (head :dots)] d) @[0] cells))

(defn- show-input
  "A prompt's line: its label, then what's typed, the end of it in view
  unless `back` cells of panning say to show earlier."
  [lbl cells width blink tables &opt back]
  (def shown (input-cells lbl cells tables))
  (def start (max 0 (- (inc (length shown)) width (or back 0))))
  (def dots (buffer/new-filled width 0))
  (for k start (length shown) (put dots (- k start) (in shown k)))
  (def cur (- (length shown) start))
  (when (and blink (< cur width)) (put dots cur (bor (in dots cur) cells/dots-7-8)))
  dots)

# ------------------------------------------------------------------
# Completion
#
# A completer is a function from the text typed so far to candidate
# strings (it may return more than match; non-matches are dropped).
# spc+45 completes: first to the longest common prefix, then, pressed
# again, it cycles through the candidates. spc+48 and spc+17 step forward
# and back through the candidates for what's there.


(defn common-prefix "The longest string every one of `strs` starts with." [strs]
  (if (empty? strs) ""
    (do
      (var p (first strs))
      (each s strs
        (var i 0)
        (while (and (< i (length p)) (< i (length s)) (= (in p i) (in s i))) (++ i))
        (set p (string/slice p 0 i)))
      p)))

(defn completions
  "Sorted candidates from `completer` that extend `text`."
  [completer text]
  (sort (distinct (filter |(string/has-prefix? text $) (completer text)))))

(defn make-completion
  "Completion state for a prompt or a buffer: call the result with the
  current text; it returns the new text, or nil if nothing completes.
  Call (reset) on it via :reset when the reader types anything else."
  [completer]
  (var cycle nil)
  (var index 0)
  @{:reset (fn [] (set cycle nil))
    # One candidate on (step 1) or back (step -1), round and round.
    :step (fn [text step]
            (unless cycle
              (def cands (completions completer text))
              (unless (empty? cands)
                (set cycle cands)
                # Starting forward lands on the first that isn't the
                # text itself; starting back, on the last.
                (set index (if (> step 0)
                             (if (and (= (first cands) text) (> (length cands) 1)) 0 -1)
                             0))))
            (when cycle
              (set index (% (+ index step (length cycle)) (length cycle)))
              (in cycle index)))
    :next (fn [text]
            (if cycle
              (do (set index (% (inc index) (length cycle))) (in cycle index))
              (let [cands (completions completer text)
                    p (common-prefix cands)]
                (cond
                  (empty? cands) nil
                  (> (length p) (length text)) p
                  (= 1 (length cands)) (first cands)
                  (do (set cycle cands)
                      # Start on the first candidate that differs from the text.
                      (set index (if (= (first cands) text) 1 0))
                      (in cycle index))))))})

(defn- nested-runner
  "Run a key pressed at a prompt that the prompt doesn't use: what the
  key does in the ordinary way (editor.janet supplies it)."
  [ed ev]
  ((wiring :run-key) ed ev))

(defn- text->cells [tables text]
  (seq [d :in (get (n/louis-translate tables text) :dots)] d))

(defn- cells->text [tables cells]
  (get (n/louis-back-translate tables (n/cells->braille cells)) :text))

(defed read-cells
  "Read cells typed after a print label until return. Dot 7 deletes,
  spc+123456 cancels, and with a `completer`, spc+45 completes (`tables`
  translates between the cells and the completer's text). `initial`
  is text to start from; `history`, an array of earlier answers (oldest
  first), which spc+1 and spc+4 step back and forward through. With a
  completer, spc+48 and spc+17 step through the completions. The keys
  that pan show the earlier part of a line longer than the display.
  Returns the cells."
  [ed lbl &opt tables completer initial history]
  (def cells (if (and initial tables) (text->cells tables initial) @[]))
  (def comp (when completer (make-completion completer)))
  (var h-index (when history (length history)))
  (defn complete [&opt step]
    (def text (cells->text tables cells))
    (if-let [new (if step ((comp :step) text step) ((comp :next) text))]
      (do (array/clear cells) (array/concat cells (text->cells tables new)))
      (message ed "no completions")))
  (defn step-history [d]
    (def i (+ h-index d))
    (when (<= 0 i (length history))
      (set h-index i)
      (array/clear cells)
      (when (< i (length history)) (array/concat cells (text->cells tables (in history i))))))
  (var done false)
  # How far back from the end the line is panned, in cells.
  (var back 0)
  # The label is print, shown as messages are.
  (def label-tables (ed-setting ed :message-table))
  (while (not done)
    (def ev (read-key ed (fn [ed width blink] (show-input lbl cells width blink label-tables back))))
    (def m (ev :dots))
    (def action (keymap-action prompt-keymap ev))
    # The keys that pan (spc+2 and spc+5, unless they've been bound to
    # something else, and any others bound to panning) pan a prompt or
    # a completion longer than the display. Anything else shows its end.
    (def pan (and (nil? action) ({:pan-backward -1 :pan-forward 1} (lookup-in global-keymap ev))))
    (def width ((ed :display) :width))
    (def furthest (max 0 (- (inc (length (input-cells lbl cells label-tables))) width)))
    (set back (if pan (max 0 (min furthest (- back (* pan width)))) 0))
    (def stepping (and comp (case (lookup-in completion-keymap ev)
                              :next-completion 1 :previous-completion -1)))
    (def completing (and comp (or stepping (= action :complete))))
    (when (and comp (not completing) (not pan)) ((comp :reset)))
    (cond
      pan nil
      (= action :cancel) (cancelled)
      (= action :delete) (array/pop cells)
      (= action :accept) (set done true)
      stepping (complete stepping)
      completing (complete)
      (and history (= action :previous-history)) (step-history -1)
      (and history (= action :next-history)) (step-history 1)
      (= (ev :kind) :dots) (array/push cells m)
      # A character from a computer keyboard in typing mode: the answer
      # is translated again with it, so its braille stays as the table
      # writes it (a lone letter may take a letter sign, say)
      (= (ev :kind) :char)
      (if tables
        (let [t (string (cells->text tables cells) (ev :text))]
          (array/clear cells)
          (array/concat cells (text->cells tables t)))
        (array/concat cells (text->cells (ed-setting ed :code-table) (ev :text))))
      # Any other command runs on top of the prompt, which then
      # carries on (a recursive prompt, if it asks too).
      (nested-runner ed ev)))
  cells)

(defed read-field
  "An edit field: `lbl` (end it with a colon) and an answer typed after
  it, back-translated with :tables (default: the prompt table). Options:
  :initial, text to start from; :completer, for spc+45; :history, a name
  (keyword) whose earlier answers spc+1 and spc+4 step through."
  [ed lbl &named tables completer initial history]
  (def t (or tables (ed-setting ed :prompt-table)))
  (def hs (when history
            (unless (ed :histories) (put ed :histories @{}))
            (or (get-in ed [:histories history])
                (let [h @[]] (put-in ed [:histories history] h) h))))
  (def text (cells->text t (read-cells ed lbl t completer initial
                                       (when hs (array/slice hs)))))
  (when (and hs (not (empty? text)) (not= text (last hs)))
    (array/push hs text))
  text)

(defed read-string
  "Read braille at a prompt and back-translate it with `tables`
  (default: the prompt table). With a `completer`, spc+45 completes."
  [ed lbl &opt tables completer]
  (read-field ed lbl :tables tables :completer completer))

# ------------------------------------------------------------------
# Menus
#
# A menu shows one line at a time: spc+1 and spc+4 (or the thumb keys)
# move, a typed letter jumps to the next line starting with it, return
# picks, spc+123456 cancels. Lines may be selectable or not (headings,
# information).

(defn- menu-item [x]
  (if (and (dictionary? x) (x :text))
    {:text (x :text) :value (get x :value (x :text)) :selectable (get x :selectable true)}
    {:text (value-text x) :value x :selectable true}))

(defn- menu-step
  "1 or -1 if `ev` moves through a menu: by menu-keymap, or by being a
  key that moves by line or pans."
  [ev action]
  (case action
    :next 1
    :previous -1
    nil (case (lookup-in global-keymap ev)
          :next-line 1 :pan-forward 1
          :previous-line -1 :pan-backward -1
          nil)
    nil))

(defn- menu-loop
  "Run a menu over `items` (from menu-item); `on-pick` is called with an
  item's index when it is accepted, and returns true to finish. With
  `ticks`, the finish keys end the menu and accepting only picks. With
  `on-key`, a function of an event, a key it answers for (by returning
  true) is the menu's own, and typed letters don't jump to lines."
  [ed lbl items start on-pick &opt ticks on-key]
  (var i start)
  (var done false)
  (def letter-of |(get (n/utf8-decode (string/ascii-lower ((in items $) :text))) 0))
  (while (not done)
    (def ev (read-key ed (fn [ed width blink]
                           (show-text ed (if (< i 0) lbl ((in items i) :text)) width))))
    (def m (ev :dots))
    (def action (keymap-action menu-keymap ev))
    (def step (menu-step ev action))
    (cond
      step (set i (max -1 (min (dec (length items)) (+ i step))))
      (= action :cancel) (cancelled)
      (and ticks (= action :finish)) (set done true)
      (or (= action :accept) (= action :finish))
      (when (and (>= i 0) ((in items i) :selectable))
        (when (on-pick i) (set done true)))
      # The menu's own keys.
      on-key (when (on-key ev) (set done true))
      # A letter goes to the next line starting with it.
      (and (= (ev :kind) :dots) (not= m 0))
      (let [c (get (n/utf8-decode (string/ascii-lower
                                    (get (n/louis-back-translate (ed-setting ed :prompt-table)
                                                                 (n/utf8-encode [(cells/cell->cp m)]))
                                         :text "")))
                   0)
            n (length items)]
        (when-let [k (find |(= c (letter-of (% (+ i 1 $) n))) (range n))]
          (set i (% (+ i 1 k) n)))))))

(defed choose
  "Ask for one of `choices` with a menu: values shown as their words, or
  {:text :value :selectable} tables. The first line is `lbl`. Starts on
  :initial (a value) if given, or on line :at (0 is the first choice,
  selectable or not). :keys gives the menu keys of its own, key ->
  value: pressing one chooses that value at once, as
  {(letter \"234\") :skip}; typed letters then don't jump to lines.
  Returns the chosen value."
  [ed lbl choices &named initial at keys]
  (def items (map menu-item choices))
  (var picked nil)
  (def start (or (when at (max -1 (min at (dec (length items)))))
                 (find-index |(and (= ($ :value) initial) ($ :selectable)) items)
                 (find-index |($ :selectable) items)
                 -1))
  (menu-loop ed lbl items start (fn [i] (set picked ((in items i) :value)) true) nil
             (when keys
               (fn [ev]
                 (def v (get keys (event-key ev)))
                 (unless (nil? v) (set picked v) true))))
  picked)

(defed choose-many
  "Ask for some of `choices` with a menu: dot 8 ticks or unticks a line,
  spc+8 or spc+e finishes. `chosen` are those ticked to start with.
  Returns the ticked values in the order of `choices`."
  [ed lbl choices &named chosen]
  (def on (tabseq [c :in (or chosen [])] c true))
  (def items (map (fn [c] @{:value c :text "" :selectable true}) choices))
  (defn relabel [it] (put it :text (string (value-text (it :value)) ": "
                                         (if (on (it :value)) "on" "off"))))
  (each it items (relabel it))
  (menu-loop ed lbl items (if (empty? items) -1 0)
             (fn [i]
               (def v ((in items i) :value))
               (put on v (if (on v) nil true))
               (relabel (in items i))
               false)
             true)
  (tuple ;(filter on choices)))

(defed y-or-n?
  "Ask a question answered with a single y or n (typed or with space).
  The question shows from its start, broken at words; the keys that pan
  show the rest of a long one."
  [ed question]
  (def y (cells/dots "13456"))
  (def no (cells/dots "1345"))
  (def text (string question " (y or n)"))
  (var segment 0)
  (var segments 1)
  (var answer nil)
  (while (nil? answer)
    (def ev (read-key ed (fn [ed width blink]
                           (def tables (ed-setting ed :message-table))
                           (set segments (length (r/text-segments text width tables)))
                           (set segment (min segment (dec segments)))
                           (show-text ed text width segment))))
    (def m (ev :dots))
    (def pan ({:pan-backward -1 :pan-forward 1} (lookup-in global-keymap ev)))
    (cond
      (cancel? ev) (cancelled)
      pan (set segment (max 0 (min (dec segments) (+ segment pan))))
      (or (= m y) (= (ev :text) "y")) (set answer :yes)
      (or (= m no) (= (ev :text) "n")) (set answer :no)))
  (= answer :yes))

(defed yes-or-no?
  "Ask a question answered with the whole word yes or no, then return."
  [ed question]
  (var answer nil)
  (while (nil? answer)
    (def text (string/ascii-lower (string/trim (read-string ed (string question " (yes or no)")))))
    (case text
      "yes" (set answer :yes)
      "no" (set answer :no)
      (message ed "please type yes or no")))
  (= answer :yes))

(defed read-number
  "A number: the numeric argument if one was given, else typed at a
  prompt (UEB with the number sign, or computer braille)."
  [ed lbl]
  (or (when-let [a (ed :arg)] (put ed :arg nil) a)
      (let [cells (read-cells ed lbl)
            braille (n/cells->braille cells)
            try-table |(scan-number (string/trim (get (n/louis-back-translate $ braille) :text)))]
        (or (try-table (ed-setting ed :prompt-table))
            (try-table (ed-setting ed :code-table))
            (error "not a number")))))

