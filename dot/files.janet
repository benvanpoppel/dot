# The file manager (files mode).
#
# A folder, one entry a line, in the order a reader wants: name, then
# size, then when it changed - "notes.txt, 3 k, today 14:02" - and
# folders first, ending in /, with how many entries they hold. Marked
# entries start with "* ".
#
#   return   open a file, or go into a folder
#   c        copy          m   move          r   rename
#   d        delete (to the trash, after asking)
#   n        new folder    x   mark or unmark this entry
#   u        unmark all    s   sort by name, size or date in turn
#   h        hidden files on or off             g   list again
#
# c, m and d act on the marked entries, or the one under the cursor.
# spc+s finds a name. spc+i says where you are and how much is here.
# restore-from-trash and empty-trash look after the trash, in
# ~/.dot.d/trash.

(import ./native :as n)
(import ./buffer :as b)
(import ./tables)
(import ./cells)
(import ./commands :prefix "")

(defgroup files "The file manager." :parent :dot)

(defsetting file-fields [:size :date]
  "What each line shows after the name: size, date changed."
  :type :set :choices [:size :date] :group :files :safe true)

(defsetting file-sort :name
  "How the file manager sorts: by name, size (largest first) or date
  (newest first). Folders always come first."
  :type :choice :choices [:name :size :date] :group :files :safe true)

(defsetting file-hidden false
  "Whether the file manager shows hidden files (names starting with a dot)."
  :type :boolean :group :files :safe true)

# ------------------------------------------------------------------
# Paths

(defn join-path [dir name] (if (= dir "/") (string "/" name) (string dir "/" name)))

(defn parent-of [path]
  (def parts (string/split "/" path))
  (def up (string/join (slice parts 0 (dec (length parts))) "/"))
  (if (empty? up) "/" up))

(defn base-name [path] (last (string/split "/" path)))

(defn dir? [path] (= :directory (os/stat path :mode)))

(defn absolute [path]
  (def p (expand-home path))
  (if (string/has-prefix? "/" p) p (join-path (os/cwd) p)))

# ------------------------------------------------------------------
# Copying, moving, deleting

(defn copy-path
  "Copy a file, or a folder and everything in it."
  [from to]
  (if (dir? from)
    (do (unless (os/stat to) (os/mkdir to))
        (each name (os/dir from) (copy-path (join-path from name) (join-path to name))))
    (do (spit to (slurp from))
        (protect (os/chmod to (os/stat from :int-permissions))))))

(defn remove-path
  "Delete a file, or a folder and everything in it, for good."
  [path]
  (if (dir? path)
    (do (each name (os/dir path) (remove-path (join-path path name)))
        (os/rmdir path))
    (os/rm path)))

(defn move-path
  "Move a file or folder, copying across filesystems if need be."
  [from to]
  (unless (first (protect (os/rename from to)))
    (copy-path from to)
    (remove-path from)))

# ------------------------------------------------------------------
# The trash

(defn trash-dir [] (string (tables/config-dir) "/trash"))
(defn- trash-index-file [] (string (trash-dir) "/index.jdn"))

(defn trash-index
  "What's in the trash: name in the trash -> {:path where it was :time}."
  []
  (def f (trash-index-file))
  (if (os/stat f)
    (let [[ok v] (protect (parse (slurp f)))] (if (and ok (dictionary? v)) (table ;(kvs v)) @{}))
    @{}))

(defn- save-trash-index [idx]
  (spit (trash-index-file) (string/format "%j" (table/to-struct idx))))

(defn trash
  "Move a file or folder to the trash, remembering where it came from."
  [path]
  (def dir (trash-dir))
  (unless (os/stat (tables/config-dir)) (os/mkdir (tables/config-dir)))
  (unless (os/stat dir) (os/mkdir dir))
  (def idx (trash-index))
  (var name (string (os/time) "-" (base-name path)))
  (var k 1)
  (while (or (idx name) (os/stat (join-path dir name)))
    (set name (string (os/time) "-" k "-" (base-name path)))
    (++ k))
  (move-path path (join-path dir name))
  (put idx name {:path path :time (os/time)})
  (save-trash-index idx)
  name)

