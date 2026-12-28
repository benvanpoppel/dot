# dot/editor.janet - the editor core: running commands, redrawing, and
# the event loop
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

# The Dot editor core: running commands, and the event loop. Its state
# and keymaps are in session.janet and prompts in prompts.janet; both
# are passed on from here. The commands themselves are in commands.janet
# and the files it gathers.
#
# Commands run in fibers. A prompt (prompts/read-key, prompts/read-string, prompts/y-or-n? ...)
# suspends the command until the reader answers, so commands can ask
# questions in the middle of their work:
#
#   (defcommand tidy "..." [ed]
#     (when (prompts/y-or-n? ed "remove blank lines?") ...))

(import ./native)
(import ./cells)
(import ./keys)
(import ./keyboard)
(import ./buffer)
(import ./render)
(import ./formats)
(import ./session :prefix "" :export true)
(import ./prompts :prefix "" :export true)

# ------------------------------------------------------------------
# Running commands in fibers

(defn- drive
  "Resume a command fiber with `input` and deal with what comes back."
  [f input]
  (def ed (editor))
  (def v (resume f input))
  (case (fiber/status f)
    :pending (put ed :waiting {:fiber f :render (v :render)})
    :error (do (put ed :waiting nil)
               (unless (= v :cancelled) (error-message (string v))))
    (put ed :waiting nil)))

(defn command/start
  "Run `thunk` as a command that may prompt."
  [thunk]
  # i: the command sees the same dynamic bindings as the rest of Dot.
  # Without it a pattern using Janet's named rules (:d, :s, :w...)
  # can't be compiled inside a command.
  (drive (fiber/new thunk :yei) nil))

# ------------------------------------------------------------------
# Composition (contracted input)

(defn editor/commit-composition
  "Back-translate pending cells with the buffer's input table and insert
  the result at the cursor."
  []
  (def buf (buffer/current))
  (def comp (buf :composition))
  (unless (empty? comp)
    (def braille (native/cells->braille comp))
    (def res (native/louis-back-translate (buffer/table-for buf :in) braille))
    (array/clear comp)
    (buffer/insert-string buf (res :text))))

(defn editor/self-insert "Type the cell `m` into the current buffer, as its view takes input." [m]
  (def buf (buffer/current))
  (when (buf :read-only) (error (string (buf :name) " is read-only")))
  # In a buffer with an input area (a game), typing goes to the end.
  (when-let [s (buf :input-start)]
    (when (and (empty? (buf :composition)) (buffer/pos< (buffer/point buf) s))
      (buffer/goto buf [(dec (buffer/line-count buf)) (buffer/line-length buf (dec (buffer/line-count buf)))])))
  # The view decides what typing means (see formats.janet).
  (case ((formats/view-of buf) :input)
    :compose (if (= m 0)
               (do (editor/commit-composition) (buffer/insert-string buf " "))
               (array/push (buf :composition) m))
    :code (buffer/insert-string buf
                           (if (= m 0) " "
                             (get (native/louis-back-translate (settings/setting buf :code-table)
                                                          (native/utf8-encode [(cells/cell->cp m)]))
                                  :text)))
    :cells (buffer/insert buf [(cells/cell->cp m)])
    (error (string "this view can't be typed into; spc+b v changes view"))))

# ------------------------------------------------------------------
# Running commands with arguments

(def command/arg-readers
  "How to read each kind of command argument: kind -> (fn [prompt]).
  Add your own kinds here."
  @{:string (fn [p] (prompts/read-string p))
    :code (fn [p] (prompts/read-string p (settings/current :code-table)))
    :number (fn [p] (prompts/read-number p))
    :y-or-n (fn [p] (prompts/y-or-n? p))
    :yes-or-no (fn [p] (prompts/yes-or-no? p))
    :arg (fn [_] (editor/argument))
    :point (fn [_] (buffer/point (buffer/current)))
    :region (fn [_]
              (def buf (buffer/current))
              (unless (buf :mark) (error "no mark set"))
              (buffer/ordered (buf :mark) (buffer/point buf)))})

