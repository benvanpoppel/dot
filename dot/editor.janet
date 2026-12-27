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
# Commands run in fibers. A prompt (read-key, read-string, y-or-n? ...)
# suspends the command until the reader answers, so commands can ask
# questions in the middle of their work:
#
#   (defcommand tidy "..." [ed]
#     (when (y-or-n? ed "remove blank lines?") ...))

(import ./native :as n)
(import ./cells)
(import ./keys)
(import ./keyboard)
(import ./buffer :as b)
(import ./render :as r)
(import ./formats :as f)
(import ./session :prefix "" :export true)
(import ./prompts :prefix "" :export true)

# ------------------------------------------------------------------
# Running commands in fibers

(defn- drive
  "Resume a command fiber with `input` and deal with what comes back."
  [ed f input]
  (def v (resume f input))
  (case (fiber/status f)
    :pending (put ed :waiting {:fiber f :render (v :render)})
    :error (do (put ed :waiting nil)
               (unless (= v :cancelled) (error-message ed (string v))))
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

(defed commit-composition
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

(defed call-command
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
    :char v
    (if (index-of kind [:ctrl :alt :meta :shift])
      # a computer keyboard's key with modifiers: alt+x
      (string/join (map |(if (keyword? $) (string $) (string/format "%q" $)) key) "+")
      (string/format "%q" key))))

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
  (error-message ed (string (string/join names " ") " is not bound" (if why (string "; " why) ""))))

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

(put wiring :run-key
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
      ([err] (unless (= err :cancelled) (error-message ed (string err)))))))

# ------------------------------------------------------------------
# Events

(defn- undo-boundary [ed ev binding]
  # One undo group per command; typing groups by word.
  (def typing (and (nil? binding) (= (ev :kind) :dots)))
  (unless (and typing
               (= (ed :last-command) :self-insert)
               (not= (ev :dots) 0))
    (b/undo-boundary (current ed))))

(defn- type-into-braille
  "Type print `text` into a braille buffer, forward-translated with its
  output table: the word being typed is kept as print and translated
  again with each character, its cells replaced, so it shows as the
  table writes the whole word. A space, or typing anywhere else, ends
  the word."
  [buf text]
  (def here (b/point buf))
  (def run (buf :typed-run))
  (def r (if (and run (deep= here (run :end))) run @{:start here :text ""}))
  (unless (deep= (r :start) here) (b/delete-range buf (r :start) here))
  (def t (string (r :text) text))
  (b/insert buf (n/utf8-decode ((n/louis-translate (b/table-for buf :out) t) :braille)))
  (put buf :typed-run
       (unless (index-of text [" " "\t" "\n"])
         @{:start (r :start) :text t :end (b/point buf)})))

(defn type-text
  "Type `text` (print, from a computer keyboard in typing mode) into the
  current buffer. Into a braille buffer only if you say so: asked, yes
  puts it in text mode (an empty one becomes print; one holding braille
  takes what you type forward-translated, word by word); no puts the
  keyboard in Perkins mode, to type braille. In an input area (a
  conversation, a game) it's forward-translated without asking, word by
  word, and read back like any braille when it's sent."
  [ed text]
  (def buf (current ed))
  (when (buf :read-only) (error (string (buf :name) " is read-only")))
  (when-let [s (buf :input-start)]
    (when (and (empty? (buf :composition)) (b/pos< (b/point buf) s))
      (b/goto buf [(dec (b/line-count buf)) (b/line-length buf (dec (b/line-count buf)))])))
  (defn type-in [buf]
    (case ((f/view-of buf) :input)
      :compose (do (commit-composition ed) (b/insert-string buf text))
      :code (b/insert-string buf text)
      :cells (type-into-braille buf text)
      (error (string "this view can't be typed into; spc+b v changes view"))))
  (cond
    # An input area (a conversation, a game): typed print is forward-
    # translated into braille as you go, and read back when it's sent
    (and (buf :input-start) (= ((f/view-of buf) :input) :cells))
    (type-into-braille buf text)
    (and (= ((f/view-of buf) :input) :cells) (not (buf :type-print)))
    (start-command ed
      (fn []
        (if (y-or-n? ed "type print into this braille buffer, in text mode?")
          (do (call-command ed :text-mode)
              (put buf :type-print true)
              (type-in buf))
          (do (keys/set-keyboard-mode :perkins) (message ed "Perkins")))))
    (type-in buf)))

