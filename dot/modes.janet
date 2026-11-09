# Modes and hooks.
#
# A major mode decides how a buffer behaves: its keys, its settings,
# what spc+i says about it, which files open in it. A buffer has one.
# Minor modes add to it; a buffer can have any number, switched on and
# off.
#
#   (defmode janet "Janet source code."
#     :parent :prog                      # inherits keys and settings
#     :files [".janet" ".jdn"]           # file names that open in it (globs:
#                                        #   "Makefile", "README*", "*.txt")
#     :interpreters ["janet"]            # #! lines that open in it
#     :content ["<!doctype html"]        # what such files start with, or
#                                        #   (fn [text] ...) deciding
#     :title "Janet"                     # its name in spc+i
#     :bindings {(chord "15") :eval-print-last-form}
#     :settings {:route-style :expand}
#     :info (fn [ed buf] "in defn main"))  # added to spc+i
#
#   (defminor spelling "Mark misspelt words."
#     :title "spell" :bindings {...} :settings {...})
#
# Each defines a command, janet-mode or spelling-mode, that switches the
# current buffer to the major mode, or the minor mode on and off.
#
# Changing major mode clears the buffer's own setting values (except
# permanent ones, such as its source format) and its minor modes, then
# runs the hooks of the mode's ancestors and the mode itself, oldest
# first: (add-hook :janet-mode (fn [ed buf] ...)).

(import ./buffer :as b)
(import ./editor :prefix "")
(import ./formats :as f)

# ------------------------------------------------------------------
# Hooks

(def hooks
  "Hooks: name -> array of functions. Dot runs these:
  :<mode>-mode (ed buf)       a buffer entered the mode (or an heir of it)
  :after-major-mode (ed buf)  a buffer changed major mode
  :<minor>-mode (ed buf on?)  a minor mode was switched on or off
  :after-visit (ed buf)       a file was opened
  :before-save (ed buf)       a buffer is about to be saved
  :after-save (ed buf)        a buffer was saved"
  @{})

(defn add-hook
  "Run `f` whenever hook `name` runs. Adding the same function twice
  does nothing."
  [name f]
  (unless (hooks name) (put hooks name @[]))
  (unless (index-of f (hooks name)) (array/push (hooks name) f))
  f)

(defn remove-hook [name f]
  (when-let [h (hooks name)]
    (when-let [i (index-of f h)] (array/remove h i))))

(defn run-hooks
  "Run hook `name`'s functions with `args`, in the order they were added."
  [name & args]
  (each f (array/slice (get hooks name @[])) (f ;args)))

# ------------------------------------------------------------------
# Major modes

(def modes "Major modes: name -> description table." @{})
(def minor-modes "Minor modes: name -> description table." @{})

(defn mode-title [m] (get-in modes [m :title] (string m)))

(defn- capitalise [s] (string (string/ascii-upper (string/slice s 0 1)) (string/slice s 1)))

(defn run-mode-hooks
  "Run the hooks for `buf`'s major mode and its ancestors, oldest first."
  [ed buf]
  (each m (reverse (mode-chain (buf :mode)))
    (run-hooks (keyword m "-mode") ed buf)))

(defn set-major-mode
  "Put `buf` in major mode `name`: clear its own settings (all but
  permanent ones) and minor modes, then run the mode hooks."
  [ed buf name]
  (unless (modes name) (error (string "no major mode " name)))
  (kill-all-locals buf)
  (array/clear (buf :minor-modes))
  (put buf :mode name)
  (run-mode-hooks ed buf)
  (run-hooks :after-major-mode ed buf)
  buf)

