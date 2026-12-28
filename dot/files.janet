# dot/files.janet - the file manager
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
# spc+s finds a name. spc+i spc+i says where you are and how much is here.
# restore-from-trash and empty-trash look after the trash, in
# ~/.dot.d/trash.

(import spork/sh)
(import spork/path)
(import ./native)
(import ./buffer)
(import ./tables)
(import ./cells)
(import ./commands :prefix "")

(defgroup files "The file manager." :parent :dot)

(defsetting files/fields [:size :date]
  "What each line shows after the name: size, date changed."
  :type :set :choices [:size :date] :group :files :safe true)

(defsetting files/sort :name
  "How the file manager sorts: by name, size (largest first) or date
  (newest first). Folders always come first."
  :type :choice :choices [:name :size :date] :group :files :safe true)

(defsetting files/hidden? false
  "Whether the file manager shows hidden files (names starting with a dot)."
  :type :boolean :group :files :safe true)

# ------------------------------------------------------------------
# Paths

(defn dir? "Whether path `p` is a folder." [p] (= :directory (os/stat p :mode)))

# ------------------------------------------------------------------
# Copying, moving, deleting

(defn move-path
  "Move a file or folder, copying across filesystems if need be."
  [from to]
  (unless (first (protect (os/rename from to)))
    (sh/copy from to)
    (sh/rm from)))

# ------------------------------------------------------------------
# The trash

(defn trash-dir "Where deleted files go: trash/ in your Dot folder." [] (string (paths/dot-home) "/trash"))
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
  (sh/create-dirs dir)
  (def idx (trash-index))
  (var name (string (os/time) "-" (path/basename path)))
  (var k 1)
  (while (or (idx name) (os/stat (path/join dir name)))
    (set name (string (os/time) "-" k "-" (path/basename path)))
    (++ k))
  (move-path path (path/join dir name))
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
  (move-path (path/join (trash-dir) name) (entry :path))
  (put idx name nil)
  (save-trash-index idx)
  (entry :path))

# ------------------------------------------------------------------
# Lines

(defn size-text "A size in bytes, said briefly: 300 bytes, 3 k, 2 m." [n]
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
                 :let [path (path/join dir name) st (os/stat path)]
                 :when st]
             {:name name :path path :dir (= (st :mode) :directory)
              :size (st :size) :time (st :modified)}))
  (def key (case sort-by-what
             :size |[(not ($ :dir)) (- ($ :size)) (string/ascii-lower ($ :name))]
             :date |[(not ($ :dir)) (- ($ :time)) (string/ascii-lower ($ :name))]
             |[(not ($ :dir)) (string/ascii-lower ($ :name))]))
  (array/concat
    (if (= dir "/") @[] @[{:name ".." :path (paths/folder-of dir) :dir true :up true}])
    (sort-by key all)))

