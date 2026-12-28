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

(import ./native)
(import ./cells)
(import ./buffer)
(import ./render)
(import ./formats)
(import ./settings :export true)
(import ./hooks :export true)

# The definition forms are used bare everywhere.
(def defsetting :macro settings/defsetting)
(def defgroup :macro settings/defgroup)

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

(defn editor/set-in-force
  "Make `ed` the editor in force. Code seldom needs this: editor/new
  does it, and with-editor does it for a while."
  [ed]
  (set the-editor ed))

(defn editor/in-force "The editor in force, or nil if there's none." [] the-editor)

(defmacro with-editor
  "Run `body` with `ed` as the editor in force, then put back the one
  that was in force before, even if `body` fails. The one before is
  noted before `ed` is evaluated, so (with-editor (editor/new d) ...)
  works too."
  [ed & body]
  (def old (gensym))
  # The functions are embedded as values, so the macro works from any
  # module or evaluated buffer.
  ~(let [,old (,editor/in-force)]
     (,editor/set-in-force ,ed)
     (defer (,editor/set-in-force ,old) ,;body)))

# ------------------------------------------------------------------
# State

(defn editor/new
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
  (editor/set-in-force ed)
  ed)

(defn buffer/current "The buffer that is showing." [] ((editor) :buffer))

# What the editor holds that code most often asks about.
(defn editor/buffers "The open buffers, in the order spc+b lists them." [] ((editor) :buffers))
(defn editor/display "The display the editor writes to." [] ((editor) :display))
(defn editor/message-text "The text of the message showing, or nil." [] (get-in (editor) [:message :text]))
(defn editor/waiting
  "What a command is waiting for, such as an answer to a prompt, or nil
  if none is."
  [] ((editor) :waiting))
(defn editor/modal "The modal view that has the keys, such as a menu, or nil." [] ((editor) :modal))
(defn editor/argument "The numeric argument given with spc+u, or nil." [] ((editor) :arg))

(defn settings/current
  "A setting's value for the current buffer."
  [name]
  (settings/setting (buffer/current) name))

(defn- run-leave [buf] (hooks/run-hooks-safely :leave-buffer buf))

(defn buffer/note-viewed
  "Keep the record of which buffers were looked at most recently
  (ed :recent, newest first) up to date with the one showing now."
  []
  (def ed (editor))
  (unless (ed :recent) (put ed :recent @[]))
  (def recent (ed :recent))
  (def buf (ed :buffer))
  (when (and buf (not= buf (first recent)))
    (when-let [old (first recent)]
      (when (index-of old (editor/buffers)) (run-leave old)))
    (when-let [i (index-of buf recent)] (array/remove recent i))
    (array/insert recent 0 buf))
  recent)

(defn buffer/show
  "Make `buf` the buffer that is showing, and return it. The one that
  was showing is left as leaving a buffer always is (its place
  remembered)."
  [buf]
  (def ed (editor))
  (put ed :buffer buf)
  (buffer/note-viewed)
  buf)

(defn buffer/add "Add `buf` to the editor and show it." [buf]
  (def ed (editor))
  (buffer/note-viewed)
  (array/push (editor/buffers) buf)
  (put ed :buffer buf)
  (buffer/note-viewed)
  buf)

(defn buffer/notes
  "A new, empty notes buffer: print in text mode, or braille in braille
  mode if translate-notes-buffer? is off."
  []
  (if (settings/setting nil :translate-notes-buffer?)
    (buffer/make :name "notes")
    (buffer/make :name "notes" :format :braille :mode :braille)))

