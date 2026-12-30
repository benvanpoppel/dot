# dot/editor.janet - the editor: the one in force, its state and
# messages, and the loop that reads keys and runs commands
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

(import ./hooks)
(import ./native)
(import ./cells)
(import ./key)
(import ./command)
(import ./settings)
(import ./text)
(import ./formats)
(import ./render)
(import ./keyboard)
(import ./keymap)
(import ./command :prefix "" :only [call-command defcommand])

(hooks/later buffer buffer/current buffer/note-viewed buffer/unsaved)
(hooks/later prompts prompts/read-key prompts/show-text prompts/y-or-n? prompts/yes-or-no?)

# ------------------------------------------------------------------
# The editor in force
#
# There is one editor in force, which functions find with (editor)
# rather than being passed it. editor/new makes the editor it creates
# the one in force; code that works with more than one, such as a test,
# makes another the one in force for a while with with-editor.

(def- editor-proto "What every editor inherits from, so it can be told from other tables." @{})

(defn editor? "Whether `x` is an editor." [x]
  (and (table? x) (= (table/getproto x) editor-proto)))

(var- the-editor nil)

(defn editor "The editor in force." []
  (or the-editor (error "no editor in force")))

(defn set-in-force
  "Make `ed` the editor in force. Code seldom needs this: editor/new
  does it, and with-editor does it for a while."
  [ed]
  (set the-editor ed))

(defn in-force "The editor in force, or nil if there's none." [] the-editor)

(defmacro with-editor
  "Run `body` with `ed` as the editor in force, then put back the one
  that was in force before, even if `body` fails. The one before is
  noted before `ed` is evaluated, so (with-editor (editor/new d) ...)
  works too."
  [ed & body]
  (def old (gensym))
  # The functions are embedded as values, so the macro works from any
  # module or evaluated buffer.
  ~(let [,old (,in-force)]
     (,set-in-force ,ed)
     (defer (,set-in-force ,old) ,;body)))

# ------------------------------------------------------------------
# State

(defn new
  "A new editor on `display`, with no buffers yet. It is the editor in
  force from now on."
  [display]
  (def ed (table/setproto @{:display display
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
                            :ticks 0}
                          editor-proto))
  (set-in-force ed)
  ed)

# What the editor holds that code most often asks about.
(defn buffers "The open buffers, in the order spc+b lists them." [] ((editor) :buffers))

(defn display "The display the editor writes to." [] ((editor) :display))

(defn message-text "The text of the message showing, or nil." [] (get-in (editor) [:message :text]))

(defn waiting
  "What a command is waiting for, such as an answer to a prompt, or nil
  if none is."
  [] ((editor) :waiting))

(defn modal "The modal view that has the keys, such as a menu, or nil." [] ((editor) :modal))

(defn argument "The numeric argument given with spc+u, or nil." [] ((editor) :arg))

(def- message-log-limit 500)

(defn message
  "Flash `text` on the line, and keep it in the message log."
  [text &opt tables]
  (def ed (editor))
  (def text (string text))
  (array/push (ed :message-log) text)
  (when (> (length (ed :message-log)) message-log-limit)
    (array/remove (ed :message-log) 0))
  (put ed :message {:text text
                    :tables (or tables (settings/current :message-table))
                    :time (os/clock)}))

(defn tip
  "Offer `text` as a tip, said as a message, if show-tips? is on; else say
  nothing. For help you didn't ask for: what's said in answer to you
  goes through message."
  [text]
  (when (settings/current :show-tips?) (message text)))

(defn error-message
  "Say what went wrong: the display flashes every dot for error-flash
  seconds, then shows `text` as a message."
  [text]
  (def ed (editor))
  (message text)
  (def t (settings/current :error-flash))
  (when (and t (> t 0))
    (put ed :flash-until (+ (os/clock :monotonic) t))
    # Once it's over, the display is drawn again (a :call redraws).
    (when-let [ch (ed :channel)]
      (ev/spawn (ev/sleep t) (ev/give ch {:kind :call :fn (fn [] nil)})))))

# ------------------------------------------------------------------
# Composition (contracted input)

(defn commit-composition
  "Back-translate pending cells with the buffer's input table and insert
  the result at the cursor."
  []
  (def buf (buffer/current))
  (def comp (buf :composition))
  (unless (empty? comp)
    (def braille (native/cells->braille comp))
    (def res (native/louis-back-translate (text/table-for buf :in) braille))
    (array/clear comp)
    (text/insert-string buf (res :text))))