(defn command/read-arg "Read one command argument of `kind` with its reader in command/arg-readers, prompting with `lbl`." [kind lbl]
  (when kind
    (def reader (get command/arg-readers kind))
    (unless reader (error (string "no reader for " kind " arguments")))
    (reader (or lbl (string kind)))))

(defn call-command
  "Run command `name` as a command, with the given arguments; any not
  given are read as when the command is run from a key. Returns what
  the command returns."
  [name & given]
  (def ed (editor))
  (def c (command/entry name))
  (unless c (error (string "no command " name)))
  (put ed :this-command name)
  (def specs (c :args))
  (when (> (length specs) (length given)) (editor/commit-composition))
  (def args (seq [i :range [0 (length specs)]]
              (if (< i (length given))
                (in given i)
                (command/read-arg ;(in specs i)))))
  (def times (if (c :repeat) (or (editor/argument) 1) 1))
  (var result nil)
  (repeat times
    (command/mark-call name)
    (set result (defer (command/mark-call nil) ((c :fn) ;args))))
  # command/universal-argument sets :keep-arg so its count reaches the next command.
  (if (ed :keep-arg) (put ed :keep-arg nil) (put ed :arg nil))
  # A command run by name (command/execute) counts as itself.
  (put ed :last-command (ed :this-command))
  result)

(def key/dot-names
  "Letters and contractions for chords, used when describing keys."
  {"1" "a" "12" "b" "14" "c" "145" "d" "15" "e" "124" "f" "1245" "g" "125" "h"
   "24" "i" "245" "j" "13" "k" "123" "l" "134" "m" "1345" "n" "135" "o" "1234" "p"
   "12345" "q" "1235" "r" "234" "s" "2345" "t" "136" "u" "1236" "v" "2456" "w"
   "1346" "x" "13456" "y" "1356" "z" "12346" "and" "2346" "the"})

(defn key/describe
  "Readable name for a key: [:chord 13] -> \"spc+k\"."
  [key]
  (def [kind v m] [(first key) (get key 1) (get key 2)])
  (defn dn [m] (if (= m 0) "space" (let [s (cells/dots->string m)] (get key/dot-names s s))))
  (case kind
    :chord (string "spc+" (dn v))
    :dots (dn v)
    :route "routing"
    :route-space "spc+routing"
    :key (if m (string v "+" (dn m)) (string v))
    :key-space (string "spc+" v)
    :char v
    (if (index-of kind [:ctrl :alt :meta :shift])
      # a computer keyboard's key with modifiers: alt+x
      (string/join (map |(if (keyword? $) (string $) (string/format "%q" $)) key) "+")
      (string/format "%q" key))))

(def key/prefix-help
  "The key that, after a prefix, lists what the prefix offers - unless
  the prefix binds it to something of its own."
  [:chord (cells/dots "125")])                                          # spc+h

(defn- prefix-help
  "List the bindings under prefix keymap `km`, reached by `names`."
  [km names]
  (def ed (editor))
  (put ed :help-prefix {:keymap km :names (array/slice names)})
  (call-command :help/describe-prefix))

(defn- say-unbound
  "Tell the reader that the key just pressed (the last of `names`, after
  any prefixes) does nothing."
  [names &opt why]
  (error-message (string (string/join names " ") " is not bound" (if why (string "; " why) ""))))

# Following a key through prefix keymaps is done in two places, for
# keys pressed in the ordinary way (editor/handle-event, one event at a time)
# and keys pressed during a prompt (nested-runner, which waits for the
# rest itself). Both take each step with prefix-step.

(defn- prefix-step
  "What `ev` is bound to under prefix keymap `km`, reached by the keys
  named in `names`: its binding (the key's name is then added to
  `names`), or, for the help key where the prefix has no use for it, a
  function listing what the prefix offers."
  [km ev names]
  (def v (keymap/lookup km ev))
  (if (and (nil? v) (deep= (key/of-event ev) key/prefix-help))
    (let [so-far (array/slice names)] (fn [] (prefix-help km so-far)))
    (do (when-let [k (key/of-event ev)] (array/push names (key/describe k)))
        v)))

