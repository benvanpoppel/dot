# dot/janet.janet - Janet mode: reading and writing Janet source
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

# Janet mode: reading and writing Janet source.
#
# Built on program mode (lines kept, computer braille). It adds:
#
#   spc+17 / spc+48     previous / next top-level form (a definition)
#   spc+26 / spc+35     back / forward a form
#   spc+236             up to the start of the enclosing form
#   spc+e               evaluate the form before the cursor, insert the result
#   spc+45              complete the name before the cursor
#
# spc+i adds where you are: the definition holding the cursor and how
# deeply nested it is, e.g. "in defn render-buffer, depth 3". spc+h f
# offers the name under the cursor.

(import ./native)
(import ./buffer)
(import ./cells)
(import ./commands :prefix "")

# ------------------------------------------------------------------
# Scanning
#
# The buffer is read as one run of code points (lines joined by
# newlines) into forms: lists ((...) [...] {...}, with any @ ' ~ , ; |
# before them), strings ("..." and `...`), and other atoms. Comments
# (# to the end of the line) and brackets inside strings are skipped.
# Positions are offsets into that run.

(defn- buffer-run [buf]
  (string/join (map native/utf8-encode (buf :lines)) "\n"))

(defn- line-starts [buf]
  (def out @[])
  (var o 0)
  (each line (buf :lines)
    (array/push out o)
    (+= o (inc (length line))))
  out)

(defn- offset-of "Offset of position [line col] in the buffer's run." [buf [l c]]
  (+ c (in (line-starts buf) l)))

(defn- pos-of "Position [line col] of an offset in the buffer's run." [buf off]
  (def starts (line-starts buf))
  (var l 0)
  (while (and (< (inc l) (length starts)) (<= (in starts (inc l)) off)) (++ l))
  [l (- off (in starts l))])

(def- openers editing/open-brackets)
(def- closers editing/close-brackets)
(def- prefixes {64 true 39 true 126 true 44 true 59 true 124 true})   # @ ' ~ , ; |
(defn- space? [c] (or (= c 32) (= c 9) (= c 10) (= c 13)))
(defn- atom-end? [c] (or (space? c) (openers c) (closers c) (= c 34)))

(defn scan
  "The forms in a run of code points: an array of {:start :end :depth
  :list bool}, in order of their starts. :depth is how many lists hold
  the form; :end is just past it."
  [cps]
  (def n (length cps))
  (def forms @[])
  (def stack @[])
  (var i 0)
  (var pre nil)                     # where pending prefix characters began
  (defn add [start end list]
    (array/push forms @{:start start :end end :depth (length stack) :list list}))
  (while (< i n)
    (def c (in cps i))
    (cond
      (space? c) (do (set pre nil) (++ i))
      # A comment runs to the end of the line.
      (= c 35) (do (set pre nil) (while (and (< i n) (not= (in cps i) 10)) (++ i)))
      (and (prefixes c) (< (inc i) n) (not (space? (in cps (inc i)))))
      (do (unless pre (set pre i)) (++ i))
      (openers c)
      (do (def f @{:start (or pre i) :end n :depth (length stack) :list true})
          (array/push forms f)
          (array/push stack f)
          (set pre nil)
          (++ i))
      (closers c)
      (do (when-let [f (array/pop stack)] (put f :end (inc i)))
          (set pre nil)
          (++ i))
      # "..." with backslash escapes.
      (= c 34)
      (let [start (or pre i)]
        (++ i)
        (while (and (< i n) (not= (in cps i) 34))
          (when (= (in cps i) 92) (++ i))
          (++ i))
        (add start (min n (inc i)) false)
        (set pre nil)
        (++ i))
      # `...`, closed by the same number of backticks.
      (= c 96)
      (let [start (or pre i)]
        (var k 0)
        (while (and (< i n) (= (in cps i) 96)) (++ k) (++ i))
        (var done false)
        (while (and (not done) (< i n))
          (if (= (in cps i) 96)
            (do (var m 0)
                (while (and (< i n) (= (in cps i) 96)) (++ m) (++ i))
                (when (= m k) (set done true)))
            (++ i)))
        (add start i false)
        (set pre nil))
      (let [start (or pre i)]
        (while (and (< i n) (not (atom-end? (in cps i)))) (++ i))
        (add start i false)
        (set pre nil))))
  (sort-by |($ :start) forms))

