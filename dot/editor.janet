# The Dot editor core: state, commands, keymaps, prompts and the event
# loop. The commands themselves are in commands.janet.
#
# Commands run in fibers. A prompt (read-key, read-string, y-or-n? ...)
# suspends the command until the reader answers, so commands can ask
# questions in the middle of their work:
#
#   (defcommand tidy "..." [ed]
#     (when (y-or-n? ed "remove blank lines?") ...))

(import ./native :as n)
(import ./cells)
(import ./buffer :as b)
(import ./render :as r)
(import ./formats :as f)
(import ./settings :prefix "" :export true)
(import ./hooks :prefix "" :export true)

(var editor "The running editor, for hacking." nil)

# ------------------------------------------------------------------
# State

(defn new-editor "A new editor on `display`, with no buffers yet." [display]
  (def ed @{:display display
            :buffers @[]
            :buffer nil
            :copy-ring @[]
            :ring-index 0
            :blink-on true
            :message nil
            :message-log @[]
            :modal nil
            :waiting nil
            :prefix nil
            :arg nil
            :last-command nil
            :frame nil
            :ticks 0})
  (set editor ed)
  ed)

(defn current "The buffer that is showing." [ed] (ed :buffer))

(defn ed-setting
  "A setting's value for the current buffer."
  [ed name]
  (setting (current ed) name))

(defn- run-leave [ed buf] (run-hooks-safely :leave-buffer ed buf))

(defn note-viewed
  "Keep the record of which buffers were looked at most recently
  (ed :recent, newest first) up to date with the one showing now."
  [ed]
  (unless (ed :recent) (put ed :recent @[]))
  (def recent (ed :recent))
  (def buf (ed :buffer))
  (when (and buf (not= buf (first recent)))
    (when-let [old (first recent)]
      (when (index-of old (ed :buffers)) (run-leave ed old)))
    (when-let [i (index-of buf recent)] (array/remove recent i))
    (array/insert recent 0 buf))
  recent)

(defn show-buffer
  "Make `buf` the buffer that is showing, and return it. The one that
  was showing is left as leaving a buffer always is (its place
  remembered)."
  [ed buf]
  (put ed :buffer buf)
  (note-viewed ed)
  buf)

(defn add-buffer "Add `buf` to the editor and show it." [ed buf]
  (note-viewed ed)
  (array/push (ed :buffers) buf)
  (put ed :buffer buf)
  (note-viewed ed)
  buf)

(defn remove-buffer
  "Close a buffer. If it was showing, show the one before it. A buffer's
  :on-close function, if it has one, runs first."
  [ed buf]
  (run-leave ed buf)
  (when-let [f (buf :on-close)] (put buf :on-close nil) (f))
  (def recent (note-viewed ed))
  (when-let [i (index-of buf (ed :buffers))] (array/remove (ed :buffers) i))
  (when-let [i (index-of buf recent)] (array/remove recent i))
  (when (= buf (current ed))
    (put ed :buffer nil)
    (if (empty? (ed :buffers))
      (add-buffer ed (b/new :name "notes"))
      # Back to the buffer you were looking at before this one.
      (put ed :buffer (or (find |(index-of $ (ed :buffers)) recent) (last (ed :buffers)))))
    (note-viewed ed)))

(defn bury-buffer
  "Leave a buffer without closing it: show the one you were looking at
  before, and put this one at the back of the queue. Returns the buffer
  now showing, or nil if there is no other."
  [ed buf]
  (def recent (note-viewed ed))
  (when-let [other (find |(and (not= $ buf) (index-of $ (ed :buffers))) recent)]
    (when-let [i (index-of buf recent)] (array/remove recent i))
    (array/push recent buf)
    (when (= buf (current ed))
      (put ed :buffer other)
      (note-viewed ed))
    other))

(def- message-log-limit 500)

(defn message
  "Flash `text` on the line, and keep it in the message log."
  [ed text &opt tables]
  (def text (string text))
  (array/push (ed :message-log) text)
  (when (> (length (ed :message-log)) message-log-limit)
    (array/remove (ed :message-log) 0))
  (put ed :message {:text text
                    :tables (or tables (ed-setting ed :message-table))
                    :time (os/clock)}))

