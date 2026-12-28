# dot/info.janet - info manuals
#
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

# info/manual reads GNU info manuals itself (no info program is needed):
# it splits the file into its nodes and shows one at a time.

(import spork/sh)
(import ./native)
(import ./buffer)
(import ./cells)
(import ./commands :prefix "")
(import ./manuals)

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
        (array/push found [(manuals/byte->char text i) (manuals/byte->char text z) (string/trim target)])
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
  (manuals/show-page (string "info " (m :name)) :info text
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

(defcommand manual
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

(defcommand follow "Go where the reference under the cursor leads." []
  (def buf (this-info))
  (def r (manuals/ref-at info-refs buf))
  (unless r (error "no reference here"))
  (def [f nd] (split-target (in r 2)))
  (show-node (or f (buf :manual)) nd))

(defcommand next-node "Go to the next node." [] (go-link :next "no next node"))
(defcommand previous-node "Go to the previous node." [] (go-link :prev "no previous node"))
(defcommand up "Go up to the node this one is part of." [] (go-link :up "this is the top"))
(defcommand top "Go to this manual's first node." []
  (def buf (this-info))
  (show-node (buf :manual) ((load-manual (buf :manual)) :first)))
(defcommand directory "Go to the directory of every manual." [] (show-node "dir" "Top"))

(defcommand back "Go back to the node you were reading before." []
  (def buf (this-info))
  (def h (buf :history))
  (when (empty? h) (error "nothing before this"))
  (def [m nd pos] (array/pop h))
  (show-node m nd true)
  (buffer/goto (buffer/current) pos))

(defcommand where "Say which manual and node this is." []
  (def buf (this-info))
  (message (string "(" (buf :manual) ") " (buf :node))))

(defcommand next-reference "Go to the next reference." []
  (manuals/move-ref (buffer/current) info-refs 1))
(defcommand previous-reference "Go to the previous reference." []
  (manuals/move-ref (buffer/current) info-refs -1))

(defmode info "A node of an info manual." :parent :text :title "Info"
  :settings {:wrap :lines}
  :syntax manuals/heading-syntax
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

(apps/register "info" :info/manual)