(defn- forms-of
  "The buffer's forms, scanned once per change of its text."
  [buf]
  (def text (buffer-run buf))
  (if (= text (get-in buf [:janet-scan :text]))
    (get-in buf [:janet-scan :forms])
    (let [forms (scan (native/utf8-decode text))]
      (put buf :janet-scan @{:text text :forms forms})
      forms)))

(defn- enclosing
  "The innermost list holding offset `off` (inside its brackets), or nil."
  [forms off]
  (var best nil)
  (each f forms
    (when (and (f :list) (< (f :start) off) (< off (f :end))
               (or (nil? best) (> (f :start) (best :start))))
      (set best f)))
  best)

# ------------------------------------------------------------------
# Moving

(defn- goto-offset [buf off] (buffer/goto buf (pos-of buf off)))

(defn- form-forward
  "Offset just past the next form at the cursor's level, or nil."
  [buf off]
  (def forms (forms-of buf))
  (def parent (enclosing forms off))
  (def d (if parent (inc (parent :depth)) 0))
  (when-let [f (find |(and (= ($ :depth) d) (>= ($ :start) off)
                            (or (nil? parent) (<= ($ :end) (parent :end))))
                     forms)]
    (f :end)))

(defn- form-backward
  "Offset of the start of the form before the cursor at its level, or nil."
  [buf off]
  (def forms (forms-of buf))
  (def parent (enclosing forms off))
  (def d (if parent (inc (parent :depth)) 0))
  (def before (filter |(and (= ($ :depth) d) (< ($ :start) off)
                            (or (nil? parent) (> ($ :start) (parent :start))))
                      forms))
  (when-let [f (last before)] (f :start)))

(defn- top-forms [buf] (filter |(= 0 ($ :depth)) (forms-of buf)))

(defmacro- defmove [name docstring f none]
  ~(defcommand ,name ,docstring :repeat []
     (editor/commit-composition)
     (def buf (buffer/current))
     (if-let [o (,f buf (offset-of buf (buffer/point buf)))]
       (goto-offset buf o)
       (error ,none))))

(defmove janet/forward-form "Move past the next form." form-forward "no more forms here")
(defmove janet/backward-form "Move back to the start of the form before the cursor." form-backward
         "no forms before this one here")

(defcommand janet/up-form "Move to the start of the form holding the cursor." :repeat []
  (editor/commit-composition)
  (def buf (buffer/current))
  (if-let [p (enclosing (forms-of buf) (offset-of buf (buffer/point buf)))]
    (goto-offset buf (p :start))
    (error "at the top level")))

(defcommand janet/next-definition "Move to the start of the next top-level form." :repeat []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def off (offset-of buf (buffer/point buf)))
  (if-let [f (find |(> ($ :start) off) (top-forms buf))]
    (goto-offset buf (f :start))
    (error "no more top-level forms")))

(defcommand janet/previous-definition
  "Move to the start of this top-level form, or the one before." :repeat []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def off (offset-of buf (buffer/point buf)))
  (if-let [f (last (filter |(< ($ :start) off) (top-forms buf)))]
    (goto-offset buf (f :start))
    (error "no top-level forms before this")))

# ------------------------------------------------------------------
# Where am I

(defn- words-of [cps f]
  # The first two atoms inside a list: (defn render-buffer ...) -> "defn render-buffer".
  (def inner (scan (array/slice cps (inc (f :start)) (max (inc (f :start)) (dec (f :end))))))
  (def atoms (take 2 (filter |(and (= 0 ($ :depth)) (not ($ :list))) inner)))
  (string/join (map |(native/utf8-encode (array/slice cps (+ (inc (f :start)) ($ :start))
                                                 (+ (inc (f :start)) ($ :end))))
                    atoms)
               " "))