(defn define-mode
  "Define a major mode; see the top of modes.janet."
  [name docstring &named parent files interpreters content title bindings settings info]
  (put modes name @{:doc docstring :parent parent :files (or files [])
                    :title (or title (capitalise (string name))) :info info})
  (put mode-parents name parent)
  # Keys: the mode's own table, inheriting its parent's (or the global
  # keymap).
  (def km (or (mode-keymaps name) @{}))
  (table/setproto km (or (and parent (mode-keymaps parent)) global-keymap))
  (put mode-keymaps name km)
  (eachp [k v] (or bindings {}) (put km k v))
  (eachp [k v] (or settings {}) (set-for-mode name k v))
  # Files that open in it: by name, by #! line, by content.
  (defn register [registry entries]
    (each e (or entries [])
      (when-let [i (find-index |(= (first $) e) registry)] (array/remove registry i))
      (array/push registry [e name])))
  (register b/file-modes files)
  (register b/interpreter-modes interpreters)
  (register b/content-modes content)
  (register-command (keyword name "-mode")
    @{:doc (string "Switch this buffer to " (mode-title name) " mode: " docstring)
      :repeat false :args [] :arg-names []
      :fn (fn [ed] (set-major-mode ed (current ed) name))})
  name)

(defmacro defmode
  "(defmode name \"doc\" :parent :text :files [...] :title \"..\" :bindings {...} :settings {...} :info f)"
  [name docstring & opts]
  ~(,define-mode ,(keyword name) ,docstring ,;opts))

# ------------------------------------------------------------------
# Minor modes

(defn minor-mode-on? [buf name] (truthy? (index-of name (buf :minor-modes))))

(defn set-minor-mode
  "Switch minor mode `name` on or off in `buf`, running its hook."
  [ed buf name on]
  (unless (minor-modes name) (error (string "no minor mode " name)))
  (def ms (buf :minor-modes))
  (if on
    (unless (index-of name ms) (array/insert ms 0 name))
    (when-let [i (index-of name ms)] (array/remove ms i)))
  (run-hooks (keyword name "-mode") ed buf on)
  on)

(defn define-minor-mode
  "Define a minor mode; see the top of modes.janet."
  [name docstring &named title bindings settings info]
  (put minor-modes name @{:doc docstring :title (or title (string name)) :info info})
  (def km (or (minor-mode-keymaps name) @{}))
  (eachp [k v] (or bindings {}) (put km k v))
  (put minor-mode-keymaps name km)
  (def st (or (minor-mode-settings name) @{}))
  (eachp [k v] (or settings {}) (put st k (check-value k v)))
  (put minor-mode-settings name st)
  (register-command (keyword name "-mode")
    @{:doc (string "Switch " (or title (string name)) " on or off in this buffer: " docstring)
      :repeat false :args [] :arg-names []
      :fn (fn [ed]
            (def buf (current ed))
            (def on (set-minor-mode ed buf name (not (minor-mode-on? buf name))))
            (message ed (string (or title (string name)) (if on " on" " off"))))})
  name)

(defmacro defminor
  "(defminor name \"doc\" :title \"..\" :bindings {...} :settings {...} :info f)"
  [name docstring & opts]
  ~(,define-minor-mode ,(keyword name) ,docstring ,;opts))

# ------------------------------------------------------------------
# What spc+i says

(defn mode-info
  "What the buffer's modes say about where you are: the major mode's
  :info (or its nearest ancestor's), then each minor mode's."
  [ed buf]
  (def major (some |(get-in modes [$ :info]) (mode-chain (buf :mode))))
  (filter |(and $ (not (empty? $)))
          (array/concat
            @[(when major (major ed buf))]
            (map |(when-let [f (get-in minor-modes [$ :info])] (f ed buf)) (buf :minor-modes)))))

(defn mode-line
  "A line about the buffer, like Emacs's mode line: name, position,
  state, modes, and what the modes add."
  [ed buf]
  (string/join
    (filter truthy?
            [(buf :name)
             (string "line " (inc (buf :line)) " of " (b/line-count buf))
             (string "column " (inc (buf :col)))
             (when (buf :modified) "modified")
             (when (buf :read-only) "read-only")
             (when (buf :mark) "mark set")
             (string/join (array/concat @[(mode-title (buf :mode))]
                                        (map |(get-in minor-modes [$ :title] (string $)) (buf :minor-modes)))
                          " ")
             (when (not= (f/view-name buf) ((f/format-of buf) :default-view))
               (string (f/view-name buf) " view"))
             ;(mode-info ed buf)])
    ", "))
