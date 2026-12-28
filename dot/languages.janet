# dot/languages.janet - modes for particular programming languages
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

# Modes for particular languages: Python, YAML, C, Rust and the shell.
# Each is program mode (lines kept, computer braille) and, from a short
# description of its language, knows enough of a file's shape to get
# about in it:
#
#   spc+17 / spc+48   the previous / next definition (a function, class,
#                     struct...; in YAML, a key at this level or above)
#   spc+236           up to the line this one is inside: the nearest line
#                     above that is indented less
#   spc+i spc+i       where you are ("in method save, in class Store";
#                     in YAML the path to the key, server.ports[1]), and
#                     how far the line is indented
#   return            a new line, indented as the language has it
#   spc+m r           run the file (language-run-command)
#
# It goes by patterns and indentation, not a full parser, so it's right
# for ordinary code and can be fooled by odd code. A language is a table
# (see python-lang below); another is a dozen lines.

(import ./native)
(import ./buffer)
(import ./cells)
(import ./shell)
(import ./commands :prefix "")

(defgroup programs "Programming languages." :parent :dot)

(defsetting language-run-command nil
  "The shell command spc+m r runs for this buffer's file, in its folder:
  %f is the file, %n its name without the extension. None uses the
  language's own (python3 %f, sh %f, cargo run, or cc and the program
  it makes)."
  :type :string :nullable true :group :programs)

# ------------------------------------------------------------------
# Lines

(defn- line-text [buf l] (native/utf8-encode (buffer/line-at buf l)))

(defn indent-of
  "How far a line of text is indented, in columns: a tab goes to the next
  multiple of 8."
  [text]
  (var col 0)
  (var i 0)
  (while (< i (length text))
    (case (in text i)
      32 (++ col)
      9 (set col (* 8 (inc (div col 8))))
      (break))
    (++ i))
  col)

(defn- code-of
  "A line without its comment, trimmed: what decides whether it opens or
  closes a block."
  [lang text]
  (def c (lang :comment))
  (def i (and c (string/find c text)))
  (string/trim
    # Not a comment sign inside a string, at least not an obvious one.
    (if (and i (even? (length (string/find-all "\"" (string/slice text 0 i)))))
      (string/slice text 0 i)
      text)))

(defn- quiet?
  "A line with nothing to say about structure: blank, or a comment."
  [lang text]
  (empty? (code-of lang text)))

(defn- ident [text]
  (first (or (peg/match ~(* (<- (* (+ (range "az" "AZ") "_") (any (+ (range "az" "AZ" "09") "_"))))) text) [])))

(defn- starts-with-word?
  "Whether `text` starts with one of `words`, as a whole word."
  [text words]
  (find |(and (string/has-prefix? $ text)
              (let [c (get text (length $))] (or (nil? c) (not (or (<= 97 c 122) (<= 65 c 90) (<= 48 c 57) (= c 95))))))
        words))

# ------------------------------------------------------------------
# The languages

(defn- after-word
  "If `text` (trimmed) starts with one of `words` then a space, the name
  after it."
  [text words]
  (def t (string/triml text))
  (when-let [w (starts-with-word? t words)]
    (ident (string/triml (string/slice t (length w))))))

(def python-lang
  @{:name "Python" :comment "#" :step 4
    :defs [(fn [t] (when-let [nm (after-word (string/replace "async " "" (string/triml t)) ["def"])] [:function nm]))
           (fn [t] (when-let [nm (after-word t ["class"])] [:class nm]))]
    :opens |(string/has-suffix? ":" $)
    :closes |(starts-with-word? $ ["else" "elif" "except" "finally"])
    :run "python3 %f"})

(def yaml-lang
  @{:name "YAML" :comment "#" :step 2
    :opens |(or (string/has-suffix? ":" $) (= $ "-"))
    :closes (fn [_] false)})

