# dot/help.janet - commands by name, keys, and help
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

# Commands by name, keys and help: naming keys, running a
# command by name, describing things, rebinding keys.

(import ./native)
(import ./charnames)
(import spork/path)
(import spork/sh)
(import ./paths :export true)
(import ./cells)
(import ./buffer)
(import ./render)
(import ./tables)
(import ./formats)
(import ./editor :prefix "" :export true)
(import ./modes :prefix "" :export true)
(import ./editing :prefix "" :export true)
(import ./evaluation :prefix "" :export true)
(import ./visiting :prefix "" :export true)

# ------------------------------------------------------------------
# Key names (used by help and command/execute)

(defn- binding-name [v]
  (cond
    (keyword? v) (string v)
    (table? v) (string (v :name) " prefix")
    (function? v) "function"
    (string v)))

(defn- every-binding
  "Pairs of [key-names binding] for a keymap and its prototypes."
  [km &opt prefix]
  (def out @[])
  (def seen @{})
  (var t km)
  (while t
    (eachp [k v] t
      # Under a prefix, Alt with a letter is the same key as the letter
      # typed (Alt still held, typing mode's Alt layers): not listed twice
      (unless (or (= k :name) (seen k)
                  (and prefix (indexed? k) (= :alt (first k)) (= 2 (length k))
                       (= v (get t [:char (string (in k 1))]))))
        (put seen k true)
        (def kname (string (if prefix (string prefix " ") "") (key/to-text k)))
        (array/push out [kname v])
        (when (table? v) (array/concat out (every-binding v kname)))))
    (set t (table/getproto t)))
  (sort-by first out))

(defn keymap/keys-for
  "Readable names of the keys that run `command` in the current buffer."
  [command]
  (def buf (buffer/current))
  (def pairs (array/concat
               (mapcat |(every-binding (get keymap/minor-modes $ @{})) (buf :minor-modes))
               (every-binding (keymap/major buf))))
  (def names (distinct (map first (filter |(= (last $) command) pairs))))
  # The braille keyboard's keys first, then a computer keyboard's
  (def modified? |(peg/match ~(+ "alt+" "ctrl+" "meta+" "shift+") $))
  (array/concat (filter |(not (modified? $)) names) (filter modified? names)))

# ------------------------------------------------------------------
# Running commands by name

(defn command/complete
  "The commands a typed `typed` could mean: the command of that typed, or
  that used to have it; for the typed of a module, its open command (mail
  is mail/open); every command starting with it; or, failing those, the
  command whose typed after its prefix is `typed`, or every command whose
  typed after its prefix starts with it."
  [typed]
  (def all (map string (keys command/defined)))
  (defn after-slash [c] (if-let [i (string/find "/" c)] (string/slice c (inc i)) c))
  (def by-start (sort (filter |(string/has-prefix? typed $) all)))
  (cond
    (get command/defined (keyword typed)) @[(keyword typed)]
    (get command/renamed (keyword typed)) @[(command/name (keyword typed))]
    (get command/defined (keyword typed "/open")) @[(keyword typed "/open")]
    # Typing the part after the prefix finds a command too: save is
    # buffer/save, cursor/next-word cursor/next-word.
    (not (empty? by-start)) (map keyword by-start)
    (let [exact (filter |(= typed (after-slash $)) all)]
      (if (= 1 (length exact))
        @[(keyword (first exact))]
        (map keyword (sort (filter |(string/has-prefix? typed (after-slash $)) all)))))))

(defcommand command/execute "Run a command by name." []
  (def ed (editor))
  (editor/commit-composition)
  # The named command sees the command before this one, so that e.g.
  # editing/paste-older works after a paste, and keeps any numeric argument.
  (def previous (ed :last-command))
  (def arg (editor/argument))
  # spc+1 and spc+4 step through the commands run before.
  (def name (string/trim (string/ascii-lower (prompts/read-field "command" :completer command/completer
                                                      :history :command))))
  (def matches (command/complete name))
  (def hs (get-in ed [:histories :command]))
  # What you typed is in the history; what it ran is more use there.
  (when (and hs (= name (last hs))) (array/pop hs))
  (put ed :last-command previous)
  (put ed :arg arg)
  (case (length matches)
    0 (error-message (string "no command " name))
    1 (let [cmd (first matches)
            before (ed :message)]
        (when (and hs (not= (string cmd) (last hs))) (array/push hs (string cmd)))
        (call-command cmd)
        # With show-tips? on, as Emacs does: if the command has a key,
        # mention it, unless the command said something itself.
        (def ks (keymap/keys-for cmd))
        (when (and (= before (ed :message)) (not (empty? ks)))
          (editor/tip (string cmd " is on " (string/join (take 3 ks) ", ")))))
    (message (string/join (map string (take 5 matches)) " "))))

