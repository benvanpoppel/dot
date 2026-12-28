# dot/gutenberg.janet - find books at Project Gutenberg, and save them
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


# gutenberg on the spc+13478 menu, or gutenberg/find-books:
#
#   a or t   by author or by title, then some words of it
#
# The books that match are listed; return saves the one at the cursor, as
# an epub. Every word must be there, in any order, capitals and accents
# aside.
#
# Nothing you look for is sent anywhere. Gutenberg publishes its whole
# catalogue for programs to use; Dot keeps a copy in ~/.dot.d/gutenberg,
# searches that, and fetches it afresh when it's old. It and the books
# come from a mirror, as Gutenberg asks of programs.

(import spork/sh)
(import spork/path)
(import ./commands :prefix "")

(defgroup gutenberg "Project Gutenberg's books." :parent :dot)

(defsetting gutenberg/mirror "https://gutenberg.pglaf.org"
  "Where the catalogue and the books come from: a mirror of Project
  Gutenberg that has its cache folder."
  :type :string :group :gutenberg)

(defsetting gutenberg/languages "en"
  "The languages of the books listed, by their codes, separated by
  spaces: \"en fr\". Empty for every language."
  :type :string :group :gutenberg)

(defsetting gutenberg/folder "~"
  "The folder a book is saved in unless you say otherwise."
  :type :string :group :gutenberg)

(defsetting gutenberg/days 30
  "How many days old the catalogue may be before it's fetched again."
  :type :number :group :gutenberg)

(defn- store [] (string (paths/dot-home) "/gutenberg"))
(defn- catalogue-file [] (string (store) "/catalogue.tsv"))

# ------------------------------------------------------------------
# The catalogue

