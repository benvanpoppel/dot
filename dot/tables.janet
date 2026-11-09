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

(import ./native :as n)
(import ./settings :as s)

(def mode-tables
  "Base tables by mode. Edit from Dot to change a mode's defaults."
  @{:text @{:in "en-ueb-g2.ctb" :out "en-ueb-g2.ctb" :isearch "en-ueb-g1.ctb"}
    :janet @{:in "en-us-comp8-ext.utb" :out "en-us-comp8-ext.utb" :isearch "en-us-comp8-ext.utb"}
    :list @{:in "en-us-comp8-ext.utb" :out "en-us-comp8-ext.utb" :isearch "en-us-comp8-ext.utb"}})

(defn config-dir
  "Where Dot keeps its files: $DOT_HOME, else ~/.dot.d."
  []
  (or (os/getenv "DOT_HOME")
      (string (os/getenv "HOME" ".") "/.dot.d")))

(defn- mkdirs [path]
  (var p "")
  (each part (string/split "/" path)
    (set p (if (= p "") (if (= part "") "/" part) (string p (if (= p "/") "" "/") part)))
    (when (and (not= p "/") (not= p "") (nil? (os/stat p))) (os/mkdir p))))

(defn table-dir [] (string (config-dir) "/tables"))

(defn rule-file
  "Path of a user rule file. which is :saved or :pending."
  [mode dir which]
  (string (table-dir) "/" mode "-" dir (if (= which :pending) ".new" "") ".cti"))

(defn- ensure-file [path]
  (unless (os/stat path)
    (mkdirs (table-dir))
    (spit path ""))
  path)

(defn merged-file [mode dir] (string (table-dir) "/" mode "-" dir ".ctb"))

(defn- base [mode dir]
  # A merged table (see merge-rules) replaces the mode's base table.
  (def m (merged-file mode dir))
  (if (and (index-of dir [:in :out]) (os/stat m))
    m
    # The mode's own, else the nearest ancestor's, else text mode's.
    (or (some |(get-in mode-tables [$ dir]) (s/mode-chain mode))
        (get-in mode-tables [:text dir]))))

(defn has-user-rules?
  "True if a mode has user rule files for a direction."
  [mode dir]
  (truthy? (or (os/stat (rule-file mode dir :saved)) (os/stat (rule-file mode dir :pending)))))

(defn table-list
  "The table list for a mode and direction (:in :out :isearch). A
  janet-braille table (a .janet file) is used alone: its rules are Janet,
  written in the table file itself."
  [mode dir]
  (if (and (index-of dir [:in :out]) (has-user-rules? mode dir)
           (not (n/janet-table? (base mode dir))))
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
  (n/louis-free)
  (put state :generation (inc (state :generation)))
  (n/louis-messages))

(defn add-rule
  "Add a liblouis rule to a mode's pending rules. Returns [true nil] or
  [false message]; a rejected rule is not kept."
  [mode dir rule]
  (when (n/janet-table? (base mode dir))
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
  (if (n/louis-check-table (table-list mode dir))
    (do (n/louis-messages) [true nil])
    (let [msg (string/trim (n/louis-messages))]
      (write-lines pending before)
      (reload)
      [false (if (empty? msg) "rule rejected" (first (string/split "\n" msg)))])))

(defn pending-rules [mode dir] (lines-of (rule-file mode dir :pending)))
(defn saved-rules [mode dir] (lines-of (rule-file mode dir :saved)))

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

(defn- dirname [path]
  (def parts (string/split "/" path))
  (if (> (length parts) 1) (string/join (slice parts 0 (dec (length parts))) "/") "."))

(defn table-dirs
  "Folders liblouis finds tables in: $LOUIS_TABLEPATH, then the folder
  of its installed tables."
  []
  (def out @[])
  (when-let [p (os/getenv "LOUIS_TABLEPATH")]
    (array/concat out (filter |(not (empty? $)) (string/split "," p))))
  (when-let [t (first (n/louis-list-tables))] (array/push out (dirname t)))
  (distinct out))

(defn resolve-table
  "Path of table `name`, looked for beside `from` (a table that
  includes it), then in liblouis's folders."
  [name &opt from]
  (def candidates (array/concat
                    (if (string/has-prefix? "/" name) @[name] @[])
                    (if from @[(string (dirname from) "/" name)] @[])
                    (map |(string $ "/" name) (table-dirs))))
  (or (find os/stat candidates)
      (error (string "can't find table " name))))

(defn flatten-table
  "The lines of a table with every include replaced by the included
  table's lines, recursively, so the result stands alone. A table
  included twice is copied once."
  [name &opt from seen]
  (default seen @{})
  (def path (resolve-table name from))
  (if (seen path)
    @[]
    (do
      (put seen path true)
      (def out @[(string "# --- " (last (string/split "/" path)))])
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
  (when (n/janet-table? (base mode dir))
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
