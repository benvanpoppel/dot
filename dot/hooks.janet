# dot/hooks.janet - hooks: named moments at which Dot calls your
# functions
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

# Hooks: named moments at which Dot calls whatever functions have been
# added for them.
#
#   (add-hook :after-save (fn [buf] ...))
#
# Dot runs these:
#
#   :<mode>-mode (buf)           a buffer entered the mode (or an heir of it)
#   :after-major-mode (buf)      a buffer changed major mode
#   :<minor>-mode (buf on?)      a minor mode was switched on or off
#   :after-visit (buf)           a file was opened
#   :before-save (buf)           a buffer is about to be saved
#   :after-save (buf)            a buffer was saved
#   :leave-buffer (buf)          a buffer stopped being the one showing,
#                                was closed, or Dot is quitting: for
#                                remembering where you were
#   :setting-declared (name)     a setting was declared
#   :quit ()                     Dot is quitting, its buffers still open
#
# An app may run hooks of its own with run-hooks.

(def hooks
  "Hooks: name -> array of functions. See the top of hooks.janet for
  those Dot runs."
  @{})

(defn add-hook
  "Run `f` whenever hook `name` runs. Adding the same function twice
  does nothing."
  [name f]
  (unless (hooks name) (put hooks name @[]))
  (unless (index-of f (hooks name)) (array/push (hooks name) f))
  f)

(defn remove-hook "Take function `f` off hook `name`." [name f]
  (when-let [h (hooks name)]
    (when-let [i (index-of f h)] (array/remove h i))))

(defn run-hooks
  "Run hook `name`'s functions with `args`, in the order they were added."
  [name & args]
  (each f (array/slice (get hooks name @[])) (f ;args)))

(defn run-hooks-safely
  "As run-hooks, but a function that fails doesn't stop the rest, or
  whatever ran the hook."
  [name & args]
  (each f (array/slice (get hooks name @[])) (protect (f ;args))))

(def wiring
  "Not for apps. Dot's lower modules reach its higher ones through this
  table, which the higher ones fill in as they load (later, below, does
  the same for a function by its name):
  :mode-wanted (fn [mode])      modes, for text: a file is about to
                                open in `mode`; returns the mode to use
  :load-module (fn [name])      modules, for command: load a lazy module
  :module-for (fn [command])    modules, for command: the lazy module a
                                command name points to, if any
  :run-key (fn [ev])            editor, for prompts: run what a key is
                                bound to
  :app-env                      eval, for modules: the environment your
                                modules see
  :load-file (fn [file])        eval, for modules: run a file as
                                init.janet is run
  :module-loaded (fn [name])    eval, for modules: a module loaded
  :add-application (fn [title command])  apps, for modules"
  @{})

(defmacro later
  "Not for apps. Names from module `mod`, one above this module that it
  can't import (it imports this one, perhaps through others), written
  here as they are used: (later prompts prompts/y-or-n? message) gives
  this module prompts/y-or-n? and message, each looked up in the prompts
  module when it is called. Functions only: a macro, or a table to
  change, has to come from a module below."
  [mod & names]
  (def path (first (module/find (string "./" mod))))
  (unless path (error (string "no module " mod)))
  ~(upscope
     ,;(seq [n :in names]
         (def key (symbol (last (string/split "/" n))))
         ~(defn- ,n [& args]
            (def f (get-in module/cache [,path ',key :value]))
            (unless f (error ,(string mod " hasn't loaded, for " n)))
            (f ;args)))))