(defn untrash
  "Put something from the trash back where it was."
  [name]
  (def idx (trash-index))
  (def entry (idx name))
  (unless entry (error (string "nothing called " name " in the trash")))
  (when (os/stat (entry :path)) (error (string (entry :path) " is there again; not replacing it")))
  (move-path (join-path (trash-dir) name) (entry :path))
  (put idx name nil)
  (save-trash-index idx)
  (entry :path))

# ------------------------------------------------------------------
# Lines

(defn size-text [n]
  (cond (< n 1024) (string n " bytes")
        (< n 1048576) (string (math/round (/ n 1024)) " k")
        (string (math/round (/ n 1048576)) " m")))

(def- months ["jan" "feb" "mar" "apr" "may" "jun" "jul" "aug" "sep" "oct" "nov" "dec"])

(defn date-text
  "When, as briefly as is clear: today 14:02, yesterday 09:15, 3 nov,
  3 nov 2025."
  [t]
  (def d (os/date t true))
  (def now (os/date (os/time) true))
  (def hm (string/format "%02d:%02d" (d :hours) (d :minutes)))
  (def day (string (inc (d :month-day)) " " (in months (d :month))))
  (cond
    (and (= (d :year) (now :year)) (= (d :year-day) (now :year-day))) (string "today " hm)
    (and (= (d :year) (now :year)) (= (d :year-day) (dec (now :year-day)))) (string "yesterday " hm)
    (= (d :year) (now :year)) day
    (string day " " (d :year))))

(defn- entries [dir hidden sort-by-what]
  (def names (filter |(or hidden (not (string/has-prefix? "." $))) (os/dir dir)))
  (def all (seq [name :in names
                 :let [path (join-path dir name) st (os/stat path)]
                 :when st]
             {:name name :path path :dir (= (st :mode) :directory)
              :size (st :size) :time (st :modified)}))
  (def key (case sort-by-what
             :size |[(not ($ :dir)) (- ($ :size)) (string/ascii-lower ($ :name))]
             :date |[(not ($ :dir)) (- ($ :time)) (string/ascii-lower ($ :name))]
             |[(not ($ :dir)) (string/ascii-lower ($ :name))]))
  (array/concat
    (if (= dir "/") @[] @[{:name ".." :path (parent-of dir) :dir true :up true}])
    (sort-by key all)))

(defn- line-of [buf e]
  (def fields (setting buf :file-fields))
  (string
    (if (get-in buf [:marks (e :path)]) "* " "")
    (e :name)
    (if (e :dir) "/" "")
    (cond
      (e :up) ""
      (e :dir) (let [n (length (or (try (filter |(or (setting buf :file-hidden)
                                                         (not (string/has-prefix? "." $)))
                                                   (os/dir (e :path)))
                                         ([_] nil))
                                   []))]
                 (if (index-of :size fields) (string ", " n (if (= n 1) " entry" " entries")) ""))
      (string (if (index-of :size fields) (string ", " (size-text (e :size))) "")
              (if (index-of :date fields) (string ", " (date-text (e :time))) "")))))

(defn list-folder
  "Show folder `dir` in `buf`, with the cursor on `on` (a path) if it's
  there, else on line `line`."
  [buf dir &opt on line]
  (def es (entries dir (setting buf :file-hidden) (setting buf :file-sort)))
  (put buf :directory dir)
  (put buf :items es)
  (put buf :lines (map |(n/utf8-decode (line-of buf $)) es))
  (put buf :modified false)
  (def i (or (and on (find-index |(= ($ :path) on) es)) line 0))
  (b/goto buf [(max 0 (min i (dec (length es)))) 0]))