(defn- c-function
  "A C function definition's name: a line at the left that has a name
  then (, isn't a statement or a declaration ending in ;, and isn't a
  preprocessor line."
  [t]
  (when (and (= 0 (indent-of t)) (not (string/has-prefix? "#" t)))
    (def code (string/trim (first (string/split "//" t))))
    (def paren (string/find "(" code))
    (when (and paren (not (string/has-suffix? ";" code))
               (not (starts-with-word? code ["if" "for" "while" "switch" "return" "else" "do" "typedef"])))
      (def before (string/trimr (string/slice code 0 paren)))
      (def name (last (peg/match ~(any (+ (<- (* (+ (range "az" "AZ") "_") (any (+ (range "az" "AZ" "09") "_")))) 1)) before)))
      (when name [:function name]))))

(def c-lang
  @{:name "C" :comment "//" :step 4 :braces true
    :defs [c-function
           (fn [t] (when (= 0 (indent-of t))
                     (def u (string/replace "typedef " "" t))
                     (some |(when-let [nm (after-word u [$])] [(keyword $) nm]) ["struct" "enum" "union"])))]
    :opens |(some (fn [c] (string/has-suffix? c $)) ["{" "(" "["])
    :closes |(some (fn [c] (string/has-prefix? c $)) ["}" ")" "]"])
    :run (fn [file name] (string "cc -Wall -o " name " " file " && ./" name))})

(defn- rust-item
  "A Rust item: after any pub, async, const, unsafe or extern, the
  keyword and its name. An impl is named by what follows it."
  [t]
  (var s (string/triml t))
  (var going true)
  (while going
    (set going false)
    (each w ["pub(crate) " "pub(super) " "pub " "async " "const " "unsafe " "extern \"C\" " "default "]
      (when (string/has-prefix? w s) (set s (string/slice s (length w))) (set going true))))
  (cond
    (starts-with-word? s ["impl"])
    (let [rest (string/trim (first (string/split "{" (string/slice s 4))))]
      [:impl (if (string/has-prefix? "<" rest) (string/trim (string/slice rest (inc (or (string/find ">" rest) 0)))) rest)])
    (string/has-prefix? "macro_rules!" s) [:macro (ident (string/triml (string/slice s 12)))]
    (some |(when-let [nm (after-word s [$])] [(keyword $) nm]) ["fn" "struct" "enum" "trait" "mod" "union" "type"])))

(def rust-lang
  @{:name "Rust" :comment "//" :step 4 :braces true
    :defs [rust-item]
    :opens |(some (fn [c] (string/has-suffix? c $)) ["{" "(" "["])
    :closes |(some (fn [c] (string/has-prefix? c $)) ["}" ")" "]"])
    :run "cargo run"})

(def sh-lang
  @{:name "Shell" :comment "#" :step 4 :braces true
    :defs [(fn [t] (when-let [nm (after-word t ["function"])] [:function nm]))
           (fn [t] (when-let [m (peg/match ~(* (any (set " \t")) (<- (some (+ (range "az" "AZ" "09") (set "_-")))) (any " ") "()") t)]
                     [:function (first m)]))]
    :opens |(or (some (fn [c] (string/has-suffix? c $)) ["{" "("])
                (some (fn [w] (or (= $ w) (string/has-suffix? (string " " w) $) (string/has-suffix? (string ";" w) $)))
                      ["then" "do" "else" "in"]))
    :closes |(or (starts-with-word? $ ["fi" "done" "esac" "else" "elif"]) (some (fn [c] (string/has-prefix? c $)) ["}" ")"]))
    :run "sh %f"})

(def languages
  "The languages with modes of their own: mode -> description."
  @{:python python-lang :yaml yaml-lang :c c-lang :rust rust-lang :sh sh-lang})

(defn- lang-of [buf]
  (some |(languages $) (settings/mode-chain (buf :mode))))

# ------------------------------------------------------------------
# Definitions

(defn- definition
  "What line `text` defines: [kind name], or nil."
  [lang text]
  (unless (quiet? lang text)
    (some |($ text) (get lang :defs []))))

(defn- extent
  "The last line of what starts on line `l`: the lines after it indented
  more, and, in a language with braces, its closing brace's line."
  [lang buf l]
  (def ind (indent-of (line-text buf l)))
  (var end l)
  (var k (inc l))
  (def n (buffer/line-count buf))
  (while (< k n)
    (def t (line-text buf k))
    (cond
      (quiet? lang t) nil
      (> (indent-of t) ind) (set end k)
      # A brace on a line of its own, under the line it opens for.
      (and (lang :braces) (= (indent-of t) ind) (= "{" (string/trim t)) (= end (dec k)))
      (set end k)
      # A closing bracket at the same depth ends it, and belongs to it.
      (and (lang :braces) (= (indent-of t) ind) ((lang :closes) (string/triml t)))
      (do (set end k) (break))
      (break))
    (++ k))
  end)

(defn definitions
  "Every definition in `buf`: [{:line :kind :name :end}], in order."
  [buf]
  (def lang (lang-of buf))
  (seq [l :range [0 (buffer/line-count buf)]
        :let [d (definition lang (line-text buf l))]
        :when d]
    {:line l :kind (in d 0) :name (in d 1) :end (extent lang buf l)}))

# ------------------------------------------------------------------
# YAML: the path to a key

(def- yaml-key
  (peg/compile ~{:quoted (+ (* "\"" (<- (any (if-not "\"" 1))) "\"") (* "'" (<- (any (if-not "'" 1))) "'"))
                 :plain (<- (some (if-not (+ ":" (set " \t#")) 1)))
                 :main (* (any (set " \t")) (? (* "-" (some " "))) (+ :quoted :plain) (any " ") ":" (+ (set " \t") -1))}))

(defn- yaml-item? [text] (truthy? (peg/match '(* (any (set " \t")) "-" (+ (set " \t") -1)) text)))

(defn yaml-path
  "The path to line `l` in YAML: server.ports[1].name."
  [buf l]
  (def parts @[])
  (var want math/inf)
  (var k l)
  (while (>= k 0)
    (def t (line-text buf k))
    (def ind (indent-of t))
    (when (and (not (quiet? yaml-lang t)) (< ind want))
      (def key (first (or (peg/match yaml-key t) [])))
      (if (yaml-item? t)
        (do
          # The key on an item's own line is the item's, so it's in the
          # path only when it's the line asked about.
          (when (and key (= k l)) (array/insert parts 0 key))
          # Which item of its list: the items before it at its indent.
          (var i 0)
          (var j (dec k))
          (while (>= j 0)
            (def u (line-text buf j))
            (unless (quiet? yaml-lang u)
              (cond (< (indent-of u) ind) (break)
                    (and (= (indent-of u) ind) (yaml-item? u)) (++ i)))
            (-- j))
          (array/insert parts 0 (string "[" i "]")))
        (when key (array/insert parts 0 key)))
      (set want ind)
      (when (= 0 ind) (break)))
    (-- k))
  (string/replace-all ".[" "[" (string/join parts ".")))

# ------------------------------------------------------------------
# Where you are

(def- kind-words
  {:function "function" :class "class" :struct "struct" :enum "enum" :union "union" :fn "fn"
   :impl "impl" :trait "trait" :mod "mod" :type "type" :macro "macro"})

(defn- where
  [buf]
  (def lang (lang-of buf))
  (def l (buf :line))
  (def ind (indent-of (line-text buf l)))
  (def place
    (if (= lang yaml-lang)
      (let [p (yaml-path buf l)] (unless (empty? p) p))
      (let [around (reverse (filter |(<= ($ :line) l ($ :end)) (definitions buf)))]
        (unless (empty? around)
          (string/join
            (seq [i :range [0 (length around)] :let [d (in around i) outer (get around (inc i))]]
              (string "in " (if (and (= :function (d :kind)) outer (= :class (outer :kind))) "method"
                              (get kind-words (d :kind) (string (d :kind))))
                      " " (d :name)))
            ", ")))))
  (string/join (filter truthy? [place (string "indent " ind)]) ", "))

# ------------------------------------------------------------------
# Getting about

(defn- code-line?
  [lang buf k]
  (not (quiet? lang (line-text buf k))))

(defn- move-definition [dir]
  (editor/commit-composition)
  (def buf (buffer/current))
  (def lang (lang-of buf))
  (def l (buf :line))
  (def target
    (if (= lang yaml-lang)
      # The next key at this level or above.
      (let [ind (indent-of (line-text buf l))
            ok? (fn [k] (def t (line-text buf k))
                  (and (not (quiet? lang t)) (<= (indent-of t) ind) (peg/match yaml-key t)))]
        (if (> dir 0)
          (find ok? (range (inc l) (buffer/line-count buf)))
          (find ok? (range (dec l) -1 -1))))
      (let [ds (map |($ :line) (definitions buf))]
        (if (> dir 0) (find |(> $ l) ds) (last (filter |(< $ l) ds))))))
  (unless target (error (if (> dir 0) "no more definitions" "no definition before this")))
  (buffer/goto buf [target (indent-of (line-text buf target))]))

(defcommand language/next-definition "Move to the next definition (in YAML, the next key at this level or above)." :repeat []
  (move-definition 1))
(defcommand language/previous-definition "Move to the definition before this one (in YAML, the key)." :repeat []
  (move-definition -1))

(defcommand language/up
  "Move to the line this one is inside: the nearest line above with
  text that is indented less." :repeat []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def lang (lang-of buf))
  (def ind (indent-of (line-text buf (buf :line))))
  (def k (find |(and (code-line? lang buf $) (< (indent-of (line-text buf $)) ind))
               (range (dec (buf :line)) -1 -1)))
  (unless k (error "this isn't inside anything"))
  (buffer/goto buf [k (indent-of (line-text buf k))]))

# ------------------------------------------------------------------
# Indenting

(defn- step-of
  "How far the file indents a level: the smallest step up between one
  line and the next, else the language's own."
  [lang buf]
  (var best nil)
  (var prev nil)
  (for k 0 (min 2000 (buffer/line-count buf))
    (def t (line-text buf k))
    (unless (quiet? lang t)
      (def i (indent-of t))
      (when (and prev (> i prev) (or (nil? best) (< (- i prev) best))) (set best (- i prev)))
      (set prev i)))
  (or best (lang :step)))

(defn- indent-for
  "The column line `l` should start in."
  [buf l]
  (def lang (lang-of buf))
  (def k (find |(code-line? lang buf $) (range (dec l) -1 -1)))
  (if (nil? k)
    0
    (let [above (line-text buf k)
          base (indent-of above)
          step (step-of lang buf)
          here (string/triml (line-text buf l))]
      (max 0 (+ base
                (if ((lang :opens) (code-of lang above)) step 0)
                (if (and (not (empty? here)) ((lang :closes) here)) (- step) 0))))))

(defcommand language/return "Start a new line, indented as the language has it." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (buffer/insert buf [10])
  (call-command :editing/indent-line))

# ------------------------------------------------------------------
# Running the file

(defn- shell-quote [s] (string "'" (string/replace-all "'" "'\\''" s) "'"))

(defcommand language/run
  "Run this buffer's file, in its folder, its output in *Async Shell
  Output*: by language-run-command, else the language's own way." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def lang (lang-of buf))
  (def file (or (buf :file) (error "save this as a file first")))
  (when (buf :modified)
    (unless (prompts/y-or-n? (string "save " (buf :name) " first?")) (command/abandon))
    (call-command :buffer/save))
  (def way (or (settings/setting buf :language-run-command) (get lang :run)
               (error (string "nothing to run a " (lang :name) " file with: set language-run-command"))))
  (def base (let [f (last (string/split "/" file))] (first (string/split "." f))))
  (def command (if (function? way)
                 (way (shell-quote file) (shell-quote base))
                 (string/replace-all "%n" (shell-quote base) (string/replace-all "%f" (shell-quote file) way))))
  (shell/start-async command (shell/folder-for buf))
  (message (string "running " command)))

# ------------------------------------------------------------------
# The modes

(def- language-syntax
  {:indent indent-for
   :comment-line? (fn [buf l] (def lang (lang-of buf)) (def t (string/trim (line-text buf l)))
                    (and (lang :comment) (string/has-prefix? (lang :comment) t)))})

(def- language-bindings
  {[:dots (cells/dots "8")] :language/return
   (key/chord "8") :language/return
   (key/chord "17") :language/previous-definition
   (key/chord "48") :language/next-definition
   (key/chord "236") :language/up})

(defmode python "Python source." :parent :program :title "Python"
  :files [".py" ".pyw"] :interpreters ["python" "python3"]
  :info where :syntax language-syntax :bindings language-bindings
  :mode-keys {"1235" :language/run})                 # r

(defmode yaml "YAML data." :parent :program :title "YAML"
  :files [".yaml" ".yml"]
  :info where :syntax language-syntax :bindings language-bindings)

(defmode c "C source." :parent :program :title "C"
  :files [".c" ".h"]
  :info where :syntax language-syntax :bindings language-bindings
  :mode-keys {"1235" :language/run})

(defmode rust "Rust source." :parent :program :title "Rust"
  :files [".rs"]
  :info where :syntax language-syntax :bindings language-bindings
  :mode-keys {"1235" :language/run})

(defmode sh "Shell scripts." :parent :program :title "Shell"
  :files [".sh" ".bash"] :interpreters ["sh" "bash" "dash" "ksh"]
  :info where :syntax language-syntax :bindings language-bindings
  :mode-keys {"1235" :language/run})
