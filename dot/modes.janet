# dot/modes.janet - major and minor modes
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

# A major mode decides how a buffer behaves: its keys, its settings,
# what spc+i says about it, which files open in it. A buffer has one.
# Minor modes add to it; a buffer can have any number, switched on and
# off.
#
#   (defmode janet "Janet source code."
#     :parent :program                      # inherits keys and settings;
#                                        #   [:janet :interaction] from
#                                        #   both, the first's keys as they
#                                        #   change, the others' as they
#                                        #   are when it's defined
#     :files [".janet" ".jdn"]           # file names that open in it (globs:
#                                        #   "Makefile", "README*", "*.txt")
#     :interpreters ["janet"]            # #! lines that open in it
#     :content ["<!doctype html"]        # what such files start with, or
#                                        #   (fn [text] ...) deciding
#     :title "Janet"                     # its name in spc+i
#     :bindings {(key/chord "15") :eval/print-last-form}
#     :mode-keys {"15" :eval/last-form}  # keys after spc+m, the prefix
#                                        #   kept for a mode's own commands:
#                                        #   spc+m e here. Dot strings are
#                                        #   typed letters; any key works.
#                                        #   F3 with e is bound to it too.
#     :settings {:route-style :expand}
#     :tables {:in "en-us-comp8-ext.utb"  # its translation tables, for
#              :out "en-us-comp8-ext.utb" #   typing, showing and search;
#              :isearch "en-us-comp8-ext.utb"}  # its parent's if not given
#     :syntax {:indent (fn [buf line] ...)}    # what it knows of its
#                                        #   text's structure (modes/syntaxes)
#     :info (fn [buf] "in defn main")      # added to spc+i
#     :open (fn [path] ...))             # such files aren't read in as
#                                        #   text: this shows them instead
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
# first: (hooks/add-hook :janet-mode (fn [buf] ...)).

(import ./hooks)
(import ./key)
(import ./command)
(import ./settings)
(import ./tables)
(import ./text)
(import ./formats)
(import ./keymap)
(import ./editor :prefix "" :only [message])

(hooks/later modules modules/load)
(hooks/later buffer buffer/current)

# ------------------------------------------------------------------
# Major modes

(def defined "Major modes: name -> description table." @{})

# What a mode knows about its text's structure, for commands that
# indent, match brackets and move by heading. Each entry is optional; a
# mode's parents are asked next.
#
#   :indent (fn [buf line])          the column a line should start in,
#                                    or nil to leave it
#   :close (fn [buf pos])            where the bracket closing the
#                                    innermost bracketed text around
#                                    `pos` is, or nil
#   :expression-end (fn [buf pos])   where the expression after `pos` ends
#   :comment-line? (fn [buf line])   whether a line ends in a comment
#   :move-heading (fn [dir])         go to the next (dir 1) or previous
#                                    (-1) heading

(def prefix-key
  "The key kept for a mode's own commands, as Emacs keeps C-c: spc+m.
  Nothing global is bound to it. A mode puts its commands after it
  with defmode's :mode-keys, and spc+m spc+h lists them."
  (key/chord "134"))

(def typed-prefix-key "The same from a computer keyboard in typing mode: Alt+m." [:alt :m])