(defn handle-event "Act on one event from the display: run what its key is bound to, type it, or pass it to a prompt." [ed ev]
  # What the event does is done with its editor in force.
  (setdyn :editor ed)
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
              # So is a character from a computer keyboard in typing mode.
              (and (= (ev :kind) :char) (not prefix) (not (buf :read-only)))
              (do (type-text ed (ev :text))
                  (put ed :arg nil)
                  (put ed :last-command :self-insert))
              # Every other key that leads nowhere says so.
              (say-unbound ed names
                           (when (and (index-of (ev :kind) [:dots :char]) (not prefix))
                             (string (buf :name) " is read-only"))))))
        ([err] (error-message ed (string err))))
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

(defn- write-dots
  "Write a line to the display: not if it's what the display shows
  already, and with display-write-interval set, not sooner than that
  after the last line (the newest line is written once the time is up)."
  [ed dots]
  (def d (ed :display))
  (def line (string dots))
  (def interval (ed-setting ed :display-write-interval))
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
        (ev/give (ed :channel) {:kind :call :fn (fn [ed] (put ed :write-due nil) (put ed :written-at 0))})))
    (do (:write d dots)
        (put ed :written line)
        (put ed :written-at now))))

(defn redraw "Show the current state on the display." [ed]
  (note-viewed ed)
  (def d (ed :display))
  (def width (d :width))
  (def blink (or (not (d :blink)) (not (ed-setting ed :cursor-blink?)) (ed :blink-on)))
  (put ed :text-offset 0)
  (def flashing (when-let [u (ed :flash-until)]
                  (if (< (os/clock :monotonic) u) true (do (put ed :flash-until nil) false))))
  (def dots
    (cond
      # An error: every dot, for a moment (error-message).
      flashing (buffer/new-filled width 0xFF)
      (ed :message) (let [m (ed :message)] (r/render-text (m :text) width (m :tables) (m :segment)))
      (ed :modal) ((get-in ed [:modal :render]) ed width blink)
      (ed :waiting) ((get-in ed [:waiting :render]) ed width blink)
      (ed :prefix) (show-text ed (string ((ed :prefix) :name) " -") width)
      # The buffer, with status cells (and a blank cell) at one end.
      (let [status (status-cells ed)
            sw (if (empty? status) 0 (inc (length status)))
            left (= (ed-setting ed :status-side) :left)
            mark-on (if-let [n (ed-setting ed :mark-blink)] (even? (div (ed :ticks) n)) true)
            buf (current ed)
            # The line's indentation as a number at the left end, then a
            # blank cell (indent-display number).
            indent (r/indent-number buf (buf :line))
            lead (if (and indent (> indent 0))
                   (array/concat (seq [d :in (get (n/louis-translate (ed-setting ed :message-table) (string indent)) :dots)] d) @[0])
                   @[])
            f (r/render-buffer buf (- width sw (length lead)) blink mark-on)
            out (buffer/new-filled width 0)]
        (put ed :frame f)
        (put ed :text-offset (+ (if left sw 0) (length lead)))
        (for k 0 (length lead) (put out (+ k (if left sw 0)) (in lead k)))
        (for k 0 (- width sw (length lead)) (put out (+ k (ed :text-offset)) (in (f :dots) k)))
        (def start (if left 0 (inc (- width sw))))
        (for k 0 (length status) (put out (+ start k) (in status k)))
        out)))
  (write-dots ed dots))

(defed post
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
  (each f fs (try (f ed) ([err] (error-message ed (string err)))))
  (length fs))

(defn run
  "Run the event loop until the quit command or end of input."
  [ed]
  (def d (ed :display))
  (def ch (ev/chan 64))
  (put ed :channel ch)
  (setdyn :editor ed)
  (ev/spawn (forever (ev/give ch (:read d))))
  # A computer keyboard to type braille on (Perkins mode), if one is set
  (when-let [part (ed-setting ed :keyboard)]
    (keys/set-keyboard-mode (or (ed-setting ed :keyboard-start-mode) :typing))
    (keyboard/source ch part keys/keyboard-assembler
                     (fn [why] (ev/give ch {:kind :call :fn (fn [ed] (message ed why))}))))
  (when (d :blink)
    (ev/spawn (forever (ev/sleep 0.5) (ev/give ch {:kind :tick}))))
  (redraw ed)
  (while (not (ed :quit))
    (def e (ev/take ch))
    (case (e :kind)
      :eof (put ed :quit true)
      :reconnected (do (message ed "display reconnected") (redraw ed))
      :call (do (try ((e :fn) ed) ([err] (error-message ed (string err)))) (redraw ed))
      (do (handle-event ed e) (redraw ed))))
  (each buf (ed :buffers) (run-hooks-safely :leave-buffer ed buf))
  (run-hooks-safely :quit ed)
  (:close d))

