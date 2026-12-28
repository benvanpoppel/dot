# dot/manuals.janet - the system's documentation: man pages and info manuals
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

# `man` shows a manual page, formatted by man itself with lines so long
# that each paragraph is one line, which the display then wraps.
# `info` reads GNU info manuals itself (no info program is needed): it
# splits the file into its nodes and shows one at a time.
#
# Both are read-only, and alike: return follows the reference under the
# cursor, n and p go to the next and previous reference, spc+35 and
# spc+26 to the next and previous heading, backspace back.

(import spork/sh)
(import ./native)
(import ./buffer)
(import ./cells)
(import ./commands :prefix "")

(defn- line-text [buf l] (native/utf8-encode (buffer/line-at buf l)))

(defn- word-here
  "The name under the cursor: letters, digits and _ . : + -, with a
  (section) after it if there is one."
  [buf]
  (def cps (buffer/line-at buf (buf :line)))
  (def c (min (last (buffer/point buf)) (length cps)))
  (defn name-char? [cp] (or (<= 97 cp 122) (<= 65 cp 90) (<= 48 cp 57) (index-of cp [95 46 58 43 45])))
  (var from c)
  (while (and (> from 0) (name-char? (in cps (dec from)))) (-- from))
  (var to c)
  (while (and (< to (length cps)) (name-char? (in cps to))) (++ to))
  (string/trim (native/utf8-encode (array/slice cps from to)) ".:-"))

(defn- move-to-line
  "Go to the next (dir 1) or previous line after this one for which
  (keep? l) is true, or say `none`."
  [buf dir keep? none]
  (var l (+ (buf :line) dir))
  (while (and (>= l 0) (< l (buffer/line-count buf)) (not (keep? l))) (+= l dir))
  (if (and (>= l 0) (< l (buffer/line-count buf)))
    (buffer/goto buf [l 0])
    (error none)))

(defn- show-page
  "Show `text` in the read-only buffer `name` in `mode`, replacing what
  it had, and give it `fields`."
  [name mode text fields]
  (def old (find |(= ($ :name) name) (editor/buffers)))
  (def buf (buffer/make :name name :mode mode :read-only true :text text))
  (when old (buffer/remove old))
  (merge-into buf fields)
  (buffer/add buf)
  buf)

# ------------------------------------------------------------------
# References: [start end target] in a line, by a peg capturing each with
# its position.

(defn- refs-in
  "Each reference `grammar` finds in `text`: [from to target]."
  [grammar text]
  (or (peg/match ~(any (+ (/ (* ($) ,grammar ($)) ,(fn [a t z] [a z t])) 1)) text) @[]))

(defn- ref-at
  "The reference on line `l` under column `c`, else the first on the line."
  [refs-of buf]
  (def rs (refs-of (line-text buf (buf :line))))
  (def c (last (buffer/point buf)))
  (or (find (fn [[a z]] (and (<= a c) (< c z))) rs) (first rs)))

(defn- move-ref
  "Go to the next (dir 1) or previous reference."
  [buf refs-of dir]
  (def [l0 c0] (buffer/point buf))
  (defn on-line [l] (map first (refs-of (line-text buf l))))
  (def here (if (> dir 0) (find |(> $ c0) (on-line l0)) (last (filter |(< $ c0) (on-line l0)))))
  (if here
    (buffer/goto buf [l0 here])
    (do
      (var l (+ l0 dir))
      (while (and (>= l 0) (< l (buffer/line-count buf)) (empty? (on-line l))) (+= l dir))
      (unless (and (>= l 0) (< l (buffer/line-count buf)))
        (error (if (> dir 0) "no more references" "no reference before this")))
      (buffer/goto buf [l (if (> dir 0) (first (on-line l)) (last (on-line l)))]))))

# Byte columns are what the pegs give; the buffer counts characters. They
# agree for ASCII, which references are; a line with other characters
# before a reference is found by line, not column.
(defn- byte->char [text i] (length (native/utf8-decode (string/slice text 0 (min i (length text))))))

# ------------------------------------------------------------------
# Man pages

(def- man-folders ["/usr/share/man" "/usr/local/share/man"])

(var- man-names nil)
(defn- all-man-names []
  (unless man-names
    (def names @{})
    (each top man-folders
      (when (= :directory (os/stat top :mode))
        (each d (os/dir top)
          (when (and (string/has-prefix? "man" d) (= :directory (os/stat (string top "/" d) :mode)))
            (each f (os/dir (string top "/" d))
              (def base (string/replace ".gz" "" f))
              (def dot (last (string/find-all "." base)))
              (put names (if dot (string/slice base 0 dot) base) true))))))
    (set man-names (sort (keys names))))
  man-names)

