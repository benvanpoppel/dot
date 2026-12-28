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
#   tags/build-file          make one for a file or a folder
#   tags/goto-definition          ask for a name and go to its definition
#   tags/goto-this-definition     go to the definition of the name at the cursor
#   tags/set-local-table     the table this buffer uses
#   tags/set-global-table    the table every other buffer uses
#   tags/return   back to where you were before going to one
#
# spc+j d is tags/goto-definition, spc+j ⣙ (d with 78, the thing at the
# cursor) tags/goto-this-definition, spc+j backspace
# (dot 7) tags/return, as backspace goes back elsewhere.
#
# A tags table is a file named tags, in the format ctags writes.
# tags/build-file has Universal Ctags make it (the setting
# ctags-program; Debian's and Raspberry Pi OS's package universal-ctags),
# so every language ctags knows has tags; Janet, which it doesn't, it is
# taught here: def, defn, defmacro, var, defcommand and every other
# def... or var... form at the start of a line. Made for a folder, the table covers the files in it, and
# with yes to the question those in the folders inside too, except
# hidden ones and build. Made for a file, only that file's definitions
# are replaced: in the table in use if the file is under its folder,
# else in a table in the file's own folder.
#
# The table used is the setting tags-table: the buffer's own value,
# else the global one. A folder's .dot file can set it too.

(import spork/path)
(import ./native)
(import ./buffer)
(import ./commands :prefix "")

(defgroup tags "Tags tables: where things are defined." :parent :dot)

(defsetting tags-table nil
  "The tags file tags/goto-definition and tags/goto-this-definition use. A
  buffer's own value (tags/set-local-table) comes before the global one
  (tags/set-global-table)."
  :type :string :nullable true :permanent true :safe true :group :tags)

(defsetting ctags-program "ctags"
  "The program tags/build-file runs: Universal Ctags (sudo apt install
  universal-ctags), a name on your PATH or a full path."
  :type :string :group :tags)

# ------------------------------------------------------------------
# Finding definitions, by ctags

(def- janet-options
  "Janet, for ctags: each top-level def... or var... form, by kind."
  ["--langdef=Janet" "--map-Janet=+.janet"
   "--kinddef-Janet=f,function,functions" "--kinddef-Janet=m,macro,macros"
   "--kinddef-Janet=v,variable,variables" "--kinddef-Janet=c,command,commands"
   "--kinddef-Janet=d,definition,definitions"
   `--regex-Janet=/^\((defn-?)[ \t]+([^][ \t()"]+)/\2/f/{exclusive}`
   `--regex-Janet=/^\((defmacro-?)[ \t]+([^][ \t()"]+)/\2/m/{exclusive}`
   `--regex-Janet=/^\((def-?|var-?)[ \t]+([^][ \t()"]+)/\2/v/{exclusive}`
   `--regex-Janet=/^\((defcommand)[ \t]+([^][ \t()"]+)/\2/c/{exclusive}`
   `--regex-Janet=/^\((def[a-z-]*|var[a-z-]*)[ \t]+([^][ \t()"]+)/\2/d/`])

(defn ctags-lines
  "The tags lines ctags writes for `names` (files, relative to `base`),
  or with `deep` for everything under `base` but hidden folders and
  build. Kinds by name (function, macro ...), each line's number too."
  [prog base names deep]
  (def args [prog "-f" "-" "--fields=+nK" "--extras=-{anonymous}"
             "--exclude=.*" "--exclude=build" ;janet-options
             ;(if deep ["-R"] names)])
  (def [ok proc] (protect (os/spawn args :p {:cd base :out :pipe :err :pipe})))
  (unless ok
    (error (string "tags/build-file needs " prog ": sudo apt install universal-ctags,"
                   " or set ctags-program")))
  (def out (:read (proc :out) :all))
  (def err (:read (proc :err) :all))
  (def code (os/proc-wait proc))
  (unless (= code 0)
    (error (string prog ": " (string/trim (string (or err "failed"))))))
  (filter |(and (not (empty? $)) (not (string/has-prefix? "!_" $)))
          (string/split "\n" (string (or out "")))))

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
  "Write the tags ctags (`prog`) finds into the tags file `out`: for
  `files`, or with `deep` everything under out's folder. With
  `keep-others`, what it already says about other files stays. Returns
  [definitions files], how many of each were written."
  [prog out files deep keep-others]
  (def base (paths/folder-of (path/abspath out)))
  (def rels (map |(path/relpath base (path/abspath $)) files))
  (def mine (tabseq [f :in rels] f true))
  (def lines @[])
  (when (and keep-others (os/stat out))
    (each line (string/split "\n" (slurp out))
      (when-let [f (entry-file line)]
        (unless (mine f) (array/push lines line)))))
  (def found (ctags-lines prog base rels deep))
  (array/concat lines found)
  (sort lines)
  (spit out (string header (string/join lines "\n") (if (empty? lines) "" "\n")))
  [(length found) (length (distinct (map entry-file found)))])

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
    # The address runs to the field ending ;" (a pattern may hold a tab);
    # then the kind, and fields like line:12
    (def k (or (find-index |(string/find ";\"" $) fields 2) (dec (length fields))))
    (def address (string/join (slice fields 2 (inc k)) "\t"))
    (def address (if-let [q (string/find ";\"" address)] (string/slice address 0 q) address))
    (def extras (slice fields (inc k)))
    (def kind (find |(not (string/find ":" $)) extras))
    (def line-field (find |(string/has-prefix? "line:" $) extras))
    (def hint (when line-field (scan-number (string/slice line-field 5))))
    (def where (if-let [l (scan-number address)]
                 {:line (dec l)}
                 (when (string/has-prefix? "/" address)
                   {:pattern (unescape-pattern address) :line (when hint (dec hint))})))
    (when where
      (merge {:name name :file (path/join base file) :kind kind} where))))