(defn- relist [ed &opt on]
  (def buf (current ed))
  (list-folder buf (buf :directory) on (buf :line)))

(defn- entry-here [ed] (get-in (current ed) [:items ((current ed) :line)]))

(defn- targets
  "The marked entries, or the one under the cursor."
  [ed]
  (def buf (current ed))
  (def marked (filter |(get-in buf [:marks ($ :path)]) (buf :items)))
  (cond
    (not (empty? marked)) marked
    (and (entry-here ed) (not ((entry-here ed) :up))) @[(entry-here ed)]
    (error "nothing to act on")))

(defn- what [es] (if (= 1 (length es)) ((first es) :name) (string (length es) " entries")))

# ------------------------------------------------------------------
# Commands

(defn open-folder
  "Show the file manager on folder `dir`."
  [ed dir]
  (def dir (absolute dir))
  (unless (dir? dir) (error (string dir " isn't a folder")))
  (def old (find |(= ($ :name) "files") (ed :buffers)))
  (def buf (or old (add-buffer ed (b/new-buffer :name "files" :read-only true))))
  (put ed :buffer buf)
  (unless (= (buf :mode) :files)
    (set-major-mode ed buf :files)
    (put buf :marks @{})
    (put buf :activate (fn [ed e] (call-command ed :file-open))))
  (list-folder buf dir)
  buf)

(defcommand file-manager "List the files in the current buffer's folder." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (open-folder ed (or (buf :directory)
                      (when-let [f (buf :file)] (parent-of (absolute f)))
                      (os/cwd))))

(defcommand file-open "Open the file, or go into the folder, under the cursor." [ed]
  (def e (entry-here ed))
  (cond
    (nil? e) nil
    (e :dir) (let [buf (current ed) from (buf :directory)]
               (list-folder buf (e :path) (when (e :up) from)))
    (visit ed (e :path))))

(defcommand file-mark "Mark or unmark the entry under the cursor, and move on." [ed]
  (def e (entry-here ed))
  (when (and e (not (e :up)))
    (def marks ((current ed) :marks))
    (put marks (e :path) (if (marks (e :path)) nil true))
    (relist ed)
    (b/line-forward (current ed))))

(defcommand file-unmark-all "Unmark every entry." [ed]
  (table/clear ((current ed) :marks))
  (relist ed))

(defn- destination [ed verb es]
  (def buf (current ed))
  (def to (absolute (read-field ed (string verb " " (what es) " to:")
                                :tables (ed-setting ed :code-table)
                                :completer file-completer
                                :initial (string (buf :directory) "/")
                                :history :file-destination)))
  (cond
    (dir? to) (map |[$ (join-path to ($ :name))] es)
    (> (length es) 1) (error (string to " isn't a folder"))
    @[[(first es) to]]))

(defn- carry [ed verb f]
  (def es (targets ed))
  (def pairs (destination ed verb es))
  (each [e to] pairs
    (when (os/stat to)
      (unless (y-or-n? ed (string (base-name to) " is there; replace it?")) (cancelled))
      (remove-path to))
    (f (e :path) to))
  (table/clear ((current ed) :marks))
  (relist ed)
  (message ed (string (if (= f copy-path) "copied " "moved ") (what es))))

(defcommand file-copy "Copy the marked entries, or this one, to a folder or a new name." [ed]
  (carry ed "copy" copy-path))

(defcommand file-move "Move the marked entries, or this one, to a folder or a new name." [ed]
  (carry ed "move" move-path))

(defcommand file-rename "Rename the entry under the cursor." [ed]
  (def e (entry-here ed))
  (when (or (nil? e) (e :up)) (error "nothing to rename"))
  (def name (string/trim (read-field ed "rename to:" :tables (ed-setting ed :code-table)
                                     :initial (e :name))))
  (when (or (empty? name) (string/find "/" name)) (error "a name, without slashes"))
  (def to (join-path ((current ed) :directory) name))
  (when (os/stat to) (error (string name " is there already")))
  (move-path (e :path) to)
  (relist ed to))