(defn where
  "Where the cursor is in Janet source, as text for spc+i."
  [buf]
  (def cps (native/utf8-decode (buffer-run buf)))
  (def forms (forms-of buf))
  (def off (offset-of buf (buffer/point buf)))
  (def top (find |(and (= 0 ($ :depth)) ($ :list) (<= ($ :start) off) (< off ($ :end))) forms))
  (def depth (if-let [p (enclosing forms off)] (inc (p :depth)) 0))
  (if top
    (string "in " (words-of cps top) ", depth " depth)
    "between top-level forms"))

(defn- symbol-at
  "The Janet name under or just before the cursor, or nil."
  [buf]
  (def line (buffer/line-at buf (buf :line)))
  # Not a blank, a bracket, a quote, or a prefix (@ ' ~ , ; |): none can
  # be in a name, and text often has a comma after one.
  (def name-char? |(not (or (space? $) (openers $) (closers $) (prefixes $) (= $ 34) (= $ 96))))
  (var a (buf :col))
  (var z (buf :col))
  (while (and (> a 0) (name-char? (in line (dec a)))) (-- a))
  (while (and (< z (length line)) (name-char? (in line z))) (++ z))
  (when (< a z) (native/utf8-encode (array/slice line a z))))

(defcommand janet/describe-this-function
  "Show the documentation of the Janet function, variable or special
  form named at the cursor, in any buffer, without asking. On a keyword
  that names a command (:open-file), that command's." []
  (editor/commit-composition)
  (def name (or (symbol-at (buffer/current)) (error "no name at the cursor")))
  (def command (when (string/has-prefix? ":" name) (keyword (string/slice name 1))))
  (if (and command (command/entry command))
    (call-command :help/describe-command command)
    (call-command :help/describe-function name)))

# spc+h f (and any :symbol argument) starts from the name under the
# cursor in Janet buffers.
(put command/arg-readers :symbol
     (fn [p]
       (def buf (buffer/current))
       (string/trim (prompts/read-field p :tables (settings/current :code-table)
                                :completer eval/completer
                                :initial (when (index-of :janet (settings/mode-chain (buf :mode)))
                                           (symbol-at buf))))))

# ------------------------------------------------------------------
# Indentation, as spork's janet-format does it

(def- indent-2-forms
  (tabseq [w :in ["fn" "match" "with" "with-dyns" "def" "def-" "var" "var-" "defn" "defn-"
                  "varfn" "defmacro" "defmacro-" "defer" "edefer" "loop" "seq" "tabseq" "catseq"
                  "generate" "coro" "for" "each" "eachp" "eachk" "case" "cond" "do" "defglobal"
                  "varglobal" "if" "when" "when-let" "when-with" "while" "with-syms" "with-vars"
                  "if-let" "if-not" "if-with" "let" "short-fn" "try" "unless" "default" "forever"
                  "upscope" "repeat" "forv" "compwhen" "compif" "ev/spawn" "ev/do-thread"
                  "ev/spawn-thread" "ev/with-deadline" "label" "prompt"]]
    w true))

(defn- indent-2? [head]
  (or (indent-2-forms head)
      (some |(string/has-prefix? $ head) ["with-" "def" "if-" "when-"])))

(defn indent-for
  "The column line `l` of Janet source should start in, or nil if it
  starts inside a string."
  [buf l]
  (def cps (native/utf8-decode (buffer-run buf)))
  (def forms (forms-of buf))
  (def off (offset-of buf [l 0]))
  (def col |(last (pos-of buf $)))
  (cond
    # Inside a string: its lines are what they are.
    (find |(and (not ($ :list)) (< ($ :start) off) (< off ($ :end))) forms) nil
    (if-let [p (enclosing forms off)]
      (do
        (var bracket (p :start))
        (while (prefixes (in cps bracket)) (++ bracket))
        (def kids (filter |(and (= ($ :depth) (inc (p :depth))) (> ($ :start) bracket)
                                (< ($ :start) off) (<= ($ :end) (p :end)))
                          forms))
        (def head (first kids))
        (def second (get kids 1))
        (cond
          # Square and curly brackets: under the first element.
          (not= 40 (in cps bracket)) (inc (col bracket))
          (nil? head) (inc (col bracket))
          # Control forms, and forms with nothing after their head on
          # its line: two in from the bracket.
          (and (not (head :list))
               (indent-2? (native/utf8-encode (array/slice cps (head :start) (head :end)))))
          (+ 2 (col bracket))
          # Otherwise under the first argument, if it's on the head's line.
          (and second (= (first (pos-of buf (second :start))) (first (pos-of buf bracket))))
          (col (second :start))
          (+ 2 (col bracket))))
      0)))