(defn- line-of [buf e]
  (def fields (settings/setting buf :files/fields))
  (string
    (if (get-in buf [:marks (e :path)]) "* " "")
    (e :name)
    (if (e :dir) "/" "")
    (cond
      (e :up) ""
      (e :dir) (let [n (length (or (try (filter |(or (settings/setting buf :files/hidden?)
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
  (def es (entries dir (settings/setting buf :files/hidden?) (settings/setting buf :files/sort)))
  (put buf :directory dir)
  # Named for its folder, so moving between buffers says where it is.
  (put buf :name (string "files: " (cond (= dir "/") "/"
                                         (= dir (os/getenv "HOME")) "~"
                                         (path/basename dir))))
  (put buf :items es)
  (put buf :lines (map |(native/utf8-decode (line-of buf $)) es))
  (put buf :modified false)
  (def i (or (and on (find-index |(= ($ :path) on) es)) line 0))
  (buffer/goto buf [(max 0 (min i (dec (length es)))) 0]))

(defn relist "List the folder again, keeping the cursor on entry `on` if given." [&opt on]
  (def buf (buffer/current))
  (list-folder buf (buf :directory) on (buf :line)))

(defn entry-here "The entry on the cursor's line in the file manager." [] (get-in (buffer/current) [:items ((buffer/current) :line)]))

(defn targets
  "The marked entries, or the one under the cursor."
  []
  (def buf (buffer/current))
  (def marked (filter |(get-in buf [:marks ($ :path)]) (buf :items)))
  (cond
    (not (empty? marked)) marked
    (and (entry-here) (not ((entry-here) :up))) @[(entry-here)]
    (error "nothing to act on")))

(defn what "How to name some entries in a message: the one's name, or how many." [es] (if (= 1 (length es)) ((first es) :name) (string (length es) " entries")))

# ------------------------------------------------------------------
# Commands

(defn open-folder
  "Show the file manager on folder `dir`."
  [dir]
  (def dir (paths/absolute dir))
  (unless (dir? dir) (error (string dir " isn't a folder")))
  (def old (find |(= ($ :mode) :files) (editor/buffers)))
  (def buf (or old (buffer/add (buffer/make :name "files" :read-only true))))
  (buffer/show buf)
  (unless (= (buf :mode) :files)
    (modes/set-major buf :files)
    (put buf :marks @{})
    (put buf :activate (fn [e] (call-command :files/visit))))
  (list-folder buf dir)
  buf)


(defcommand files/open "List the files in the current buffer's folder." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (open-folder (or (buf :directory)
                   (when-let [f (buf :file)] (paths/folder-of (paths/absolute f)))
                   (os/cwd))))

(defcommand files/visit "Open the file, or go into the folder, under the cursor." []
  (def e (entry-here))
  (cond
    (nil? e) nil
    (e :dir) (let [buf (buffer/current) from (buf :directory)]
               (list-folder buf (e :path) (when (e :up) from)))
    (buffer/visit (e :path))))

(defcommand files/up "Go up to the parent folder, the cursor on the one you were in." []
  (def buf (buffer/current))
  (def from (buf :directory))
  (def parent (paths/folder-of from))
  (if (or (= parent from) (empty? parent))
    (error "this is the top folder")
    (list-folder buf parent from)))

(defcommand files/mark "Mark or unmark the entry under the cursor, and move on." []
  (def e (entry-here))
  (when (and e (not (e :up)))
    (def marks ((buffer/current) :marks))
    (put marks (e :path) (if (marks (e :path)) nil true))
    (relist)
    (buffer/line-forward (buffer/current))))

(defcommand files/unmark-all "Unmark every entry." []
  (table/clear ((buffer/current) :marks))
  (relist))

(defn- destination [verb es]
  (def buf (buffer/current))
  (def to (paths/absolute (prompts/read-field (string verb " " (what es) " to:")
                             :tables (settings/current :code-table)
                             :completer paths/completer
                             :initial (string (buf :directory) "/")
                             :history :file-destination)))
  (cond
    (dir? to) (map |[$ (path/join to ($ :name))] es)
    (> (length es) 1) (error (string to " isn't a folder"))
    @[[(first es) to]]))

(defn- carry [verb f]
  (def es (targets))
  (def pairs (destination verb es))
  (each [e to] pairs
    (when (os/stat to)
      (unless (prompts/y-or-n? (string (path/basename to) " is there; replace it?")) (command/abandon))
      (sh/rm to))
    (f (e :path) to))
  (table/clear ((buffer/current) :marks))
  (relist)
  (message (string (if (= f sh/copy) "copied " "moved ") (what es))))

(defcommand files/copy "Copy the marked entries, or this one, to a folder or a new name." []
  (carry "copy" sh/copy))

(defcommand files/move "Move the marked entries, or this one, to a folder or a new name." []
  (carry "move" move-path))

(defcommand files/rename "Rename the entry under the cursor." []
  (def e (entry-here))
  (when (or (nil? e) (e :up)) (error "nothing to rename"))
  (def name (string/trim (prompts/read-field "rename to:" :tables (settings/current :code-table)
                                  :initial (e :name))))
  (when (or (empty? name) (string/find "/" name)) (error "a name, without slashes"))
  (def to (path/join ((buffer/current) :directory) name))
  (when (os/stat to) (error (string name " is there already")))
  (move-path (e :path) to)
  (relist to))

(defcommand files/delete "Move the marked entries, or this one, to the trash." []
  (def es (targets))
  (unless (prompts/y-or-n? (string "move " (what es) " to the trash?")) (command/abandon))
  (each e es (trash (e :path)))
  (table/clear ((buffer/current) :marks))
  (relist)
  (message (string "trashed " (what es) "; restore-from-trash puts it back")))

(defcommand files/new-folder "Make a new folder here." []
  (def name (string/trim (prompts/read-field "new folder:" :tables (settings/current :code-table))))
  (when (or (empty? name) (string/find "/" name)) (error "a name, without slashes"))
  (def path (path/join ((buffer/current) :directory) name))
  (os/mkdir path)
  (relist path))

(defcommand files/set-sort "Sort by name, size or date, in turn." []
  (def buf (buffer/current))
  (def order [:name :size :date])
  (def next (in order (% (inc (or (index-of (settings/setting buf :files/sort) order) 0)) 3)))
  (settings/set-local buf :files/sort next)
  (relist (get (entry-here) :path))
  (message (string "sorted by " next)))

(defcommand files/toggle-hidden "Show or hide hidden files." []
  (def buf (buffer/current))
  (settings/set-local buf :files/hidden? (not (settings/setting buf :files/hidden?)))
  (relist (get (entry-here) :path))
  (message (if (settings/setting buf :files/hidden?) "hidden files shown" "hidden files hidden")))

(defcommand files/refresh "List the folder again." []
  (relist (get (entry-here) :path)))

(defcommand files/restore-from-trash "List the trash; return puts an entry back where it was." []
  (def idx (trash-index))
  (when (empty? idx) (error "the trash is empty"))
  (def names (sort-by |(- (get-in idx [$ :time] 0)) (keys idx)))
  (list/open "trash" names
            |(string (path/basename (get-in idx [$ :path])) ", from " (paths/folder-of (get-in idx [$ :path]))
                     ", " (date-text (get-in idx [$ :time])))
            (fn [name]
              (def path (untrash name))
              (unless (empty? (trash-index)) (call-command :files/restore-from-trash))
              (message (string "restored " path)))))

(defcommand files/empty-trash "Delete everything in the trash, for good." []
  (def idx (trash-index))
  (when (empty? idx) (error "the trash is empty"))
  (when (prompts/yes-or-no? (string "delete " (length idx) " entries in the trash for good?"))
    (each name (keys idx) (protect (sh/rm (path/join (trash-dir) name))))
    (save-trash-index @{})
    (message "trash emptied")))

# ------------------------------------------------------------------
# The mode

(defn- where [buf]
  (def es (filter |(not ($ :up)) (get buf :items [])))
  (def folders (count |($ :dir) es))
  (def marked (count |(get-in buf [:marks ($ :path)]) es))
  (string/join
    (filter truthy?
            [(buf :directory)
             (string folders (if (= folders 1) " folder, " " folders, ")
                     (- (length es) folders) (if (= 1 (- (length es) folders)) " file" " files"))
             (when (> marked 0) (string marked " marked"))
             (string "sorted by " (settings/setting buf :files/sort))])
    ", "))

(defmode files "The file manager: a folder, one entry a line."
  :parent :list :title "Files"
  :open open-folder
  :info where
  :bindings {(key/letter "7") :files/up              # backspace
             (key/chord "7") :files/up
             (key/letter "14") :files/copy           # c
             (key/letter "134") :files/move          # m
             (key/letter "1235") :files/rename       # r
             (key/letter "145") :files/delete        # d
             (key/letter "1345") :files/new-folder   # n
             (key/letter "1346") :files/mark         # x
             (key/letter "136") :files/unmark-all    # u
             (key/letter "234") :files/set-sort          # s
             (key/letter "125") :files/toggle-hidden        # h
             (key/letter "1245") :files/refresh})    # g
