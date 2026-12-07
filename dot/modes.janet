# dot/modes.janet - major and minor modes, and the modules that load
# when first used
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

# Modes and hooks.
#
# A major mode decides how a buffer behaves: its keys, its settings,
# what spc+i says about it, which files open in it. A buffer has one.
# Minor modes add to it; a buffer can have any number, switched on and
# off.
#
#   (defmode janet "Janet source code."
#     :parent :program                      # inherits keys and settings
#     :files [".janet" ".jdn"]           # file names that open in it (globs:
#                                        #   "Makefile", "README*", "*.txt")
#     :interpreters ["janet"]            # #! lines that open in it
#     :content ["<!doctype html"]        # what such files start with, or
#                                        #   (fn [text] ...) deciding
#     :title "Janet"                     # its name in spc+i
#     :bindings {(chord "15") :eval-print-last-form}
#     :mode-keys {"15" :eval-last-form}  # keys after spc+m, the prefix
#                                        #   kept for a mode's own commands:
#                                        #   spc+m e here. Dot strings are
#                                        #   typed letters; any key works.
#                                        #   F3 with e is bound to it too.
#     :settings {:route-style :expand}
#     :tables {:in "en-us-comp8-ext.utb"  # its translation tables, for
#              :out "en-us-comp8-ext.utb" #   typing, showing and search;
#              :isearch "en-us-comp8-ext.utb"}  # its parent's if not given
#     :syntax {:indent (fn [buf line] ...)}    # what it knows of its
#                                        #   text's structure (mode-syntax)
#     :info (fn [ed buf] "in defn main")   # added to spc+i
#     :open (fn [ed path] ...))          # such files aren't read in as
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
# first: (add-hook :janet-mode (fn [ed buf] ...)).

(import spork/sh)
(import ./paths)
(import ./tables)
(import ./buffer :as b)
(import ./editor :prefix "")
(import ./formats :as f)

# ------------------------------------------------------------------
# Major modes

(def modes "Major modes: name -> description table." @{})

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
#   :move-heading (fn [ed dir])      go to the next (dir 1) or previous
#                                    (-1) heading

(def mode-prefix-key
  "The key kept for a mode's own commands, as Emacs keeps C-c: spc+m.
  Nothing global is bound to it. A mode puts its commands after it
  with defmode's :mode-keys, and spc+m spc+h lists them."
  (chord "134"))

