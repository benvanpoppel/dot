# dot/modules.janet - modules that load when first used, and finding
# modules by name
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

# Modules that load when first used.
#
# An app needn't be loaded until someone uses it. index, below, finds
# such modules and what they provide by itself; autoload is what it
# calls, and can be called by hand for a module somewhere else:
#
#   (modules/autoload "soup"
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
#   (import dot/buffer)        the buffer module Dot itself uses
#   (import intfiction)      ~/.dot.d/autoload/intfiction.janet

(import spork/sh)
(import ./hooks)
(import ./paths)
(import ./command)
(import ./text)
(import ./modes)

(def autoloads "Modules that load when first used: name -> true once loaded." @{})

# Where Dot's own modules are, as this one was asked for, so that a
# module loaded later is the same module to everything that imports it.
(def- this-file (dyn :current-file))

(defn- module-file [name]
  (if (or (string/find "/" name) (string/has-prefix? "~" name))
    (paths/expand-home name)
    (string (paths/dot-home) "/autoload/" name ".janet")))

(defn- own-file [name]
  (string (if this-file (string/slice this-file 0 (- (length this-file) (length "modules.janet"))) "./dot/")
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
# sees what init.janet sees (eval.janet supplies it, as :app-env).
(put module/loaders :dot-app
     (fn [path args]
       (put module/loading path true)
       (defer (put module/loading path nil)
         # Its commands take its name as their prefix, as in Dot's own.
         (def env (make-env (or (hooks/wiring :app-env) (curenv))))
         (put env :dot/command-prefix :file)
         (dofile path :env env))))

(unless (find |(= (first $) find-own) module/paths)
  (array/insert module/paths 0 [find-own :source] [find-app :dot-app]))

(defn load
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
          ((or (hooks/wiring :load-file) dofile) file)))
      ([err] (error (string "couldn't load " name ": " err))))
    (put autoloads name true)
    (when-let [f (hooks/wiring :module-loaded)] (f name)))
  name)

(put hooks/wiring :load-module load)

(defn load-all
  "Load every module that would load when first used. Returns problems."
  []
  (def problems @[])
  (each name (sort (keys autoloads))
    (try (load name) ([err] (array/push problems (string err)))))
  problems)

(defn autoload
  "Have module `name` load when first used: when one of `commands`
  (name -> description) is run, or a file opens in one of `modes` (mode
  -> file name patterns, as defmode's :files). `applications` (menu name
  -> command) go in the application menu."
  [name &named commands modes applications]
  (unless (autoloads name) (put autoloads name false))
  (eachp [c docstring] (or commands {})
    (unless (and (get command/defined c) (not (get-in command/defined [c :autoload])))
      (command/define c @{:doc docstring :repeat false :args [] :arg-names [] :autoload name})))
  (eachp [m globs] (or modes {})
    (unless (modes/defined m)
      (put modes/autoloads m name)
      (each g globs (put text/auto-modes g m))))
  (eachp [title c] (or applications {})
    (when-let [f (hooks/wiring :add-application)] (f title c)))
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
  (let [here (os/realpath (or this-file "dot/modules.janet"))]
    (string/slice here 0 (- (length here) (length "modules.janet")))))

(defn- loaded?
  "Whether Dot's own module `name` is loaded."
  [name]
  (def tail (string "dot/" name ".janet"))
  (truthy? (some |(and (string? $) (string/has-suffix? tail $)) (keys module/cache))))

(defn lazy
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

(defn index
  "Find the lazy modules and make what they provide known: commands to
  complete, describe and bind; file names for their modes; menu
  entries. Reads a module only if its file has changed since last time.
  Returns problems, each a line of text."
  []
  (def problems @[])
  (def mods (lazy))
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
(put hooks/wiring :module-for
     (fn [name]
       (when-let [i (string/find "/" name)]
         (def module (string/slice name 0 i))
         (when (false? (autoloads module)) module))))