(defn- comment-line?
  "Whether line `l` ends in a comment."
  [buf l]
  (def line (buffer/line-at buf l))
  (def start (offset-of buf [l 0]))
  # A # that no string holds starts one.
  (def strings (filter |(not ($ :list)) (forms-of buf)))
  (truthy? (find (fn [c] (and (= 35 (in line c))
                              (not (find |(and (< ($ :start) (+ start c)) (< (+ start c) ($ :end))) strings))))
                 (range (length line)))))

(def- janet-syntax
     {:indent indent-for
      :close (fn [buf pos]
               (when-let [p (enclosing (forms-of buf) (offset-of buf pos))]
                 # An unclosed form "ends" at the end of the buffer.
                 (def at (dec (p :end)))
                 (def cps (native/utf8-decode (buffer-run buf)))
                 (when (closers (get cps at)) (pos-of buf at))))
      :expression-end (fn [buf pos]
                        (when-let [o (form-forward buf (offset-of buf pos))] (pos-of buf o)))
      :comment-line? comment-line?})

# ------------------------------------------------------------------
# The mode

(defmode janet "Janet source code."
  :parent :program
  :files [".janet" ".jdn"]
  :interpreters ["janet"]
  :title "Janet"
  :info where
  :syntax janet-syntax
  :bindings {(key/chord "45") :eval/complete-symbol        # complete the name
             (key/chord "15") :eval/print-last-form    # spc+e: evaluate, insert
             (key/chord "17") :janet/previous-definition
             (key/chord "48") :janet/next-definition
             (key/chord "26") :janet/backward-form
             (key/chord "35") :janet/forward-form
             (key/chord "236") :janet/up-form})

# ------------------------------------------------------------------
# The REPL
#
# janet/repl (the spc+13478 menu's janet repl) is a buffer where what
# you type at the end is evaluated when you press return, if it's a
# whole form (else return starts a new line of it), and what it printed
# and its value come after it. What's above can be read and copied from,
# but not changed. spc+m p and spc+m n bring back what you typed before.

(defn- repl-buffer [] (find |(= ($ :mode) :janet-repl) (editor/buffers)))

(defn- input-text [buf]
  (def [l c] (buf :input-start))
  (native/utf8-encode (buffer/slice-range buf [l c] [(dec (buffer/line-count buf)) (buffer/line-length buf (dec (buffer/line-count buf)))])))

(defn- set-input
  "Put `text` where you type, in place of what's there."
  [buf text]
  (def end [(dec (buffer/line-count buf)) (buffer/line-length buf (dec (buffer/line-count buf)))])
  (buffer/delete-range buf (buf :input-start) end)
  (buffer/insert-string buf text))

(defn- append-lines
  "Add lines of text after what's there, and start the input after them."
  [buf text]
  (each l (string/split "\n" text) (array/push (buf :lines) (array ;(native/utf8-decode l))))
  (array/push (buf :lines) @[])
  (put buf :input-start [(dec (buffer/line-count buf)) 0])
  (buffer/goto buf (buf :input-start))
  (buffer/forget-undo buf))

(defn- repl-evaluate
  "Evaluate `text` (from `file`, if given), and put what it printed and
  its value, or its error, after what's in the REPL. Returns how it went."
  [buf text &opt file]
  (def ed (editor))
  (def r (eval/evaluate text file))
  (def printed (string/trimr (r :out) "\n"))
  (append-lines buf (string (if (empty? printed) "" (string printed "\n"))
                            (if (r :error)
                              (do (put ed :janet-trace (r :trace))
                                  (string "error: " (r :error)))
                              (string "=> " (string/format "%q" (r :value))))))
  r)

