# dot/tags.janet - tags tables: finding where things are defined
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

# Tags tables: where each top-level definition in some source is.
#
#   build-tags-file          make one for a file or a folder
#   goto-definition          ask for a name and go to its definition
#   goto-this-definition     go to the definition of the name at the cursor
#   set-local-tags-table     the table this buffer uses
#   set-global-tags-table    the table every other buffer uses
#   return-from-definition   back to where you were before going to one
#
# spc+j d is goto-definition, spc+j ⣙ (d with 78, the thing at the
# cursor) goto-this-definition, spc+j backspace
# (dot 7) return-from-definition, as backspace goes back elsewhere.
#
# A tags table is a file named tags, in the format ctags writes, so
# one made by ctags works too. build-tags-file reads Janet (def, defn,
# defmacro, var and every other def... or var... form at the start of a
# line) and C (functions, #defines, structs, enums, unions and
# typedefs). Made for a folder, the table covers the files in it, and
# with yes to the question those in the folders inside too, except
# hidden ones and build. Made for a file, only that file's definitions
# are replaced: in the table in use if the file is under its folder,
# else in a table in the file's own folder.
#
# The table used is the setting tags-table: the buffer's own value,
# else the global one. A folder's .dot file can set it too.

(import spork/path)
(import ./native :as n)
(import ./buffer :as b)
(import ./commands :prefix "")

(defgroup tags "Tags tables: where things are defined." :parent :dot)

(defsetting tags-table nil
  "The tags file goto-definition and goto-this-definition use. A
  buffer's own value (set-local-tags-table) comes before the global one
  (set-global-tags-table)."
  :type :string :nullable true :permanent true :safe true :group :tags)

# ------------------------------------------------------------------
# Finding definitions

(def- languages
  "The languages read, by file name ending."
  {".janet" :janet ".c" :c ".h" :c})

(defn- language-of [file]
  (some (fn [[ending lang]] (when (string/has-suffix? ending file) lang)) (pairs languages)))

(def- janet-definition
  (peg/compile
    ~{:name-char (if-not (set " \t\r\n()[]{}\"'`@~,;|") 1)
      :main (* "(" (<- (* (+ "def" "var") (any :name-char)))
               (some (set " \t")) (<- (* (if-not (set ":[{") :name-char) (any :name-char))))}))

(defn janet-definitions
  "The definitions in Janet source `lines`: [name line-index kind]. Only
  forms at the start of a line count, as top-level ones are."
  [lines]
  (def out @[])
  (eachp [i line] lines
    (when-let [[kind name] (peg/match janet-definition line)]
      (array/push out [name i kind])))
  out)

(def- c-words
  "C's keywords that can come before ( and aren't names being defined."
  {"if" true "while" true "for" true "switch" true "return" true "sizeof" true
   "do" true "else" true "case" true "goto" true "typeof" true "__attribute__" true})

(def- c-define (peg/compile ~(* "#" (any (set " \t")) "define" (some (set " \t"))
                                 (<- (* (range "az" "AZ" "__") (any (range "az" "AZ" "09" "__")))))))
(def- c-tagged (peg/compile ~(* (? (* "typedef" (some (set " \t"))))
                                 (+ "struct" "enum" "union") (some (set " \t"))
                                 (<- (* (range "az" "AZ" "__") (any (range "az" "AZ" "09" "__"))))
                                 (any (set " \t")) (+ "{" -1))))
(def- c-ident (peg/compile ~(any (+ (<- (* (range "az" "AZ" "__") (any (range "az" "AZ" "09" "__")))) 1))))

(defn- last-ident [text] (last (or (peg/match c-ident text) [])))