(put hooks/wiring :run-key
  (fn [ev]
    (def names @[])
    (when-let [k (key/of-event ev)] (array/push names (key/describe k)))
    (var v (keymap/binding ev))
    (while (table? v)
      (def km v)
      (def next-ev (prompts/read-key (fn [width blink]
                                  (prompts/show-text (string (km :name) " -") width))))
      (set v (prefix-step km next-ev names)))
    (try
      (cond (keyword? v) (call-command v)
            (function? v) (v)
            (not (empty? names)) (say-unbound names))
      ([err] (unless (= err :cancelled) (error-message (string err)))))))

# ------------------------------------------------------------------
# Events

(defn- undo-boundary [ev binding]
  (def ed (editor))
  # One undo group per command; typing groups by word.
  (def typing (and (nil? binding) (= (ev :kind) :dots)))
  (unless (and typing
               (= (ed :last-command) :self-insert)
               (not= (ev :dots) 0))
    (buffer/undo-boundary (buffer/current))))

(defn- type-into-braille
  "Type print `text` into a braille buffer, forward-translated with its
  output table: the word being typed is kept as print and translated
  again with each character, its cells replaced, so it shows as the
  table writes the whole word. A space, or typing anywhere else, ends
  the word."
  [buf text]
  (def here (buffer/point buf))
  (def run (buf :typed-run))
  (def r (if (and run (deep= here (run :end))) run @{:start here :text ""}))
  (unless (deep= (r :start) here) (buffer/delete-range buf (r :start) here))
  (def t (string (r :text) text))
  (buffer/insert buf (native/utf8-decode ((native/louis-translate (buffer/table-for buf :out) t) :braille)))
  (put buf :typed-run
       (unless (index-of text [" " "\t" "\n"])
         @{:start (r :start) :text t :end (buffer/point buf)})))

(defn editor/type-text
  "Type `text` (print, from a computer keyboard in typing mode) into the
  current buffer. Into a braille buffer only if you say so: asked, yes
  puts it in text mode (an empty one becomes print; one holding braille
  takes what you type forward-translated, word by word); no puts the
  keyboard in Perkins mode, to type braille. In an input area (a
  conversation, a game) it's forward-translated without asking, word by
  word, and read back like any braille when it's sent."
  [text]
  (def buf (buffer/current))
  (when (buf :read-only) (error (string (buf :name) " is read-only")))
  (when-let [s (buf :input-start)]
    (when (and (empty? (buf :composition)) (buffer/pos< (buffer/point buf) s))
      (buffer/goto buf [(dec (buffer/line-count buf)) (buffer/line-length buf (dec (buffer/line-count buf)))])))
  (defn type-in [buf]
    (case ((formats/view-of buf) :input)
      :compose (do (editor/commit-composition) (buffer/insert-string buf text))
      :code (buffer/insert-string buf text)
      :cells (type-into-braille buf text)
      (error (string "this view can't be typed into; spc+b v changes view"))))
  (cond
    # An input area (a conversation, a game): typed print is forward-
    # translated into braille as you go, and read back when it's sent
    (and (buf :input-start) (= ((formats/view-of buf) :input) :cells))
    (type-into-braille buf text)
    (and (= ((formats/view-of buf) :input) :cells) (not (buf :type-print)))
    (command/start
      (fn []
        (if (prompts/y-or-n? "type print into this braille buffer, in text mode?")
          (do (call-command :text-mode)
              (put buf :type-print true)
              (type-in buf))
          (do (keys/set-keyboard-mode :perkins) (message "Perkins")))))
    (type-in buf)))

