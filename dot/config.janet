# dot/config.janet - your configuration in ~/.dot.d: custom.janet,
# init.janet and apps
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

# Your configuration, in ~/.dot.d (or $DOT_HOME):
#
#   custom.janet   what Customise saved: setting values, read as data
#                  and never run
#   apps/*.janet   your apps, loaded at startup; each may register
#                  itself on the menu
#   autoload/      modules loaded when first used; an app in apps/ (or
#                  init.janet) says what each provides, with autoload
#   init.janet     your own code, run at startup
#   tables/        your translation tables and rules
#
# At startup Dot applies custom.janet, loads the apps, then runs
# init.janet, so your own code has the last word.

(import spork/path)
(import ./native)
(import ./tables)
(import ./commands :prefix "")


(defn custom-file "The file Customise saves to." [] (string (paths/dot-home) "/custom.janet"))
(defn init-file "Your init.janet." [] (string (paths/dot-home) "/init.janet"))
(defn apps-dir "Where your apps are: apps/ in your Dot folder." [] (string (paths/dot-home) "/apps"))

# ------------------------------------------------------------------
# Customised values

(def customised
  "Setting values set through Customise or loaded from custom.janet:
  name -> value. These are what saving writes."
  @{})

(def waiting
  "Values custom.janet has for settings nothing has declared yet: those
  of apps that load when first used. Each is applied when its setting
  is declared, and saved again meanwhile."
  @{})

(hooks/add-hook :setting-declared
  (fn [name]
    (def v (waiting name))
    (unless (nil? v)
      (put waiting name nil)
      (when (settings/type-ok? (settings/all-settings name) v)
        (settings/set-global name v)
        (put customised name v)))))

(def state "Customise's state: {:unsaved how-many-changes}." @{:unsaved 0})

(defn customise-setting
  "Set a setting for every buffer, as Customise does: for this session,
  and to be saved."
  [name value]
  (settings/set-global name value)
  (put customised name value)
  (put state :unsaved (inc (state :unsaved)))
  value)

(defn load-custom
  "Apply custom.janet's values globally. Returns a list of problems."
  []
  (def path (custom-file))
  (def problems @[])
  (when (os/stat path)
    (def p (parser/new))
    (parser/consume p (slurp path))
    (parser/eof p)
    (def data (when (and (not= (parser/status p) :error) (parser/has-more p)) (parser/produce p)))
    (if (dictionary? data)
      (eachp [k v] data
        (def k (settings/setting-name k))
        (cond
          (nil? (settings/all-settings k)) (put waiting k v)
          (settings/type-ok? (settings/all-settings k) v) (do (settings/set-global k v) (put customised k v))
          (array/push problems (string "custom.janet: ignored " k))))
      (array/push problems "custom.janet isn't a {...} table of settings")))
  problems)

(defn save-custom
  "Write the customised values to custom.janet. Returns its path."
  []
  (def path (custom-file))
  (def dir (paths/dot-home))
  (unless (os/stat dir) (os/mkdir dir))
  (def all (merge waiting customised))
  (def body (string/join (seq [k :in (sort (keys all))]
                           (let [v (all k)]
                             (string/format "  %j %j" k (if (array? v) (tuple ;v) v))))
                         "\n"))
  (spit path (string "# Saved by Dot's Customise. Edit with care: it is read as data, not run.\n"
                     "{\n" body "}\n"))
  (put state :unsaved 0)
  path)

# ------------------------------------------------------------------
# Apps and init

(defn- run-file
  "Run a Janet file in Dot's environment, so what it defines is there
  for evaluated code too. Returns nil, or a problem."
  [path]
  (try (do (dofile path :env eval/env) nil)
    ([err] (string (path/basename path) ": " err))))

(defn- run-app
  "Run a file in apps/ as init.janet is run, but with its commands taking
  its file's name as their prefix, as a module's do."
  [path]
  (put eval/env :dot/command-prefix :file)
  (defer (put eval/env :dot/command-prefix false)
    (run-file path)))

(defn load-apps
  "Load every .janet file in apps/, in name order. Returns problems."
  []
  (def dir (apps-dir))
  (if (= :directory (os/stat dir :mode))
    (filter truthy? (seq [f :in (sort (os/dir dir)) :when (string/has-suffix? ".janet" f)]
                      (run-app (string dir "/" f))))
    @[]))

(defn run-init
  "Run init.janet, if there is one. Returns problems."
  []
  (def path (init-file))
  (if (os/stat path) (filter truthy? @[(run-file path)]) @[]))

(defn start
  "Apply custom.janet, load apps, run init.janet. Returns problems, each
  a line of text; none of them stops Dot starting."
  []
  (array/concat (load-custom) (load-apps) (run-init)))