# ------------------------------------------------------------------
# Commands

(def commands "Command name -> {:doc :fn :repeat}" @{})

(defn- squash-spaces
  "Collapse runs of spaces and newlines (as in wrapped docstrings)."
  [s]
  (string/join (filter |(not (empty? $)) (string/split " " (string/replace-all "\n" " " s))) " "))

(defn define-command
  "Add or replace a command."
  [name entry]
  (put commands name entry))

(defn command-entry
  "The command called `name`, its module loaded first if it is one
  that loads when first used. Nil if there's no such command."
  [name]
  (var c (get commands name))
  # Not known, but named for a lazy module: loading it may define it.
  (when (nil? c)
    (when-let [f (wiring :module-for) module (f (string name))]
      ((wiring :load-module) module)
      (set c (get commands name))))
  (if-let [module (and c (c :autoload))]
    (do ((wiring :load-module) module)
        (def now (get commands name))
        (when (get now :autoload)
          (error (string module " didn't define the command " name)))
        now)
    c))

(defmacro defcommand
  "Define a command:

    (defcommand name \"doc\" [ed] body...)
    (defcommand name \"doc\" [ed (line :number \"line\") (path :file \"file\")] body...)

  Arguments after `ed` are (name kind prompt). Run from a key or by
  name, each is read with its kind's reader in arg-readers (prompting
  where needed); called from code with call-command, given values are
  used instead. A plain symbol is an argument that is nil unless given.
  Put :repeat before the argument list to have a numeric argument run
  the command that many times."
  [name docstring & more]
  (def rep (= (first more) :repeat))
  (def [params & body] (if rep (slice more 1) more))
  (def [ed-sym & specs] params)
  (def names (map |(if (tuple? $) (first $) $) specs))
  (def arg-specs (map |(if (tuple? $) [(get $ 1) (get $ 2)] [nil nil]) specs))
  (def args (gensym))
  # define-command and squash-spaces are embedded as values, so the
  # macro works from any module or evaluated buffer.
  ~(do (,define-command ,(keyword name)
            {:doc (,squash-spaces ,docstring)
             :repeat ,rep
             :args ,(tuple/brackets ;(map |(tuple/brackets ;$) arg-specs))
             :arg-names ,(tuple/brackets ;(map string names))
             :fn (fn [,ed-sym & ,args]
                   ,;(if (empty? names) [] [~(def ,(tuple/brackets ;names) ,args)])
                   ,;body)})
       ,(keyword name)))

# ------------------------------------------------------------------
# Keymaps
#
# Keys are tuples: [:chord m] (space + dots), [:dots m] (typed cell),
# [:key name] or [:key name m] (a display key, alone or with dots),
# [:key-space name], [:route], [:route-space].
# Values are command names, functions of `ed`, or prefix keymaps
# (tables with a :name). Every control is its own key, inside a prefix
# as anywhere: after spc+f, the letter s and spc+s are different keys.
#
# Lookup order: prefix keymap, then the buffer's minor modes in order,
# then its major mode keymap, which inherits from global-keymap.

(defn chord "Key for space + dots: (chord \"14\")." [s] [:chord (cells/dots s)])
(defn letter "Key for a typed cell: (letter \"14\")." [s] [:dots (cells/dots s)])

(defn prefix-keymap
  "A prefix keymap called `name`. Pairs are dot strings (typed letters)
  and bindings, which may be further prefix keymaps:
  (prefix-keymap \"file\" \"135\" :open-file \"134\" (prefix-keymap ...))"
  [name & pairs]
  (def km @{:name name})
  (each [k v] (partition 2 pairs) (put km (letter k) v))
  km)

(def global-keymap "Bindings for every buffer; filled in by commands.janet." @{})

(def mode-keymaps
  "Major mode keymaps by mode. Each inherits from global-keymap."
  @{:text (table/setproto @{} global-keymap)
    :janet (table/setproto @{} global-keymap)
    :list (table/setproto @{} global-keymap)})

(def minor-mode-keymaps
  "Minor mode keymaps by name. A buffer lists its minor modes in
  :minor-modes; their keymaps are searched before the major mode's."
  @{})

(defn bind
  "Bind `key` to `binding` in `keymap` (default: the global keymap)."
  [key binding &opt keymap]
  (put (or keymap global-keymap) key binding)
  binding)

(defn major-keymap "The keymap of `buf`'s major mode." [buf]
  (or (get mode-keymaps (buf :mode)) global-keymap))

(defn event-key "The key an event is, as keymaps name it: [:chord m], [:dots m], [:key name]..., or nil." [ev]
  (case (ev :kind)
    :chord [:chord (ev :dots)]
    :dots [:dots (ev :dots)]
    :route (if (ev :space) [:route-space] [:route])
    :key (cond (ev :space) [:key-space (ev :name)]
               (not= 0 (get ev :dots 0)) [:key (ev :name) (ev :dots)]
               [:key (ev :name)])
    nil))

(defn lookup-in "What `ev`'s key is bound to in keymap `km`, or nil." [km ev]
  (def key (event-key ev))
  # Each control is its own key: after a prefix, spc+s is not s.
  (get km key))

(def transient-keymaps
  "Keymaps in force only while something is going on: [active? keymap]
  pairs, where (active? ed) says whether it is. They come before a
  buffer's own keys, so their keys are free for anything else the rest
  of the time."
  @[])

(def completion-keymap
  "Keys while choosing among completions: at a prompt that completes,
  and in a buffer straight after completing a name. Bind others with
  (bind key :next-completion completion-keymap)."
  @{[:chord (cells/dots "48")] :next-completion
    [:chord (cells/dots "17")] :previous-completion})

(defn- transient-binding [ed ev]
  (some (fn [[active? km]] (and (active? ed) (lookup-in km ev))) transient-keymaps))

(defn key-binding
  "What `ev` is bound to in the current state, or nil."
  [ed ev]
  (def buf (current ed))
  # What the buffer's own handler, or a keymap in force for now, says:
  # asked once each.
  (var mine nil)
  (cond
    (ed :prefix) (lookup-in (ed :prefix) ev)
    # A buffer can take keys itself first (a game waiting for a key).
    (set mine (and (buf :key-handler) ((buf :key-handler) ed ev))) mine
    (set mine (transient-binding ed ev)) mine
    # Typed cells reach the keymaps only as dots 7 and 8 alone, and only
    # when the buffer uses them as editing keys - except in read-only
    # buffers, where nothing is typed and letters can be keys.
    (and (= (ev :kind) :dots)
         (not (buf :read-only))
         (not (and (f/dots78-keys? buf)
                   (index-of (ev :dots) [(cells/dots "7") (cells/dots "8")]))))
    nil
    (or (some |(when-let [km (get minor-mode-keymaps $)] (lookup-in km ev))
              (buf :minor-modes))
        (lookup-in (major-keymap buf) ev))))

# ------------------------------------------------------------------
# Prompts
#
# These can only be called from a command (they suspend its fiber).

(defn read-key
  "Wait for the next key event, showing `render` (a function of
  [ed width blink] returning dots) meanwhile."
  [ed render]
  (yield {:render render}))

(def prompt-keymap
  "What keys do at a prompt: key -> :cancel, :delete, :accept,
  :complete, :previous-history or :next-history. Other keys type, step
  through completions (completion-keymap), pan, or run their usual
  command. (bind (chord \"13\") :cancel prompt-keymap) changes one."
  @{[:chord (cells/dots "1356")] :cancel            # spc+z
    [:dots (cells/dots "7")] :delete
    [:chord (cells/dots "7")] :delete
    [:dots (cells/dots "8")] :accept
    [:chord (cells/dots "8")] :accept
    [:chord (cells/dots "45")] :complete
    [:chord (cells/dots "1")] :previous-history
    [:chord (cells/dots "4")] :next-history})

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
    [:chord (cells/dots "1356")] :cancel})

(defn- keymap-action [km ev] (when (event-key ev) (get km (event-key ev))))

(defn cancel?
  "Whether `ev` is the key that cancels, as prompt-keymap has it."
  [ev]
  (= :cancel (keymap-action prompt-keymap ev)))

(defn show-text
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

(var- nested-runner
  "Runs a key pressed at a prompt that the prompt doesn't use (set once
  call-command exists)."
  nil)

(defn- text->cells [tables text]
  (seq [d :in (get (n/louis-translate tables text) :dots)] d))

(defn- cells->text [tables cells]
  (get (n/louis-back-translate tables (n/cells->braille cells)) :text))

(defn read-cells
  "Read cells typed after a print label until return. Dot 7 deletes,
  spc+z cancels, and with a `completer`, spc+45 completes (`tables`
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
      # Any other command runs on top of the prompt, which then
      # carries on (a recursive prompt, if it asks too).
      (nested-runner ed ev)))
  cells)

