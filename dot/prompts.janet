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
# A prompt (prompts/read-key, prompts/read-string, choose, prompts/y-or-n? ...) suspends the
# command's fiber until the reader answers, so commands can ask
# questions in the middle of their work.

(import ./native)
(import ./cells)
(import ./buffer)
(import ./render)
(import ./formats)
(import ./session :prefix "" :export true)

# ------------------------------------------------------------------
# Prompts
#
# These can only be called from a command (they suspend its fiber).

(defn prompts/read-key
  "Wait for the next key event, showing `render` (a function of
  [width blink] returning dots) meanwhile."
  [render]
  (yield {:render render}))

(def keymap/at-prompt
  "What keys do at a prompt: key -> :cancel, :delete, :accept,
  :complete, :previous-history or :next-history. Other keys type, step
  through completions (keymap/completion), pan, or run their usual
  command. (keymap/bind (key/chord \"13\") :cancel keymap/at-prompt) changes one."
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

(def keymap/menu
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

(defn- keymap-action [km ev] (when (key/of-event ev) (get km (key/of-event ev))))

(defn prompts/cancel?
  "Whether `ev` is the key that cancels, as keymap/at-prompt has it."
  [ev]
  (= :cancel (keymap-action keymap/at-prompt ev)))

(defn prompts/show-text
  "A print string as a display line, in the table for messages: for
  what a command shows while it waits for a key."
  [text width &opt segment]
  (render/render-text text width (settings/current :message-table) segment))

(defn command/abandon
  "Abandon the current command quietly."
  []
  (error :cancelled))

(defn prompts/label-text
  "A prompt's label as shown: ending in a colon, unless it's a question."
  [lbl]
  (def l (string/trim lbl))
  (if (or (string/has-suffix? ":" l) (string/has-suffix? "?" l)) l (string l ":")))

(defn- input-cells [lbl cells tables]
  (def head (native/louis-translate tables (prompts/label-text lbl)))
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


(defn prompts/common-prefix "The longest string every one of `strs` starts with." [strs]
  (if (empty? strs) ""
    (do
      (var p (first strs))
      (each s strs
        (var i 0)
        (while (and (< i (length p)) (< i (length s)) (= (in p i) (in s i))) (++ i))
        (set p (string/slice p 0 i)))
      p)))

(defn prompts/completions
  "Sorted candidates from `completer` that extend `text`."
  [completer text]
  (sort (distinct (filter |(string/has-prefix? text $) (completer text)))))

(defn prompts/make-completion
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
              (def cands (prompts/completions completer text))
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
              (let [cands (prompts/completions completer text)
                    p (prompts/common-prefix cands)]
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
  [ev]
  ((hooks/wiring :run-key) ev))

(defn- text->cells [tables text]
  (seq [d :in (get (native/louis-translate tables text) :dots)] d))

(defn- cells->text [tables cells]
  (get (native/louis-back-translate tables (native/cells->braille cells)) :text))

(defn prompts/read-cells
  "Read cells typed after a print label until return. Dot 7 deletes,
  spc+123456 cancels, and with a `completer`, spc+45 completes (`tables`
  translates between the cells and the completer's text). `initial`
  is text to start from; `history`, an array of earlier answers (oldest
  first), which spc+1 and spc+4 step back and forward through. With a
  completer, spc+48 and spc+17 step through the completions. The keys
  that pan show the earlier part of a line longer than the display.
  Returns the cells."
  [lbl &opt tables completer initial history]
  (def cells (if (and initial tables) (text->cells tables initial) @[]))
  (def comp (when completer (prompts/make-completion completer)))
  (var h-index (when history (length history)))
  (defn complete [&opt step]
    (def text (cells->text tables cells))
    (if-let [new (if step ((comp :step) text step) ((comp :next) text))]
      (do (array/clear cells) (array/concat cells (text->cells tables new)))
      (message "no completions")))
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
  (def label-tables (settings/current :message-table))
  (while (not done)
    (def ev (prompts/read-key (fn [width blink] (show-input lbl cells width blink label-tables back))))
    (def m (ev :dots))
    (def action (keymap-action keymap/at-prompt ev))
    # The keys that pan (spc+2 and spc+5, unless they've been bound to
    # something else, and any others bound to panning) pan a prompt or
    # a completion longer than the display. Anything else shows its end.
    (def pan (and (nil? action) ({:view/pan-backward -1 :view/pan-forward 1} (keymap/lookup keymap/global ev))))
    (def width ((editor/display) :width))
    (def furthest (max 0 (- (inc (length (input-cells lbl cells label-tables))) width)))
    (set back (if pan (max 0 (min furthest (- back (* pan width)))) 0))
    (def stepping (and comp (case (keymap/lookup keymap/completion ev)
                              :eval/next-completion 1 :eval/previous-completion -1)))
    (def completing (and comp (or stepping (= action :complete))))
    (when (and comp (not completing) (not pan)) ((comp :reset)))
    (cond
      pan nil
      (= action :cancel) (command/abandon)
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
        (array/concat cells (text->cells (settings/current :code-table) (ev :text))))
      # Any other command runs on top of the prompt, which then
      # carries on (a recursive prompt, if it asks too).
      (nested-runner ev)))
  cells)

(defn prompts/read-field
  "An edit field: `lbl` (end it with a colon) and an answer typed after
  it, back-translated with :tables (default: the prompt table). Options:
  :initial, text to start from; :completer, for spc+45; :history, a name
  (keyword) whose earlier answers spc+1 and spc+4 step through."
  [lbl &named tables completer initial history]
  (def ed (editor))
  (def t (or tables (settings/current :prompt-table)))
  (def hs (when history
            (unless (ed :histories) (put ed :histories @{}))
            (or (get-in ed [:histories history])
                (let [h @[]] (put-in ed [:histories history] h) h))))
  (def text (cells->text t (prompts/read-cells lbl t completer initial
                                       (when hs (array/slice hs)))))
  (when (and hs (not (empty? text)) (not= text (last hs)))
    (array/push hs text))
  text)

(defn prompts/read-string
  "Read braille at a prompt and back-translate it with `tables`
  (default: the prompt table). With a `completer`, spc+45 completes."
  [lbl &opt tables completer]
  (prompts/read-field lbl :tables tables :completer completer))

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
    {:text (settings/value-text x) :value x :selectable true}))

(defn- menu-step
  "1 or -1 if `ev` moves through a menu: by keymap/menu, or by being a
  key that moves by line or pans."
  [ev action]
  (case action
    :next 1
    :previous -1
    nil (case (keymap/lookup keymap/global ev)
          :cursor/next-line 1 :view/pan-forward 1
          :cursor/previous-line -1 :view/pan-backward -1
          nil)
    nil))

(defn- menu-loop
  "Run a menu over `items` (from menu-item); `on-pick` is called with an
  item's index when it is accepted, and returns true to finish. With
  `ticks`, the finish keys end the menu and accepting only picks. With
  `on-key`, a function of an event, a key it answers for (by returning
  true) is the menu's own, and typed letters don't jump to lines."
  [lbl items start on-pick &opt ticks on-key]
  (var i start)
  (var done false)
  (def letter-of |(get (native/utf8-decode (string/ascii-lower ((in items $) :text))) 0))
  (while (not done)
    (def ev (prompts/read-key (fn [width blink]
                           (prompts/show-text (if (< i 0) lbl ((in items i) :text)) width))))
    (def m (ev :dots))
    (def action (keymap-action keymap/menu ev))
    (def step (menu-step ev action))
    (cond
      step (set i (max -1 (min (dec (length items)) (+ i step))))
      (= action :cancel) (command/abandon)
      (and ticks (= action :finish)) (set done true)
      (or (= action :accept) (= action :finish))
      (when (and (>= i 0) ((in items i) :selectable))
        (when (on-pick i) (set done true)))
      # The menu's own keys.
      on-key (when (on-key ev) (set done true))
      # A letter goes to the next line starting with it.
      (and (= (ev :kind) :dots) (not= m 0))
      (let [c (get (native/utf8-decode (string/ascii-lower
                                    (get (native/louis-back-translate (settings/current :prompt-table)
                                                                 (native/utf8-encode [(cells/cell->cp m)]))
                                         :text "")))
                   0)
            n (length items)]
        (when-let [k (find |(= c (letter-of (% (+ i 1 $) n))) (range n))]
          (set i (% (+ i 1 k) n)))))))

(defn prompts/choose
  "Ask for one of `choices` with a menu: values shown as their words, or
  {:text :value :selectable} tables. The first line is `lbl`. Starts on
  :initial (a value) if given, or on line :at (0 is the first choice,
  selectable or not). :keys gives the menu keys of its own, key ->
  value: pressing one chooses that value at once, as
  {(key/letter \"234\") :skip}; typed letters then don't jump to lines.
  Returns the chosen value."
  [lbl choices &named initial at keys]
  (def items (map menu-item choices))
  (var picked nil)
  (def start (or (when at (max -1 (min at (dec (length items)))))
                 (find-index |(and (= ($ :value) initial) ($ :selectable)) items)
                 (find-index |($ :selectable) items)
                 -1))
  (menu-loop lbl items start (fn [i] (set picked ((in items i) :value)) true) nil
             (when keys
               (fn [ev]
                 (def v (get keys (key/of-event ev)))
                 (unless (nil? v) (set picked v) true))))
  picked)

(defn prompts/choose-many
  "Ask for some of `choices` with a menu: dot 8 ticks or unticks a line,
  spc+8 or spc+e finishes. `chosen` are those ticked to start with.
  Returns the ticked values in the order of `choices`."
  [lbl choices &named chosen]
  (def on (tabseq [c :in (or chosen [])] c true))
  (def items (map (fn [c] @{:value c :text "" :selectable true}) choices))
  (defn relabel [it] (put it :text (string (settings/value-text (it :value)) ": "
                                         (if (on (it :value)) "on" "off"))))
  (each it items (relabel it))
  (menu-loop lbl items (if (empty? items) -1 0)
             (fn [i]
               (def v ((in items i) :value))
               (put on v (if (on v) nil true))
               (relabel (in items i))
               false)
             true)
  (tuple ;(filter on choices)))

(defn prompts/y-or-n?
  "Ask a question answered with a single y or n (typed or with space).
  The question shows from its start, broken at words; the keys that pan
  show the rest of a long one."
  [question]
  (def y (cells/dots "13456"))
  (def no (cells/dots "1345"))
  (def text (string question " (y or n)"))
  (var segment 0)
  (var segments 1)
  (var answer nil)
  (while (nil? answer)
    (def ev (prompts/read-key (fn [width blink]
                           (def tables (settings/current :message-table))
                           (set segments (length (render/text-segments text width tables)))
                           (set segment (min segment (dec segments)))
                           (prompts/show-text text width segment))))
    (def m (ev :dots))
    (def pan ({:view/pan-backward -1 :view/pan-forward 1} (keymap/lookup keymap/global ev)))
    (cond
      (prompts/cancel? ev) (command/abandon)
      pan (set segment (max 0 (min (dec segments) (+ segment pan))))
      (or (= m y) (= (ev :text) "y")) (set answer :yes)
      (or (= m no) (= (ev :text) "n")) (set answer :no)))
  (= answer :yes))

(defn prompts/yes-or-no?
  "Ask a question answered with the whole word yes or no, then return."
  [question]
  (var answer nil)
  (while (nil? answer)
    (def text (string/ascii-lower (string/trim (prompts/read-string (string question " (yes or no)")))))
    (case text
      "yes" (set answer :yes)
      "no" (set answer :no)
      (message "please type yes or no")))
  (= answer :yes))

(defn prompts/read-number
  "A number: the numeric argument if one was given, else typed at a
  prompt (UEB with the number sign, or computer braille)."
  [lbl]
  (def ed (editor))
  (or (when-let [a (editor/argument)] (put ed :arg nil) a)
      (let [cells (prompts/read-cells lbl)
            braille (native/cells->braille cells)
            try-table |(scan-number (string/trim (get (native/louis-back-translate $ braille) :text)))]
        (or (try-table (settings/current :prompt-table))
            (try-table (settings/current :code-table))
            (error "not a number")))))