(defn self-insert "Type the cell `m` into the current buffer, as its view takes input." [m]
  (def buf (buffer/current))
  (when (buf :read-only) (error (string (buf :name) " is read-only")))
  # In a buffer with an input area (a game), typing goes to the end.
  (when-let [s (buf :input-start)]
    (when (and (empty? (buf :composition)) (text/pos< (text/point buf) s))
      (text/goto buf [(dec (text/line-count buf)) (text/line-length buf (dec (text/line-count buf)))])))
  # The view decides what typing means (see formats.janet).
  (case ((formats/view-of buf) :input)
    :compose (if (= m 0)
               (do (commit-composition) (text/insert-string buf " "))
               (array/push (buf :composition) m))
    :code (text/insert-string buf
                           (if (= m 0) " "
                             (get (native/louis-back-translate (settings/setting buf :code-table)
                                                          (native/utf8-encode [(cells/cell->cp m)]))
                                  :text)))
    :cells (text/insert buf [(cells/cell->cp m)])
    (error (string "this view can't be typed into; spc+b v changes view"))))

                                          # spc+h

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
    (do (when-let [k (key/of-event ev)] (array/push names (key/to-text k)))
        v)))

(put hooks/wiring :run-key
  (fn [ev]
    (def names @[])
    (when-let [k (key/of-event ev)] (array/push names (key/to-text k)))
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
    (text/undo-boundary (buffer/current))))

(defn- type-into-braille
  "Type print `text` into a braille buffer, forward-translated with
  table list `tables`: the word being typed is kept as print and translated
  again with each character, its cells replaced, so it shows as the
  table writes the whole word. A space, or typing anywhere else, ends
  the word."
  [buf text tables]
  (def here (text/point buf))
  (def run (buf :typed-run))
  (def r (if (and run (deep= here (run :end))) run @{:start here :text ""}))
  (unless (deep= (r :start) here) (text/delete-range buf (r :start) here))
  (def t (string (r :text) text))
  (text/insert buf (native/utf8-decode ((native/louis-translate tables t) :braille)))
  (put buf :typed-run
       (unless (index-of text [" " "\t" "\n"])
         @{:start (r :start) :text t :end (text/point buf)})))

(defn type-text
  "Type `text` (print, from a computer keyboard in typing mode) into the
  current buffer. Into a braille buffer only if you say so: asked, yes
  puts it in text mode (an empty one becomes print; one holding braille
  takes what you type forward-translated, word by word); no puts the
  keyboard in Perkins mode, to type braille. In an input area (a
  conversation, a game) it's forward-translated without asking, word by
  word, with the input table, which reads it back when it's sent."
  [text]
  (def buf (buffer/current))
  (when (buf :read-only) (error (string (buf :name) " is read-only")))
  (when-let [s (buf :input-start)]
    (when (and (empty? (buf :composition)) (text/pos< (text/point buf) s))
      (text/goto buf [(dec (text/line-count buf)) (text/line-length buf (dec (text/line-count buf)))])))
  (defn type-in [buf]
    (case ((formats/view-of buf) :input)
      :compose (do (commit-composition) (text/insert-string buf text))
      :code (text/insert-string buf text)
      :cells (type-into-braille buf text (text/table-for buf :out))
      (error (string "this view can't be typed into; spc+b v changes view"))))
  (cond
    # An input area (a conversation, a game): typed print is forward-
    # translated into braille as you go, and read back when it's sent:
    # with the input table both ways, or it would be read as other words
    (and (buf :input-start) (= ((formats/view-of buf) :input) :cells))
    (type-into-braille buf text (text/table-for buf :in))
    (and (= ((formats/view-of buf) :input) :cells) (not (buf :type-print)))
    (command/start
      (fn []
        (if (prompts/y-or-n? "type print into this braille buffer, in text mode?")
          (do (call-command :text-mode)
              (put buf :type-print true)
              (type-in buf))
          (do (key/set-keyboard-mode :perkins) (message "Perkins")))))
    (type-in buf)))

(defn handle-event "Act on one event from the display: run what its key is bound to, type it, or pass it to a prompt." [ev]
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
             n (length (render/text-segments (m :text) ((display) :width) (m :tables)))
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
          (modal) ((get-in ed [:modal :handle]) ev)
          (waiting) (command/drive (get-in ed [:waiting :fiber]) ev)
          (let [prefix (ed :prefix)
                key (key/of-event ev)
                # The key so far: the prefixes pressed, then this press.
                names (if prefix (array/slice (get ed :prefix-keys @[])) @[])
                binding (if prefix
                          (prefix-step prefix ev names)
                          (do (when key (array/push names (key/to-text key)))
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
              (do (self-insert (ev :dots))
                  (put ed :arg nil)
                  (put ed :last-command :self-insert))
              # So is a character from a computer keyboard in typing mode.
              (and (= (ev :kind) :char) (not prefix) (not (buf :read-only)))
              (do (type-text (ev :text))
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
        (handle-event again))))))

# ------------------------------------------------------------------
# Status cells

(def status-fields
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
                                         (sort (keys status-fields)))))))

