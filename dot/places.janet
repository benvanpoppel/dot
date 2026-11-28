# dot/places.janet - places, bookmarks, and how far you've read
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

# Places: where you were in every file, bookmarks, and what you read
# or wrote lately.
#
# When you leave a file's buffer - switch away, close it, or quit - Dot
# remembers the cursor's place, and goes back to it when the file is
# opened again. That goes for documents in the viewer as much as for
# files you edit.
#
#   spc+j a     add a bookmark here
#   spc+j b     this file's bookmarks; return goes to one, d removes it
#   spc+f r     recent files, newest first, with how far through you
#               are; return opens one where you left it
#
# Everything is kept in ~/.dot.d/places.jdn, as data.

(import spork/path)
(import ./native :as n)
(import ./buffer :as b)
(import ./cells)
(import ./tables)
(import ./commands :prefix "")
(import ./files :as fm)

(defgroup known "Remembering where you were." :parent :dot)

(defsetting places/remember true
  "Whether Dot remembers where you were in each file and goes back there."
  :type :boolean :group :places)

(defsetting places/limit 300
  "How many files' places are kept; the oldest are forgotten first
  (never ones with bookmarks)."
  :type :number :group :places :check |(<= 10 $ 100000))

# ------------------------------------------------------------------
# The store

(defn file "The file remembered places are kept in." [] (string (dot-home) "/places.jdn"))

(def- state @{:file nil :places nil})

(defn known
  "Every remembered place: path -> @{:line :col :total :time :bookmarks}."
  []
  (def f (file))
  (unless (= f (state :file))
    (put state :file f)
    (put state :places
         (let [[ok v] (protect (parse (slurp f)))]
           (if (and ok (dictionary? v))
             (tabseq [[k p] :pairs v :when (and (string? k) (dictionary? p))]
               k (merge-into @{} p {:bookmarks (array ;(get p :bookmarks []))}))
             @{}))))
  (state :places))

(defn- save-places []
  (def all (known))
  # Forget the oldest beyond the limit.
  (def limit (setting nil :places/limit))
  (when (> (length all) limit)
    (def old (sort-by |(get-in all [$ :time] 0)
                      (filter |(empty? (get-in all [$ :bookmarks] [])) (keys all))))
    (each k (take (- (length all) limit) old) (put all k nil)))
  (def dir (dot-home))
  (unless (os/stat dir) (os/mkdir dir))
  (def out @"{\n")
  (each k (sort (keys all))
    (def p (all k))
    (buffer/push out (string/format " %j {:line %d :col %d :total %d :time %d :bookmarks %j}\n"
                                    k (p :line) (p :col) (get p :total 1) (get p :time 0)
                                    (tuple ;(map |(table/to-struct (merge-into @{} $)) (get p :bookmarks []))))))
  (buffer/push out "}\n")
  (spit (file) out))

(defn key-for
  "What a buffer's place is filed under: the path of its file, or of the
  document it shows. Nil for buffers that aren't a file."
  [buf]
  (if-let [source (get-in buf [:document :source])]
    # A document viewed is filed apart from the same file edited: the
    # lines aren't the same lines.
    (string "view:" (if (os/stat source) (os/realpath source) source))
    (when-let [path (buf :file)]
      (if (os/stat path) (os/realpath path) path))))

(defn- key-path "The file a place is for." [key]
  (if (string/has-prefix? "view:" key) (string/slice key 5) key))

# A buffer may be showing only some of its lines (a document with
# sections folded). Places are kept in terms of all of them.

(def- all-lines b/whole-lines)
(defn- line-here [buf] (b/whole-line buf))
(def- goto-place b/goto-whole)

(defn- resolve
  "Where a remembered [line col] is now. If the buffer has a different
  number of lines than when it was remembered (a document shown with
  other styles), the same way through."
  [buf place]
  (def lines (all-lines buf))
  (def total (length lines))
  (def line (if (or (= total (get place :total total)) (get-in buf [:document :loading]))
              (place :line)
              (math/floor (* total (/ (place :line) (max 1 (get place :total 1)))))))
  (def l (max 0 (min (dec total) line)))
  [l (min (get place :col 0) (length (in lines l)))])

(defn remember
  "Note where the cursor is in `buf`, if it shows a file."
  [ed buf]
  (when-let [key (key-for buf)]
    # Not a document still on its way to the place it was left at.
    (when (and (setting buf :places/remember) (not (buf :place-pending)) (os/stat (key-path key)))
      (def all (known))
      (unless (all key) (put all key @{:bookmarks @[]}))
      (def p (all key))
      (merge-into p {:line (line-here buf) :col (buf :col) :total (length (all-lines buf)) :time (os/time)})
      (protect (save-places)))))

(add-hook :leave-buffer remember)