(defn- man-completer [text] (filter |(string/has-prefix? text $) (all-man-names)))

(def- man-ref
  ~(* (<- (* (+ (range "az" "AZ" "09") "_") (any (+ (range "az" "AZ" "09") (set "_.:+-")))))
      "(" (<- (* (range "19") (any (range "az")))) ")"))

(defn- man-refs [text]
  (map (fn [[a z [name sec]]] [(byte->char text a) (byte->char text z) (string sec " " name)])
       (refs-in ~(/ ,man-ref ,(fn [& c] c)) text)))

(defn- tidy-man
  "Man's output made for a braille display: the outer indent gone,
  deeper ones two cells a step, the header's and footer's runs of blanks
  one. Returns [text heading-lines]."
  [text]
  (def heads @[])
  (def out @[])
  (each line (string/split "\n" (string/trimr text))
    (def t (string/trimr line))
    (def ind (- (length t) (length (string/triml t))))
    (when (and (not (empty? t)) (< ind 7) (not (empty? out)))
      (array/push heads (length out)))
    (array/push out
                (if (< ind 7)
                  (string/triml (peg/replace-all ~(at-least 3 " ") " " t))
                  (string (string/repeat "  " (div (- ind 4) 7)) (string/triml t)))))
  # The last line is the footer, not a heading.
  (when (= (last heads) (dec (length out))) (array/pop heads))
  [(string/join out "\n") heads])

(defn- man-page
  "Show the manual page for `topic`: a name, a name and section (\"3
  printf\", \"printf(3)\", \"printf.3\")."
  [topic]
  (def topic (string/trim topic))
  (def args (if-let [[name sec] (peg/match ~(* (<- (some (if-not "(" 1))) "(" (<- (some (if-not ")" 1))) ")" -1) topic)]
              [sec name]
              (string/split " " topic)))
  (def res (sh/exec-slurp-all "env" "MANWIDTH=2000" "MAN_KEEP_FORMATTING=" "man" "--" ;(filter |(not (empty? $)) args)))
  (when (empty? (string/trim (res :out)))
    (error (let [e (string/trim (res :err))] (if (empty? e) (string "no manual entry for " topic) (first (string/split "\n" e))))))
  (def [text heads] (tidy-man (res :out)))
  (def buf (show-page (string "man " topic) :man text {:headings heads}))
  (message (string "man " topic)))

(defcommand help/man
  "Show a manual page: a name (ls), or a section then a name (3 printf).
  spc+45 completes the name." []
  (editor/commit-composition)
  (def here (let [w (word-here (buffer/current))] (when (not (empty? w)) w)))
  (def topic (string/trim (prompts/read-field "man:" :tables (settings/current :code-table) :initial here
                                      :completer man-completer :history :man)))
  (when (empty? topic) (command/abandon))
  (man-page topic))

(defcommand man/follow "Show the page named under the cursor (ls(1))." []
  (def buf (buffer/current))
  (def r (ref-at man-refs buf))
  (unless r (error "no reference here"))
  (man-page (in r 2)))

(defcommand man/next-reference "Go to the next reference to another page." []
  (move-ref (buffer/current) man-refs 1))
(defcommand man/previous-reference "Go to the previous reference to another page." []
  (move-ref (buffer/current) man-refs -1))

(def- man-syntax
  {:move-heading (fn [dir]
                   (def buf (buffer/current))
                   (def hs (or (buf :headings) []))
                   (move-to-line buf dir |(index-of $ hs)
                                 (if (> dir 0) "no more headings" "no heading before this")))})

(defmode man "A manual page." :parent :text :title "Man"
  :settings {:wrap :lines}
  :syntax man-syntax
  :bindings {[:dots (cells/dots "8")] :man/follow
             (key/chord "8") :man/follow
             (key/letter "1345") :man/next-reference         # n
             (key/letter "1234") :man/previous-reference     # p
             (key/letter "7") :buffer/previous               # backspace
             (key/chord "35") :cursor/next-heading
             (key/chord "26") :cursor/previous-heading})

# ------------------------------------------------------------------
# Info manuals

(defn- info-folders []
  (distinct [;(filter |(not (empty? $)) (string/split ":" (or (os/getenv "INFOPATH") "")))
             "/usr/share/info" "/usr/local/share/info"]))

(defn- info-file
  "The path of manual `name`'s main file, or nil."
  [name]
  (def name (string/ascii-lower name))
  (some (fn [d] (find os/stat (map |(string d "/" name $) [".info.gz" ".info" ".gz" "" ".info.xz"])))
        (info-folders)))