# ------------------------------------------------------------------
# Help

(defn- describe-binding [v]
  (cond
    (keyword? v)
    (let [names (get-in command/defined [v :arg-names] [])]
      (string v (if (empty? names) "" (string " (" (string/join names ", ") ")"))
              ": " (get-in command/defined [v :doc] "")))
    (binding-name v)))

# Help text stays up in a buffer of its own, in help mode: q (typed, or
# the braille letter) closes it; dot 7, or a computer keyboard's Escape,
# puts it to the back for later.
(defmode help
  "Help: what help/describe-function, help/describe-command, help/describe-mode and
  help/describe-setting show. q closes it; dot 7, or a computer keyboard's
  Escape, puts it to the back, still there."
  :parent :text :title "Help"
  :bindings {(key/letter "12345") :buffer/kill
             [:char "q"] :buffer/kill
             (key/letter "7") :buffer/bury
             [:key :escape] :buffer/bury})

(defn- help-text "Show `text` in the help buffer, in help mode." [text]
  (buffer/show-text "help" text :help))

(defn- run-binding [v]
  (cond (keyword? v) (call-command v)
        (function? v) (v)))

(defcommand help/describe-key "Say what the next key does." []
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

(defcommand help/describe-char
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
  (def line (buffer/line-at buf (buf :line)))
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

# ------------------------------------------------------------------
# Rebinding keys
#
# keymap/bind-globally and keymap/bind-locally ask for a key, pressed on the
# display, then for the command it should run. A key may be several
# presses: after a prefix such as spc+f, Dot waits for the next, which
# can be any control: spc+f f, spc+f spc+f and spc+f thumb-left are
# three different keys, none standing in for another. Locally
# means in the current buffer's major mode (and the modes built on it).
# An empty answer takes the binding away; a local one then falls back
# to what the key does everywhere.
#
# They have no keys of their own, on purpose: run them by name
# (spc+x). spc+123456 cancels, so it can't be rebound this way. What
# they change lasts until Dot quits; (bind ...) in init.janet is for
# keeps.

(defn prompts/read-key-sequence
  "Read a key from the display, following prefix keymaps from `top`
  until a press that isn't a prefix. Returns [keys names]: the keys as
  keymaps hold them, and their names (\"spc+f x\")."
  [top lbl]
  (def ks @[])
  (def names @[])
  (var km nil)
  (var done false)
  (while (not done)
    (def ev (prompts/read-key (fn [width blink]
                           (prompts/show-text (string lbl ": " (string/join names " ") (if (empty? names) "" " ") "-") width))))
    (when (prompts/cancel? ev) (command/abandon))
    # Any control counts, after a prefix as much as on its own: a
    # letter, a chord, a thumb key, a routing key.
    (when-let [key (key/of-event ev)]
      (def v (keymap/lookup (or km top) ev))
      (array/push ks key)
      (array/push names (key/to-text key))
      (if (table? v) (set km v) (set done true))))
  [ks (string/join names " ")])

(defn keymap/bind-sequence
  "Bind the key sequence `ks` to `binding` in `keymap` (nil unbinds).
  Prefix keymaps the keymap only inherits get a table of its own that
  still inherits the rest, so one new binding hides nothing else."
  [keymap ks binding]
  (var m keymap)
  (each k (slice ks 0 -2)
    (def own (table/rawget m k))
    (set m (if (table? own)
             own
             (let [inherited (get m k)
                   fresh @{:name (if (table? inherited) (inherited :name) (key/to-text k))}]
               (when (table? inherited) (table/setproto fresh inherited))
               (put m k fresh)
               fresh))))
  (put m (last ks) binding)
  binding)

(defn- rebind [keymap where]
  (def ed (editor))
  (editor/commit-composition)
  (put ed :prefix nil)
  (def [ks names] (prompts/read-key-sequence keymap "bind key"))
  (var at keymap)
  (each k (slice ks 0 -2) (set at (get at k)))
  (def now (get at (last ks)))
  (def answer (string/trim (string/ascii-lower
                             (prompts/read-field (string "bind " names (if now (string " (" (binding-name now) ")") "") " to:")
                                         :completer command/completer :history :command))))
  (if (empty? answer)
    (do (keymap/bind-sequence keymap ks nil)
        (def left (get at (last ks)))
        (message (if left
                      (string names " is back to " (binding-name left))
                      (string names " now does nothing" where))))
    (let [matches (command/complete answer)]
      (case (length matches)
        0 (error (string "no command " answer))
        1 (do (keymap/bind-sequence keymap ks (first matches))
              (message (string names " now runs " (first matches) where)))
        (error (string/join (map string (take 5 matches)) " "))))))

(defcommand keymap/bind-globally
  "Change what a key does everywhere: press the key, then name the
  command. An empty answer takes the binding away." []
  (rebind keymap/global ""))

(defcommand keymap/bind-locally
  "Change what a key does in this buffer's mode: press the key, then
  name the command. An empty answer gives the key back what it does
  everywhere." []
  (def mode ((buffer/current) :mode))
  (unless (keymap/modes mode)
    (put keymap/modes mode (table/setproto @{} keymap/global)))
  (rebind (keymap/modes mode) (string " in " (modes/title-of mode) " mode")))

(defcommand help/describe-command "Show what a command does, and its keys, in the help buffer." [(cmd :command "command")]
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

(defcommand help/describe-function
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

(defcommand eval/backtrace "Show where the last Janet error came from: its stack trace." []
  (def ed (editor))
  (def trace (or (ed :janet-trace) (error "no Janet error to trace")))
  (buffer/show-text "backtrace" trace))

(defcommand help/apropos "List commands whose name or description contains a word."
  [(word :string "apropos")]
  (def word (string/ascii-lower (string/trim word)))
  (def names (sort (filter (fn [k] (or (string/find word (string k))
                                       (string/find word (string/ascii-lower (get-in command/defined [k :doc] "")))))
                           (keys command/defined))))
  (when (empty? names) (error (string "nothing about " word)))
  (list/open "apropos" names describe-binding run-binding))

(defcommand help/where-is "Say which keys run a command." [(cmd :command "where is")]
  (def cmd (command/name cmd))
  (def ks (keymap/keys-for cmd))
  (message (if (empty? ks)
             (string cmd " is not on any key; run it with spc+x")
             (string cmd " is on " (string/join ks ", ")))))

(defcommand keymap/list-local "List the keys that work in this buffer." []
  (def buf (buffer/current))
  (def pairs (array/concat
               (mapcat |(every-binding (get keymap/minor-modes $ @{})) (buf :minor-modes))
               (every-binding (keymap/major buf))))
  (list/open "keys" pairs
               (fn [[k v]] (string k " " (binding-name v)))
               (fn [[k v]] (unless (table? v) (run-binding v)))))

(defcommand help/describe-prefix
  "List the keys that follow the prefix just pressed. Pressing spc+h
  after any prefix runs this." []
  (def ed (editor))
  (def {:keymap km :names names} (or (ed :help-prefix) (error "press a prefix, then spc+h")))
  (def pairs (every-binding km (string/join names " ")))
  (when (empty? pairs) (error (string (string/join names " ") " has no keys yet")))
  (list/open "keys" pairs
               (fn [[k v]] (string k " " (binding-name v)))
               (fn [[k v]] (unless (table? v) (run-binding v)))))

(defcommand help/describe-mode "Describe this buffer's modes, its tables, and the keys its modes add." []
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
        @[(string "source format: " (buffer/source-format buf) ", view: " (formats/view-name buf))
          (string "input table: " (buffer/table-for buf :in))
          (string "output table: " (buffer/table-for buf :out))
          (string "search table: " (buffer/table-for buf :isearch))]
        # The keys this mode itself adds, not those it inherits.
        (let [km (keymap/modes (buf :mode))
              own (seq [[k v] :pairs (or km @{}) :unless (= k :name)] [(key/to-text k) v])]
          (if (empty? own) @[]
            (array/concat @["keys this mode adds:"]
                          (map (fn [[k v]] (string k " " (binding-name v))) (sort-by first own)))))
        @["spc+h b lists every key in this buffer"])
      "\n")
    :list))

(defn- show-value [v] (string/format "%j" v))

(defcommand help/describe-setting "Show a setting: its value here, where that comes from, and what it does."
  [(name :setting "setting")]
  (def buf (buffer/current))
  (def s (settings/all-settings name))
  (help-text
    (string/join
      [(string name ": " (show-value (settings/setting buf name)))
       (string "from: " (settings/setting-source buf name))
       (string "default: " (show-value (s :default)))
       (s :doc)
       (if (s :safe) "folder and file settings may set it" "only set from Dot itself")]
      "\n")))

(defcommand settings/change
  "Change a setting for this buffer, or for every buffer if a numeric
  argument (spc+u) was given. Typed, the value is Janet data, e.g.
  :expand, 5, [:modified :time]. Returns the value."
  [(name :setting "change") (value :data "value")]
  (if (editor/argument)
    (settings/set-global name value)
    (settings/set-local (buffer/current) name value))
  (when (called-as-command?)
    (message (string name " " (show-value value) (if (editor/argument) " everywhere" ""))))
  value)

(defcommand settings/unset-local "Drop this buffer's own value of a setting, so it inherits again."
  [(name :setting "unset")]
  (settings/kill-local (buffer/current) name)
  (message (string name " " (show-value (settings/current name)) " from " (settings/setting-source (buffer/current) name))))

(defcommand settings/list "List every setting with its value here; return describes one." []
  (def buf (buffer/current))
  (list/open "settings" (sort (keys settings/all-settings))
               (fn [k] (string k " " (show-value (settings/setting buf k)) ", " (settings/setting-source buf k)))
               (fn [k]
                 (buffer/show buf)
                 (call-command :help/describe-setting k))))

(defcommand settings/reload-file-settings "Read this buffer's folder and file settings again." []
  (def buf (buffer/current))
  (unless (buf :file) (error "this buffer has no file"))
  (def problems (settings/load-file-settings buf (buf :file) (string/join (map native/utf8-encode (take 3 (buf :lines))) "\n")))
  (message (if (empty? problems) "settings reloaded" (string/join problems "; "))))

(defcommand help/messages "Show recent messages in a buffer." []
  (def ed (editor))
  (def log (array/slice (ed :message-log)))
  (def buf (buffer/show-text "messages" (string/join log "\n")))
  (buffer/goto buf [(dec (buffer/line-count buf)) 0]))

(def- day-names ["Sunday" "Monday" "Tuesday" "Wednesday" "Thursday" "Friday" "Saturday"])
(def- month-names ["January" "February" "March" "April" "May" "June" "July" "August"
                   "September" "October" "November" "December"])

(defn editor/time-text
  "The time and date as Dot says them, the time first: 16:31, Sunday 22
  November 2026. `at` is seconds since 1970 (default: now)."
  [&opt at]
  (def t (os/date at true))
  (string/format "%02d:%02d, %s %d %s %d" (t :hours) (t :minutes)
                 (in day-names (t :week-day)) (inc (t :month-day))
                 (in month-names (t :month)) (t :year)))

(defn editor/date-text
  "Today's date as Dot writes it: Sunday 22 November 2026. With `time`,
  the time after it: Sunday 22 November 2026, 16:31."
  [&opt time]
  (def t (os/date nil true))
  (string (in day-names (t :week-day)) " " (inc (t :month-day)) " " (in month-names (t :month)) " " (t :year)
          (if time (string/format ", %02d:%02d" (t :hours) (t :minutes)) "")))

(defcommand editing/insert-date
  "Put today's date at the cursor; with spc+u first, the time too. In a
  braille buffer it goes in as braille, in your output table." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def text (editor/date-text (editor/argument)))
  (if (formats/braille-canonical? buf)
    (buffer/insert buf (native/utf8-decode (get (native/louis-translate (buffer/table-for buf :out) text) :braille)))
    (buffer/insert-string buf text)))

(defcommand help/time "Say the time and the date." []
  (message (editor/time-text)))

(defcommand buffer/info
  "Say where you are and what the buffer is: its name, position, state,
  modes, and whatever the modes add (like Emacs's mode line)." []
  (message (modes/line (buffer/current))))