(defn- open-repl
  "The REPL's buffer, started if need be, without showing it."
  []
  (or (repl-buffer)
      (let [buf (buffer/make :name "janet repl")]
        (modes/set-major buf :janet-repl)
        (put buf :lines @[@[]])
        (put buf :input-start [0 0])
        (put buf :history @[])
        (array/push (editor/buffers) buf)
        buf)))

(defn- send-to-repl
  "Evaluate `text` in the REPL: a line there says what it was, then what
  it printed and its value follow, and the value is said here too.
  What you were typing in the REPL is kept."
  [text what file]
  (def here (buffer/current))
  (when (= :janet-repl (here :mode)) (error "this is the REPL: type a form and press return"))
  (def repl (open-repl))
  (def typed (input-text repl))
  (set-input repl "")
  (def line-count (length (string/split "\n" (string/trimr text "\n"))))
  # The empty line where you type gives way to a note of what was sent.
  (array/pop (repl :lines))
  (array/push (repl :lines) (array ;(native/utf8-decode (string "# " what ", " line-count
                                                           (if (= 1 line-count) " line" " lines")))))
  (def r (repl-evaluate repl text file))
  (set-input repl typed)
  (eval/report r))

(defcommand janet/repl-eval-region
  "Evaluate the region's Janet in the REPL, where what it printed and
  its value are kept; its value is said here too." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (unless (buf :mark) (error "no region"))
  (def [a z] (buffer/ordered (buf :mark) (buffer/point buf)))
  (send-to-repl (native/utf8-encode (buffer/slice-range buf a z)) (string "region of " (buf :name))
                (when (buf :file) (paths/absolute (buf :file)))))

(defcommand janet/repl-eval-buffer
  "Evaluate this buffer's Janet in the REPL, where what it printed and
  its value are kept; its value is said here too." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (send-to-repl (buffer/text buf) (buf :name) (when (buf :file) (paths/absolute (buf :file)))))

(defcommand janet-repl/return
  "Evaluate what you've typed if it's a whole form, showing what it
  printed and its value; otherwise start a new line of it." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def text (input-text buf))
  (cond
    (empty? (string/trim text)) (error "type a form first")
    # Not finished: a new line of it, indented.
    (not (eval/complete-source? text)) (call-command :editing/newline)
    (do
      (def history (buf :history))
      (unless (= text (last history)) (array/push history text))
      (put buf :history-at nil)
      (def r (repl-evaluate buf text))
      (when (r :error) (message "eval/backtrace says where")))))

(defn- step-history [dir]
  (def buf (buffer/current))
  (def history (get buf :history @[]))
  (when (empty? history) (error "nothing typed yet"))
  (def at (+ (or (buf :history-at) (length history)) dir))
  (cond
    (< at 0) (error "nothing typed before that")
    (>= at (length history)) (do (put buf :history-at nil) (set-input buf ""))
    (do (put buf :history-at at) (set-input buf (in history at)))))

(defcommand janet-repl/previous "Bring back what you typed before this." [] (step-history -1))
(defcommand janet-repl/next "Bring back what you typed after this." [] (step-history 1))

(defmode janet-repl "A Janet REPL: forms typed at the end are evaluated."
  :parent :janet :title "Janet REPL"
  :bindings {[:dots (cells/dots "8")] :janet-repl/return
             (key/chord "8") :janet-repl/return
             (key/chord "15") :janet-repl/return}
  :mode-keys {"1234" :janet-repl/previous     # p
              "1345" :janet-repl/next})       # n

(defcommand janet/repl "Show the Janet REPL, starting it if need be." []
  (editor/commit-composition)
  (def new (nil? (repl-buffer)))
  (buffer/show (open-repl))
  (when new (message "type a form, then return")))

(apps/register "janet repl" :janet/repl)
