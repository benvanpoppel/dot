# dot/command.janet - commands: defining them, and running them with
# their arguments read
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

# Commands run in fibers. A prompt (prompts/read-key,
# prompts/read-string, prompts/y-or-n? ...) suspends the command until
# the reader answers, so commands can ask questions in the middle of
# their work:
#
#   (defcommand tidy "..." []
#     (when (prompts/y-or-n? "remove blank lines?") ...))

(import ./hooks)
(import ./cells)

(hooks/later settings settings/current)
(hooks/later text text/ordered text/point)
(hooks/later keymap keymap/keys-for)
(hooks/later editor editor editor/argument editor/commit-composition editor/tip error-message message)
(hooks/later buffer buffer/current)
(hooks/later prompts prompts/cancel? prompts/read-field prompts/read-key prompts/read-number prompts/read-string prompts/show-text prompts/y-or-n? prompts/yes-or-no?)

# ------------------------------------------------------------------
# Commands

(def defined "Command name -> {:doc :fn :repeat}" @{})

(defn- squash-spaces
  "Collapse runs of spaces and newlines (as in wrapped docstrings)."
  [s]
  (string/join (filter |(not (empty? $)) (string/split " " (string/replace-all "\n" " " s))) " "))

(defn define
  "Add or replace a command. It notes the file defining it, so that
  loading one module that loads another can tell their commands apart."
  [name entry]
  (put defined name (if-let [f (dyn :current-file)] (merge entry {:file f}) entry)))

