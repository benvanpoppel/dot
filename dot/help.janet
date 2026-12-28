# dot/help.janet - help: what keys, commands, functions, modes and
# settings do; Dot's manual and reference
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

(import ./paths)
(import ./key)
(import ./command)
(import ./settings)
(import ./text)
(import ./formats)
(import ./charnames)
(import ./keymap)
(import ./editor)
(import ./modes)
(import ./buffer)
(import ./prompts)
(import ./list)
(import ./eval)
(import ./command :prefix "" :only [defcommand])
(import ./editor :prefix "" :only [editor message])

(defn- read-doc [name missing]
  (def file (paths/doc-file name))
  (unless file (error missing))
  (modes/ensure :document)
  ((get-in modes/defined [:document :open]) file)
  (message "c folds it to sections, return opens one, o lists every heading"))

(defcommand manual
  "Read Dot's manual: its keys, its settings, and each thing it does." []
  (read-doc "manual.md" "the manual isn't here"))

(defcommand reference
  "Read Dot's reference: every command, setting, mode and function,
  from the descriptions in its source." []
  (read-doc "reference.md" "no reference here; make reference writes it"))

(defcommand janet-reference
  "Read the Janet reference: the language guide from janet-lang.org, then
  every function, macro and value Janet has, from its own documentation." []
  (read-doc "janet-reference.md" "no Janet reference here; make janet-reference writes it"))

(defcommand licence "Read Dot's licence, the GNU General Public License." []
  (def file (or (paths/doc-file "COPYING") (find os/stat [(string paths/dot-root "/COPYING")])))
  (unless file (error "the licence isn't here"))
  (buffer/visit-text file)
  (put (buffer/current) :read-only true))

(defcommand janet "Show the Janet interaction buffer." []
  (editor/commit-composition)
  (if-let [buf (find |(= ($ :name) "janet") (editor/buffers))]
    (buffer/show buf)
    (let [buf (buffer/add (text/make :name "janet"))]
      (modes/set-major buf :janet))))

# ------------------------------------------------------------------
# Help

(defn- describe-binding [v]
  (cond
    (keyword? v)
    (let [names (get-in command/defined [v :arg-names] [])]
      (string v (if (empty? names) "" (string " (" (string/join names ", ") ")"))
              ": " (get-in command/defined [v :doc] "")))
    (keymap/binding-name v)))

(defn- help-text "Show `text` in the help buffer, in help mode." [text]
  (buffer/show-text "help" text :help))

(defcommand describe-key "Say what the next key does." []
  (def ed (editor))
  (put ed :prefix nil)
  (var km nil)
  (var v nil)
  (while (or (nil? v) (table? v))
    (def ev (prompts/read-key (fn [width blink]
                        (prompts/show-text (if km (string (km :name) " -") "describe key -") width))))
    (set v (or (if km (keymap/lookup km ev) (keymap/binding ev)) :unbound))
    (when (table? v) (set km v)))
  (message (if (= v :unbound) "not bound" (describe-binding v))))

(defcommand describe-char
  "Say what the character at the cursor is: its Unicode name and code
  point (in a document shown as braille, of the print the cell under
  the cursor begins); an emoji by its name, the whole emoji however many characters
  it takes (a skin tone, a flag's two letters, people joined into a
  family). Names come from Unicode's own lists, as the system has them
  (the package unicode-data) or where unicode-data-path says, read
  only when asked for; without them,
  the code points alone. Read in your message table like any message." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def line (text/line-at buf (buf :line)))
  (def col (buf :col))
  (if (>= col (length line))
    (message "end of line")
    (let [dir (settings/setting buf :unicode-data-path)
          # In a document shown as braille, the print the cell came from.
          [line col] (or (when-let [f (buf :print-at)] (f buf (buf :line) col)) [line col])
          [s e name] (charnames/describe line col dir)
          codes (string/join (map |(string/format "U+%04X" $) (array/slice line s e)) " ")]
      (message (cond
                 name (string name ", " codes)
                 (charnames/available? dir) codes
                 (string codes " (no Unicode names here: install unicode-data, or set unicode-data-path)"))))))

(defcommand describe-command "Show what a command does, and its keys, in the help buffer." [(cmd :command "command")]
  # An old name describes the command as it's called now.
  (def cmd (command/name cmd))
  (def ks (keymap/keys-for cmd))
  (help-text (string (describe-binding cmd) "\n\n"
                     (if (empty? ks) (string "not on any key; run it with spc+x") (string "keys: " (string/join ks ", "))))))

