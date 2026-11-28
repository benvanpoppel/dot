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
(import ./native :as n)
(import ./tables)
(import ./commands :prefix "")


(defn custom-file "The file Customise saves to." [] (string (dot-home) "/custom.janet"))
(defn init-file "Your init.janet." [] (string (dot-home) "/init.janet"))
(defn apps-dir "Where your apps are: apps/ in your Dot folder." [] (string (dot-home) "/apps"))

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

(add-hook :setting-declared
  (fn [name]
    (def v (waiting name))
    (unless (nil? v)
      (put waiting name nil)
      (when (type-ok? (all-settings name) v)
        (set-global name v)
        (put customised name v)))))

(def- renamed-settings
  "Settings that had other names before November 2026: old -> new. A
  custom.janet using the old names is read as if it used the new, and
  saved with them. Interactive fiction's are now the dot-intfiction
  app's."
  {
   :compress-format :archives/format
   :document-emphasis :document/emphasis
   :document-pandoc :pandoc-program
   :document-paragraphs :document/paragraphs
   :document-pdftotext :document/pdftotext-program
   :document-run-in-headings :document/run-in-headings
   :document-styles :document/styles
   :document-table :document/table
   :document-tables :document/tables
   :fiction-folder :intfiction/folder
   :fiction-interpreters :intfiction/interpreters
   :fiction-show-windows :intfiction/show-windows
   :fiction-width :intfiction/width
   :fiction/folder :intfiction/folder
   :fiction/interpreters :intfiction/interpreters
   :fiction/show-windows :intfiction/show-windows
   :fiction/width :intfiction/width
   :file-fields :files/fields
   :file-hidden :files/hidden
   :file-sort :files/sort
   :mail-account :mail/account
   :mail-attachments-folder :mail/attachments-folder
   :mail-himalaya :mail/himalaya-program
   :mail-list-size :mail/list-limit
   :mail-neverest :mail/neverest-program
   :mail-sync-minutes :mail/sync-minutes
   :mail-sync-timeout :mail/sync-timeout
   :places-kept :places/limit
   :remember-places :places/remember
   :search-file-limit :writing/search-limit
   :spell-language :writing/spell-language
   :spell-program :writing/spell-program})

(def state "Customise's state: {:unsaved how-many-changes}." @{:unsaved 0})

(defn customise-setting
  "Set a setting for every buffer, as Customise does: for this session,
  and to be saved."
  [name value]
  (set-global name value)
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
        (def k (get renamed-settings k k))
        (cond
          (nil? (all-settings k)) (put waiting k v)
          (type-ok? (all-settings k) v) (do (set-global k v) (put customised k v))
          (array/push problems (string "custom.janet: ignored " k))))
      (array/push problems "custom.janet isn't a {...} table of settings")))
  problems)

(defn save-custom
  "Write the customised values to custom.janet. Returns its path."
  []
  (def path (custom-file))
  (def dir (dot-home))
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
  (try (do (dofile path :env eval-env) nil)
    ([err] (string (path/basename path) ": " err))))

(defn load-apps
  "Load every .janet file in apps/, in name order. Returns problems."
  []
  (def dir (apps-dir))
  (if (= :directory (os/stat dir :mode))
    (filter truthy? (seq [f :in (sort (os/dir dir)) :when (string/has-suffix? ".janet" f)]
                      (run-file (string dir "/" f))))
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
