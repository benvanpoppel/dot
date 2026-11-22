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

(defgroup places "Remembering where you were." :parent :dot)

(defsetting places/remember true
  "Whether Dot remembers where you were in each file and goes back there."
  :type :boolean :group :places)

(defsetting places/limit 300
  "How many files' places are kept; the oldest are forgotten first
  (never ones with bookmarks)."
  :type :number :group :places :check |(<= 10 $ 100000))

# ------------------------------------------------------------------
# The store

(defn places-file "The file remembered places are kept in." [] (string (tables/config-dir) "/places.jdn"))

(def- state @{:file nil :places nil})

(defn places
  "Every remembered place: path -> @{:line :col :total :time :bookmarks}."
  []
  (def f (places-file))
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
  (def all (places))
  # Forget the oldest beyond the limit.
  (def limit (setting nil :places/limit))
  (when (> (length all) limit)
    (def old (sort-by |(get-in all [$ :time] 0)
                      (filter |(empty? (get-in all [$ :bookmarks] [])) (keys all))))
    (each k (take (- (length all) limit) old) (put all k nil)))
  (def dir (tables/config-dir))
  (unless (os/stat dir) (os/mkdir dir))
  (def out @"{\n")
  (each k (sort (keys all))
    (def p (all k))
    (buffer/push out (string/format " %j {:line %d :col %d :total %d :time %d :bookmarks %j}\n"
                                    k (p :line) (p :col) (get p :total 1) (get p :time 0)
                                    (tuple ;(map |(table/to-struct (merge-into @{} $)) (get p :bookmarks []))))))
  (buffer/push out "}\n")
  (spit (places-file) out))

(defn place-key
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
# sections folded). Places are kept in terms of all of them, through
# three things such a buffer provides: :true-line, :true-lines, :goto-true.

(defn- all-lines [buf] (if-let [f (buf :true-lines)] (f buf) (buf :lines)))
(defn- line-here [buf] (if-let [f (buf :true-line)] (f buf (buf :line)) (buf :line)))
(defn- goto-place [buf [l c]]
  (if-let [f (buf :goto-true)] (f buf l c) (b/goto buf [l c])))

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
  (when-let [key (place-key buf)]
    # Not a document still on its way to the place it was left at.
    (when (and (setting buf :places/remember) (not (buf :place-pending)) (os/stat (key-path key)))
      (def all (places))
      (unless (all key) (put all key @{:bookmarks @[]}))
      (def p (all key))
      (merge-into p {:line (line-here buf) :col (buf :col) :total (length (all-lines buf)) :time (os/time)})
      (protect (save-places)))))

(array/push leave-functions remember)

(defn- go-back
  "Put the cursor where it was left in this file."
  [ed buf]
  (when-let [key (place-key buf)
             place (get (places) key)]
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
  `items` each have :line; return calls (activate ed item)."
  [ed name buf items activate]
  (def list (list-buffer ed name items (fn [_] "") activate))
  (def braille (= :braille (b/source-format buf)))
  (when braille (set-local list :source-format :braille))
  (put list :lines
       (map (fn [it]
              (def lines (all-lines buf))
              (def l (max 0 (min (dec (length lines)) (it :line))))
              (def cells (array/slice (in lines l) 0 (min 80 (length (in lines l)))))
              (if braille
                cells
                (n/utf8-decode (string "line " (inc l) ": " (n/utf8-encode cells)))))
            items))
  list)

(defcommand places/add-bookmark "Bookmark this place in the file." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (def key (place-key buf))
  (unless key (error "bookmarks are for files; save this first"))
  (remember ed buf)
  (def p (get (places) key))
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
  (def key (place-key buf))
  (def marks (and key (get-in (places) [key :bookmarks])))
  (when (or (nil? marks) (empty? marks)) (error "no bookmarks here; spc+j a adds one"))
  (def items (map |(merge $ {:line (first (resolve buf $))}) marks))
  (def list
    (excerpt-list ed "bookmarks" buf items
                  (fn [ed it]
                    (put ed :buffer buf)
                    (goto-place buf [(it :line) (min (get it :col 0) (length (in (all-lines buf) (it :line))))]))))
  # d removes the bookmark under the cursor.
  (put list :key-handler
       (fn [ed ev]
         (when (and (= (ev :kind) :dots) (= (ev :dots) (cells/dots "145")))
           (fn [ed]
             (def i (list :line))
             (when (< i (length marks))
               (array/remove marks i)
               (array/remove (list :items) i)
               (array/remove (list :lines) i)
               (save-places)
               (if (empty? marks)
                 (do (remove-buffer ed list) (message ed "no bookmarks left"))
                 (do (b/goto list [(min i (dec (length marks))) 0])
                     (message ed "bookmark removed")))))))))

# ------------------------------------------------------------------
# Recent files

(defcommand places/recent-files
  "List the files you've had open lately, newest first, with how far
  through each you were; return opens one where you left it." [ed]
  (commit-composition ed)
  (when-let [buf (current ed)] (remember ed buf))
  (def all (places))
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
                   (find |(= (place-key $) p) (ed :buffers))
                   (put ed :buffer (find |(= (place-key $) p) (ed :buffers)))
                   # A document opens in the viewer again.
                   (string/has-prefix? "view:" p) (do (ensure-mode :document) ((get-in modes [:document :open]) ed (key-path p)))
                   (visit ed p)))))

(register-application "recent files" :places/recent-files)

(bind (letter "1") :places/add-bookmark (global-keymap (chord "245")))        # spc+j a
(bind (letter "12") :places/bookmarks (global-keymap (chord "245")))          # spc+j b
(bind (letter "1235") :places/recent-files (global-keymap (chord "124")))     # spc+f r
