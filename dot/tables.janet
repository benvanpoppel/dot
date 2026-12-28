# dot/tables.janet - translation tables for modes, and your own rules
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

# Translation tables for modes, and user rules.
#
# Each mode has base tables for input, output and isearch. For input and
# output it can also have user rules, kept in two files in front of the
# base table, so that they override it (in liblouis the first rule for a
# string wins):
#
#   <pending>,<saved>,<base>
#
#   saved    tables/<mode>-<dir>.cti    rules kept from earlier sessions
#   pending  tables/<mode>-<dir>.new.cti rules added since the last save
#
# Adding a rule appends it to the pending file and reloads. If liblouis
# rejects it, the line is taken out again and its message returned.

(import spork/path)
(import spork/sh)
(import ./paths)
(import ./native)
(import ./settings)

(def base-tables
  "Each mode's own tables: mode -> {:in :out :isearch}, from defmode's
  :tables. A mode without them uses its nearest ancestor's; text mode's
  are the last resort."
  @{:text @{:in "en-ueb-g2.ctb" :out "en-ueb-g2.ctb" :isearch "en-ueb-g1.ctb"}})


(defn folder "Where your own tables are: tables/ in your Dot folder." [] (string (paths/dot-home) "/tables"))

(defn- rule-file
  "Path of a user rule file. which is :saved or :pending."
  [mode dir which]
  (string (folder) "/" mode "-" dir (if (= which :pending) ".new" "") ".cti"))

(defn- ensure-file [path]
  (unless (os/stat path)
    (sh/create-dirs (folder))
    (spit path ""))
  path)

(defn merged-file "The table file holding a mode's saved rules for a direction." [mode dir] (string (folder) "/" mode "-" dir ".ctb"))

(defn- base [mode dir]
  # A merged table (see merge-rules) replaces the mode's base table.
  (def m (merged-file mode dir))
  (if (and (index-of dir [:in :out]) (os/stat m))
    m
    # The mode's own, else the nearest ancestor's, else text mode's.
    (or (some |(get-in base-tables [$ dir]) (settings/mode-chain mode))
        (get-in base-tables [:text dir]))))

(defn- has-user-rules?
  "True if a mode has user rule files for a direction."
  [mode dir]
  (truthy? (or (os/stat (rule-file mode dir :saved)) (os/stat (rule-file mode dir :pending)))))

(defn table-list
  "The table list for a mode and direction (:in :out :isearch). A
  janet-braille table (a .janet file) is used alone: its rules are Janet,
  written in the table file itself."
  [mode dir]
  (if (and (index-of dir [:in :out]) (has-user-rules? mode dir)
           (not (native/janet-table? (base mode dir))))
    (string (ensure-file (rule-file mode dir :pending)) ","
            (ensure-file (rule-file mode dir :saved)) ","
            (base mode dir))
    (base mode dir)))

(defn- lines-of [path]
  (if (os/stat path)
    (filter |(not (empty? $)) (string/split "\n" (slurp path)))
    @[]))

(defn- write-lines [path lines]
  (spit path (if (empty? lines) "" (string (string/join lines "\n") "\n"))))

(def state "Bumped whenever tables reload, so caches can tell." @{:generation 0})

(defn reload
  "Make liblouis reload every table from file."
  []
  (native/louis-free)
  (put state :generation (inc (state :generation)))
  (native/louis-messages))

(defn add-rule
  "Add a liblouis rule to a mode's pending rules. Returns [true nil] or
  [false message]; a rejected rule is not kept."
  [mode dir rule]
  (when (native/janet-table? (base mode dir))
    (break [false (string "this mode uses " (base mode dir)
                          "; janet-braille rules go in the table file itself")]))
  (def rule (string/trim rule))
  (def pending (do (table-list mode dir)    # creates the files
                   (ensure-file (rule-file mode dir :pending))
                   (ensure-file (rule-file mode dir :saved))
                   (rule-file mode dir :pending)))
  (def before (lines-of pending))
  (write-lines pending (array/concat (array/slice before) [rule]))
  (reload)
  (if (native/louis-check-table (table-list mode dir))
    (do (native/louis-messages) [true nil])
    (let [msg (string/trim (native/louis-messages))]
      (write-lines pending before)
      (reload)
      [false (if (empty? msg) "rule rejected" (first (string/split "\n" msg)))])))