(defn- read-file [path]
  (cond
    (string/has-suffix? ".gz" path) ((sh/exec-slurp-all "gzip" "-dc" path) :out)
    (string/has-suffix? ".xz" path) ((sh/exec-slurp-all "xz" "-dc" path) :out)
    (slurp path)))

(def- header-field
  ~(* (<- (+ "File" "Node" "Next" "Prev" "Up")) ":" (any " ")
      (<- (any (if-not (+ (* (? ",") (any (set " \t")) (+ "File" "Node" "Next" "Prev" "Up") ":") "\t" "\n") 1)))
      (any (set ", \t"))))

(defn- parse-node [chunk]
  (def chunk (string/replace-all "\x7f" "" (string/triml chunk "\n")))
  (when (string/has-prefix? "File:" chunk)
    (def nl (or (string/find "\n" chunk) (length chunk)))
    (def fields (peg/match ~(some (/ ,header-field ,(fn [k v] [(keyword (string/ascii-lower k)) (string/trim v)]))) (string/slice chunk 0 nl)))
    (when fields
      (def node (from-pairs fields))
      (put node :text (string/slice chunk (min (length chunk) (inc nl))))
      node)))

(def- manuals @{})

(defn- all-manual-files []
  (seq [d :in (info-folders) :when (= :directory (os/stat d :mode))
        f :in (sort (os/dir d))
        :when (and (not (string/has-prefix? "dir" f))
                   (not (peg/match ~(* (thru "-") (some (range "09")) (? (* "." (some 1))) -1) f))
                   (or (string/find ".info" f) (string/has-suffix? ".gz" f)))]
    (string d "/" f)))

(defn- directory
  "The directory of manuals, made from the entries each manual gives
  for it, by section: (dir)Top. Debian leaves its own dir file empty."
  []
  (def sections @{})
  (each path (all-manual-files)
    (def text (read-file path))
    (def section (or (first (peg/match ~(thru (* "INFO-DIR-SECTION " (<- (to "\n")))) text)) "Other"))
    (each block (peg/match ~(any (thru (* "START-INFO-DIR-ENTRY\n" (<- (to "END-INFO-DIR-ENTRY"))))) text)
      (each line (string/split "\n" block)
        (when (string/has-prefix? "* " line)
          (array/push (or (sections section) (let [a @[]] (put sections section a) a))
                      (string (peg/replace-all ~(at-least 2 " ") " " (string/trimr line))))))))
  (def out @["The manuals on this computer, by section."])
  (each sec (sort (keys sections))
    (array/push out "" sec (string/repeat "*" (length sec)) "" ;(sort-by string/ascii-lower (distinct (sections sec)))))
  (def m {:name "dir" :first "Top"
          :nodes @{"Top" @{:node "Top" :file "dir" :text (string/join out "\n")}}})
  (put manuals "dir" m)
  m)

(defn- load-manual
  "Manual `name`: {:name :nodes {name node} :first}, read once."
  [name]
  (def key (string/ascii-lower name))
  (or (manuals key)
      (when (= key "dir") (directory))
      (let [path (or (info-file key) (error (string "no info manual " name)))
            main (read-file path)
            dir (string/slice path 0 (inc (last (string/find-all "/" path))))
            # A big manual is in pieces, listed in its Indirect: table.
            indirect (peg/match ~(* (thru "\x1fIndirect:\n") (some (* (<- (to ":")) ":" (thru "\n")))) main)
            texts (if indirect
                    (map |(read-file (or (find os/stat (map (fn [x] (string dir $ x)) ["" ".gz" ".xz"]))
                                         (error (string "missing part of the manual: " $))))
                         indirect)
                    [main])
            nodes @{}
            order @[]]
        (each t texts
          (each chunk (string/split "\x1f" t)
            (when-let [node (parse-node chunk)]
              (when (node :node)
                (put nodes (node :node) node)
                (array/push order (node :node))))))
        (when (empty? order) (error (string name " has no nodes Dot can read")))
        (def m {:name key :nodes nodes :first (if (nodes "Top") "Top" (first order))})
        (put manuals key m)
        m)))

(defn- find-node [m name]
  (def nodes (m :nodes))
  (or (nodes name)
      (let [low (string/ascii-lower name)]
        (some |(when (= low (string/ascii-lower $)) (nodes $)) (keys nodes)))))

(defn- split-target
  "\"(file)node\" -> [file node]; \"node\" -> [nil node]."
  [t]
  (if-let [[f nd] (peg/match ~(* "(" (<- (to ")")) ")" (<- (any 1))) (string/trim t))]
    [f (if (empty? (string/trim nd)) "Top" (string/trim nd))]
    [nil (string/trim t)]))

