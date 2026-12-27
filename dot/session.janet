# dot/session.janet - the editor's state: its buffers, messages and key
# lookup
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

# The editor's state: the editor itself, its buffers and which is
# showing, messages, the command registry, and keymaps. Prompts are in
# prompts.janet; running commands and the event loop in editor.janet,
# which passes all of this on, so other modules import only that.

(import ./native :as n)
(import ./cells)
(import ./buffer :as b)
(import ./render :as r)
(import ./formats :as f)
(import ./settings :prefix "" :export true)
(import ./hooks :prefix "" :export true)

# ------------------------------------------------------------------
# The editor in force
#
# There is one editor in force, which functions find with (editor)
# rather than being passed it. new-editor makes the editor it creates
# the one in force; code that works with more than one, such as a test,
# makes another the one in force for a while with with-editor.

(def- editor-proto "What every editor inherits from, so it can be told from other tables." @{})

(defn editor? "Whether `x` is an editor." [x]
  (and (table? x) (= (table/getproto x) editor-proto)))

(var- in-force nil)

(defn editor "The editor in force." []
  (or in-force (error "no editor in force")))

(defn use-editor
  "Make `ed` the editor in force. Code seldom needs this: new-editor
  does it, and with-editor does it for a while."
  [ed]
  (set in-force ed))

(defn editor-in-force "The editor in force, or nil if there's none." [] in-force)

(defmacro with-editor
  "Run `body` with `ed` as the editor in force, then put back the one
  that was in force before, even if `body` fails. The one before is
  noted before `ed` is evaluated, so (with-editor (new-editor d) ...)
  works too."
  [ed & body]
  (def old (gensym))
  # The functions are embedded as values, so the macro works from any
  # module or evaluated buffer.
  ~(let [,old (,editor-in-force)]
     (,use-editor ,ed)
     (defer (,use-editor ,old) ,;body)))

# ------------------------------------------------------------------
# State

(defn new-editor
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
  (use-editor ed)
  ed)

(defn current "The buffer that is showing." [] (def ed (editor)) (ed :buffer))

(defn ed-setting
  "A setting's value for the current buffer."
  [name]
  (setting (current) name))

(defn- run-leave [buf] (run-hooks-safely :leave-buffer buf))

(defn note-viewed
  "Keep the record of which buffers were looked at most recently
  (ed :recent, newest first) up to date with the one showing now."
  []
  (def ed (editor))
  (unless (ed :recent) (put ed :recent @[]))
  (def recent (ed :recent))
  (def buf (ed :buffer))
  (when (and buf (not= buf (first recent)))
    (when-let [old (first recent)]
      (when (index-of old (ed :buffers)) (run-leave old)))
    (when-let [i (index-of buf recent)] (array/remove recent i))
    (array/insert recent 0 buf))
  recent)

(defn show-buffer
  "Make `buf` the buffer that is showing, and return it. The one that
  was showing is left as leaving a buffer always is (its place
  remembered)."
  [buf]
  (def ed (editor))
  (put ed :buffer buf)
  (note-viewed)
  buf)

(defn add-buffer "Add `buf` to the editor and show it." [buf]
  (def ed (editor))
  (note-viewed)
  (array/push (ed :buffers) buf)
  (put ed :buffer buf)
  (note-viewed)
  buf)

(defn notes-buffer
  "A new, empty notes buffer: print in text mode, or braille in braille
  mode if translate-notes-buffer? is off."
  []
  (if (setting nil :translate-notes-buffer?)
    (b/new :name "notes")
    (b/new :name "notes" :format :braille :mode :braille)))

(defn remove-buffer
  "Close a buffer. If it was showing, show the one before it. A buffer's
  :on-close function, if it has one, runs first."
  [buf]
  (def ed (editor))
  (run-leave buf)
  (when-let [f (buf :on-close)] (put buf :on-close nil) (f))
  (def recent (note-viewed))
  (when-let [i (index-of buf (ed :buffers))] (array/remove (ed :buffers) i))
  (when-let [i (index-of buf recent)] (array/remove recent i))
  (when (= buf (current))
    (put ed :buffer nil)
    (if (empty? (ed :buffers))
      (add-buffer (notes-buffer))
      # Back to the buffer you were looking at before this one.
      (put ed :buffer (or (find |(index-of $ (ed :buffers)) recent) (last (ed :buffers)))))
    (note-viewed)))

(defn bury-buffer
  "Leave a buffer without closing it: show the one you were looking at
  before, and put this one at the back of the queue. Returns the buffer
  now showing, or nil if there is no other."
  [buf]
  (def ed (editor))
  (def recent (note-viewed))
  (when-let [other (find |(and (not= $ buf) (index-of $ (ed :buffers))) recent)]
    (when-let [i (index-of buf recent)] (array/remove recent i))
    (array/push recent buf)
    (when (= buf (current))
      (put ed :buffer other)
      (note-viewed))
    other))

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
                    :tables (or tables (ed-setting :message-table))
                    :time (os/clock)}))