(defn mode-control-key
  "The one-press key for what's after spc+m: F3 held with the letter's
  dots (the eMotion's Control key is F3)."
  [dots]
  [:key :f3 dots])

(def mode-syntax
  "Structure functions by major mode: mode -> table, from defmode's
  :syntax (see above)."
  @{})
(def minor-modes "Minor modes: name -> description table." @{})

(defn mode-title "A major mode's name as spc+i says it." [m] (get-in modes [m :title] (string m)))

(defn- capitalise [s] (string (string/ascii-upper (string/slice s 0 1)) (string/slice s 1)))

(defn run-mode-hooks
  "Run the hooks for `buf`'s major mode and its ancestors, oldest first."
  [ed buf]
  (each m (reverse (mode-chain (buf :mode)))
    (run-hooks (keyword m "-mode") ed buf)))

# ------------------------------------------------------------------
# Loading when first used
#
# An app needn't be loaded until someone uses it. index-modules, below,
# finds such modules and what they provide by itself; autoload is what
# it calls, and can be called by hand for a module somewhere else:
#
#   (autoload "soup"
#     :commands {:soup/make "Make soup."
#                :soup/eat "Eat it."}
#     :modes {:soup [".soup"]}
#     :applications {"soup" :soup/make})
#
# The commands can be run by name, bound to keys and described straight
# away; the first to be run loads the module, which defines them
# properly, and then runs. Files matching a mode's patterns load the
# module when one is opened, as does anything else that asks for the
# mode. Customise loads every such module, to show all the settings.
#
# A module is one of Dot's own (dot/NAME.janet), or a file
# ~/.dot.d/autoload/NAME.janet, or a path to a file. Each is a module of
# its own. Yours see everything init.janet sees, and can import Dot's
# modules and each other by name:
#
#   (import dot/buffer :as b)        the buffer module Dot itself uses
#   (import intfiction :as fic)      ~/.dot.d/autoload/intfiction.janet

(def auto-modes
  "Which major mode a file opens in, by its name: glob -> mode. See
  auto-modes in buffer.janet; this is the same table."
  b/auto-modes)

(def autoloads "Modules that load when first used: name -> true once loaded." @{})
(def mode-autoloads "Modes whose module loads when first used: mode -> module." @{})

# Where Dot's own modules are, as this one was asked for, so that a
# module loaded later is the same module to everything that imports it.
(def- this-file (dyn :current-file))

(defn- module-file [name]
  (if (or (string/find "/" name) (string/has-prefix? "~" name))
    (paths/expand-home name)
    (string (paths/dot-home) "/autoload/" name ".janet")))

(defn- own-file [name]
  (string (if this-file (string/slice this-file 0 (- (length this-file) (length "modes.janet"))) "./dot/")
          name ".janet"))

# Modules found by name. dot/NAME is one of Dot's own, found just as Dot
# found it, so that it is the very module Dot is using and not a second
# copy; NAME alone is one in ~/.dot.d/autoload, if there is one.
(defn- find-module [p]
  (cond
    (string/has-prefix? "dot/" p)
    (let [name (string/slice p 4)]
      (when (and (not (string/find "/" name)) (os/stat (own-file name)))
        (with-dyns [:current-file this-file] (first (module/find (string "./" name))))))
    (and (not (string/find "/" p)) (not (string/find "." p)) (os/stat (module-file p)))
    (module-file p)))

(defn- find-own [p] (when (string/has-prefix? "dot/" p) (find-module p)))
(defn- find-app [p] (when (not (string/has-prefix? "dot/" p)) (find-module p)))

# Your modules are each a module of their own, in an environment that
# sees what init.janet sees (evaluation.janet supplies it, as :app-env).
(put module/loaders :dot-app
     (fn [path args]
       (put module/loading path true)
       (defer (put module/loading path nil)
         (dofile path :env (make-env (or (wiring :app-env) (curenv)))))))

(unless (find |(= (first $) find-own) module/paths)
  (array/insert module/paths 0 [find-own :source] [find-app :dot-app]))

(defn load-module
  "Load an autoloaded module now, if it hasn't been."
  [name]
  (unless (autoloads name)
    (try
      (cond
        (and (not (string/find "/" name)) (os/stat (own-file name)))
        (with-dyns [:current-file this-file] (require (string "./" name)))
        (and (not (string/find "/" name)) (os/stat (module-file name)))
        (require name)
        (let [file (module-file name)]
          (unless (os/stat file) (error (string "no file " file)))
          ((or (wiring :load-file) dofile) file)))
      ([err] (error (string "couldn't load " name ": " err))))
    (put autoloads name true)
    (when-let [f (wiring :module-loaded)] (f name)))
  name)

(put wiring :load-module load-module)

(defn load-all-modules
  "Load every module that would load when first used. Returns problems."
  []
  (def problems @[])
  (each name (sort (keys autoloads))
    (try (load-module name) ([err] (array/push problems (string err)))))
  problems)

(def- all-commands commands)
(def- all-modes modes)

(defn autoload
  "Have module `name` load when first used: when one of `commands`
  (name -> description) is run, or a file opens in one of `modes` (mode
  -> file name patterns, as defmode's :files). `applications` (menu name
  -> command) go in the application menu."
  [name &named commands modes applications]
  (unless (autoloads name) (put autoloads name false))
  (eachp [c docstring] (or commands {})
    (unless (and (get all-commands c) (not (get-in all-commands [c :autoload])))
      (define-command c @{:doc docstring :repeat false :args [] :arg-names [] :autoload name})))
  (eachp [m globs] (or modes {})
    (unless (all-modes m)
      (put mode-autoloads m name)
      (each g globs (put b/auto-modes g m))))
  (eachp [title c] (or applications {})
    (when-let [f (wiring :add-application)] (f title c)))
  name)

# ------------------------------------------------------------------
# Finding lazy modules
#
# Nobody has to write those autoload forms. A module that isn't loaded
# at startup is lazy: any file in dot/ that startup.janet doesn't
# import, and every file in ~/.dot.d/autoload. Dot reads each one once,
# in a separate janet so that nothing it does touches this Dot, and
# keeps what it found in ~/.dot.d/cache/lazy.jdn: its commands with
# their descriptions, its modes with their file names, its menu
# entries. That is read again only when the module's file changes.
# From it the commands can be completed, described and bound, files
# open in the right mode, and the menu is whole, with nothing loaded
# until a command is run or a file opened.
#
# A lazy module must stand alone: it is read with Dot as it starts,
# before your apps and init.janet.

(def- own-folder
  (let [here (os/realpath (or this-file "dot/modes.janet"))]
    (string/slice here 0 (- (length here) (length "modes.janet")))))

(defn- loaded?
  "Whether Dot's own module `name` is loaded."
  [name]
  (def tail (string "dot/" name ".janet"))
  (truthy? (some |(and (string? $) (string/has-suffix? tail $)) (keys module/cache))))

(defn lazy-modules
  "The modules that load when first used: [{:name :file}], Dot's own
  first, then yours in ~/.dot.d/autoload."
  []
  (def found @[])
  (defn scan [dir keep?]
    (when (= :directory (os/stat dir :mode))
      (each f (sort (os/dir dir))
        (when (string/has-suffix? ".janet" f)
          (def name (string/slice f 0 -7))
          (when (and (keep? name) (not (find |(= ($ :name) name) found)))
            (array/push found {:name name :file (string dir f)}))))))
  # The indexer, startup and Claude Code's permission helper are programs
  # run on their own, not modules.
  (scan own-folder |(and (not (index-of $ ["indexer" "startup" "claude-permit"])) (not (loaded? $))))
  (scan (string (paths/dot-home) "/autoload/") (fn [_] true))
  found)

(defn- stamp [file] (let [st (os/stat file)] [(st :modified) (st :size)]))

(defn- cache-file [] (string (paths/dot-home) "/cache/lazy.jdn"))

(defn- read-cache []
  (def [ok v] (protect (parse (slurp (cache-file)))))
  (if (and ok (dictionary? v)) (merge-into @{} v) @{}))

(defn- write-cache [cache]
  (protect
    (each d [(paths/dot-home) (string (paths/dot-home) "/cache")] (unless (os/stat d) (os/mkdir d)))
    (spit (cache-file) (string "# What Dot found in its lazy modules. Safe to delete.\n"
                               (string/format "%j" cache) "\n"))))

(defn- read-modules
  "What each of `mods` provides, found by loading them in a janet of
  their own: name -> {:stamp :commands :modes :applications}, or
  {:stamp :error}."
  [mods]
  (def found @{})
  (def [ok res] (protect (sh/exec-slurp-all (or (dyn :executable) "janet")
                                            (string own-folder "indexer.janet")
                                            ;(map |($ :name) mods))))
  (each m mods
    (put found (m :name) {:stamp (stamp (m :file))
                          :error (if ok
                                   (string/trim (or (last (string/split "\n" (string/trim (res :err)))) "nothing came back"))
                                   (string res))}))
  (when ok
    (each line (string/split "\n" (res :out))
      (when (string/has-prefix? "DOT-INDEX " line)
        (def [ok2 entry] (protect (parse (string/slice line 10))))
        (when (and ok2 (dictionary? entry))
          (when-let [m (find |(= ($ :name) (entry :name)) mods)]
            (put found (m :name) (merge entry {:stamp (stamp (m :file))})))))))
  found)

(defn index-modules
  "Find the lazy modules and make what they provide known: commands to
  complete, describe and bind; file names for their modes; menu
  entries. Reads a module only if its file has changed since last time.
  Returns problems, each a line of text."
  []
  (def problems @[])
  (def mods (lazy-modules))
  (def cache (read-cache))
  (def stale (filter |(not (deep= (stamp ($ :file)) (get-in cache [($ :name) :stamp]))) mods))
  (unless (empty? stale)
    (merge-into cache (read-modules stale))
    # Forget modules that are gone.
    (each k (keys cache) (unless (find |(= ($ :name) k) mods) (put cache k nil)))
    (write-cache cache))
  (each m mods
    (def entry (get cache (m :name) {}))
    (if (entry :error)
      (do (array/push problems (string (m :name) " couldn't be read: " (entry :error)))
          # Its commands can still be run by their full names.
          (autoload (m :name)))
      (autoload (m :name) :commands (entry :commands) :modes (entry :modes)
                :applications (entry :applications))))
  problems)

# A command nobody has heard of, named module/something, may be in a
# lazy module that couldn't be read: say which module to try.
(put wiring :module-for
     (fn [name]
       (when-let [i (string/find "/" name)]
         (def module (string/slice name 0 i))
         (when (false? (autoloads module)) module))))

(defn ensure-mode
  "Load the module that defines major mode `name`, if it isn't loaded."
  [name]
  (when-let [module (and (nil? (modes name)) (mode-autoloads name))]
    (load-module module)
    (unless (modes name) (error (string module " didn't define the mode " name))))
  name)

# A file about to open as text in a mode: load the mode. A mode that
# opens files its own way isn't one for a buffer of text.
(put wiring :mode-wanted
     (fn [mode]
       (def mode (try (ensure-mode mode) ([err] (eprint err) :text)))
       (if (and (modes mode) (not (get-in modes [mode :open]))) mode :text)))

(defed set-major-mode
  "Put `buf` in major mode `name`: clear its own settings (all but
  permanent ones) and minor modes, then run the mode hooks."
  [ed buf name]
  (ensure-mode name)
  (unless (modes name) (error (string "no major mode " name)))
  (kill-all-locals buf)
  (array/clear (buf :minor-modes))
  (put buf :mode name)
  (run-mode-hooks ed buf)
  (run-hooks :after-major-mode ed buf)
  buf)