(defn control-key
  "The one-press key for what's after spc+m: F3 held with the letter's
  dots (the eMotion's Control key is F3)."
  [dots]
  [:key :f3 dots])

(def syntaxes
  "Structure functions by major mode: mode -> table, from defmode's
  :syntax (see above)."
  @{})

(def minor "Minor modes: name -> description table." @{})

(defn title-of "A major mode's name as spc+i says it." [m] (get-in defined [m :title] (string m)))

(defn- capitalise [s] (string (string/ascii-upper (string/slice s 0 1)) (string/slice s 1)))

(defn run-hooks
  "Run the hooks for `buf`'s major mode and its ancestors, oldest first."
  [buf]
  (each m (reverse (settings/mode-chain (buf :mode)))
    (hooks/run-hooks (keyword m "-mode") buf)))

(def auto
  "Which major mode a file opens in, by its name: glob -> mode. See
  auto-modes in text.janet; this is the same table."
  text/auto-modes)

(def autoloads "Modes whose module loads when first used: mode -> module." @{})

(defn ensure
  "Load the module that defines major mode `name`, if it isn't loaded."
  [name]
  (when-let [module (and (nil? (defined name)) (autoloads name))]
    (modules/load module)
    (unless (defined name) (error (string module " didn't define the mode " name))))
  name)

# A file about to open as text in a mode: load the mode. A mode that
# opens files its own way isn't one for a buffer of text.
(put hooks/wiring :mode-wanted
     (fn [mode]
       (def mode (try (ensure mode) ([err] (eprint err) :text)))
       (if (and (defined mode) (not (get-in defined [mode :open]))) mode :text)))

(defn set-major
  "Put `buf` in major mode `name`: clear its own settings (all but
  permanent ones) and minor modes, then run the mode hooks."
  [buf name]
  (ensure name)
  (unless (defined name) (error (string "no major mode " name)))
  (settings/kill-all-locals buf)
  (array/clear (buf :minor-modes))
  (put buf :mode name)
  (run-hooks buf)
  (hooks/run-hooks :after-major-mode buf)
  buf)

(defn define
  "Define a major mode; see the top of modes.janet."
  [name docstring &named parent files interpreters content title bindings settings info open tables syntax mode-keys]
  (put defined name @{:doc docstring :parent parent :files (or files [])
                    :title (or title (capitalise (string name))) :info info :open open
                    :file (dyn :current-file)})
  (put settings/mode-parents name parent)
  # Keys: the mode's own table, inheriting its parent's (or the global
  # keymap).
  (def [parent & others] (if (indexed? parent) parent [parent]))
  (def km (or (keymap/modes name) @{}))
  (table/setproto km (or (and parent (keymap/modes parent)) keymap/global))
  (put keymap/modes name km)
  # A table has one prototype, so other parents' keys are copied.
  (def others-own @{})
  (each o others
    (eachp [k v] (or (keymap/modes o) {})
      (cond
        (= k prefix-key) (merge-into others-own v)
        (= k typed-prefix-key) nil       # made again below
        (put km k v))))
  (eachp [k v] (or bindings {}) (put km k v))
  # Its own commands after spc+m; a mode's parent's are there too.
  (def mode-keys (if (empty? others-own) mode-keys
                   (merge (tabseq [[k v] :pairs others-own :when (not= k :name)] k v)
                          (tabseq [[k v] :pairs (or mode-keys {})] (if (string? k) (key/letter k) k) v))))
  (when mode-keys
    (def bindings (or bindings {}))
    (def own @{:name (string/ascii-lower (or title (string name)))})
    (def inherited (and parent (get (keymap/modes parent) prefix-key)))
    (when (table? inherited) (table/setproto own inherited))
    (eachp [k v] mode-keys
      (def key (if (string? k) (key/letter k) k))
      (put own key v)
      # The same with F3 held, in one press: bindings of their own, to be
      # changed or taken away one by one. The mode's :bindings come first.
      (when (= :dots (first key))
        (def held (control-key (last key)))
        (unless (get bindings held) (put km held v))))
    (put km prefix-key own)
    # Alt+m, from a computer keyboard in typing mode
    (def typed (keymap/typing-copy own))
    (def typed-above (and parent (get (keymap/modes parent) typed-prefix-key)))
    (when (table? typed-above) (table/setproto typed typed-above))
    (unless (get bindings typed-prefix-key) (put km typed-prefix-key typed)))
  (eachp [k v] (or settings {}) (settings/set-for-mode name k v))
  (when tables (put tables/base-tables name (merge-into @{} tables)))
  (when syntax (put syntaxes name syntax))
  # Files that open in it: by name, by #! line, by content.
  (defn register [all-settings entries]
    (each e (or entries [])
      (when-let [i (find-index |(= (first $) e) all-settings)] (array/remove all-settings i))
      (array/push all-settings [e name])))
  (each g (or files []) (put text/auto-modes g name))
  (register text/interpreter-modes interpreters)
  (register text/content-modes content)
  (command/define (keyword name "-mode")
    @{:doc (string "Switch this buffer to " (title-of name) " mode: " docstring)
      :repeat false :args [] :arg-names []
      :fn (fn [] (set-major (buffer/current) name))})
  name)

