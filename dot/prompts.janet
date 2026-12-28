# dot/prompts.janet - prompts on the line: text, keys, choices and
# answers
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

# A prompt (prompts/read-key, prompts/read-string, prompts/choose,
# prompts/y-or-n? ...) suspends the command's fiber until the reader
# answers, so commands can ask questions in the middle of their work.

(import ./hooks)
(import ./paths)
(import ./native)
(import ./cells)
(import ./key)
(import ./command)
(import ./settings)
(import ./render)
(import ./keymap)
(import ./editor)
(import ./buffer)
(import ./editor :prefix "" :only [editor message])

# ------------------------------------------------------------------
# Prompts
#
# These can only be called from a command (they suspend its fiber).

(defn read-key
  "Wait for the next key event, showing `render` (a function of
  [width blink] returning dots) meanwhile."
  [render]
  (yield {:render render}))

(defn- keymap-action [km ev] (when (key/of-event ev) (get km (key/of-event ev))))

(defn cancel?
  "Whether `ev` is the key that cancels, as keymap/at-prompt has it."
  [ev]
  (= :cancel (keymap-action keymap/at-prompt ev)))

(defn show-text
  "A print string as a display line, in the table for messages: for
  what a command shows while it waits for a key."
  [text width &opt segment]
  (render/render-text text width (settings/current :message-table) segment))

(defn label-text
  "A prompt's label as shown: ending in a colon, unless it's a question."
  [lbl]
  (def l (string/trim lbl))
  (if (or (string/has-suffix? ":" l) (string/has-suffix? "?" l)) l (string l ":")))

(defn- input-cells [lbl cells tables]
  (def head (native/louis-translate tables (label-text lbl)))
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
  [ev]
  ((hooks/wiring :run-key) ev))

(defn- text->cells [tables text]
  (seq [d :in (get (native/louis-translate tables text) :dots)] d))

(defn- cells->text [tables cells]
  (get (native/louis-back-translate tables (native/cells->braille cells)) :text))

(defn read-cells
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
  (def comp (when completer (make-completion completer)))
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
    (def ev (read-key (fn [width blink] (show-input lbl cells width blink label-tables back))))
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

(defn read-field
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
  (def text (cells->text t (read-cells lbl t completer initial
                                       (when hs (array/slice hs)))))
  (when (and hs (not (empty? text)) (not= text (last hs)))
    (array/push hs text))
  text)

(defn read-string
  "Read braille at a prompt and back-translate it with `tables`
  (default: the prompt table). With a `completer`, spc+45 completes."
  [lbl &opt tables completer]
  (read-field lbl :tables tables :completer completer))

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
    (def ev (read-key (fn [width blink]
                           (show-text (if (< i 0) lbl ((in items i) :text)) width))))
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

(defn choose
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

(defn choose-many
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

(defn y-or-n?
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
    (def ev (read-key (fn [width blink]
                           (def tables (settings/current :message-table))
                           (set segments (length (render/text-segments text width tables)))
                           (set segment (min segment (dec segments)))
                           (show-text text width segment))))
    (def m (ev :dots))
    (def pan ({:view/pan-backward -1 :view/pan-forward 1} (keymap/lookup keymap/global ev)))
    (cond
      (cancel? ev) (command/abandon)
      pan (set segment (max 0 (min (dec segments) (+ segment pan))))
      (or (= m y) (= (ev :text) "y")) (set answer :yes)
      (or (= m no) (= (ev :text) "n")) (set answer :no)))
  (= answer :yes))

(defn yes-or-no?
  "Ask a question answered with the whole word yes or no, then return."
  [question]
  (var answer nil)
  (while (nil? answer)
    (def text (string/ascii-lower (string/trim (read-string (string question " (yes or no)")))))
    (case text
      "yes" (set answer :yes)
      "no" (set answer :no)
      (message "please type yes or no")))
  (= answer :yes))

(defn read-number
  "A number: the numeric argument if one was given, else typed at a
  prompt (UEB with the number sign, or computer braille)."
  [lbl]
  (def ed (editor))
  (or (when-let [a (editor/argument)] (put ed :arg nil) a)
      (let [cells (read-cells lbl)
            braille (native/cells->braille cells)
            try-table |(scan-number (string/trim (get (native/louis-back-translate $ braille) :text)))]
        (or (try-table (settings/current :prompt-table))
            (try-table (settings/current :code-table))
            (error "not a number")))))

(defn read-path
  "Read a file path, starting from the current buffer's folder and
  completing with spc+45; ~ means the home folder."
  [lbl &opt completer]
  (def here (paths/short-home (buffer/folder (buffer/current))))
  (paths/typed (read-field lbl :tables (settings/current :code-table)
                          :completer (or completer paths/completer)
                          :initial (if (string/has-suffix? "/" here) here (string here "/"))
                          :history :file)))

# ------------------------------------------------------------------
# Rebinding keys
#
# keymap/bind-globally and keymap/bind-locally ask for a key, pressed on the
# display, then for the command it should run. A key may be several
# presses: after a prefix such as spc+f, Dot waits for the next, which
# can be any control: spc+f f, spc+f spc+f and spc+f thumb-left are
# three different keys, none standing in for another. Locally
# means in the current buffer's major mode (and the modes built on it).
# An empty answer takes the binding away; a local one then falls back
# to what the key does everywhere.
#
# They have no keys of their own, on purpose: run them by name
# (spc+x). spc+123456 cancels, so it can't be rebound this way. What
# they change lasts until Dot quits; (bind ...) in init.janet is for
# keeps.

(defn read-key-sequence
  "Read a key from the display, following prefix keymaps from `top`
  until a press that isn't a prefix. Returns [keys names]: the keys as
  keymaps hold them, and their names (\"spc+f x\")."
  [top lbl]
  (def ks @[])
  (def names @[])
  (var km nil)
  (var done false)
  (while (not done)
    (def ev (read-key (fn [width blink]
                           (show-text (string lbl ": " (string/join names " ") (if (empty? names) "" " ") "-") width))))
    (when (cancel? ev) (command/abandon))
    # Any control counts, after a prefix as much as on its own: a
    # letter, a chord, a thumb key, a routing key.
    (when-let [key (key/of-event ev)]
      (def v (keymap/lookup (or km top) ev))
      (array/push ks key)
      (array/push names (key/to-text key))
      (if (table? v) (set km v) (set done true))))
  [ks (string/join names " ")])