(defn- pending-rules [mode dir] (lines-of (rule-file mode dir :pending)))
(defn saved-rules "A mode's saved rules for a direction, a line each." [mode dir] (lines-of (rule-file mode dir :saved)))

(defn save-rules
  "Move pending rules into the saved file. Newer rules go first, so
  they win over older ones for the same string."
  [mode dir]
  (def p (pending-rules mode dir))
  (unless (empty? p)
    (write-lines (ensure-file (rule-file mode dir :saved))
                 (array/concat (reverse p) (saved-rules mode dir)))
    (write-lines (rule-file mode dir :pending) [])
    (reload))
  (length p))

(defn discard-rules
  "Drop pending rules."
  [mode dir]
  (def p (pending-rules mode dir))
  (when (os/stat (rule-file mode dir :pending))
    (write-lines (rule-file mode dir :pending) [])
    (reload))
  (length p))

# ------------------------------------------------------------------
# Copying tables


(defn folders
  "Folders liblouis finds tables in: $LOUIS_TABLEPATH, then the folder
  of its installed tables."
  []
  (def out @[])
  (when-let [p (os/getenv "LOUIS_TABLEPATH")]
    (array/concat out (filter |(not (empty? $)) (string/split "," p))))
  (when-let [t (first (native/louis-list-tables))] (array/push out (paths/folder-of t)))
  (distinct out))

(defn resolve
  "Path of table `name`, looked for beside `from` (a table that
  includes it), then in liblouis's folders."
  [name &opt from]
  (def candidates (array/concat
                    (if (string/has-prefix? "/" name) @[name] @[])
                    (if from @[(string (paths/folder-of from) "/" name)] @[])
                    (map |(string $ "/" name) (folders))))
  (or (find os/stat candidates)
      (error (string "can't find table " name))))

(defn- flatten-table
  "The lines of a table with every include replaced by the included
  table's lines, recursively, so the result stands alone. A table
  included twice is copied once."
  [name &opt from seen]
  (default seen @{})
  (def path (resolve name from))
  (if (seen path)
    @[]
    (do
      (put seen path true)
      (def out @[(string "# --- " (path/basename path))])
      (each line (string/split "\n" (slurp path))
        (def words (filter |(not (empty? $)) (string/split " " (string/replace-all "\t" " " line))))
        (if (= (first words) "include")
          (array/concat out (flatten-table (get words 1) path seen))
          (array/push out (string/trimr line))))
      out)))

(defn merge-rules
  "Fold a mode's saved rules into a standalone copy of its base table
  (includes inlined), make that the mode's base, and empty the saved
  rules. The new table is tables/<mode>-<dir>.ctb and can be forked
  again."
  [mode dir]
  (when (native/janet-table? (base mode dir))
    (error "janet-braille tables are merged by editing the table file"))
  (save-rules mode dir)
  (def rules (saved-rules mode dir))
  (def merged (merged-file mode dir))
  (def old-base (base mode dir))
  # Merging twice keeps the same file: put the new rules in front.
  (def parent-lines (if (= old-base merged) (lines-of merged) (flatten-table old-base)))
  (write-lines merged (array/concat (array/slice rules) parent-lines))
  (write-lines (rule-file mode dir :saved) [])
  (reload)
  merged)

(defn completer
  "liblouis table names, your merged tables, or paths."
  [text]
  (if (string/find "/" text)
    (paths/completer text)
    (let [base |(path/basename $)
          user (try (filter |(string/has-suffix? ".ctb" $) (os/dir (folder))) ([_] @[]))]
      (array/concat (map base (native/louis-list-tables))
                    (map |(string (folder) "/" $) user)))))