(defmacro defmode
  "(defmode name \"doc\" :parent :text :files [...] :title \"..\" :bindings {...} :settings {...} :info f)"
  [name docstring & opts]
  ~(,define ,(keyword name) ,docstring ,;opts))

# ------------------------------------------------------------------
# Minor modes

(defn minor-on? "Whether minor mode `name` is on in `buf`." [buf name] (truthy? (index-of name (buf :minor-modes))))

(defn set-minor
  "Switch minor mode `name` on or off in `buf`, running its hook."
  [buf name on]
  (unless (minor name) (error (string "no minor mode " name)))
  (def ms (buf :minor-modes))
  (if on
    (unless (index-of name ms) (array/insert ms 0 name))
    (when-let [i (index-of name ms)] (array/remove ms i)))
  (hooks/run-hooks (keyword name "-mode") buf on)
  on)

(defn define-minor
  "Define a minor mode; see the top of modes.janet."
  [name docstring &named title bindings settings info]
  (put minor name @{:doc docstring :title (or title (string name)) :info info})
  (def km (or (keymap/minor-modes name) @{}))
  (eachp [k v] (or bindings {}) (put km k v))
  (put keymap/minor-modes name km)
  (def st (or (settings/minor-mode-settings name) @{}))
  (eachp [k v] (or settings {}) (put st k (settings/check-value k v)))
  (put settings/minor-mode-settings name st)
  (command/define (keyword name "-mode")
    @{:doc (string "Switch " (or title (string name)) " on or off in this buffer: " docstring)
      :repeat false :args [] :arg-names []
      :fn (fn []
            (def buf (buffer/current))
            (def on (set-minor buf name (not (minor-on? buf name))))
            (message (string (or title (string name)) (if on " on" " off"))))})
  name)

(defmacro defminor
  "(defminor name \"doc\" :title \"..\" :bindings {...} :settings {...} :info f)"
  [name docstring & opts]
  ~(,define-minor ,(keyword name) ,docstring ,;opts))

# ------------------------------------------------------------------
# What spc+i says

(defn info
  "What the buffer's modes say about where you are: the major mode's
  :info (or its nearest ancestor's), then each minor mode's."
  [buf]
  (def major (some |(get-in defined [$ :info]) (settings/mode-chain (buf :mode))))
  (filter |(and $ (not (empty? $)))
          (array/concat
            @[(when major (major buf))]
            (map |(when-let [f (get-in minor [$ :info])] (f buf)) (buf :minor-modes)))))

(defn line
  "A line about the buffer, like Emacs's mode line: name, position,
  state, modes, and what the modes add."
  [buf]
  (string/join
    (filter truthy?
            [(buf :name)
             # Counted among all its lines, whatever is folded away.
             (string "line " (inc (text/whole-line buf)) " of " (length (text/whole-lines buf)))
             (string "column " (inc (buf :col)))
             (when (buf :modified) "modified")
             (when (buf :read-only) "read-only")
             (when (buf :narrowed) "narrowed")
             (when (buf :mark) "mark set")
             (string/join (array/concat @[(title-of (buf :mode))]
                                        (map |(get-in minor [$ :title] (string $)) (buf :minor-modes)))
                          " ")
             (when (not= (formats/view-name buf) ((formats/format-of buf) :default-view))
               (string (formats/view-name buf) " view"))
             ;(info buf)])
    ", "))