(defn buffer/remove
  "Close a buffer. If it was showing, show the one before it. A buffer's
  :on-close function, if it has one, runs first."
  [buf]
  (def ed (editor))
  (run-leave buf)
  (when-let [f (buf :on-close)] (put buf :on-close nil) (f))
  (def recent (buffer/note-viewed))
  (when-let [i (index-of buf (editor/buffers))] (array/remove (editor/buffers) i))
  (when-let [i (index-of buf recent)] (array/remove recent i))
  (when (= buf (buffer/current))
    (put ed :buffer nil)
    (if (empty? (editor/buffers))
      (buffer/add (buffer/notes))
      # Back to the buffer you were looking at before this one.
      (put ed :buffer (or (find |(index-of $ (editor/buffers)) recent) (last (editor/buffers)))))
    (buffer/note-viewed)))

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

(defn editor/tip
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
# Commands

(def command/defined "Command name -> {:doc :fn :repeat}" @{})

(defn- squash-spaces
  "Collapse runs of spaces and newlines (as in wrapped docstrings)."
  [s]
  (string/join (filter |(not (empty? $)) (string/split " " (string/replace-all "\n" " " s))) " "))

(defn command/define
  "Add or replace a command. It notes the file defining it, so that
  loading one module that loads another can tell their commands apart."
  [name entry]
  (put command/defined name (if-let [f (dyn :current-file)] (merge entry {:file f}) entry)))

(def command/renamed
  "Commands' old names: old name -> name. The old names still work
  wherever a command is named."
  {# Short names that would hide Janet's own functions in their modules.
   :claude/return :claude/enter :claude/resume :claude/resume-conversation
   :customise/describe :customise/describe-setting :janet/repl :janet/show-repl
   :mail/next :mail/next-message :mail/previous :mail/previous-message
   :tags/return :tags/go-back :intfiction/return :intfiction/enter
   :gutenberg/find :gutenberg/find-books :nethack/map :nethack/show-map
   :buffer/next :buffer/forward
   :buffer/previous :buffer/backward
   :command/cancel :command/back-out
   :editor/quit :editor/exit
   :editor/quit-silently :editor/exit-silently
   :eval/buffer :eval/this-buffer
   :view/toggle :view/switch
   # Before commands had prefixes.
   :activate-item :list/activate :add-translation-rule :translation/add-rule
   :application-menu :apps/menu :apropos :help/apropos
   :backspace :editing/backspace :backward-form :janet/backward-form
   :beginning-of-buffer :cursor/beginning-of-buffer
   :beginning-of-line :cursor/beginning-of-line
   :bind-key-globally :keymap/bind-globally
   :bind-key-locally :keymap/bind-locally :buffer-info :buffer/info
   :buffer-manager :buffer/manager :build-tags-file :tags/build-file
   :bury-buffer :buffer/bury :cancel :command/back-out :cd :buffer/cd
   :change-setting :settings/change :chord-7 :editing/chord-7
   :chord-8 :editing/chord-8 :complete-symbol :eval/complete-symbol
   :copy :editing/copy :copy-file-name :buffer/copy-file-name
   :create-buffer :buffer/create :cut :editing/cut
   :cut-line-down :editing/cut-line-down :cut-line-up :editing/cut-line-up
   :delete :editing/delete :delete-blank-lines :editing/delete-blank-lines
   :delete-indentation :editing/delete-indentation
   :describe-char :help/describe-char
   :describe-command :help/describe-command
   :describe-function :help/describe-function
   :describe-key :help/describe-key :describe-mode :help/describe-mode
   :describe-prefix-bindings :help/describe-prefix
   :describe-setting :help/describe-setting
   :describe-this-function :janet/describe-this-function
   :discard-translation-rules :translation/discard-rules
   :dot-licence :help/licence :dot-manual :help/manual
   :dot-reference :help/reference :end-of-buffer :cursor/end-of-buffer
   :end-of-line :cursor/end-of-line :eval-buffer :eval/this-buffer
   :eval-buffer-in-repl :janet/repl-eval-buffer
   :eval-expression :eval/expression :eval-last-form :eval/last-form
   :eval-print-last-form :eval/print-last-form :eval-region :eval/region
   :eval-region-in-repl :janet/repl-eval-region
   :execute-command :command/execute :forward-form :janet/forward-form
   :goto-definition :tags/goto-definition
   :goto-this-definition :tags/goto-this-definition
   :indent-line :editing/indent-line :info :help/info
   :info-column :position/column :info-line :position/line
   :info-position :position/percent
   :info-whole-position :position/whole-percent
   :insert-date :editing/insert-date :insert-file :buffer/insert-file
   :insert-parentheses :editing/insert-parentheses
   :isearch :search/incremental :janet :help/janet
   :janet-backtrace :eval/backtrace :janet-reference :help/janet-reference
   :janet-repl :janet/show-repl :jump-to-line :cursor/to-line
   :jump-to-mark :cursor/to-mark :jump-to-position :cursor/to-position
   :kill-buffer :buffer/kill :kill-local-setting :settings/unset-local
   :list-local-key-bindings :keymap/list-local
   :list-settings :settings/list :man :help/man
   :mark-whole-buffer :region/whole-buffer
   :merge-translation-rules :translation/merge-rules
   :move-past-close-and-reindent :editing/move-past-close-and-reindent
   :narrow-to-region :region/narrow :newline :editing/newline
   :next-buffer :buffer/forward :next-character :cursor/next-character
   :next-completion :eval/next-completion
   :next-heading :cursor/next-heading :next-line :cursor/next-line
   :next-paragraph :cursor/next-paragraph :next-word :cursor/next-word
   :open-file :buffer/open-file :open-this-file :buffer/open-file-at-cursor
   :pan-backward :view/pan-backward :pan-forward :view/pan-forward
   :paste :editing/paste :paste-newer :editing/paste-newer
   :paste-older :editing/paste-older :previous-buffer :buffer/backward
   :previous-character :cursor/previous-character
   :previous-completion :eval/previous-completion
   :previous-heading :cursor/previous-heading
   :previous-line :cursor/previous-line
   :previous-paragraph :cursor/previous-paragraph
   :previous-word :cursor/previous-word :pwd :buffer/pwd
   :query-then-quit :editor/exit
   :re-search-backward :search/regexp-backward
   :re-search-forward :search/regexp-forward :redo :editing/redo
   :reload-file-settings :settings/reload-file-settings
   :reload-tables :translation/reload-tables :rename-buffer :buffer/rename
   :replace-regexp :search/replace-regexp :replace-string :search/replace
   :return-from-definition :tags/go-back
   :reverse-isearch :search/incremental-backward
   :revert-buffer :buffer/revert :route-cursor :cursor/to-route
   :save :buffer/save :save-as :buffer/save-as
   :save-some-buffers :buffer/save-some
   :save-translation-rules :translation/save-rules
   :set-global-tags-table :tags/set-global-table
   :set-input-table :translation/set-input-table
   :set-isearch-table :translation/set-isearch-table
   :set-local-tags-table :tags/set-local-table :set-mark :region/set-mark
   :set-mark-at-route :region/set-mark-at-route
   :set-message-table :translation/set-message-table
   :set-output-table :translation/set-output-table :show-time :help/time
   :silently-quit :editor/exit-silently :switch-to-buffer :buffer/switch
   :toggle-keyboard-mode :keyboard/toggle-mode
   :toggle-region-style :view/toggle-region-style
   :toggle-route-style :view/toggle-route-style
   :toggle-status-cells :view/toggle-status-cells :toggle-view :view/switch
   :toggle-wrap :view/toggle-wrap
   :translate-buffer :translation/translate-buffer :undo :editing/undo
   :universal-argument :command/universal-argument
   :view-messages :help/messages :where-is :help/where-is
   :widen :region/widen})

(defn command/name
  "The name command `name` goes by now: itself, unless it's an old name."
  [name]
  (get command/renamed name name))

(defn command/entry
  "The command called `name`, its module loaded first if it is one
  that loads when first used. Nil if there's no such command."
  [name]
  (def name (command/name name))
  (var c (get command/defined name))
  # Not known, but named for a lazy module: loading it may define it.
  (when (nil? c)
    (when-let [f (hooks/wiring :module-for) module (f (string name))]
      ((hooks/wiring :load-module) module)
      (set c (get command/defined name))))
  (if-let [module (and c (c :autoload))]
    (do ((hooks/wiring :load-module) module)
        (def now (get command/defined name))
        (when (get now :autoload)
          (error (string module " didn't define the command " name)))
        now)
    c))

# called-as-command? tells a command's body whether it was run as a
# command (from a key, by name, or by call-command) rather than called
# from Janet. call-command notes which command it is about to run; the
# command's function takes that note as it starts, so that the commands
# and other functions it calls don't see it.

(defn command/mark-call "Not for apps: call-command notes that it runs command `name`." [name]
  (setdyn :dot/command-call name))

(defn command/run-body
  "Not for apps: run a command's body, `f`, with called-as-command? true
  if call-command ran command `name`."
  [name f]
  (def as (= (dyn :dot/command-call) name))
  (setdyn :dot/command-call nil)
  (def old (dyn :dot/as-command))
  (setdyn :dot/as-command as)
  (defer (setdyn :dot/as-command old) (f)))

(defn called-as-command?
  "Whether the command whose body this is was run as a command, from a
  key, by name or with call-command, rather than called from Janet."
  []
  (truthy? (dyn :dot/as-command)))

(defn command/prefix-here
  "The prefix defcommand gives a command named here without one: the
  dynamic binding :dot/command-prefix if it's set (false for none), else
  the name of the file being loaded, the name other modules import it
  under. init.janet and evaluated code get none."
  []
  (def p (dyn :dot/command-prefix :file))
  (if (= p :file)
    (when-let [f (dyn :current-file)]
      (def base (last (string/split "/" f)))
      (if (string/has-suffix? ".janet" base) (string/slice base 0 -7) base))
    p))

(defmacro defcommand
  "Define a command, and a function of the same name:

    (defcommand name \"doc\" [] body...)
    (defcommand name \"doc\" [(line :number \"line\") (path :file \"file\")] body...)

  In a module's own file, the command's name is the module's name, a
  slash and `name`: in mail.janet, (defcommand expunge ...) defines
  the command mail/expunge and the function expunge, which other modules
  call as mail/expunge. A name with a slash in it is taken as it is.

  Arguments are (name kind prompt). Run from a key, by name or with
  call-command, each argument not given is read with its kind's reader
  in command/arg-readers (prompting where needed). Called as a function,
  it takes them in order like any other. A plain symbol is an argument
  that is nil unless given; those at the end may be left out. Put
  :repeat before the argument list to have a numeric argument run the
  command that many times. (called-as-command?) tells the body which
  way it was run.

  The body finds the editor, if it needs it, with (editor)."
  [name docstring & more]
  (def rep (= (first more) :repeat))
  (def [params & body] (if rep (slice more 1) more))
  (def names (map |(if (tuple? $) (first $) $) params))
  (def arg-specs (map |(if (tuple? $) [(get $ 1) (get $ 2)] [nil nil]) params))
  # Plain symbols at the end are optional.
  (var first-opt (length params))
  (while (and (> first-opt 0) (symbol? (get params (dec first-opt)))) (-- first-opt))
  (def fn-params (if (< first-opt (length params))
                   [;(slice names 0 first-opt) '&opt ;(slice names first-opt)]
                   names))
  (def prefix (unless (string/find "/" name) (command/prefix-here)))
  (def kw (keyword (if prefix (string prefix "/" name) name)))
  # The functions are embedded as values, so the macro works from any
  # module or evaluated buffer.
  ~(upscope
     (defn ,name ,docstring ,(tuple/brackets ;fn-params)
       (,command/run-body ,kw (fn [] ,;body)))
     (,command/define ,kw
       {:doc (,squash-spaces ,docstring)
        :repeat ,rep
        :args ,(tuple/brackets ;(map |(tuple/brackets ;$) arg-specs))
        :arg-names ,(tuple/brackets ;(map string names))
        :fn ,name})
     ,kw))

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
# then its major mode keymap, which inherits from keymap/global.

(defn key/chord "Key for space + dots: (key/chord \"14\")." [s] [:chord (cells/dots s)])
(defn key/letter "Key for a typed cell: (key/letter \"14\")." [s] [:dots (cells/dots s)])

(defn keymap/prefix
  "A prefix keymap called `name`. Pairs are dot strings (typed letters)
  and bindings, which may be further prefix keymaps:
  (keymap/prefix \"file\" \"135\" :open-file \"134\" (keymap/prefix ...))"
  [name & pairs]
  (def km @{:name name})
  (each [k v] (partition 2 pairs) (put km (key/letter k) v))
  km)

(def keymap/global "Bindings for every buffer; filled in by commands.janet." @{})

(def keymap/modes
  "Major mode keymaps by mode. Each inherits from keymap/global."
  @{:text (table/setproto @{} keymap/global)
    :janet (table/setproto @{} keymap/global)
    :list (table/setproto @{} keymap/global)})

(def keymap/minor-modes
  "Minor mode keymaps by name. A buffer lists its minor modes in
  :minor-modes; their keymaps are searched before the major mode's."
  @{})

(defn keymap/bind
  "Bind `key` to `binding` in `keymap` (default: the global keymap)."
  [key binding &opt keymap]
  (put (or keymap keymap/global) key binding)
  binding)

(defn keymap/major "The keymap of `buf`'s major mode." [buf]
  (or (get keymap/modes (buf :mode)) keymap/global))

(defn key/of-event "The key an event is, as keymaps name it: [:chord m], [:dots m], [:key name], [:char \"a\"], [:alt :x]..., or nil." [ev]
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

(defn keymap/lookup "What `ev`'s key is bound to in keymap `km`, or nil." [km ev]
  (def key (key/of-event ev))
  # Each control is its own key: after a prefix, spc+s is not s.
  (get km key))

(def keymap/transient
  "Keymaps in force only while something is going on: [active? keymap]
  pairs, where (active? ed) says whether it is. They come before a
  buffer's own keys, so their keys are free for anything else the rest
  of the time."
  @[])

(def keymap/completion
  "Keys while choosing among completions: at a prompt that completes,
  and in a buffer straight after completing a name. Bind others with
  (keymap/bind key :eval/next-completion keymap/completion)."
  @{[:chord (cells/dots "48")] :eval/next-completion
    [:chord (cells/dots "17")] :eval/previous-completion})

(defn- transient-binding [ev]
  (some (fn [[active? km]] (and (active?) (keymap/lookup km ev))) keymap/transient))

(defn keymap/binding
  "What `ev` is bound to in the current state, or nil."
  [ev]
  (def ed (editor))
  (def buf (buffer/current))
  # What the buffer's own handler, or a keymap in force for now, says:
  # asked once each.
  (var mine nil)
  (cond
    (ed :prefix) (keymap/lookup (ed :prefix) ev)
    # A buffer can take keys itself first (a game waiting for a key).
    (set mine (and (buf :key-handler) ((buf :key-handler) ev))) mine
    (set mine (transient-binding ev)) mine
    # Typed cells reach the keymaps only as dots 7 and 8 alone, and only
    # when the buffer uses them as editing keys - except in read-only
    # buffers, where nothing is typed and letters can be keys.
    (and (= (ev :kind) :dots)
         (not (buf :read-only))
         (not (and (not (settings/setting buf :require-chord-for-backspace?))
                   (index-of (ev :dots) [(cells/dots "7") (cells/dots "8")]))))
    nil
    (or (some |(when-let [km (get keymap/minor-modes $)] (keymap/lookup km ev))
              (buf :minor-modes))
        (keymap/lookup (keymap/major buf) ev))))