(defn define-mode
  "Define a major mode; see the top of modes.janet."
  [name docstring &named parent files interpreters content title bindings settings info open tables syntax mode-keys]
  (put modes name @{:doc docstring :parent parent :files (or files [])
                    :title (or title (capitalise (string name))) :info info :open open
                    :file (dyn :current-file)})
  (put mode-parents name parent)
  # Keys: the mode's own table, inheriting its parent's (or the global
  # keymap).
  (def km (or (mode-keymaps name) @{}))
  (table/setproto km (or (and parent (mode-keymaps parent)) global-keymap))
  (put mode-keymaps name km)
  (eachp [k v] (or bindings {}) (put km k v))
  # Its own commands after spc+m; a mode's parent's are there too.
  (when mode-keys
    (def own @{:name (string/ascii-lower (or title (string name)))})
    (def inherited (and parent (get (mode-keymaps parent) mode-prefix-key)))
    (when (table? inherited) (table/setproto own inherited))
    (eachp [k v] mode-keys
      (def key (if (string? k) (letter k) k))
      (put own key v)
      # The same with F3 held, in one press: bindings of their own, to be
      # changed or taken away one by one. The mode's :bindings come first.
      (when (= :dots (first key))
        (def held (mode-control-key (last key)))
        (unless (get bindings held) (put km held v))))
    (put km mode-prefix-key own))
  (eachp [k v] (or settings {}) (set-for-mode name k v))
  (when tables (put tables/base-tables name (merge-into @{} tables)))
  (when syntax (put mode-syntax name syntax))
  # Files that open in it: by name, by #! line, by content.
  (defn register [all-settings entries]
    (each e (or entries [])
      (when-let [i (find-index |(= (first $) e) all-settings)] (array/remove all-settings i))
      (array/push all-settings [e name])))
  (each g (or files []) (put b/auto-modes g name))
  (register b/interpreter-modes interpreters)
  (register b/content-modes content)
  (define-command (keyword name "-mode")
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

(defn minor-mode-on? "Whether minor mode `name` is on in `buf`." [buf name] (truthy? (index-of name (buf :minor-modes))))

(defed set-minor-mode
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
  (define-command (keyword name "-mode")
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
             # Counted among all its lines, whatever is folded away.
             (string "line " (inc (b/whole-line buf)) " of " (length (b/whole-lines buf)))
             (string "column " (inc (buf :col)))
             (when (buf :modified) "modified")
             (when (buf :read-only) "read-only")
             (when (buf :narrowed) "narrowed")
             (when (buf :mark) "mark set")
             (string/join (array/concat @[(mode-title (buf :mode))]
                                        (map |(get-in minor-modes [$ :title] (string $)) (buf :minor-modes)))
                          " ")
             (when (not= (f/view-name buf) ((f/format-of buf) :default-view))
               (string (f/view-name buf) " view"))
             ;(mode-info ed buf)])
    ", "))