(defn editor/handle-event "Act on one event from the display: run what its key is bound to, type it, or pass it to a prompt." [ev]
  (def ed (editor))
  (case (ev :kind)
    :tick (do
            (put ed :ticks (inc (ed :ticks)))
            (put ed :blink-on (not (ed :blink-on)))
            (when-let [m (ed :message)
                       t (settings/current :message-timeout)]
              (when (> (- (os/clock) (m :time)) t)
                (put ed :message nil))))
    (if-let [m (ed :message)
             step (and (not (ed :prefix))
                       ({:view/pan-forward 1 :view/pan-backward -1} (keymap/lookup keymap/global ev)))
             n (length (render/text-segments (m :text) ((editor/display) :width) (m :tables)))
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
          (editor/modal) ((get-in ed [:modal :handle]) ev)
          (editor/waiting) (drive (get-in ed [:waiting :fiber]) ev)
          (let [prefix (ed :prefix)
                key (key/of-event ev)
                # The key so far: the prefixes pressed, then this press.
                names (if prefix (array/slice (get ed :prefix-keys @[])) @[])
                binding (if prefix
                          (prefix-step prefix ev names)
                          (do (when key (array/push names (key/describe key)))
                              (keymap/binding ev)))
                buf (buffer/current)]
            (put ed :prefix nil)
            (put ed :prefix-keys nil)
            (undo-boundary ev binding)
            (cond
              (table? binding) (do (put ed :prefix binding) (put ed :prefix-keys names))
              (function? binding) (command/start |(binding))
              (keyword? binding) (command/start |(call-command binding))
              (nil? key) nil
              # A cell typed on its own is text, where text can go.
              (and (= (ev :kind) :dots) (not prefix) (not (buf :read-only)))
              (do (editor/self-insert (ev :dots))
                  (put ed :arg nil)
                  (put ed :last-command :self-insert))
              # So is a character from a computer keyboard in typing mode.
              (and (= (ev :kind) :char) (not prefix) (not (buf :read-only)))
              (do (editor/type-text (ev :text))
                  (put ed :arg nil)
                  (put ed :last-command :self-insert))
              # Every other key that leads nowhere says so.
              (say-unbound names
                           (when (and (index-of (ev :kind) [:dots :char]) (not prefix))
                             (string (buf :name) " is read-only"))))))
        ([err] (error-message (string err))))
      # A key that ended a modal state or a numeric argument runs again
      # on its own.
      (when-let [again (ed :replay)]
        (put ed :replay nil)
        (editor/handle-event again))))))

# ------------------------------------------------------------------
# Status cells

(def editor/status-fields
  "Status cell fields: name -> function of ed returning dot patterns.
  Each field keeps its width, blank when it has nothing to say."
  @{:modified (fn [] @[(if ((buffer/current) :modified) (cells/dots "134") 0)])       # m
    :region (fn [] @[(if ((buffer/current) :mark) (cells/dots "1235") 0)])           # r
    :time (fn []
            (def t (os/date nil true))
            (def hhmm (string/format "%02d%02d" (t :hours) (t :minutes)))
            (seq [d :in (get (native/louis-translate (settings/current :message-table) hhmm) :dots)] d))})

# The status settings offer every field defined.
(each name [:status-cells :status-fields]
  (put-in settings/all-settings [name :choices]
          (fn [] (distinct (array/concat @[:modified :region :time]
                                         (sort (keys editor/status-fields)))))))

(defn editor/status-cells
  "The status cells for the current state, or an empty array."
  []
  (def out @[])
  (each f (settings/current :status-cells)
    (when-let [field (get editor/status-fields f)]
      (unless (empty? out) (array/push out 0))
      (array/concat out (field))))
  out)

(defn- write-dots
  "Write a line to the display: not if it's what the display shows
  already, and with display-write-interval set, not sooner than that
  after the last line (the newest line is written once the time is up)."
  [dots]
  (def ed (editor))
  (def d (editor/display))
  (def line (string dots))
  (def interval (settings/current :display-write-interval))
  (def now (os/clock :monotonic))
  (def since (- now (get ed :written-at 0)))
  (cond
    (= line (ed :written)) nil
    (and (> interval 0) (ed :channel) (< since interval))
    # Too soon: come back when it's time, and write whatever is newest then.
    (unless (ed :write-due)
      (put ed :write-due true)
      (ev/spawn
        (ev/sleep (- interval since))
        # The redraw after this call writes the newest line.
        (ev/give (ed :channel) {:kind :call :fn (fn [] (def ed (editor)) (put ed :write-due nil) (put ed :written-at 0))})))
    (do (:write d dots)
        (put ed :written line)
        (put ed :written-at now))))