(def- loaded "Tags tables read: path -> {:stamp :names}." @{})

(defn read-tags
  "Tags file `file` as a table: name -> array of places."
  [file]
  (def st (os/stat file))
  (unless st (error (string "no tags file " (paths/short-home file))))
  (def stamp [(st :modified) (st :size)])
  (def known (loaded file))
  (if (and known (deep= stamp (known :stamp)))
    (known :names)
    (do
      (def base (paths/folder-of file))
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
  (def a (paths/absolute p))
  (if (= :directory (os/stat a :mode)) (path/join a "tags") a))

(defn- current-table []
  (or (settings/setting (buffer/current) :tags-table)
      (error "no tags table: tags/build-file makes one, tags/set-global-table chooses one")))

# ------------------------------------------------------------------
# Going to a definition

(defn- line-index
  "Which line of `buf` a place is at."
  [buf place]
  (def total (length (buf :lines)))
  (if-let [p (place :pattern)]
    (let [hit? (fn [cps]
                 (def l (native/utf8-encode cps))
                 (cond
                   (and (p :anchored) (p :whole)) (= l (p :text))
                   (p :anchored) (string/has-prefix? (p :text) l)
                   (string/find (p :text) l)))
          hint (place :line)]
      # The line ctags gave, if it still holds the pattern, else the first
      # that does
      (or (when (and hint (< hint total) (hit? (in (buf :lines) hint))) hint)
          (find-index hit? (buf :lines))
          (error (string (place :name) " is no longer where the tags table says; build it again"))))
    (do
      (when (>= (place :line) total)
        (error (string (place :name) " is past the end of " (buf :name) "; build the tags table again")))
      (place :line))))

(def- trail-limit "How many places tags/return can go back through." 100)

(defn- go-to [place]
  (def ed (editor))
  (def file (paths/absolute (place :file)))
  (unless (os/stat file) (error (string (paths/short-home file) " isn't there any more")))
  (def from (buffer/current))
  (def buf (buffer/for-file file))
  (def l (line-index buf place))
  # Where you were, for return-from-definition.
  (unless (ed :definition-trail) (put ed :definition-trail @[]))
  (def trail (ed :definition-trail))
  (array/push trail {:buffer from :file (when-let [f (from :file)] (paths/absolute f)) :point (buffer/point from)})
  (when (> (length trail) trail-limit) (array/remove trail 0))
  (buffer/show buf)
  (def text (native/utf8-encode (buffer/line-at buf l)))
  # On the name itself, if the line has it.
  (def col (if-let [k (string/find (place :name) text)]
             (length (native/utf8-decode (string/slice text 0 k)))
             0))
  # No message: the display shows the jump.
  (buffer/goto buf [l col]))

(defcommand tags/return
  "Go back to where you were before the last tags/goto-definition or
  tags/goto-this-definition; again, to where you were before that." []
  (def ed (editor))
  (editor/commit-composition)
  (def trail (get ed :definition-trail @[]))
  (when (empty? trail) (error "no definition to come back from"))
  (def {:buffer buf :file file :point at} (array/pop trail))
  (def back (cond
              (index-of buf (editor/buffers)) buf
              # Its buffer was closed: open the file again.
              (and file (os/stat file)) (buffer/for-file file)
              (error "the buffer you came from is gone")))
  (buffer/show back)
  (buffer/goto back [(min (in at 0) (dec (length (back :lines)))) (in at 1)])
  (buffer/clamp-point back))

(defn- place-text [p]
  (string (path/basename (p :file)) " " (or (p :kind) "")
          (if (p :line) (string " line " (inc (p :line))) "")))

(defn- go-to-one [name places]
  (go-to (if (= 1 (length places))
              (first places)
              (prompts/choose (string name ", which?")
                      (map |{:text (place-text $) :value $ :selectable true}
                           (sort-by |[($ :file) (get $ :line 0)] (array ;places)))))))

(defn- lookup
  "The places `name` is defined in `names`: exactly, else after any
  module prefix (buffer/goto finds goto), else nil."
  [names name]
  (def bare (if (string/has-prefix? ":" name) (string/slice name 1) name))
  (or (names bare)
      (when-let [k (last (string/find-all "/" bare))]
        (names (string/slice bare (inc k))))))

(defcommand tags/goto-definition
  "Ask for a name, completing from the tags table, and go to where it is
  defined. If it's defined in several places, a menu asks which." []
  (def names (read-tags (current-table)))
  (def name (string/trim (prompts/read-string "definition:" (settings/current :code-table)
                                      (fn [_] (keys names)))))
  (when (empty? name) (command/abandon))
  (go-to-one name (or (lookup names name) (error (string "no definition of " name " in the tags table")))))

(defn- name-char-for [buf]
  (if (index-of :janet (settings/mode-chain (buf :mode)))
    (fn [c] (not (or (<= c 32) (index-of c (string/bytes "()[]{}\"'`@~,;|")))))
    (fn [c] (or (<= 97 c 122) (<= 65 c 90) (<= 48 c 57) (= c 95)))))

(defn name-at
  "The name under or just before the cursor in `buf`, or nil."
  [buf]
  (def line (buffer/line-at buf (buf :line)))
  (def ok? (name-char-for buf))
  (var a (buf :col))
  (var z (buf :col))
  (while (and (> a 0) (ok? (in line (dec a)))) (-- a))
  (while (and (< z (length line)) (ok? (in line z))) (++ z))
  (when (< a z) (native/utf8-encode (array/slice line a z))))

(defcommand tags/goto-this-definition
  "Go to where the name at the cursor is defined, as the tags table
  says. A Janet name with a module prefix, buffer/goto, finds goto if
  buffer/goto itself isn't there, and a keyword, :open-file, finds the
  command open-file." []
  (editor/commit-composition)
  (def name (or (name-at (buffer/current)) (error "no name at the cursor")))
  (def names (read-tags (current-table)))
  (go-to-one name (or (lookup names name) (error (string "no definition of " name " in the tags table")))))

# ------------------------------------------------------------------
# Making and choosing tables

(defcommand tags/build-file
  "Make a tags table, a file named tags, of the definitions in a file or
  folder. For a folder it asks whether to take in the folders inside;
  the table goes in that folder and covers just what was read. For a
  file, only that file's definitions are replaced: in the table in use
  if the file is in its folder or one inside it, else in a table in
  the file's own folder. It becomes the global table
  if there isn't one yet."
  [(p :file "tags for")]
  (def target (paths/absolute p))
  (def mode (os/stat target :mode))
  (unless mode (error (string (paths/short-home target) " isn't there")))
  (def folder? (= mode :directory))
  (def deep (and folder? (prompts/y-or-n? "the folders inside too?")))
  # A file goes into the table in use if it's in that table's folder
  # or one inside it, else into a table in its own folder.
  (def in-use (settings/setting (buffer/current) :tags-table))
  (def out (cond
             folder? (path/join target "tags")
             (and in-use (string/has-prefix? (string (paths/folder-of (paths/absolute in-use)) "/") target))
             (paths/absolute in-use)
             (path/join (paths/folder-of target) "tags")))
  # A folder alone: its own files, not hidden ones (ctags skips what
  # it can't read); with the folders inside, ctags walks them itself
  (def files (cond
               deep @[]
               folder? (seq [name :in (sort (os/dir target))
                             :let [f (path/join target name)]
                             :when (and (not (string/has-prefix? "." name)) (= :file (os/stat f :mode)))]
                         f)
               [target]))
  (def [count nfiles] (write-tags (settings/setting (buffer/current) :ctags-program) out files deep (not folder?)))
  (def global? (nil? (settings/setting nil :tags-table)))
  (when global? (settings/set-global :tags-table out))
  (message (string count " definitions from " nfiles (if (= 1 nfiles) " file" " files")
                      " in " (paths/short-home out) (if global? ", now the global tags table" ""))))

(defn- check-table [p]
  (def file (tags-file-of p))
  (unless (os/stat file) (error (string "no tags file " (paths/short-home file))))
  (read-tags file)
  file)

(defcommand tags/set-local-table
  "Choose the tags table this buffer uses: a tags file, or a folder
  with one. Other buffers keep the global one." [(p :file "tags table")]
  (def file (check-table p))
  (settings/set-local (buffer/current) :tags-table file)
  (message (string "this buffer uses " (paths/short-home file))))

(defcommand tags/set-global-table
  "Choose the tags table every buffer uses unless it has its own: a tags
  file, or a folder with one." [(p :file "tags table")]
  (def file (check-table p))
  (settings/set-global :tags-table file)
  (message (string "tags table " (paths/short-home file))))