(def- accents
  (let [out @{}]
    (each [plain marked] [["a" "àáâãäåāăą"] ["c" "çćčĉ"] ["d" "ďđð"] ["e" "èéêëēęěė"] ["g" "ğĝģ"] ["h" "ĥ"]
                          ["i" "ìíîïīįı"] ["j" "ĵ"] ["l" "łĺľļ"] ["n" "ñńňņ"] ["o" "òóôõöøōő"] ["r" "řŕ"]
                          ["s" "śšşŝș"] ["t" "ťţț"] ["u" "ùúûüūůűŭ"] ["y" "ýÿ"] ["z" "źžż"]
                          ["a" "ÀÁÂÃÄÅĀĂĄ"] ["c" "ÇĆČĈ"] ["d" "ĎĐÐ"] ["e" "ÈÉÊËĒĘĚĖ"] ["i" "ÌÍÎÏĪĮİ"]
                          ["l" "ŁĹĽĻ"] ["n" "ÑŃŇŅ"] ["o" "ÒÓÔÕÖØŌŐ"] ["r" "ŘŔ"] ["s" "ŚŠŞŜȘ"] ["t" "ŤŢȚ"]
                          ["u" "ÙÚÛÜŪŮŰŬ"] ["y" "Ý"] ["z" "ŹŽŻ"] ["ae" "æÆ"] ["oe" "œŒ"] ["ss" "ß"]
                          ["'" "’‘"]]
      (each c (peg/match '(some (<- (+ (* (range "\xC0\xDF") 1) (* (range "\xE0\xEF") 2)))) marked)
        (put out c plain)))
    out))

(def- fold-peg
  (peg/compile ~{:wide (cmt (<- (+ (* (range "\xC0\xDF") 1) (* (range "\xE0\xEF") 2)))
                            ,(fn [c] (get accents c c)))
                 :main (% (any (+ :wide (<- 1))))}))

(defn fold
  "Text without capitals or accents, for comparing."
  [text]
  (def low (string/ascii-lower text))
  (if (peg/find '(range "\x80\xFF") low) (first (peg/match fold-peg low)) low))

# A field of the catalogue, and a record: to the end of a line that isn't
# within quotes.
(def- record-peg
  (peg/compile
    ~{:quoted (* `"` (% (any (+ (* `""` (constant `"`)) (<- (some (if-not `"` 1)))))) `"`)
      :plain (<- (any (if-not (set ",\r\n") 1)))
      :field (+ :quoted :plain)
      :main (* (group (* :field (any (* "," :field)))) (any "\r") (+ "\n" -1) ($))}))

(defn- one-line [text]
  (string/join (filter |(not (empty? $)) (string/split " " (string/trim
    (reduce (fn [t c] (string/replace-all c " " t)) text ["\r" "\n" "\t"])))) " "))

(defn convert
  "The lines kept of the catalogue, from its CSV: number, languages,
  authors and title, and the last two folded, with tabs between. Only
  texts: some of its works are recordings. Gives way to other things as
  it goes, if it can."
  [csv]
  (def out @"")
  (var at 0)
  (var k 0)
  (while (< at (length csv))
    (def m (or (peg/match record-peg csv at) (error "the catalogue isn't as expected")))
    (def [r next] m)
    (when (= next at) (break))
    (set at next)
    (when (and (>= (length r) 6) (= "Text" (in r 1)) (scan-number (in r 0)))
      (def title (one-line (in r 3)))
      (def authors (one-line (in r 5)))
      (buffer/push out (in r 0) "\t" (in r 4) "\t" authors "\t" title "\t" (fold authors) "\t" (fold title) "\n"))
    (when (= 0 (% (++ k) 500)) (ev/sleep 0)))
  out)

(defn- curl
  "Fetch `url` to a file. Nothing of yours goes with it."
  [url file secs]
  (def prog (or (program/which "curl") (error "can't find curl, to fetch books with; sudo apt install curl")))
  (def r (program/result [prog "--silent" "--show-error" "--fail" "--location" "--proto" "=https,file"
                          "--proto-redir" "=https" "--max-time" (string secs) "--output" file "--" url]))
  (= 0 (r :status)))

(defn- mirror [] (string/trimr (settings/setting nil :gutenberg/mirror) "/"))

(defn- fetch-catalogue []
  (sh/create-dirs (store))
  (def gz (string (store) "/catalogue-" (os/getpid) ".gz"))
  (defer (protect (os/rm gz))
    (unless (curl (string (mirror) "/cache/epub/feeds/pg_catalog.csv.gz") gz 300)
      (error "couldn't fetch Gutenberg's catalogue"))
    (def r (program/result ["gzip" "-dc" gz]))
    (unless (= 0 (r :status)) (error "Gutenberg's catalogue came damaged"))
    (def lines (convert (r :out)))
    (when (empty? lines) (error "Gutenberg's catalogue came empty"))
    (def new (string (catalogue-file) "." (os/getpid)))
    (spit new lines)
    (os/rename new (catalogue-file))))

(defn- age-days []
  (when-let [t (os/stat (catalogue-file) :modified)] (/ (- (os/time) t) 86400)))

(defn search
  "Books with every one of `words` in their author or title (`by`), in
  order of title: [{:id :authors :title}]."
  [by words]
  (def wanted (filter |(not (empty? $)) (string/split " " (fold (string/replace-all "," " " words)))))
  (def langs (filter |(not (empty? $)) (string/split " " (string/replace-all "," " " (settings/setting nil :gutenberg/languages)))))
  (def found @[])
  (unless (empty? wanted)
    (each line (string/split "\n" (slurp (catalogue-file)))
      # Cheaply, before the line is taken apart.
      (when (all |(string/find $ line) wanted)
        (def [id lang authors title fa ft] (string/split "\t" line))
        (def text (if (= by :author) fa ft))
        (when (and text (all |(string/find $ text) wanted)
                   (or (empty? langs)
                       (some |(index-of $ langs) (string/split "; " lang))))
          (array/push found {:id id :authors authors :title title :key ft})))))
  (sort-by |[($ :key) (scan-number ($ :id))] found))

# ------------------------------------------------------------------
# Saving one

(defn- printable [text] (string/from-bytes ;(map |(if (or (< $ 32) (= $ 127)) 32 $) (string/bytes text))))

(defn author-text
  "Authors as they're spoken of: the dates, and what a name's initials
  stand for, left out."
  [authors]
  (string/join
    (map (fn [a]
           (def name (first (string/split " [" a)))
           (def parts (filter |(not (peg/match '(* (any (+ (range "09") (set "-? ") "BCE" "." "ca" "active")) -1) $))
                              (string/split ", " (string/trim name))))
           (def short (map |(string/trim (first (string/split " (" $))) parts))
           (string/join short ", "))
         (filter |(not (empty? $)) (string/split "; " authors)))
    "; "))

(defn file-name
  "A name for a book's file: its title, without what a name can't have,
  cut at a word if it's very long."
  [title]
  (def clean (string/from-bytes ;(map |(if (or (< $ 32) (index-of $ (string/bytes "/\\:*?\"<>|"))) 32 $)
                                      (string/bytes title))))
  (def words (filter |(not (empty? $)) (string/split " " clean)))
  (def out @"")
  (each w words
    (when (and (> (length out) 0) (> (+ (length out) (length w)) 90)) (break))
    (unless (empty? out) (buffer/push out " "))
    (buffer/push out w))
  (def name (string/trim (string out) ". "))
  (if (empty? name) "book" name))

(defn- free-path [base]
  (var out (string base ".epub"))
  (var k 2)
  (while (os/lstat out) (set out (string base " " k ".epub")) (++ k))
  out)

(defn- epub? [file]
  (def [ok head] (protect (with [f (file/open file :rb)] (file/read f 2))))
  (and ok head (= "PK" (string head))))

(defn- fetch-book
  "Fetch book `id` to `file`: the epub with pictures if there is one."
  [id file]
  (def got
    (find (fn [kind]
            (and (curl (string (mirror) "/cache/epub/" id "/pg" id kind) file 300) (epub? file)))
          ["-images-3.epub" "-images.epub" ".epub"]))
  (unless got
    (protect (os/rm file))
    (error "Gutenberg has no epub of that, or it couldn't be fetched")))

(defn- save-book [book]
  (def folder (string/trimr (paths/expand-home (settings/setting nil :gutenberg/folder)) "/"))
  (def start (paths/short-home (free-path (string folder "/" (file-name (book :title))))))
  (def typed (paths/typed (prompts/read-field "save as:" :tables (settings/current :code-table) :initial start
                                     :completer paths/completer :history :file)))
  (when (empty? typed) (command/abandon))
  (def to (paths/absolute (if (= :directory (os/stat typed :mode))
                      (free-path (string (string/trimr typed "/") "/" (file-name (book :title))))
                      typed)))
  (unless (= :directory (os/stat (path/dirname to) :mode))
    (error (string "no folder " (paths/short-home (path/dirname to)))))
  (when (= :directory (os/stat to :mode)) (error (string (paths/short-home to) " is a folder")))
  (when (and (os/lstat to) (not (prompts/y-or-n? (string (path/basename to) " is there; replace it?")))) (command/abandon))
  (message (string "fetching " (printable (book :title))))
  (def part (string to "." (os/getpid) ".part"))
  (ev/spawn
    (def [ok err] (protect (do (fetch-book (book :id) part) (os/rename part to))))
    (unless ok (protect (os/rm part)))
    (editor/post (fn [] (if ok (message (string "saved " (paths/short-home to))) (error-message (string err)))))))

# ------------------------------------------------------------------
# Finding one

(defn- line-for [book]
  (def by (author-text (book :authors)))
  (printable (string (book :title) (if (empty? by) "" (string ", by " by)))))

(defn- show [by words]
  (def found (search by words))
  (if (empty? found)
    (message (string "nothing at Gutenberg by that " (if (= by :author) "author" "title")))
    (do
      (list/open "gutenberg" found line-for save-book)
      (message (string (length found) (if (= 1 (length found)) " book" " books"))))))

(defcommand find-books
  "Find books at Project Gutenberg, by author (a) or title (t); return in
  the list saves one." []
  (editor/commit-composition)
  (def by (prompts/choose "gutenberg: a author, t title" [{:text "a author" :value :author} {:text "t title" :value :title}]
               :at -1 :keys {(key/letter "1") :author (key/letter "2345") :title}))
  (def words (string/trim (prompts/read-field (string by ":") :history (keyword "gutenberg-" by))))
  (when (empty? words) (command/abandon))
  (def age (age-days))
  (defn refresh-catalogue [then]
    (ev/spawn
      (def [ok err] (protect (fetch-catalogue)))
      (editor/post (fn [] (if ok (then) (error-message (string err)))))))
  (if age
    (do
      (show by words)
      # Out of date is good enough for now; a newer one for next time.
      (when (> age (settings/setting nil :gutenberg/days))
        (ev/spawn (protect (fetch-catalogue)))))
    (do
      (message "fetching Gutenberg's catalogue, this first time")
      (refresh-catalogue (fn [] (show by words))))))

(defcommand refresh "Fetch Gutenberg's catalogue again now." []
  (message "fetching Gutenberg's catalogue")
  (ev/spawn
    (def [ok err] (protect (fetch-catalogue)))
    (editor/post (fn [] (if ok (message "Gutenberg's catalogue is up to date") (error-message (string err)))))))

(apps/register "gutenberg" :gutenberg/find-books)