(defn- go-back
  "Put the cursor where it was left in this file."
  [ed buf]
  (when-let [key (key-for buf)
             place (get (known) key)]
    (when (setting buf :places/remember)
      (defn there? [] (< (place :line) (length (all-lines buf))))
      (defn go [] (goto-place buf (resolve buf place)))
      (if (get-in buf [:document :loading])
        # A long document is still arriving: go when the place has, and
        # settle once it all has - unless you've moved in the meantime.
        (do
          (put buf :place-pending true)
          (var mine (b/point buf))
          (put buf :on-progress
               (fn [buf]
                 (def done (not (get-in buf [:document :loading])))
                 (if (deep= mine (b/point buf))
                   (when (or done (there?))
                     (go)
                     (set mine (b/point buf)))
                   (put buf :place-pending nil))
                 (when done
                   (put buf :place-pending nil)
                   (put buf :on-progress nil))))
          (when (there?) (go) (set mine (b/point buf))))
        (go)))))

(add-hook :after-visit go-back)

# ------------------------------------------------------------------
# Bookmarks

(defn- excerpt-list
  "A list buffer of lines from `buf`, in its own braille or print:
  `items` each have :line; return calls (activate ed item). `keys` are
  more keys for the list, as list-buffer takes."
  [ed name buf items activate &opt keys]
  (def lines (all-lines buf))
  (defn excerpt [it]
    (def l (max 0 (min (dec (length lines)) (it :line))))
    [l (array/slice (in lines l) 0 (min 80 (length (in lines l))))])
  (if (= :braille (b/source-format buf))
    (list-buffer ed name items (fn [_] "") activate :keys keys
                 :braille (fn [it] (last (excerpt it))))
    (list-buffer ed name items
                 (fn [it] (let [[l cells] (excerpt it)] (string "line " (inc l) ": " (n/utf8-encode cells))))
                 activate :keys keys)))

(defcommand places/add-bookmark "Bookmark this place in the file." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (def key (key-for buf))
  (unless key (error "bookmarks are for files; save this first"))
  (remember ed buf)
  (def p (get (known) key))
  (def marks (p :bookmarks))
  (if (find |(= ($ :line) (line-here buf)) marks)
    (message ed "already bookmarked")
    (do (array/push marks {:line (line-here buf) :col (buf :col) :total (length (all-lines buf))})
        (sort-by |($ :line) marks)
        (save-places)
        (message ed (string "bookmark " (length marks) " added")))))

(defcommand places/bookmarks "List this file's bookmarks; return goes to one, d removes it." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (def key (key-for buf))
  (def marks (and key (get-in (known) [key :bookmarks])))
  (when (or (nil? marks) (empty? marks)) (error "no bookmarks here; spc+j a adds one"))
  (def items (map |(merge $ {:line (first (resolve buf $))}) marks))
  (excerpt-list ed "bookmarks" buf items
                (fn [ed it]
                  (show-buffer ed buf)
                  (goto-place buf [(it :line) (min (get it :col 0) (length (in (all-lines buf) (it :line))))]))
                # d removes the bookmark under the cursor.
                {(letter "145")
                 (fn [ed it i]
                   (def list (current ed))
                   (array/remove marks i)
                   (remove-list-item list i)
                   (save-places)
                   (if (empty? marks)
                     (do (remove-buffer ed list) (message ed "no bookmarks left"))
                     (message ed "bookmark removed")))}))

# ------------------------------------------------------------------
# Recent files

(defcommand places/recent-files
  "List the files you've had open lately, newest first, with how far
  through each you were; return opens one where you left it." [ed]
  (commit-composition ed)
  (when-let [buf (current ed)] (remember ed buf))
  (def all (known))
  (def paths (sort-by |(- (get-in all [$ :time] 0)) (filter |(os/stat (key-path $)) (keys all))))
  (when (empty? paths) (error "no files yet"))
  (list-buffer ed "recent" paths
               (fn [p]
                 (def place (all p))
                 (def total (get place :total 1))
                 (string (path/basename (key-path p))
                         (if (> total 1)
                           (string ", " (math/round (* 100 (/ (place :line) (max 1 (dec total))))) " percent")
                           "")
                         ", " (fm/date-text (get place :time 0))))
               (fn [ed p]
                 # The buffer, if it's open; else open it.
                 (cond
                   (find |(= (key-for $) p) (ed :buffers))
                   (show-buffer ed (find |(= (key-for $) p) (ed :buffers)))
                   # A document opens in the viewer again.
                   (string/has-prefix? "view:" p) (do (ensure-mode :document) ((get-in modes [:document :open]) ed (key-path p)))
                   (visit ed p)))))

(register-application "recent files" :places/recent-files)

(bind (letter "1") :places/add-bookmark (global-keymap (chord "245")))        # spc+j a
(bind (letter "12") :places/bookmarks (global-keymap (chord "245")))          # spc+j b
(bind (letter "1235") :places/recent-files (global-keymap (chord "124")))     # spc+f r