(defn- info-refs [text]
  (def line-start? (fn [a] (or (= a 0) (= (get text (dec a)) 10))))
  (def found @[])
  (var i 0)
  (while (< i (length text))
    (def at-note (or (string/has-prefix? "*Note" (string/slice text i (min (length text) (+ i 5))))
                     (string/has-prefix? "*note" (string/slice text i (min (length text) (+ i 5))))))
    (def at-item (and (line-start? i) (string/has-prefix? "* " (string/slice text i (min (length text) (+ i 2))))
                      (not (string/has-prefix? "* Menu:" (string/slice text i)))))
    (if-let [m (and (or at-note at-item)
                    (peg/match ~(* (+ (* (+ "*Note" "*note") (some " ")) "* ")
                                   (+ (* (<- (some (if-not (+ ":" "\n") 1))) "::" ($))
                                      (* (<- (some (if-not (+ ":" "\n") 1))) ":" (any " ")
                                         (<- (* (? (* "(" (to ")") ")")) (any (if-not (set ".,\t\n") 1))))
                                         ($))))
                               text i))]
      (let [[lbl t z] (if (= 3 (length m)) m [(in m 0) nil (in m 1)])
            target (if (string? t) (if (empty? (string/trim t)) lbl t) lbl)]
        (array/push found [(byte->char text i) (byte->char text z) (string/trim target)])
        (set i z))
      (++ i)))
  found)

(defn- tidy-info
  "A node's text for a braille display: paragraphs that were filled to
  a width joined into one line each, and the underlines under titles
  dropped, their titles kept as headings. Returns [text heading-lines]."
  [text]
  (def lines (string/split "\n" (string/trimr text)))
  (def out @[])
  (def heads @[])
  (defn ind [t] (- (length t) (length (string/triml t))))
  (defn rule? [t] (and (>= (length (string/trim t)) 3) (peg/match ~(* (any " ") (some (set "*=-.")) (any " ") -1) t)))
  (each t lines
    (def t (string/trimr t))
    (def prev (last out))
    (cond
      (and (rule? t) prev (not (empty? prev)))
      (array/push heads (dec (length out)))
      # Join a line to the one before when that was filled (long, and
      # not the end of a menu entry) and this one carries it on.
      (and prev (>= (length prev) 55) (not (empty? t))
           # The same indent, or the paragraph's first line three further in.
           (or (= (ind t) (ind prev)) (= (ind prev) (+ 3 (ind t))))
           (not (string/has-prefix? "* " (string/triml t)))
           (not (string/has-suffix? "::" prev))
           (not (index-of (dec (length out)) heads)))
      (put out (dec (length out)) (string prev " " (string/triml t)))
      (array/push out t)))
  (when-let [m (find-index |(string/has-prefix? "* Menu:" $) out)] (array/push heads m))
  [(string/join out "\n") (sort heads)])

(defn- info-buffer [] (find |(= ($ :mode) :info) (editor/buffers)))

(defn- show-node
  "Show node `node-name` of manual `manual` in the info buffer,
  remembering where it was for backspace unless `back?`."
  [manual node-name &opt back?]
  (def m (load-manual manual))
  (def node (or (find-node m node-name) (error (string "no node " node-name " in " (m :name)))))
  (def old (info-buffer))
  (def history (if old (old :history) @[]))
  (when (and old (not back?))
    (array/push history [(old :manual) (old :node) (buffer/point old)]))
  (def [text heads] (tidy-info (node :text)))
  (show-page (string "info " (m :name)) :info text
             {:manual (m :name) :node (node :node) :links node :headings heads :history history})
  (message (string "(" (m :name) ") " (node :node))))

(defn- dir-entry
  "The target of the directory's menu entry labelled `topic`, or nil."
  [topic]
  (def [ok m] (protect (load-manual "dir")))
  (when ok
    (def low (string/ascii-lower topic))
    (some (fn [line]
            (when (and (string/has-prefix? "* " line)
                       (= low (string/ascii-lower (string/trim (first (string/split ":" (string/slice line 2)))))))
              (get-in (info-refs line) [0 2])))
          (string/split "\n" (get-in m [:nodes "Top" :text] "")))))

