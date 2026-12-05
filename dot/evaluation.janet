# dot/evaluation.janet - evaluating Janet from a buffer, and the
# environment it runs in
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

# Evaluating Janet from a buffer, and the environment it runs in, which
# is init.janet's too: every Dot module's names by module, and
# completion of names.

(import ./native :as n)
(import spork/path)
(import spork/sh)
(import ./paths :prefix "" :export true)
(import ./cells)
(import ./buffer :as b)
(import ./render :as r)
(import ./tables)
(import ./formats :as f)
(import ./editor :prefix "" :export true)
(import ./modes :prefix "" :export true)
(import ./editing :prefix "" :export true)

# ------------------------------------------------------------------
# Janet evaluation

(def eval-env
  "Environment for code evaluated from buffers and for init.janet.
  commands.janet puts everything the core defines within its reach."
  (make-env (curenv)))

# A module of yours in ~/.dot.d/autoload is a module of its own, seeing
# what init.janet sees; one named by its path is run as init.janet is.
(put wiring :app-env eval-env)
(put wiring :load-file (fn [file] (dofile file :env eval-env)))

(defn- public-bindings
  "A module's own public bindings (not what it passes on from others)."
  [env]
  (seq [[sym binding] :pairs env
        :when (and (symbol? sym) (table? binding) (not (binding :private))
                   (nil? (table/getproto binding)))]
    [sym binding]))

(defn- dot-modules
  "Dot's loaded modules, and yours from ~/.dot.d/autoload: [name env]
  pairs, name as in dot/NAME.janet, with the native shim last, as native."
  []
  (def found @[])
  (def shim @[])
  (def apps (string (dot-home) "/autoload/"))
  (eachp [file env] module/cache
    (when (and (string? file) (table? env))
      (cond
        (string/find "dotnative" file) (array/push shim ["native" env])
        (and (string/has-suffix? ".janet" file)
             (or (string/has-prefix? apps file)
                 (= "dot" (get (string/split "/" file) (- (length (string/split "/" file)) 2)))))
        (array/push found [(string/slice (path/basename file) 0 -7) env]))))
  (array/concat (sort-by first found) shim))

(defn expose-modules
  "Give evaluated code and init.janet every public name of every Dot
  module that is loaded, as module/name: buffer/goto, files/open-folder,
  mail/account. Run again whenever a module loads."
  []
  (each [name env] (dot-modules)
    (each [sym binding] (public-bindings env)
      (def full (symbol name "/" sym))
      (unless (and (= name "native") (get eval-env full))
        (put eval-env full binding)))))

(put wiring :module-loaded (fn [name] (expose-modules)))