(defn tip
  "Offer `text` as a tip, said as a message, if show-tips? is on; else say
  nothing. For help you didn't ask for: what's said in answer to you
  goes through message."
  [text]
  (when (ed-setting :show-tips?) (message text)))

(defn error-message
  "Say what went wrong: the display flashes every dot for error-flash
  seconds, then shows `text` as a message."
  [text]
  (def ed (editor))
  (message text)
  (def t (ed-setting :error-flash))
  (when (and t (> t 0))
    (put ed :flash-until (+ (os/clock :monotonic) t))
    # Once it's over, the display is drawn again (a :call redraws).
    (when-let [ch (ed :channel)]
      (ev/spawn (ev/sleep t) (ev/give ch {:kind :call :fn (fn [] nil)})))))

# ------------------------------------------------------------------
# Commands

(def commands "Command name -> {:doc :fn :repeat}" @{})

(defn- squash-spaces
  "Collapse runs of spaces and newlines (as in wrapped docstrings)."
  [s]
  (string/join (filter |(not (empty? $)) (string/split " " (string/replace-all "\n" " " s))) " "))

(defn define-command
  "Add or replace a command. It notes the file defining it, so that
  loading one module that loads another can tell their commands apart."
  [name entry]
  (put commands name (if-let [f (dyn :current-file)] (merge entry {:file f}) entry)))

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

    (defcommand name \"doc\" [] body...)
    (defcommand name \"doc\" [(line :number \"line\") (path :file \"file\")] body...)

  Arguments are (name kind prompt). Run from a key or by name, each is
  read with its kind's reader in arg-readers (prompting where needed);
  called from code with call-command, given values are used instead. A
  plain symbol is an argument that is nil unless given. Put :repeat
  before the argument list to have a numeric argument run the command
  that many times.

  The body finds the editor, if it needs it, with (editor)."
  [name docstring & more]
  (def rep (= (first more) :repeat))
  (def [params & body] (if rep (slice more 1) more))
  (def specs params)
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
             :fn (fn [& ,args]
                   ,;(if (empty? names) [] [~(def ,(tuple/brackets ;names) ,args)])
                   ,;body)})
       ,(keyword name)))

# ------------------------------------------------------------------
# Keymaps
#
# Keys are tuples: [:chord m] (space + dots), [:dots m] (typed cell),
# [:key name] or [:key name m] (a display key, alone or with dots),
# [:key-space name], [:route], [:route-space].
# Values are command names, functions of no arguments, or prefix keymaps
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

(defn event-key "The key an event is, as keymaps name it: [:chord m], [:dots m], [:key name], [:char \"a\"], [:alt :x]..., or nil." [ev]
  (case (ev :kind)
    :chord [:chord (ev :dots)]
    :dots [:dots (ev :dots)]
    :route (if (ev :space) [:route-space] [:route])
    :key (cond (ev :mods) [;(ev :mods) (ev :name)]
               (ev :space) [:key-space (ev :name)]
               (not= 0 (get ev :dots 0)) [:key (ev :name) (ev :dots)]
               [:key (ev :name)])
    # A computer keyboard in typing mode: a character typed
    :char [:char (ev :text)]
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

(defn- transient-binding [ev]
  (some (fn [[active? km]] (and (active?) (lookup-in km ev))) transient-keymaps))

(defn key-binding
  "What `ev` is bound to in the current state, or nil."
  [ev]
  (def ed (editor))
  (def buf (current))
  # What the buffer's own handler, or a keymap in force for now, says:
  # asked once each.
  (var mine nil)
  (cond
    (ed :prefix) (lookup-in (ed :prefix) ev)
    # A buffer can take keys itself first (a game waiting for a key).
    (set mine (and (buf :key-handler) ((buf :key-handler) ev))) mine
    (set mine (transient-binding ev)) mine
    # Typed cells reach the keymaps only as dots 7 and 8 alone, and only
    # when the buffer uses them as editing keys - except in read-only
    # buffers, where nothing is typed and letters can be keys.
    (and (= (ev :kind) :dots)
         (not (buf :read-only))
         (not (and (not (setting buf :require-chord-for-backspace?))
                   (index-of (ev :dots) [(cells/dots "7") (cells/dots "8")]))))
    nil
    (or (some |(when-let [km (get minor-mode-keymaps $)] (lookup-in km ev))
              (buf :minor-modes))
        (lookup-in (major-keymap buf) ev))))