(defn- c-function
  "The name of the function defined from line `i`, or nil: a line at the
  left margin with a name and (, whose declaration reaches { before ;."
  [lines i]
  (def line (in lines i))
  (def paren (string/find "(" line))
  (when (and paren
             (peg/match ~(range "az" "AZ" "__") line)
             (not (string/find "=" (string/slice line 0 paren))))
    (def name (last-ident (string/slice line 0 paren)))
    (when (and name (not (c-words name)) (not (string/has-prefix? "typedef" line)))
      # Look on, over arguments spread across lines, for { or ;.
      (var found nil)
      (var j i)
      (var from paren)
      (while (and (nil? found) (< j (min (length lines) (+ i 12))))
        (def l (in lines j))
        (def brace (string/find "{" l from))
        (def semi (string/find ";" l from))
        (cond
          (and brace (or (nil? semi) (< brace semi))) (set found :function)
          semi (set found :declaration))
        (++ j)
        (set from 0))
      (when (= found :function)
        # A macro that defines a function, as Janet's JANET_FN(cfun_x, ...)
        # does, is named by its first argument.
        (def first-arg (peg/match ~(* (any (set " \t")) (<- (* (range "az" "AZ" "__") (any (range "az" "AZ" "09" "__"))))
                                      (any (set " \t")) (+ "," -1))
                                  line (inc paren)))
        (if (and first-arg (peg/match ~(* (some (range "AZ" "09" "__")) -1) name))
          (first first-arg)
          name)))))

(defn c-definitions
  "The definitions in C source `lines`: [name line-index kind]."
  [lines]
  (def out @[])
  (eachp [i line] lines
    (cond
      (when-let [[name] (peg/match c-define line)]
        (array/push out [name i "define"]))
      nil
      (when-let [[name] (peg/match c-tagged line)]
        (array/push out [name i "type"]))
      nil
      # The end of a typedef: } name;
      (when-let [[name] (peg/match ~(* "}" (any (set " \t"))
                                       (<- (* (range "az" "AZ" "__") (any (range "az" "AZ" "09" "__"))))
                                       (any (set " \t")) ";") line)]
        (array/push out [name i "type"]))
      nil
      (and (string/has-prefix? "typedef" line) (string/has-suffix? ";" (string/trimr line))
           (not (string/find "{" line)))
      (when-let [name (if (string/find "(*" line)
                        # A function pointer: typedef int (*name)(...);
                        (last-ident (get (string/split ")" (get (string/split "(*" line) 1 "")) 0))
                        (last-ident (string/slice line 0 (string/find ";" line))))]
        (array/push out [name i "type"]))
      (when-let [name (c-function lines i)]
        (array/push out [name i "function"]))))
  out)

(defn definitions-in
  "The definitions in `file`: [name line-index kind], or none if its
  language isn't one read."
  [file]
  (def lines (string/split "\n" (slurp file)))
  (case (language-of file)
    :janet (janet-definitions lines)
    :c (c-definitions lines)
    @[]))

(defn- source-files
  "The source files in `folder`, and with `deep` in the folders inside
  (not hidden ones, not build, not through links)."
  [folder deep]
  (def out @[])
  (defn walk [dir]
    (each name (sort (os/dir dir))
      (def p (path/join dir name))
      (def mode (os/lstat p :mode))
      (cond
        (and (= mode :file) (language-of name)) (array/push out p)
        (and deep (= mode :directory) (not (string/has-prefix? "." name)) (not= name "build"))
        (walk p))))
  (walk folder)
  out)

# ------------------------------------------------------------------
# Tags files
#
# Each line is name, file (from the tags file's folder), and where:
# a line number or ctags' /^line$/ search, then ;" and the kind.

(def- header
  "!_TAG_FILE_FORMAT\t2\t/extended format/\n!_TAG_FILE_SORTED\t1\t/0=unsorted, 1=sorted/\n!_TAG_PROGRAM_NAME\tDot\t//\n")

(defn- entry-file
  "The file a tags line is about (as written there), or nil for a header."
  [line]
  (unless (or (empty? line) (string/has-prefix? "!_" line))
    (get (string/split "\t" line) 1)))

(defn write-tags
  "Write the tags for `files` into the tags file `out`. With `keep-others`,
  what it already says about other files stays. Returns how many
  definitions were written."
  [out files keep-others]
  (def base (folder-of (path/abspath out)))
  (def mine (tabseq [f :in files] (path/relpath base (path/abspath f)) true))
  (def lines @[])
  (when (and keep-others (os/stat out))
    (each line (string/split "\n" (slurp out))
      (when-let [f (entry-file line)]
        (unless (mine f) (array/push lines line)))))
  (var count 0)
  (each f files
    (def rel (path/relpath base (path/abspath f)))
    (each [name i kind] (definitions-in f)
      (++ count)
      (array/push lines (string name "\t" rel "\t" (inc i) ";\"\t" kind))))
  (sort lines)
  (spit out (string header (string/join lines "\n") (if (empty? lines) "" "\n")))
  count)

(defn- unescape-pattern
  "The line a ctags /^...$/ search looks for."
  [p]
  (def body (string/slice p 1 (if (string/has-suffix? "/" p) -2 -1)))
  (def anchored (string/has-prefix? "^" body))
  (def body (if anchored (string/slice body 1) body))
  (def whole (and (string/has-suffix? "$" body) (not (string/has-suffix? "\\$" body))))
  (def body (if whole (string/slice body 0 -2) body))
  {:text (string (peg/replace-all ~(* "\\" (<- 1)) (fn [_ c] c) body)) :whole whole :anchored anchored})

(defn- parse-entry [base line]
  (def fields (string/split "\t" line))
  (when (>= (length fields) 3)
    (def [name file] fields)
    (def address (string/join (slice fields 2) "\t"))
    # The address ends where ;" starts the extra fields.
    (def address (if-let [k (string/find ";\"" address)] (string/slice address 0 k) address))
    (def kind (when (> (length fields) 3) (last fields)))
    (def where (if-let [l (scan-number address)]
                 {:line (dec l)}
                 (when (string/has-prefix? "/" address) {:pattern (unescape-pattern address)})))
    (when where
      (merge {:name name :file (path/join base file) :kind kind} where))))

(def- loaded "Tags tables read: path -> {:stamp :names}." @{})

(defn read-tags
  "Tags file `file` as a table: name -> array of places."
  [file]
  (def st (os/stat file))
  (unless st (error (string "no tags file " (short-home file))))
  (def stamp [(st :modified) (st :size)])
  (def known (loaded file))
  (if (and known (deep= stamp (known :stamp)))
    (known :names)
    (do
      (def base (folder-of file))
      (def names @{})
      (each line (string/split "\n" (slurp file))
        (unless (or (empty? line) (string/has-prefix? "!_" line))
          (when-let [e (parse-entry base line)]
            (unless (names (e :name)) (put names (e :name) @[]))
            (array/push (names (e :name)) e))))
      (put loaded file {:stamp stamp :names names})
      names)))

(defn- tags-file-of
  "The tags file meant by `p`: itself, or tags in it if it's a folder."
  [p]
  (def a (absolute p))
  (if (= :directory (os/stat a :mode)) (path/join a "tags") a))

(defn- current-table [ed]
  (or (setting (current ed) :tags-table)
      (error "no tags table: build-tags-file makes one, set-global-tags-table chooses one")))

# ------------------------------------------------------------------
# Going to a definition

(defn- buffer-for
  "The buffer showing `file`, opening it if none is."
  [ed file]
  (or (find |(when-let [f ($ :file)] (= file (absolute f))) (ed :buffers))
      (do (visit ed file) (current ed))))

(defn- line-index
  "Which line of `buf` a place is at."
  [buf place]
  (def total (length (buf :lines)))
  (if-let [p (place :pattern)]
    (or (find-index (fn [cps]
                      (def l (n/utf8-encode cps))
                      (cond
                        (and (p :anchored) (p :whole)) (= l (p :text))
                        (p :anchored) (string/has-prefix? (p :text) l)
                        (string/find (p :text) l)))
                    (buf :lines))
        (error (string (place :name) " is no longer where the tags table says; build it again")))
    (do
      (when (>= (place :line) total)
        (error (string (place :name) " is past the end of " (buf :name) "; build the tags table again")))
      (place :line))))

(def- trail-limit "How many places return-from-definition can go back through." 100)

(defn- go-to [ed place]
  (def file (absolute (place :file)))
  (unless (os/stat file) (error (string (short-home file) " isn't there any more")))
  (def from (current ed))
  (def buf (buffer-for ed file))
  (def l (line-index buf place))
  # Where you were, for return-from-definition.
  (unless (ed :definition-trail) (put ed :definition-trail @[]))
  (def trail (ed :definition-trail))
  (array/push trail {:buffer from :file (when-let [f (from :file)] (absolute f)) :point (b/point from)})
  (when (> (length trail) trail-limit) (array/remove trail 0))
  (show-buffer ed buf)
  (def text (n/utf8-encode (b/line-at buf l)))
  # On the name itself, if the line has it.
  (def col (if-let [k (string/find (place :name) text)]
             (length (n/utf8-decode (string/slice text 0 k)))
             0))
  (b/goto buf [l col])
  (message ed (string (place :name) ": " (buf :name) " line " (inc l))))

(defcommand return-from-definition
  "Go back to where you were before the last goto-definition or
  goto-this-definition; again, to where you were before that." [ed]
  (commit-composition)
  (def trail (get ed :definition-trail @[]))
  (when (empty? trail) (error "no definition to come back from"))
  (def {:buffer buf :file file :point at} (array/pop trail))
  (def back (cond
              (index-of buf (ed :buffers)) buf
              # Its buffer was closed: open the file again.
              (and file (os/stat file)) (buffer-for ed file)
              (error "the buffer you came from is gone")))
  (show-buffer ed back)
  (b/goto back [(min (in at 0) (dec (length (back :lines)))) (in at 1)])
  (b/clamp-point back)
  (message ed (string "back in " (back :name) " line " (inc (back :line)))))

(defn- place-text [p]
  (string (path/basename (p :file)) " " (or (p :kind) "")
          (if (p :line) (string " line " (inc (p :line))) "")))

(defn- go-to-one [ed name places]
  (go-to ed (if (= 1 (length places))
              (first places)
              (choose ed (string name ", which?")
                      (map |{:text (place-text $) :value $ :selectable true}
                           (sort-by |[($ :file) (get $ :line 0)] (array ;places)))))))

(defn- lookup
  "The places `name` is defined in `names`: exactly, else after any
  module prefix (b/goto finds goto), else nil."
  [names name]
  (def bare (if (string/has-prefix? ":" name) (string/slice name 1) name))
  (or (names bare)
      (when-let [k (last (string/find-all "/" bare))]
        (names (string/slice bare (inc k))))))

(defcommand goto-definition
  "Ask for a name, completing from the tags table, and go to where it is
  defined. If it's defined in several places, a menu asks which." [ed]
  (def names (read-tags (current-table ed)))
  (def name (string/trim (read-string ed "definition:" (ed-setting ed :code-table)
                                      (fn [_] (keys names)))))
  (when (empty? name) (cancelled))
  (go-to-one ed name (or (lookup names name) (error (string "no definition of " name " in the tags table")))))

(defn- name-char-for [buf]
  (if (index-of :janet (mode-chain (buf :mode)))
    (fn [c] (not (or (<= c 32) (index-of c (string/bytes "()[]{}\"'`@~,;|")))))
    (fn [c] (or (<= 97 c 122) (<= 65 c 90) (<= 48 c 57) (= c 95)))))

(defn name-at
  "The name under or just before the cursor in `buf`, or nil."
  [buf]
  (def line (b/line-at buf (buf :line)))
  (def ok? (name-char-for buf))
  (var a (buf :col))
  (var z (buf :col))
  (while (and (> a 0) (ok? (in line (dec a)))) (-- a))
  (while (and (< z (length line)) (ok? (in line z))) (++ z))
  (when (< a z) (n/utf8-encode (array/slice line a z))))

(defcommand goto-this-definition
  "Go to where the name at the cursor is defined, as the tags table
  says. A Janet name with a module prefix, b/goto, finds goto if
  b/goto itself isn't there, and a keyword, :open-file, finds the
  command open-file." [ed]
  (commit-composition)
  (def name (or (name-at (current ed)) (error "no name at the cursor")))
  (def names (read-tags (current-table ed)))
  (go-to-one ed name (or (lookup names name) (error (string "no definition of " name " in the tags table")))))

# ------------------------------------------------------------------
# Making and choosing tables

(defcommand build-tags-file
  "Make a tags table, a file named tags, of the definitions in a file or
  folder. For a folder it asks whether to take in the folders inside;
  the table goes in that folder and covers just what was read. For a
  file, only that file's definitions are replaced: in the table in use
  if the file is in its folder or one inside it, else in a table in
  the file's own folder. It becomes the global table
  if there isn't one yet."
  [ed (p :file "tags for")]
  (def target (absolute p))
  (def mode (os/stat target :mode))
  (unless mode (error (string (short-home target) " isn't there")))
  (def folder? (= mode :directory))
  (unless (or folder? (language-of target))
    (error "tags are read from Janet and C files only"))
  (def deep (and folder? (y-or-n? ed "the folders inside too?")))
  # A file goes into the table in use if it's in that table's folder
  # or one inside it, else into a table in its own folder.
  (def in-use (setting (current ed) :tags-table))
  (def out (cond
             folder? (path/join target "tags")
             (and in-use (string/has-prefix? (string (folder-of (absolute in-use)) "/") target))
             (absolute in-use)
             (path/join (folder-of target) "tags")))
  (def files (if folder? (source-files target deep) [target]))
  (def count (write-tags out files (not folder?)))
  (def global? (nil? (setting nil :tags-table)))
  (when global? (set-global :tags-table out))
  (message ed (string count " definitions from " (length files) (if (= 1 (length files)) " file" " files")
                      " in " (short-home out) (if global? ", now the global tags table" ""))))

(defn- check-table [p]
  (def file (tags-file-of p))
  (unless (os/stat file) (error (string "no tags file " (short-home file))))
  (read-tags file)
  file)

(defcommand set-local-tags-table
  "Choose the tags table this buffer uses: a tags file, or a folder
  with one. Other buffers keep the global one." [ed (p :file "tags table")]
  (def file (check-table p))
  (set-local (current ed) :tags-table file)
  (message ed (string "this buffer uses " (short-home file))))

(defcommand set-global-tags-table
  "Choose the tags table every buffer uses unless it has its own: a tags
  file, or a folder with one." [ed (p :file "tags table")]
  (def file (check-table p))
  (set-global :tags-table file)
  (message ed (string "tags table " (short-home file))))