(def renamed
  "Commands' old names: old name -> name. The old names still work
  wherever a command is named."
  {# Short names that would hide Janet's own functions in their modules.
   :claude/return :interaction/enter
   :claude/enter :interaction/enter :claude/send :interaction/send
   :claude/resume :claude/resume-conversation
   :customise/describe :customise/describe-setting :janet/repl :repl/show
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
   # The manual readers, each a module of its own.
   :help/man :man/page :help/info :info/manual
   :language/return :language/newline
   # Moved out of Janet mode into the REPL's own module.
   :janet/repl-eval-region :repl/eval-region :janet/repl-eval-buffer :repl/eval-buffer
   :janet-repl/return :interaction/enter :repl/enter :interaction/enter
   :janet-repl/previous :interaction/previous-input
   :repl/previous-input :interaction/previous-input
   :janet-repl/next :interaction/next-input
   :repl/next-input :interaction/next-input :janet/show-repl :repl/show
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
   :eval-buffer-in-repl :repl/eval-buffer
   :eval-expression :eval/expression :eval-last-form :eval/last-form
   :eval-print-last-form :eval/print-last-form :eval-region :eval/region
   :eval-region-in-repl :repl/eval-region
   :execute-command :command/execute :forward-form :janet/forward-form
   :goto-definition :tags/goto-definition
   :goto-this-definition :tags/goto-this-definition
   :indent-line :editing/indent-line :info :info/manual
   :info-column :position/column :info-line :position/line
   :info-position :position/percent
   :info-whole-position :position/whole-percent
   :insert-date :editing/insert-date :insert-file :buffer/insert-file
   :insert-parentheses :editing/insert-parentheses
   :isearch :search/incremental :janet :help/janet
   :janet-backtrace :eval/backtrace :janet-reference :help/janet-reference
   :janet-repl :repl/show :jump-to-line :cursor/to-line
   :jump-to-mark :cursor/to-mark :jump-to-position :cursor/to-position
   :kill-buffer :buffer/kill :kill-local-setting :settings/unset-local
   :list-local-key-bindings :keymap/list-local
   :list-settings :settings/list :man :man/page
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

(defn name
  "The name command `name` goes by now: itself, unless it's an old name."
  [name]
  (get renamed name name))

(defn entry
  "The command called `cmd`, its module loaded first if it is one
  that loads when first used. Nil if there's no such command."
  [cmd]
  (def cmd (name cmd))
  (var c (get defined cmd))
  # Not known, but named for a lazy module: loading it may define it.
  (when (nil? c)
    (when-let [f (hooks/wiring :module-for) module (f (string cmd))]
      ((hooks/wiring :load-module) module)
      (set c (get defined cmd))))
  (if-let [module (and c (c :autoload))]
    (do ((hooks/wiring :load-module) module)
        (def now (get defined cmd))
        (when (get now :autoload)
          (error (string module " didn't define the command " cmd)))
        now)
    c))

# called-as-command? tells a command's body whether it was run as a
# command (from a key, by cmd, or by call-command) rather than called
# from Janet. call-command notes which command it is about to run; the
# command's function takes that note as it starts, so that the commands
# and other functions it calls don't see it.

(defn mark-call "Not for apps: call-command notes that it runs command `name`." [name]
  (setdyn :dot/command-call name))

(defn run-body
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

(defn prefix-here
  "The prefix defcommand and defsetting give what is named here: the
  dynamic binding :dot/name-prefix if it's set (false for none), else
  the name of the file being loaded, the name other modules import it
  under. init.janet and evaluated code get none; a file in apps/ gets
  its name too."
  []
  (def p (dyn :dot/name-prefix :file))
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
  call as mail/expunge. `name` itself has no slash: a slash means a
  module. In init.janet and evaluated code the command is `name`.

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
  (when (string/find "/" name)
    (error (string "defcommand " name ": a command is named without a slash; "
                   "its module's name is put on for it")))
  (def prefix (prefix-here))
  (def kw (keyword (if prefix (string prefix "/" name) name)))
  # The functions are embedded as values, so the macro works from any
  # module or evaluated buffer.
  ~(upscope
     (defn ,name ,docstring ,(tuple/brackets ;fn-params)
       (,run-body ,kw (fn [] ,;body)))
     (,define ,kw
       {:doc (,squash-spaces ,docstring)
        :repeat ,rep
        :args ,(tuple/brackets ;(map |(tuple/brackets ;$) arg-specs))
        :arg-names ,(tuple/brackets ;(map string names))
        :fn ,name})
     ,kw))

(defn abandon
  "Abandon the current command quietly."
  []
  (error :cancelled))

# ------------------------------------------------------------------
# Running commands in fibers

(defn drive
  "Resume a command fiber with `input` and deal with what comes back."
  [f input]
  (def ed (editor))
  (def v (resume f input))
  (case (fiber/status f)
    :pending (put ed :waiting {:fiber f :render (v :render)})
    :error (do (put ed :waiting nil)
               (unless (= v :cancelled) (error-message (string v))))
    (put ed :waiting nil)))

(defn start
  "Run `thunk` as a command that may prompt."
  [thunk]
  # i: the command sees the same dynamic bindings as the rest of Dot.
  # Without it a pattern using Janet's named rules (:d, :s, :w...)
  # can't be compiled inside a command.
  (drive (fiber/new thunk :yei) nil))

# ------------------------------------------------------------------
# Running commands with arguments

(def arg-readers
  "How to read each kind of command argument: kind -> (fn [prompt]).
  Add your own kinds here."
  @{:string (fn [p] (prompts/read-string p))
    :code (fn [p] (prompts/read-string p (settings/current :code-table)))
    :number (fn [p] (prompts/read-number p))
    :y-or-n (fn [p] (prompts/y-or-n? p))
    :yes-or-no (fn [p] (prompts/yes-or-no? p))
    :arg (fn [_] (editor/argument))
    :point (fn [_] (text/point (buffer/current)))
    :region (fn [_]
              (def buf (buffer/current))
              (unless (buf :mark) (error "no mark set"))
              (text/ordered (buf :mark) (text/point buf)))})

(defn read-arg "Read one command argument of `kind` with its reader in command/arg-readers, prompting with `lbl`." [kind lbl]
  (when kind
    (def reader (get arg-readers kind))
    (unless reader (error (string "no reader for " kind " arguments")))
    (reader (or lbl (string kind)))))

(defn call-command
  "Run command `name` as a command, with the given arguments; any not
  given are read as when the command is run from a key. Returns what
  the command returns."
  [name & given]
  (def ed (editor))
  (def c (entry name))
  (unless c (error (string "no command " name)))
  (put ed :this-command name)
  (def specs (c :args))
  (when (> (length specs) (length given)) (editor/commit-composition))
  (def args (seq [i :range [0 (length specs)]]
              (if (< i (length given))
                (in given i)
                (read-arg ;(in specs i)))))
  (def times (if (c :repeat) (or (editor/argument) 1) 1))
  (var result nil)
  (repeat times
    (mark-call name)
    (set result (defer (mark-call nil) ((c :fn) ;args))))
  # command/universal-argument sets :keep-arg so its count reaches the next command.
  (if (ed :keep-arg) (put ed :keep-arg nil) (put ed :arg nil))
  # A command run by name (command/execute) counts as itself.
  (put ed :last-command (ed :this-command))
  result)

(defcommand universal-argument
  "Give the next command a number: 4, or 16 if pressed twice, or type
  digits (with or without the number sign)." []
  (def ed (editor))
  (var n nil)
  (var mult 4)
  (def digit-of {"1" 1 "12" 2 "14" 3 "145" 4 "15" 5 "124" 6 "1245" 7 "125" 8 "24" 9 "245" 0})
  (var done false)
  (while (not done)
    (def ev (prompts/read-key (fn [width blink] (prompts/show-text (string "times " (or n mult)) width))))
    (def m (ev :dots))
    (def d (get digit-of (cells/dots->string m)))
    (cond
      (and (= (ev :kind) :chord) (= m (cells/dots "136")) (nil? n)) (*= mult 4)
      (prompts/cancel? ev) (abandon)
      (and (= (ev :kind) :dots) (= m (cells/dots "3456"))) nil   # number sign
      (and (= (ev :kind) :dots) (= m (cells/dots "7")) n)
      (set n (if (< n 10) nil (div n 10)))
      (and (= (ev :kind) :dots) d) (set n (+ (* 10 (or n 0)) d))
      (do (put ed :replay ev) (set done true))))
  (put ed :arg (or n mult))
  (put ed :keep-arg true))

# ------------------------------------------------------------------
# Completers (spc+45 at a prompt)

(defn completer
  "Completer: every command's name, and each name after its prefix."
  [_]
  (def names (map string (keys defined)))
  (distinct [;names ;(keep |(when-let [i (string/find "/" $)] (string/slice $ (inc i))) names)]))

# ------------------------------------------------------------------
# Running commands by name

(defn complete
  "The commands a typed `typed` could mean: the command of that typed, or
  that used to have it; for the typed of a module, its open command (mail
  is mail/open); every command starting with it; or, failing those, the
  command whose typed after its prefix is `typed`, or every command whose
  typed after its prefix starts with it."
  [typed]
  (def all (map string (keys defined)))
  (defn after-slash [c] (if-let [i (string/find "/" c)] (string/slice c (inc i)) c))
  (def by-start (sort (filter |(string/has-prefix? typed $) all)))
  (cond
    (get defined (keyword typed)) @[(keyword typed)]
    (get renamed (keyword typed)) @[(name (keyword typed))]
    (get defined (keyword typed "/open")) @[(keyword typed "/open")]
    # Typing the part after the prefix finds a command too: save is
    # buffer/save, cursor/next-word cursor/next-word.
    (not (empty? by-start)) (map keyword by-start)
    (let [exact (filter |(= typed (after-slash $)) all)]
      (if (= 1 (length exact))
        @[(keyword (first exact))]
        (map keyword (sort (filter |(string/has-prefix? typed (after-slash $)) all)))))))

(defcommand execute "Run a command by name." []
  (def ed (editor))
  (editor/commit-composition)
  # The named command sees the command before this one, so that e.g.
  # editing/paste-older works after a paste, and keeps any numeric argument.
  (def previous (ed :last-command))
  (def arg (editor/argument))
  # spc+1 and spc+4 step through the commands run before.
  (def name (string/trim (string/ascii-lower (prompts/read-field "command" :completer completer
                                                      :history :command))))
  (def matches (complete name))
  (def hs (get-in ed [:histories :command]))
  # What you typed is in the history; what it ran is more use there.
  (when (and hs (= name (last hs))) (array/pop hs))
  (put ed :last-command previous)
  (put ed :arg arg)
  (case (length matches)
    0 (error-message (string "no command " name))
    1 (let [cmd (first matches)
            before (ed :message)]
        (when (and hs (not= (string cmd) (last hs))) (array/push hs (string cmd)))
        (call-command cmd)
        # With show-tips? on, as Emacs does: if the command has a key,
        # mention it, unless the command said something itself.
        (def ks (keymap/keys-for cmd))
        (when (and (= before (ed :message)) (not (empty? ks)))
          (editor/tip (string cmd " is on " (string/join (take 3 ks) ", ")))))
    (message (string/join (map string (take 5 matches)) " "))))

# ------------------------------------------------------------------
# Control

(defcommand back-out
  "Back out one level: pending input, then the mark." []
  (def buf (buffer/current))
  (cond
    (not (empty? (buf :composition))) (array/clear (buf :composition))
    (buf :mark) (do (put buf :mark nil) (message "mark cleared"))
    nil))