(defn status-cells
  "The status cells for the current state, or an empty array."
  []
  (def out @[])
  (each f (settings/current :status-cells)
    (when-let [field (get status-fields f)]
      (unless (empty? out) (array/push out 0))
      (array/concat out (field))))
  out)

(defn- write-dots
  "Write a line to the display: not if it's what the display shows
  already, and with display-write-interval set, not sooner than that
  after the last line (the newest line is written once the time is up)."
  [dots]
  (def ed (editor))
  (def d (display))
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

(defn redraw "Show the current state on the display." []
  (def ed (editor))
  (buffer/note-viewed)
  (def d (display))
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
      (modal) ((get-in ed [:modal :render]) width blink)
      (waiting) ((get-in ed [:waiting :render]) width blink)
      (ed :prefix) (prompts/show-text (string ((ed :prefix) :name) " -") width)
      # The buffer, with status cells (and a blank cell) at one end.
      (let [status (status-cells)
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

(defn post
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

(defn run-posted
  "Call what was posted without an event loop. Returns how many."
  []
  (def ed (editor))
  (def fs (get ed :posted @[]))
  (put ed :posted @[])
  (each f fs (try (f) ([err] (error-message (string err)))))
  (length fs))

(defn run
  "Run the event loop until the quit command or end of input."
  []
  (def ed (editor))
  (def d (display))
  (def ch (ev/chan 64))
  (put ed :channel ch)
  (ev/spawn (forever (ev/give ch (:read d))))
  # A computer keyboard to type braille on (Perkins mode), if one is set
  (when-let [part (settings/current :keyboard)]
    (key/set-keyboard-mode (or (settings/current :keyboard-start-mode) :typing))
    (keyboard/source ch part key/keyboard-assembler
                     (fn [why] (ev/give ch {:kind :call :fn (fn [] (message why))}))))
  (when (d :blink)
    (ev/spawn (forever (ev/sleep 0.5) (ev/give ch {:kind :tick}))))
  (redraw)
  (while (not (ed :quit))
    (def e (ev/take ch))
    (case (e :kind)
      :eof (put ed :quit true)
      :reconnected (do (message "display reconnected") (redraw))
      :call (do (try ((e :fn)) ([err] (error-message (string err)))) (redraw))
      (do (handle-event e) (redraw))))
  (each buf (buffers) (hooks/run-hooks-safely :leave-buffer buf))
  (hooks/run-hooks-safely :quit)
  (:close d))

(def- day-names ["Sunday" "Monday" "Tuesday" "Wednesday" "Thursday" "Friday" "Saturday"])

(def- month-names ["January" "February" "March" "April" "May" "June" "July" "August"
                   "September" "October" "November" "December"])

(defn time-text
  "The time and date as Dot says them, the time first: 16:31, Sunday 22
  November 2026. `at` is seconds since 1970 (default: now)."
  [&opt at]
  (def t (os/date at true))
  (string/format "%02d:%02d, %s %d %s %d" (t :hours) (t :minutes)
                 (in day-names (t :week-day)) (inc (t :month-day))
                 (in month-names (t :month)) (t :year)))

(defn date-text
  "Today's date as Dot writes it: Sunday 22 November 2026. With `time`,
  the time after it: Sunday 22 November 2026, 16:31."
  [&opt time]
  (def t (os/date nil true))
  (string (in day-names (t :week-day)) " " (inc (t :month-day)) " " (in month-names (t :month)) " " (t :year)
          (if time (string/format ", %02d:%02d" (t :hours) (t :minutes)) "")))

(defcommand exit
  "Leave Dot. For each file with unsaved changes, y saves it and n
  leaves it; if any are still unsaved, asks yes or no before leaving." []
  (def ed (editor))
  (commit-composition)
  (each buf (buffer/unsaved)
    (when (prompts/y-or-n? (string "save " (buf :name) "?"))
      (hooks/run-hooks :before-save buf)
      (text/save-file buf)
      (hooks/run-hooks :after-save buf)))
  (def left (buffer/unsaved))
  (when (or (empty? left)
            (prompts/yes-or-no? (string "unsaved: " (string/join (map |($ :name) left) ", ")
                                   "; really quit?")))
    (put ed :quit true)))

(defcommand exit-silently "Leave Dot at once, saving nothing and asking nothing." []
  (def ed (editor))
  (put ed :quit true))