(defn editor/redraw "Show the current state on the display." []
  (def ed (editor))
  (buffer/note-viewed)
  (def d (editor/display))
  (def width (d :width))
  (def blink (or (not (d :blink)) (not (settings/current :cursor-blink?)) (ed :blink-on)))
  (put ed :text-offset 0)
  (def flashing (when-let [u (ed :flash-until)]
                  (if (< (os/clock :monotonic) u) true (do (put ed :flash-until nil) false))))
  (def dots
    (cond
      # An error: every dot, for a moment (error-message).
      flashing (buffer/new-filled width 0xFF)
      (ed :message) (let [m (ed :message)] (render/render-text (m :text) width (m :tables) (m :segment)))
      (editor/modal) ((get-in ed [:modal :render]) width blink)
      (editor/waiting) ((get-in ed [:waiting :render]) width blink)
      (ed :prefix) (prompts/show-text (string ((ed :prefix) :name) " -") width)
      # The buffer, with status cells (and a blank cell) at one end.
      (let [status (editor/status-cells)
            sw (if (empty? status) 0 (inc (length status)))
            left (= (settings/current :status-side) :left)
            mark-on (if-let [n (settings/current :mark-blink)] (even? (div (ed :ticks) n)) true)
            buf (buffer/current)
            # The line's indentation as a number at the left end, then a
            # blank cell (indent-display number).
            indent (render/indent-number buf (buf :line))
            lead (if (and indent (> indent 0))
                   (array/concat (seq [d :in (get (native/louis-translate (settings/current :message-table) (string indent)) :dots)] d) @[0])
                   @[])
            f (render/render-buffer buf (- width sw (length lead)) blink mark-on)
            out (buffer/new-filled width 0)]
        (put ed :frame f)
        (put ed :text-offset (+ (if left sw 0) (length lead)))
        (for k 0 (length lead) (put out (+ k (if left sw 0)) (in lead k)))
        (for k 0 (- width sw (length lead)) (put out (+ k (ed :text-offset)) (in (f :dots) k)))
        (def start (if left 0 (inc (- width sw))))
        (for k 0 (length status) (put out (+ start k) (in status k)))
        out)))
  (write-dots dots))

(defn editor/post
  "Have `f` called with the editor from the event loop, as an event:
  for work done in the background (a game's output arriving, say). The
  display is redrawn after. Without an event loop (in tests), it waits
  for editor/run-posted."
  [f]
  (def ed (editor))
  (if-let [ch (ed :channel)]
    (ev/give ch {:kind :call :fn f})
    (do (unless (ed :posted) (put ed :posted @[]))
        (array/push (ed :posted) f))))

(defn editor/run-posted
  "Call what was posted without an event loop. Returns how many."
  []
  (def ed (editor))
  (def fs (get ed :posted @[]))
  (put ed :posted @[])
  (each f fs (try (f) ([err] (error-message (string err)))))
  (length fs))

(defn editor/run
  "Run the event loop until the quit command or end of input."
  []
  (def ed (editor))
  (def d (editor/display))
  (def ch (ev/chan 64))
  (put ed :channel ch)
  (ev/spawn (forever (ev/give ch (:read d))))
  # A computer keyboard to type braille on (Perkins mode), if one is set
  (when-let [part (settings/current :keyboard)]
    (keys/set-keyboard-mode (or (settings/current :keyboard-start-mode) :typing))
    (keyboard/source ch part keys/keyboard-assembler
                     (fn [why] (ev/give ch {:kind :call :fn (fn [] (message why))}))))
  (when (d :blink)
    (ev/spawn (forever (ev/sleep 0.5) (ev/give ch {:kind :tick}))))
  (editor/redraw)
  (while (not (ed :quit))
    (def e (ev/take ch))
    (case (e :kind)
      :eof (put ed :quit true)
      :reconnected (do (message "display reconnected") (editor/redraw))
      :call (do (try ((e :fn)) ([err] (error-message (string err)))) (editor/redraw))
      (do (editor/handle-event e) (editor/redraw))))
  (each buf (editor/buffers) (hooks/run-hooks-safely :leave-buffer buf))
  (hooks/run-hooks-safely :quit)
  (:close d))