(defn read-field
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

(defn read-string
  "Read braille at a prompt and back-translate it with `tables`
  (default: the prompt table). With a `completer`, spc+45 completes."
  [ed lbl &opt tables completer]
  (read-field ed lbl :tables tables :completer completer))

# ------------------------------------------------------------------
# Menus
#
# A menu shows one line at a time: spc+1 and spc+4 (or the thumb keys)
# move, a typed letter jumps to the next line starting with it, return
# picks, spc+z cancels. Lines may be selectable or not (headings,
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
  `ticks`, the finish keys end the menu and accepting only picks."
  [ed lbl items start on-pick &opt ticks]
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

(defn choose
  "Ask for one of `choices` with a menu: values shown as their words, or
  {:text :value :selectable} tables. The first line is `lbl`. Starts on
  :initial (a value) if given. Returns the chosen value."
  [ed lbl choices &named initial]
  (def items (map menu-item choices))
  (var picked nil)
  (def start (or (find-index |(and (= ($ :value) initial) ($ :selectable)) items)
                 (find-index |($ :selectable) items)
                 -1))
  (menu-loop ed lbl items start (fn [i] (set picked ((in items i) :value)) true))
  picked)

(defn choose-many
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

(defn y-or-n?
  "Ask a question answered with a single y or n (typed or with space)."
  [ed question]
  (def y (cells/dots "13456"))
  (def no (cells/dots "1345"))
  (var answer nil)
  (while (nil? answer)
    (def ev (read-key ed (fn [ed width blink]
                           (show-input (string question " (y or n)") @[] width blink
                                       (ed-setting ed :message-table)))))
    (def m (ev :dots))
    (cond
      (cancel? ev) (cancelled)
      (= m y) (set answer :yes)
      (= m no) (set answer :no)))
  (= answer :yes))

(defn yes-or-no?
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

(defn read-number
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

# ------------------------------------------------------------------
# Running commands in fibers

(defn- drive
  "Resume a command fiber with `input` and deal with what comes back."
  [ed f input]
  (def v (resume f input))
  (case (fiber/status f)
    :pending (put ed :waiting {:fiber f :render (v :render)})
    :error (do (put ed :waiting nil)
               (unless (= v :cancelled) (message ed (string v))))
    (put ed :waiting nil)))

(defn start-command
  "Run `thunk` as a command that may prompt."
  [ed thunk]
  # i: the command sees the same dynamic bindings as the rest of Dot.
  # Without it a pattern using Janet's named rules (:d, :s, :w...)
  # can't be compiled inside a command.
  (drive ed (fiber/new thunk :yei) nil))

# ------------------------------------------------------------------
# Composition (contracted input)

(defn commit-composition
  "Back-translate pending cells with the buffer's input table and insert
  the result at the cursor."
  [ed]
  (def buf (current ed))
  (def comp (buf :composition))
  (unless (empty? comp)
    (def braille (n/cells->braille comp))
    (def res (n/louis-back-translate (b/table-for buf :in) braille))
    (array/clear comp)
    (b/insert-string buf (res :text))))

(defn self-insert "Type the cell `m` into the current buffer, as its view takes input." [ed m]
  (def buf (current ed))
  (when (buf :read-only) (error (string (buf :name) " is read-only")))
  # In a buffer with an input area (a game), typing goes to the end.
  (when-let [s (buf :input-start)]
    (when (and (empty? (buf :composition)) (b/pos< (b/point buf) s))
      (b/goto buf [(dec (b/line-count buf)) (b/line-length buf (dec (b/line-count buf)))])))
  # The view decides what typing means (see formats.janet).
  (case ((f/view-of buf) :input)
    :compose (if (= m 0)
               (do (commit-composition ed) (b/insert-string buf " "))
               (array/push (buf :composition) m))
    :code (b/insert-string buf
                           (if (= m 0) " "
                             (get (n/louis-back-translate (setting buf :code-table)
                                                          (n/utf8-encode [(cells/cell->cp m)]))
                                  :text)))
    :cells (b/insert buf [(cells/cell->cp m)])
    (error (string "this view can't be typed into; spc+b v changes view"))))

# ------------------------------------------------------------------
# Running commands with arguments

(def arg-readers
  "How to read each kind of command argument: kind -> (fn [ed prompt]).
  Add your own kinds here."
  @{:string (fn [ed p] (read-string ed p))
    :code (fn [ed p] (read-string ed p (ed-setting ed :code-table)))
    :number (fn [ed p] (read-number ed p))
    :y-or-n (fn [ed p] (y-or-n? ed p))
    :yes-or-no (fn [ed p] (yes-or-no? ed p))
    :arg (fn [ed _] (ed :arg))
    :point (fn [ed _] (b/point (current ed)))
    :region (fn [ed _]
              (def buf (current ed))
              (unless (buf :mark) (error "no mark set"))
              (b/ordered (buf :mark) (b/point buf)))})

(defn read-arg "Read one command argument of `kind` with its reader in arg-readers, prompting with `lbl`." [ed kind lbl]
  (when kind
    (def reader (get arg-readers kind))
    (unless reader (error (string "no reader for " kind " arguments")))
    (reader ed (or lbl (string kind)))))

(defn call-command
  "Run command `name` with the given arguments; any not given are read
  as when the command is run from a key."
  [ed name & given]
  (def c (command-entry name))
  (unless c (error (string "no command " name)))
  (put ed :this-command name)
  (def specs (c :args))
  (when (> (length specs) (length given)) (commit-composition ed))
  (def args (seq [i :range [0 (length specs)]]
              (if (< i (length given))
                (in given i)
                (read-arg ed ;(in specs i)))))
  (def times (if (c :repeat) (or (ed :arg) 1) 1))
  (repeat times ((c :fn) ed ;args))
  # universal-argument sets :keep-arg so its count reaches the next command.
  (if (ed :keep-arg) (put ed :keep-arg nil) (put ed :arg nil))
  # A command run by name (execute-command) counts as itself.
  (put ed :last-command (ed :this-command)))

(def dot-names
  "Letters and contractions for chords, used when describing keys."
  {"1" "a" "12" "b" "14" "c" "145" "d" "15" "e" "124" "f" "1245" "g" "125" "h"
   "24" "i" "245" "j" "13" "k" "123" "l" "134" "m" "1345" "n" "135" "o" "1234" "p"
   "12345" "q" "1235" "r" "234" "s" "2345" "t" "136" "u" "1236" "v" "2456" "w"
   "1346" "x" "13456" "y" "1356" "z" "12346" "and" "2346" "the"})

(defn describe-key-name
  "Readable name for a key: [:chord 13] -> \"spc+k\"."
  [key]
  (def [kind v m] [(first key) (get key 1) (get key 2)])
  (defn dn [m] (if (= m 0) "space" (let [s (cells/dots->string m)] (get dot-names s s))))
  (case kind
    :chord (string "spc+" (dn v))
    :dots (dn v)
    :route "routing"
    :route-space "spc+routing"
    :key (if m (string v "+" (dn m)) (string v))
    :key-space (string "spc+" v)
    (string/format "%q" key)))

(def prefix-help-key
  "The key that, after a prefix, lists what the prefix offers - unless
  the prefix binds it to something of its own."
  [:chord (cells/dots "125")])                                          # spc+h

(defn- prefix-help
  "List the bindings under prefix keymap `km`, reached by `names`."
  [ed km names]
  (put ed :help-prefix {:keymap km :names (array/slice names)})
  (call-command ed :describe-prefix-bindings))

(defn- say-unbound
  "Tell the reader that the key just pressed (the last of `names`, after
  any prefixes) does nothing."
  [ed names &opt why]
  (message ed (string (string/join names " ") " is not bound" (if why (string "; " why) ""))))

# Following a key through prefix keymaps is done in two places, for
# keys pressed in the ordinary way (handle-event, one event at a time)
# and keys pressed during a prompt (nested-runner, which waits for the
# rest itself). Both take each step with prefix-step.

(defn- prefix-step
  "What `ev` is bound to under prefix keymap `km`, reached by the keys
  named in `names`: its binding (the key's name is then added to
  `names`), or, for the help key where the prefix has no use for it, a
  function listing what the prefix offers."
  [ed km ev names]
  (def v (lookup-in km ev))
  (if (and (nil? v) (deep= (event-key ev) prefix-help-key))
    (let [so-far (array/slice names)] (fn [ed] (prefix-help ed km so-far)))
    (do (when-let [k (event-key ev)] (array/push names (describe-key-name k)))
        v)))

(set nested-runner
  (fn [ed ev]
    (def names @[])
    (when-let [k (event-key ev)] (array/push names (describe-key-name k)))
    (var v (key-binding ed ev))
    (while (table? v)
      (def km v)
      (def next-ev (read-key ed (fn [ed width blink]
                                  (show-text ed (string (km :name) " -") width))))
      (set v (prefix-step ed km next-ev names)))
    (try
      (cond (keyword? v) (call-command ed v)
            (function? v) (v ed)
            (not (empty? names)) (say-unbound ed names))
      ([err] (unless (= err :cancelled) (message ed (string err)))))))

# ------------------------------------------------------------------
# Events

(defn- undo-boundary [ed ev binding]
  # One undo group per command; typing groups by word.
  (def typing (and (nil? binding) (= (ev :kind) :dots)))
  (unless (and typing
               (= (ed :last-command) :self-insert)
               (not= (ev :dots) 0))
    (b/undo-boundary (current ed))))

(defn handle-event "Act on one event from the display: run what its key is bound to, type it, or pass it to a prompt." [ed ev]
  (case (ev :kind)
    :tick (do
            (put ed :ticks (inc (ed :ticks)))
            (put ed :blink-on (not (ed :blink-on)))
            (when-let [m (ed :message)
                       t (ed-setting ed :message-timeout)]
              (when (> (- (os/clock) (m :time)) t)
                (put ed :message nil))))
    (if-let [m (ed :message)
             step (and (not (ed :prefix))
                       ({:pan-forward 1 :pan-backward -1} (lookup-in global-keymap ev)))
             n (length (r/text-segments (m :text) ((ed :display) :width) (m :tables)))
             seg (+ (get m :segment 0) step)
             _ (< -1 seg n)]
      # The keys that pan (spc+5 and spc+2; the outer thumb keys where
      # there are any) pan through a message longer than the display,
      # and keep it up a while longer.
      (put ed :message (merge m {:segment seg :time (os/clock)}))
    (do
      (put ed :message nil)
      (put ed :blink-on true)
      (put ed :event ev)
      (try
        (cond
          (ed :modal) ((get-in ed [:modal :handle]) ed ev)
          (ed :waiting) (drive ed (get-in ed [:waiting :fiber]) ev)
          (let [prefix (ed :prefix)
                key (event-key ev)
                # The key so far: the prefixes pressed, then this press.
                names (if prefix (array/slice (get ed :prefix-keys @[])) @[])
                binding (if prefix
                          (prefix-step ed prefix ev names)
                          (do (when key (array/push names (describe-key-name key)))
                              (key-binding ed ev)))
                buf (current ed)]
            (put ed :prefix nil)
            (put ed :prefix-keys nil)
            (undo-boundary ed ev binding)
            (cond
              (table? binding) (do (put ed :prefix binding) (put ed :prefix-keys names))
              (function? binding) (start-command ed |(binding ed))
              (keyword? binding) (start-command ed |(call-command ed binding))
              (nil? key) nil
              # A cell typed on its own is text, where text can go.
              (and (= (ev :kind) :dots) (not prefix) (not (buf :read-only)))
              (do (self-insert ed (ev :dots))
                  (put ed :arg nil)
                  (put ed :last-command :self-insert))
              # Every other key that leads nowhere says so.
              (say-unbound ed names
                           (when (and (= (ev :kind) :dots) (not prefix))
                             (string (buf :name) " is read-only"))))))
        ([err] (message ed (string err))))
      # A key that ended a modal state or a numeric argument runs again
      # on its own.
      (when-let [again (ed :replay)]
        (put ed :replay nil)
        (handle-event ed again))))))

# ------------------------------------------------------------------
# Status cells

(def status-field-functions
  "Status cell fields: name -> function of ed returning dot patterns.
  Each field keeps its width, blank when it has nothing to say."
  @{:modified (fn [ed] @[(if ((current ed) :modified) (cells/dots "134") 0)])       # m
    :region (fn [ed] @[(if ((current ed) :mark) (cells/dots "1235") 0)])           # r
    :time (fn [ed]
            (def t (os/date nil true))
            (def hhmm (string/format "%02d%02d" (t :hours) (t :minutes)))
            (seq [d :in (get (n/louis-translate (ed-setting ed :message-table) hhmm) :dots)] d))})

# The status settings offer every field defined.
(each name [:status-cells :status-fields]
  (put-in all-settings [name :choices]
          (fn [] (distinct (array/concat @[:modified :region :time]
                                         (sort (keys status-field-functions)))))))

(defn status-cells
  "The status cells for the current state, or an empty array."
  [ed]
  (def out @[])
  (each f (ed-setting ed :status-cells)
    (when-let [field (get status-field-functions f)]
      (unless (empty? out) (array/push out 0))
      (array/concat out (field ed))))
  out)

(defn redraw "Show the current state on the display." [ed]
  (note-viewed ed)
  (def d (ed :display))
  (def width (d :width))
  (def blink (or (not (d :blink)) (ed :blink-on)))
  (put ed :text-offset 0)
  (def dots
    (cond
      (ed :message) (let [m (ed :message)] (r/render-text (m :text) width (m :tables) (m :segment)))
      (ed :modal) ((get-in ed [:modal :render]) ed width blink)
      (ed :waiting) ((get-in ed [:waiting :render]) ed width blink)
      (ed :prefix) (show-text ed (string ((ed :prefix) :name) " -") width)
      # The buffer, with status cells (and a blank cell) at one end.
      (let [status (status-cells ed)
            sw (if (empty? status) 0 (inc (length status)))
            left (= (ed-setting ed :status-side) :left)
            mark-on (if-let [n (ed-setting ed :mark-blink)] (even? (div (ed :ticks) n)) true)
            f (r/render-buffer (current ed) (- width sw) blink mark-on)
            out (buffer/new-filled width 0)]
        (put ed :frame f)
        (put ed :text-offset (if left sw 0))
        (for k 0 (- width sw) (put out (+ k (ed :text-offset)) (in (f :dots) k)))
        (def start (if left 0 (inc (- width sw))))
        (for k 0 (length status) (put out (+ start k) (in status k)))
        out)))
  (:write d dots))

(defn post
  "Have `f` called with the editor from the event loop, as an event:
  for work done in the background (a game's output arriving, say). The
  display is redrawn after. Without an event loop (in tests), it waits
  for run-posted."
  [ed f]
  (if-let [ch (ed :channel)]
    (ev/give ch {:kind :call :fn f})
    (do (unless (ed :posted) (put ed :posted @[]))
        (array/push (ed :posted) f))))

(defn run-posted
  "Call what was posted without an event loop. Returns how many."
  [ed]
  (def fs (get ed :posted @[]))
  (put ed :posted @[])
  (each f fs (try (f ed) ([err] (message ed (string err)))))
  (length fs))

(defn run
  "Run the event loop until the quit command or end of input."
  [ed]
  (def d (ed :display))
  (def ch (ev/chan 64))
  (put ed :channel ch)
  (ev/spawn (forever (ev/give ch (:read d))))
  (when (d :blink)
    (ev/spawn (forever (ev/sleep 0.5) (ev/give ch {:kind :tick}))))
  (redraw ed)
  (while (not (ed :quit))
    (def e (ev/take ch))
    (case (e :kind)
      :eof (put ed :quit true)
      :reconnected (do (message ed "display reconnected") (redraw ed))
      :call (do (try ((e :fn) ed) ([err] (message ed (string err)))) (redraw ed))
      (do (handle-event ed e) (redraw ed))))
  (each buf (ed :buffers) (run-leave ed buf))
  (:close d))