(defn- special-form-text
  "What the Janet reference says of special form `name`: its section,
  from its heading to the next, or nil without the reference."
  [name]
  (when-let [file (paths/doc-file "janet-reference.md")]
    (def lines (string/split "\n" (slurp file)))
    (def start (find-index |(string/has-prefix? (string "## `(" name) $) lines))
    (when start
      (def out @[(string/slice (in lines start) 3)])
      # Up to the next heading, but not a # comment in a code block.
      (var fenced false)
      (var i (inc start))
      (while (< i (length lines))
        (def l (in lines i))
        (when (string/has-prefix? "```" l) (set fenced (not fenced)))
        (when (and (not fenced) (string/has-prefix? "#" l)) (break))
        (array/push out l)
        (++ i))
      (string/trim (string/join out "\n")))))

(defcommand describe-function
  "Show the documentation of a Janet function, variable or special form."
  [(name :symbol "function")]
  (def name (string/trim name))
  (def entry (get eval/env (symbol name)))
  (cond
    entry (help-text (string name "\n" (or (entry :doc) "no documentation")))
    (index-of name eval/special-forms)
    (help-text (string name ", a special form\n\n"
                                (or (special-form-text name)
                                    "The Janet reference (spc+h d j) describes it; make janet-reference writes it.")))
    (error (string "no function " name))))

(defcommand apropos "List commands whose name or description contains a word."
  [(word :string "apropos")]
  (def word (string/ascii-lower (string/trim word)))
  (def names (sort (filter (fn [k] (or (string/find word (string k))
                                       (string/find word (string/ascii-lower (get-in command/defined [k :doc] "")))))
                           (keys command/defined))))
  (when (empty? names) (error (string "nothing about " word)))
  (list/open "apropos" names describe-binding keymap/run-binding))

(defcommand where-is "Say which keys run a command." [(cmd :command "where is")]
  (def cmd (command/name cmd))
  (def ks (keymap/keys-for cmd))
  (message (if (empty? ks)
             (string cmd " is not on any key; run it with spc+x")
             (string cmd " is on " (string/join ks ", ")))))

(defcommand describe-prefix
  "List the keys that follow the prefix just pressed. Pressing spc+h
  after any prefix runs this." []
  (def ed (editor))
  (def {:keymap km :names names} (or (ed :help-prefix) (error "press a prefix, then spc+h")))
  (def pairs (keymap/every-binding km (string/join names " ")))
  (when (empty? pairs) (error (string (string/join names " ") " has no keys yet")))
  (list/open "keys" pairs
               (fn [[k v]] (string k " " (keymap/binding-name v)))
               (fn [[k v]] (unless (table? v) (keymap/run-binding v)))))

(defcommand describe-mode "Describe this buffer's modes, its tables, and the keys its modes add." []
  (def buf (buffer/current))
  (def chain (settings/mode-chain (buf :mode)))
  (buffer/show-text "help"
    (string/join
      (array/concat
        @[(string (modes/title-of (buf :mode)) " mode: " (get-in modes/defined [(buf :mode) :doc] ""))]
        (if (> (length chain) 1)
          @[(string "inherits from: " (string/join (map modes/title-of (slice chain 1)) ", "))] @[])
        (map |(string (get-in modes/minor [$ :title] (string $)) ": " (get-in modes/minor [$ :doc] ""))
             (buf :minor-modes))
        @[(string "source format: " (text/source-format buf) ", view: " (formats/view-name buf))
          (string "input table: " (text/table-for buf :in))
          (string "output table: " (text/table-for buf :out))
          (string "search table: " (text/table-for buf :isearch))]
        # The keys this mode itself adds, not those it inherits.
        (let [km (keymap/modes (buf :mode))
              own (seq [[k v] :pairs (or km @{}) :unless (= k :name)] [(key/to-text k) v])]
          (if (empty? own) @[]
            (array/concat @["keys this mode adds:"]
                          (map (fn [[k v]] (string k " " (keymap/binding-name v))) (sort-by first own)))))
        @["spc+h b lists every key in this buffer"])
      "\n")
    :list))

(defcommand describe-setting "Show a setting: its value here, where that comes from, and what it does."
  [(name :setting "setting")]
  (def buf (buffer/current))
  (def s (settings/all-settings name))
  (help-text
    (string/join
      [(string name ": " (settings/show-value (settings/setting buf name)))
       (string "from: " (settings/setting-source buf name))
       (string "default: " (settings/show-value (s :default)))
       (s :doc)
       (if (s :safe) "folder and file settings may set it" "only set from Dot itself")]
      "\n")))

(defcommand messages "Show recent messages in a buffer." []
  (def ed (editor))
  (def log (array/slice (ed :message-log)))
  (def buf (buffer/show-text "messages" (string/join log "\n")))
  (text/goto buf [(dec (text/line-count buf)) 0]))

(defcommand time "Say the time and the date." []
  (message (editor/time-text)))