(defn- node-search
  "A manual with a node about program `topic` (\"ls invocation\",
  \"Invoking ls\" or just \"ls\"), found in each manual's table of
  nodes: [manual node], or nil."
  [topic]
  (def wanted (map string/ascii-lower [(string topic " invocation") (string "invoking " topic) topic]))
  (var found nil)
  (each w wanted
    (unless found
      (each path (all-manual-files)
        (unless found
          (def text (string/ascii-lower (read-file path)))
          (when (string/find (string "node: " w "\x7f") text)
            (def base (string/slice path (inc (last (string/find-all "/" path)))))
            (def name (first (string/split "." base)))
            (def m (load-manual name))
            (when-let [nd (find-node m w)] (set found [name (nd :node)])))))))
  found)

(defn- info-topic [topic]
  (def topic (string/trim topic))
  (cond
    (empty? topic) (show-node "dir" "Top")
    (string/has-prefix? "(" topic) (let [[f nd] (split-target topic)] (show-node f nd))
    (info-file topic) (show-node topic "Top")
    (if-let [t (dir-entry topic)]
      (let [[f nd] (split-target t)] (show-node (or f "dir") nd))
      (if-let [[f nd] (node-search topic)]
        (show-node f nd)
        (error (string "no info manual or node for " topic))))))

(defn- info-completer [text]
  (def names @{})
  (each d (info-folders)
    (when (= :directory (os/stat d :mode))
      (each f (os/dir d)
        (def base (first (string/split "." f)))
        (unless (or (= base "dir") (peg/match ~(* (thru "-") (some (range "09")) -1) (string/replace-all ".info" "" (string/replace ".gz" "" f))))
          (put names base true)))))
  (sort (filter |(string/has-prefix? text $) (keys names))))

(defcommand help/info
  "Read an info manual: its name (coreutils), or a topic in the
  directory of manuals; nothing for the directory itself." []
  (editor/commit-composition)
  (def topic (prompts/read-field "info:" :tables (settings/current :code-table) :completer info-completer :history :info))
  (info-topic topic))

(defn- this-info []
  (def buf (buffer/current))
  (unless (= :info (buf :mode)) (error "this isn't an info manual"))
  buf)

(defn- go-link [which none]
  (def buf (this-info))
  (def t (get-in buf [:links which]))
  (when (or (nil? t) (empty? t)) (error none))
  (def [f nd] (split-target t))
  (show-node (or f (buf :manual)) nd))

(defcommand info/follow "Go where the reference under the cursor leads." []
  (def buf (this-info))
  (def r (ref-at info-refs buf))
  (unless r (error "no reference here"))
  (def [f nd] (split-target (in r 2)))
  (show-node (or f (buf :manual)) nd))

(defcommand info/next-node "Go to the next node." [] (go-link :next "no next node"))
(defcommand info/previous-node "Go to the previous node." [] (go-link :prev "no previous node"))
(defcommand info/up "Go up to the node this one is part of." [] (go-link :up "this is the top"))
(defcommand info/top "Go to this manual's first node." []
  (def buf (this-info))
  (show-node (buf :manual) ((load-manual (buf :manual)) :first)))
(defcommand info/directory "Go to the directory of every manual." [] (show-node "dir" "Top"))

(defcommand info/back "Go back to the node you were reading before." []
  (def buf (this-info))
  (def h (buf :history))
  (when (empty? h) (error "nothing before this"))
  (def [m nd pos] (array/pop h))
  (show-node m nd true)
  (buffer/goto (buffer/current) pos))

(defcommand info/where "Say which manual and node this is." []
  (def buf (this-info))
  (message (string "(" (buf :manual) ") " (buf :node))))

(defcommand info/next-reference "Go to the next reference." []
  (move-ref (buffer/current) info-refs 1))
(defcommand info/previous-reference "Go to the previous reference." []
  (move-ref (buffer/current) info-refs -1))

(defmode info "A node of an info manual." :parent :text :title "Info"
  :settings {:wrap :lines}
  :syntax man-syntax
  :info (fn [buf] (string "(" (buf :manual) ") " (buf :node)))
  :bindings {[:dots (cells/dots "8")] :info/follow
             (key/chord "8") :info/follow
             (key/letter "1345") :info/next-reference         # n
             (key/letter "1234") :info/previous-reference     # p
             (key/letter "124") :info/next-node               # f, forward
             (key/letter "12") :info/previous-node            # b, back a node
             (key/letter "136") :info/up                      # u
             (key/letter "2345") :info/top                    # t
             (key/letter "145") :info/directory               # d
             (key/letter "7") :info/back                      # backspace
             (key/letter "123") :info/back                    # l, as in Emacs
             (key/chord "35") :cursor/next-heading
             (key/chord "26") :cursor/previous-heading})

(apps/register "man" :help/man)
(apps/register "info" :help/info)