(defn use-module
  "Bring every public name of a Dot module in without its prefix, for
  init.janet: after (use-module \"mail\"), mail/account is also account.
  A module that loads when first used is loaded now. `prefix`, if
  given, goes before each name instead: (use-module \"buffer\" \"b/\")."
  [name &opt prefix]
  (when (index-of name (keys autoloads)) (load-module name))
  (expose-modules)
  (def found (find |(= (first $) name) (dot-modules)))
  (unless found (error (string "no module " name " is loaded")))
  (each [sym binding] (public-bindings (last found))
    (put eval-env (symbol (or prefix "") sym) binding))
  name)

(def special-forms
  "Janet's special forms: built into its compiler, so not in any
  environment."
  ["break" "def" "do" "fn" "if" "quasiquote" "quote" "set" "splice"
   "unquote" "upscope" "var" "while"])

(defn symbol-completer
  "Names defined in the evaluation environment, Janet's core included,
  and the special forms."
  [_]
  (def out (array ;special-forms))
  (var t eval-env)
  (while t
    (eachk k t (when (symbol? k) (array/push out (string k))))
    (set t (table/getproto t)))
  out)

(defn last-form-start
  "Byte index where the last complete top-level form in `src` starts, or nil."
  [src]
  (def p (parser/new))
  (var cand nil)
  (var last-start nil)
  (defn ws? [c] (or (= c 32) (= c 9) (= c 10) (= c 13)))
  (defn top? [] (= "" ((parser/state p) :delimiters)))
  (for i 0 (length src)
    (def c (in src i))
    (when (and (nil? cand) (top?) (not (ws? c))) (set cand i))
    (parser/byte p c)
    (when (= (parser/status p) :error) (break))
    (while (parser/has-more p)
      (parser/produce p)
      (set last-start cand)
      (set cand (if (or (ws? c) (find |(= $ c) ")]}")) nil i))))
  (unless (= (parser/status p) :error)
    (parser/eof p)
    (when (parser/has-more p) (set last-start cand)))
  last-start)

(defn read-forms
  "The forms in Janet source `src`, in order; an error if it's not
  complete or can't be read."
  [src]
  (def p (parser/new))
  (parser/consume p src)
  (parser/eof p)
  (when (= :error (parser/status p)) (error (string "can't read it: " (parser/error p))))
  (def out @[])
  (while (parser/has-more p) (array/push out (parser/produce p)))
  out)

(defn complete-source?
  "Whether Janet source `src` is whole: every bracket and string closed."
  [src]
  (def p (parser/new))
  (parser/consume p src)
  (and (not= :error (parser/status p)) (= "" ((parser/state p) :delimiters))
       (not= :pending (parser/status p))))

(defn evaluate
  "Evaluate the forms of Janet source `src` in eval-env, in order:
  {:value (the last one's) :out (what they printed) :error :trace}. An
  error is caught and its stack trace kept, except cancelling a prompt,
  which goes on up. `file`, if given, is the file it's from, for imports
  relative to it. Evaluated code can prompt too: it runs in the
  command's fiber."
  [src &opt file]
  (def out @"")
  (var value nil)
  (var problem nil)
  (var trace nil)
  (with-dyns [:out out :err out :current-file (or file (dyn :current-file))]
    (try
      (each form (read-forms src) (set value (eval form eval-env)))
      ([err fib]
        (when (= err :cancelled) (propagate err fib))
        (set problem err)
        (def tb @"")
        (when fib (with-dyns [:err tb] (debug/stacktrace fib err "")))
        (set trace (string tb)))))
  {:value value :out (string out) :error problem :trace trace})

(defn- one-line [text]
  (string/join (filter |(not (empty? $)) (map string/trim (string/split "\n" text))) " "))

(defn report
  "Say how an evaluation went: what it printed, if anything, and its
  value; or the error, its stack trace kept for janet-backtrace."
  [ed r]
  (def printed (one-line (r :out)))
  (if (r :error)
    (do (put ed :janet-trace (r :trace))
        (error (string (if (empty? printed) "" (string printed " | "))
                       "error: " (r :error) (if (r :trace) "; janet-backtrace says where" ""))))
    (message ed (string (if (empty? printed) "" (string printed " => ")) (string/format "%q" (r :value)))
             (ed-setting ed :code-table))))

(defn- eval-before-cursor [ed]
  (commit-composition ed)
  (def buf (current ed))
  (def text (n/utf8-encode (b/slice-range buf [0 0] (b/point buf))))
  (def start (last-form-start text))
  (unless start (error "no complete form before the cursor"))
  (evaluate (string/slice text start) (buf :file)))

(defn- symbol-char? [c]
  (not (or (<= c 32) (index-of c (map |(in $ 0) ["(" ")" "[" "]" "{" "}" "\"" "'" "`" "," ";" "@" "|"])))))

(defn- completing-here?
  "Whether the last thing done was completing the name the cursor is
  still at the end of."
  [ed]
  (def buf (current ed))
  (and (buf :completion)
       (index-of (ed :last-command) [:complete-symbol :next-completion :previous-completion])
       (deep= (buf :completion-point) (b/point buf))))

(defn- complete-here
  "Complete the Janet name before the cursor: with no `step`, as spc+45
  does; with 1 or -1, the next or previous candidate."
  [ed &opt step]
  (commit-composition ed)
  (def buf (current ed))
  (def line (b/line-at buf (buf :line)))
  (var start (buf :col))
  (while (and (> start 0) (symbol-char? (in line (dec start)))) (-- start))
  (def text (n/utf8-encode (array/slice line start (buf :col))))
  (unless (completing-here? ed)
    (put buf :completion (make-completion symbol-completer)))
  (def new (if step (((buf :completion) :step) text step) (((buf :completion) :next) text)))
  (unless new (error "no completions"))
  (b/delete-range buf [(buf :line) start] (b/point buf))
  (b/insert-string buf new)
  (put buf :completion-point (b/point buf)))

(defcommand complete-symbol
  "Complete the Janet name before the cursor; again to cycle. Straight
  after, spc+48 and spc+17 step forward and back through the candidates."
  [ed]
  (complete-here ed))

# Straight after completing a name, completion-keymap is in force:
# spc+48 and spc+17 choose among the candidates. At any other time
# those keys are whatever else they are bound to.
(array/push transient-keymaps [completing-here? completion-keymap])

(defcommand next-completion
  "Show the next completion of the name before the cursor." [ed]
  (complete-here ed 1))

(defcommand previous-completion
  "Show the previous completion of the name before the cursor." [ed]
  (complete-here ed -1))

(defcommand next-word "Move to the next word." :repeat [ed]
  (commit-composition ed)
  (b/word-forward (current ed)))

(defcommand previous-word "Move to the previous word." :repeat [ed]
  (commit-composition ed)
  (b/word-backward (current ed)))

(defcommand eval-last-form
  "Evaluate the Janet form before the cursor and show the result, after
  anything it printed." [ed]
  (report ed (eval-before-cursor ed)))

(defcommand eval-print-last-form
  "Evaluate the form before the cursor and insert what it printed, then
  the result." [ed]
  (def r (eval-before-cursor ed))
  (when (r :error) (report ed r))
  (b/insert-string (current ed) (string "\n" (r :out) (string/format "%q" (r :value)) "\n")))

(defcommand eval-expression
  "Type a Janet form, from any buffer, and see its result." [ed]
  (def src (read-field ed "eval:" :tables (ed-setting ed :code-table) :history :janet-expression))
  (when (empty? (string/trim src)) (cancelled))
  (report ed (evaluate src)))

(defcommand eval-region "Evaluate the Janet forms in the region, and show the last one's result." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (unless (buf :mark) (error "no region"))
  (def [a z] (b/ordered (buf :mark) (b/point buf)))
  (report ed (evaluate (n/utf8-encode (b/slice-range buf a z)) (buf :file))))

(defcommand eval-buffer
  "Evaluate the whole buffer as Janet: a module you're changing, say, so
  that what it defines takes effect now." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (when (= :janet-repl (buf :mode))
    (error "this is the REPL: type a form and press return; eval-buffer-in-repl sends another buffer here"))
  (def r (evaluate (b/text buf) (when (buf :file) (absolute (buf :file)))))
  (if (r :error)
    (report ed r)
    (message ed (string "evaluated " (buf :name)
                        (let [p (one-line (r :out))] (if (empty? p) "" (string "; it printed " p)))))))