(defcommand file-delete "Move the marked entries, or this one, to the trash." [ed]
  (def es (targets ed))
  (unless (y-or-n? ed (string "move " (what es) " to the trash?")) (cancelled))
  (each e es (trash (e :path)))
  (table/clear ((current ed) :marks))
  (relist ed)
  (message ed (string "trashed " (what es) "; restore-from-trash puts it back")))

(defcommand file-new-folder "Make a new folder here." [ed]
  (def name (string/trim (read-field ed "new folder:" :tables (ed-setting ed :code-table))))
  (when (or (empty? name) (string/find "/" name)) (error "a name, without slashes"))
  (def path (join-path ((current ed) :directory) name))
  (os/mkdir path)
  (relist ed path))

(defcommand file-sort "Sort by name, size or date, in turn." [ed]
  (def buf (current ed))
  (def order [:name :size :date])
  (def next (in order (% (inc (or (index-of (setting buf :file-sort) order) 0)) 3)))
  (set-local buf :file-sort next)
  (relist ed (get (entry-here ed) :path))
  (message ed (string "sorted by " next)))

(defcommand file-hidden "Show or hide hidden files." [ed]
  (def buf (current ed))
  (set-local buf :file-hidden (not (setting buf :file-hidden)))
  (relist ed (get (entry-here ed) :path))
  (message ed (if (setting buf :file-hidden) "hidden files shown" "hidden files hidden")))

(defcommand file-refresh "List the folder again." [ed]
  (relist ed (get (entry-here ed) :path)))

(defcommand restore-from-trash "List the trash; return puts an entry back where it was." [ed]
  (def idx (trash-index))
  (when (empty? idx) (error "the trash is empty"))
  (def names (sort-by |(- (get-in idx [$ :time] 0)) (keys idx)))
  (list-buffer ed "trash" names
               |(string (base-name (get-in idx [$ :path])) ", from " (parent-of (get-in idx [$ :path]))
                        ", " (date-text (get-in idx [$ :time])))
               (fn [ed name]
                 (def path (untrash name))
                 (unless (empty? (trash-index)) (call-command ed :restore-from-trash))
                 (message ed (string "restored " path)))))

(defcommand empty-trash "Delete everything in the trash, for good." [ed]
  (def idx (trash-index))
  (when (empty? idx) (error "the trash is empty"))
  (when (yes-or-no? ed (string "delete " (length idx) " entries in the trash for good?"))
    (each name (keys idx) (protect (remove-path (join-path (trash-dir) name))))
    (save-trash-index @{})
    (message ed "trash emptied")))

# ------------------------------------------------------------------
# The mode

(defn- where [ed buf]
  (def es (filter |(not ($ :up)) (get buf :items [])))
  (def folders (count |($ :dir) es))
  (def marked (count |(get-in buf [:marks ($ :path)]) es))
  (string/join
    (filter truthy?
            [(buf :directory)
             (string folders (if (= folders 1) " folder, " " folders, ")
                     (- (length es) folders) (if (= 1 (- (length es) folders)) " file" " files"))
             (when (> marked 0) (string marked " marked"))
             (string "sorted by " (setting buf :file-sort))])
    ", "))

(defn- letter [s] [:dots (cells/dots s)])

(defmode files "The file manager: a folder, one entry a line."
  :parent :list :title "Files"
  :info where
  :bindings {(letter "14") :file-copy           # c
             (letter "134") :file-move          # m
             (letter "1235") :file-rename       # r
             (letter "145") :file-delete        # d
             (letter "1345") :file-new-folder   # n
             (letter "1346") :file-mark         # x
             (letter "136") :file-unmark-all    # u
             (letter "234") :file-sort          # s
             (letter "125") :file-hidden        # h
             (letter "1245") :file-refresh})    # g
