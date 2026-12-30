# dot/settings.janet - settings, and where each value comes from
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

# Settings: Dot's variables, with global, mode, folder, file and buffer
# values.
#
# A setting is declared once with defsetting (name, default, doc, and
# optionally what values it accepts). Its value for a buffer is found by
# (setting buf :name), looking in this order and taking the first value
# set:
#
#   1. the buffer itself            (set-local)
#   2. the buffer's minor modes     (minor-mode-settings), in order
#   3. the file's own settings      (a "dot:" line in the file, or a
#                                    sidecar <file>.dot)
#   4. folder settings              (.dot files in the file's folder and
#                                    the folders above it, nearest first)
#   5. the buffer's major mode      (mode-settings)
#   6. global                       (set-global)
#   7. the declared default
#
# Folder and file settings are read as Janet data with `parse`; nothing
# in them is ever run. Only settings declared :safe may be set that way.

(import spork/path)
(import ./paths)
(import ./hooks)
(import ./native)
(import ./command)
(import ./command :prefix "" :only [call-command called-as-command? defcommand])

(hooks/later editor editor/argument message)
(hooks/later buffer buffer/current buffer/show)
(hooks/later list list/open)

(def all-settings "Declared settings: name -> {:default :doc :check :safe}." @{})

(def global "Global values, over the declared defaults." @{})

(def- declared-ahead
  "Values given to set-global with :declare for settings not declared
  yet (those of apps that load when first used): name -> [value]."
  @{})

(def mode-settings "Values by major mode: mode -> table." @{})

(def minor-mode-settings "Values by minor mode: mode -> table." @{})

(def mode-parents
  "Each major mode's parent, if it has one (see modes.janet): a mode
  inherits its parent's settings and keys."
  @{})

(defn glob-match?
  "True if file name `name` matches glob `pattern`, ignoring case: * any
  run of characters, ? any one. A pattern starting with a dot and with
  no wildcards is a suffix (\".janet\" is \"*.janet\")."
  [pattern name]
  (def p (string/ascii-lower (if (and (string/has-prefix? "." pattern)
                                      (not (string/find "*" pattern)) (not (string/find "?" pattern)))
                               (string "*" pattern) pattern)))
  (def t (string/ascii-lower name))
  (defn m [i j]
    (cond
      (= i (length p)) (= j (length t))
      (= (in p i) 42) (or (m (inc i) j) (and (< j (length t)) (m i (inc j))))
      (= j (length t)) false
      (or (= (in p i) 63) (= (in p i) (in t j))) (m (inc i) (inc j))
      false))
  (m 0 0))

(defn glob-weight
  "How specific a glob is: its characters other than wildcards."
  [pattern]
  (length (filter |(not (index-of $ [42 63])) pattern)))

(defn mode-chain
  "A major mode and its ancestors, the mode itself first. A mode with
  several parents has them in order, and an ancestor they share comes
  after all of them."
  [mode]
  (def out @[])
  (defn add [m above]
    (unless (index-of m above)
      # Met again: it goes after what led here this time.
      (when-let [i (index-of m out)] (array/remove out i))
      (array/push out m)
      (def ps (mode-parents m))
      (each p (cond (nil? ps) [] (indexed? ps) ps [ps]) (add p [;above m]))))
  (when mode (add mode []))
  out)

(defn- squash [s]
  (string/join (filter |(not (empty? $)) (string/split " " (string/replace-all "\n" " " s))) " "))

# ------------------------------------------------------------------
# Types
#
# A setting's :type says what values it takes, and so how Customise
# shows and changes it:
#
#   :boolean   on or off                      dot 8 toggles
#   :choice    one of :choices                dot 8 cycles (up to
#                                             cycle-limit), else a menu
#   :set       some of :choices, in order     a menu where dot 8 ticks
#   :number    a number                       an edit field
#   :string    text                           an edit field
#   :keyword   a keyword                      an edit field
#   :table     a translation table name       an edit field, completing
#   :data      any Janet data                 an edit field, as Janet
#
# :choices is a list, or a function returning one (for choices that
# grow, such as source formats). :nullable allows nil, shown as "none".
# :check is an extra test, for what the type can't say.

(def cycle-limit "A :choice with at most this many choices cycles; more get a menu." 4)

(defn choices-of
  "The choices of a :choice or :set setting."
  [s]
  (def c (s :choices))
  (if (function? c) (c) (or c [])))

(defn type-ok?
  "True if `value` suits setting description `s`."
  [s value]
  (and
    (or (and (nil? value) (s :nullable))
        (case (s :type)
          :boolean (or (= value true) (= value false))
          :choice (truthy? (index-of value (choices-of s)))
          :set (and (indexed? value) (all |(index-of $ (choices-of s)) value))
          :number (number? value)
          :string (string? value)
          :keyword (keyword? value)
          :table (string? value)
          true))
    (if-let [c (s :check)] (truthy? (c value)) true)))

(defn value-text
  "A setting value as Customise shows it: on, off, none, plain words."
  [value]
  (cond
    (= value true) "on"
    (= value false) "off"
    (nil? value) "none"
    (keyword? value) (string value)
    (string? value) value
    (indexed? value) (if (empty? value) "none" (string/join (map value-text value) ", "))
    (string/format "%j" value)))

# ------------------------------------------------------------------
# Groups
#
# Settings are found at the end of a chain of groups, as in Emacs's
# Customise: the group :dot holds all of Dot's, with groups inside it.

(def groups "Groups: name -> {:doc :parent}." @{})

(defn define-group "Declare a settings group for Customise; :parent is the group it is in." [name docstring &named parent]
  (put groups name @{:doc (squash docstring) :parent parent})
  name)

(defmacro defgroup
  "(defgroup name \"doc\" :parent :dot)"
  [name docstring & opts]
  ~(,define-group ,(keyword name) ,docstring ,;opts))

(defn group-members
  "The groups and settings directly in group `g`, each sorted by name:
  [subgroups settings]."
  [g]
  [(sort (seq [[k v] :pairs groups :when (= (v :parent) g)] k))
   (sort (seq [[k v] :pairs all-settings :when (= (v :group) g)] k))])

(define-group :dot "Everything Dot has to set.")

# ------------------------------------------------------------------
# Declaring settings

(defn define-setting
  "Declare a setting. Options: :type (see Types; :data if not given),
  :choices, :nullable, :check, :group (:dot if not given), :safe, true
  if folder and file settings may set it, and :permanent, true if a
  buffer's own value survives a change of major mode."
  [name dflt docstring &named type choices nullable check group safe permanent]
  (put all-settings name @{:default dflt :doc (squash docstring)
                      :type (or type :data) :choices choices
                      :nullable (truthy? nullable) :check check
                      :group (or group :dot) :safe (truthy? safe)
                      :permanent (truthy? permanent)})
  (hooks/run-hooks :setting-declared name)
  # After the hooks, so that this beats a value saved in custom.janet,
  # as set-global in init.janet does for a setting already declared. A
  # value the setting can't take is dropped: declaring must not fail.
  (when-let [ahead (declared-ahead name)]
    (put declared-ahead name nil)
    (when (type-ok? (all-settings name) (in ahead 0))
      (put global name (in ahead 0))))
  name)

(defmacro defsetting
  "(defsetting name default \"doc\" :type :choice :choices [...] :group g :safe true)

  In a module's own file the setting's name is the module's name, a
  slash and `name`, as a command's is: in mail.janet, (defsetting
  account ...) declares mail/account. Dot's own settings, declared
  here in settings.janet, have no prefix, nor do those declared in
  init.janet or evaluated code. `name` itself has no slash."
  [name dflt docstring & opts]
  (when (string/find "/" name)
    (error (string "defsetting " name ": a setting is named without a slash; "
                   "its module's name is put on for it")))
  (def prefix (let [p (command/prefix-here)] (unless (= p "settings") p)))
  ~(,define-setting ,(keyword (if prefix (string prefix "/" name) name)) ,dflt ,docstring ,;opts))

(def renamed-settings
  "Settings that had other names: old -> new. An old name is read as the
  new wherever a setting is named (custom.janet, which is saved again
  with the new; a file's or folder's settings; init.janet). Interactive
  fiction's are now the dot-intfiction app's."
  {
   # Named by their modules since December 2026.
   :language-run-command :language/run-command
   :tags-table :tags/table
   :ctags-program :tags/ctags-program
   # On/off settings end in ? since December 2026.
   :chess/dark-squares :chess/dark-squares?
   :claude/ask-permission :claude/ask-permission?
   :codebreaker/repeats :codebreaker/repeats?
   :cursor-blink :cursor-blink?
   :document/emphasis :document/emphasis?
   :files/hidden :files/hidden?
   :fourfall/blink-piece :fourfall/blink-piece?
   :fourfall/timed :fourfall/timed?
   :mail/send-at-once :mail/send-at-once?
   :places/remember :places/remember?
   :require-chord-for-backspace :require-chord-for-backspace?
   :split-sequences :split-sequences?
   :translate-notes-buffer :translate-notes-buffer?
   :compress-format :archives/format
   :document-emphasis :document/emphasis?
   :document-pandoc :pandoc-program
   :document-paragraphs :document/paragraphs
   :document-pdftotext :document/pdftotext-program
   :document-run-in-headings :document/run-in-headings
   :document-styles :document/styles
   :document-table :document/table
   :document-tables :document/tables
   :fiction-folder :intfiction/folder
   :fiction-interpreters :intfiction/interpreters
   :fiction-show-windows :intfiction/show-windows
   :fiction-width :intfiction/width
   :fiction/folder :intfiction/folder
   :fiction/interpreters :intfiction/interpreters
   :fiction/show-windows :intfiction/show-windows
   :fiction/width :intfiction/width
   :file-fields :files/fields
   :file-hidden :files/hidden?
   :file-sort :files/sort
   :mail-account :mail/account
   :mail-attachments-folder :mail/attachments-folder
   :mail-himalaya :mail/himalaya-program
   :mail-list-size :mail/list-limit
   :mail-neverest :mail/neverest-program
   :mail-sync-minutes :mail/sync-minutes
   :mail-sync-timeout :mail/sync-timeout
   :places-kept :places/limit
   :remember-places :places/remember?
   :search-file-limit :writing/search-limit
   :spell-language :writing/spell-language
   :spell-program :writing/spell-program})

(defn setting-name
  "A setting's name now: `name` itself, or what it was renamed to."
  [name]
  (get renamed-settings name name))

(defn check-value
  "Error unless `value` is acceptable for setting `name`."
  [name value]
  (def name (setting-name name))
  (def s (get all-settings name))
  (unless s (error (string "no setting " name)))
  (unless (type-ok? s value)
    (error (string/format "%s can't be %s" name (value-text value))))
  value)

# ------------------------------------------------------------------
# Lookup

(defn- has? [t name] (and t (not (nil? (table/rawget t name)))))

(defn- sources
  "Where a buffer's values come from, in lookup order: [label table] pairs."
  [buf]
  (array/concat
    @[["buffer" (get buf :locals)]]
    (map |[(string $ " mode") (get minor-mode-settings $)] (get buf :minor-modes []))
    @[["file" (get buf :file-settings)]]
    (map |["folder" $] (get buf :folder-settings []))
    # The major mode, then the modes it inherits from.
    (map |[(string $ " mode") (get mode-settings $)] (mode-chain (get buf :mode)))
    @[["global" global]]))

(defn setting
  "The value of setting `name` for `buf` (buf may be nil for global)."
  [buf name]
  (def name (setting-name name))
  (def s (get all-settings name))
  (unless s (error (string "no setting " name)))
  (var value nil)
  (var found false)
  (when buf
    (each [_ t] (sources buf)
      (when (and (not found) (has? t name))
        (set value (in t name))
        (set found true))))
  (cond found value
        (has? global name) (in global name)
        (s :default)))

(defn setting-source
  "Where the value of `name` for `buf` comes from, as text."
  [buf name]
  (def name (setting-name name))
  (or (some (fn [[where t]] (when (has? t name) where)) (sources buf))
      "default"))

(defn setting-mode
  "The major mode whose value of `name` is `buf`'s: its own mode or one
  it inherits from; nil if the value comes from anywhere else."
  [buf name]
  (def name (setting-name name))
  (def modes (mode-chain (get buf :mode)))
  (def from (setting-source buf name))
  (find |(and (= from (string $ " mode"))
              (when-let [t (get mode-settings $)] (has? t name)))
        modes))

(defn set-local
  "Give `buf` its own value of a setting."
  [buf name value]
  (def name (setting-name name))
  (check-value name value)
  (unless (buf :locals) (put buf :locals @{}))
  (put (buf :locals) name value)
  value)

(defn kill-all-locals
  "Drop all of `buf`'s own values except permanent ones, as a change of
  major mode does."
  [buf]
  (when-let [l (buf :locals)]
    (each k (keys l)
      (unless (get-in all-settings [k :permanent]) (put l k nil)))))

(defn kill-local
  "Drop `buf`'s own value, so it inherits again."
  [buf name]
  (when-let [l (buf :locals)] (put l (setting-name name) nil))
  nil)

(defn set-global
  "Set a setting for every buffer that has no nearer value. With a
  truthy `declare` (:declare), a setting nothing has declared yet is
  given the value when it is declared, as an app's is when the app
  first loads. Its name isn't checked, and a value it can't take is
  dropped then."
  [name value &opt declare]
  (def name (setting-name name))
  (if (and declare (nil? (all-settings name)))
    (put declared-ahead name [value])
    (do
      (check-value name value)
      (put global name value)))
  value)

(defn set-for-mode
  "Set a value for every buffer in major mode `mode`."
  [mode name value]
  (def name (setting-name name))
  (check-value name value)
  (unless (mode-settings mode) (put mode-settings mode @{}))
  (put (mode-settings mode) name value)
  value)

# ------------------------------------------------------------------
# Folder and file settings
#
# The format, in a .dot file or after "dot:" on a file's first lines:
#
#   {:route-style :expand
#    :status-cells [:modified :time]
#    :modes {:janet {:output-table "en-us-comp8.ctb"}}}
#
# Keys are setting names; :modes holds values for particular major
# modes; :mode (file settings only) chooses the buffer's major mode.

(defn- parse-data
  "One form of Janet data from text, never evaluated, or an error."
  [text]
  (def p (parser/new))
  (parser/consume p text)
  (parser/eof p)
  (when (= (parser/status p) :error) (error (string "can't read settings: " (parser/error p))))
  (unless (parser/has-more p) (error "no settings found"))
  (def v (parser/produce p))
  (unless (dictionary? v) (error "settings must be a {...} table"))
  v)

(defn- select
  "The settings from data `d` that apply in `mode`, keeping only safe
  ones. Returns [table ignored-names]."
  [d mode]
  (def out @{})
  (def ignored @[])
  (defn take-from [src]
    (eachp [k v] src
      (unless (index-of k [:modes :mode :file-modes])
        (def k (setting-name k))
        (def s (get all-settings k))
        (cond
          (nil? s) (array/push ignored k)
          (not (s :safe)) (array/push ignored k)
          (try (do (check-value k v) true) ([_] false)) (put out k v)
          (array/push ignored k)))))
  (take-from d)
  # Values for the mode's ancestors first, so the mode's own win.
  (each m (reverse (mode-chain mode))
    (when-let [t (get-in d [:modes m])] (take-from t)))
  [out ignored])

(defn- folder-files
  "The .dot files that apply to `path`, nearest folder first."
  [path]
  (def out @[])
  (var dir (paths/folder-of (paths/absolute path)))
  (var last-dir nil)
  (while (and dir (not= dir last-dir) (not (empty? dir)))
    (def f (path/join dir ".dot"))
    (when (= :file (os/stat f :mode)) (array/push out f))
    (set last-dir dir)
    (set dir (if (= dir "/") nil (paths/folder-of dir))))
  out)

(defn- header-settings
  "The text after \"dot:\" on one of a file's first three lines, or nil.
  The comment around it does not matter: \"# dot: {...}\",
  \"<!-- dot: {...} -->\" and so on."
  [text]
  (var found nil)
  (each line (take 3 (string/split "\n" text))
    (when-let [i (and (nil? found) (string/find "dot:" line))]
      (def rest (string/slice line (+ i 4)))
      (when-let [open (string/find "{" rest)]
        # Read just the {...} form; anything after it (a comment closer)
        # is left alone.
        (def p (parser/new))
        (var done false)
        (each c (string/slice rest open)
          (unless done
            (parser/byte p c)
            (when (parser/has-more p) (set done true))))
        (when done (set found (parser/produce p))))))
  (when (dictionary? found) found))

(defn- folder-mode
  "The mode a folder's .dot data maps file `name` to, by its :file-modes
  {glob mode}: the most specific matching glob, or nil."
  [d name]
  (var best nil)
  (eachp [g m] (get d :file-modes {})
    (when (and (string? g) (keyword? m) (glob-match? g name)
               (or (nil? best) (> (glob-weight g) (glob-weight (first best)))))
      (set best [g m])))
  (when best (last best)))

(defn load-file-settings
  "Read the settings that apply to a buffer visiting `path` from its
  sidecar or header and its folders. Sets :file-settings,
  :folder-settings and maybe :mode on `buf`: the file's own :mode, else
  the nearest folder's :file-modes mapping for the file's name, else the
  mode it already has. `text` is the file's contents (for the header).
  Returns a list of problems, if any."
  [buf path text]
  (def problems @[])
  (defn report [where ignored]
    (unless (empty? ignored)
      (array/push problems (string where ": ignored " (string/join (map string ignored) ", ")))))
  # File: a sidecar, else a header line.
  (def sidecar (string path ".dot"))
  (def file-data
    (try
      (cond (os/stat sidecar) (parse-data (slurp sidecar))
            text (header-settings text))
      ([err] (array/push problems (string sidecar ": " err)) nil)))
  # Folders, nearest first.
  (def folder-data
    (seq [f :in (folder-files path)
          :let [d (try (parse-data (slurp f))
                       ([err] (array/push problems (string f ": " err)) nil))]
          :when d]
      [f d]))
  # The mode: the file's own, else a folder's mapping.
  (def name (path/basename path))
  (def own (and file-data (file-data :mode)))
  (cond
    (keyword? own) (put buf :mode own)
    own (array/push problems "file: :mode must be a keyword")
    (when-let [m (some (fn [[_ d]] (folder-mode d name)) folder-data)]
      (put buf :mode m)))
  (when file-data
    (def [t ignored] (select file-data (buf :mode)))
    (put buf :file-settings t)
    (report "file settings" ignored))
  (put buf :folder-settings
       (seq [[f d] :in folder-data]
         (def [t ignored] (select d (buf :mode)))
         (report f ignored)
         t))
  problems)

# ------------------------------------------------------------------
# Dot's own settings

(defgroup display "How things show on the line." :parent :dot)
(defgroup status "Status cells." :parent :display)
(defgroup braille "Braille input and reading." :parent :dot)
(defgroup tables "Translation tables." :parent :braille)
(defgroup prompts "Messages and prompts." :parent :dot)

(defsetting source-format :text
  "What a buffer's text is: :text for print, :braille for Unicode
  braille, or another format defined in formats.janet."
  :type :choice :choices [:text :braille] :group :braille :safe true :permanent true)

(defsetting indent-display :blanks
  "How a line's indentation shows where lines are kept (program source):
  blanks shows it as it is; number shows how far it's indented as a
  number at the left end of the display, and the line's text from its
  first character."
  :type :choice :choices [:blanks :number] :group :display :safe true)

(defsetting wrap :auto
  "How text fills the display: reflow joins each paragraph (lines up to
  a blank line) and wraps it to fill every display line; lines keeps
  each line of text on display lines of its own, for code and
  preformatted text. auto reflows print and keeps braille's lines."
  :type :choice :choices [:auto :reflow :lines] :group :display :safe true)

(defsetting unicode-data-path nil
  "The folder with Unicode's lists of names (UnicodeData.txt, and
  emoji-test.txt in it or in its emoji folder), for describe-char. nil:
  where systems put them (/usr/share/unicode: Debian's and Raspberry Pi
  OS's package unicode-data; Fedora's, Arch's and Homebrew's places)."
  :type :string :nullable true :group :dot)

(defsetting pandoc-program "pandoc"
  "The pandoc program, which reads and writes documents for the viewer,
  for export and for mail: a name on your PATH, or a full path."
  :type :string :group :dot)

(defsetting translate-notes-buffer? true
  "Whether the notes buffer Dot starts with, or opens when the last
  buffer is closed, is print, translated (text mode), or braille and
  nothing else (braille mode)."
  :type :boolean :group :dot)

(defsetting show-tips? true
  "Whether Dot offers tips you didn't ask for: after you run a command
  by name, which keys it's on, for one. Off, Dot says only what you
  asked for or need to know."
  :type :boolean :group :prompts :safe true)

(defsetting split-sequences? true
  "Whether words the braille runs together with no space between them
  (grade 3's sequencing) may be split between words at the end of a
  display line, to fill the line. The display line's end then ends the
  sequence as a line's end does: the run is translated again as the end
  of one line and the start of the next (G3M writes IS out there,
  unjoined). Off, such a run moves whole to the next line whenever it
  fits there, leaving the line before it short."
  :type :boolean :group :display :safe true)

(defsetting show-unhandled-characters :mark
  "How a character the table has no braille for is shown (an emoji, a
  letter of a script it doesn't know), with janet-braille and liblouis
  tables alike. An emoji with its skin tone, a flag, people joined into
  a family count as one. false: left out. mark: the full cell ⣿. code:
  its Unicode value, as the table writes one. compact: ⢥ then its value
  in three cells, a byte each (é ⢥⠀⠀⣩). spc+h ⠡ says what the character
  at the cursor is."
  :type :choice :choices [false :mark :code :compact] :group :braille :safe true)

(defsetting route-style :park
  "Routing into contracted braille: park puts the cursor on the first
  print letter of the contraction; expand shows the word under the
  cursor uncontracted."
  :type :choice :choices [:park :expand] :group :braille :safe true)

(defsetting keyboard nil
  "A computer keyboard: part of its name (keychron), as
  tools/keyboard-test.janet lists them, or nil for none. In typing mode
  its keys type, and Alt with a letter starts the same groups of
  commands as space with that letter on a braille keyboard (Alt+f s
  saves); Alt+x cuts, Alt+a marks the whole buffer, and the Windows or
  application key runs a command by name. In Perkins mode f d s j k l are dots 1 to 6, a and ; dots 7
  and 8, the space bar space. Caps Lock switches modes
  (keyboard-start-mode says which comes first). In both, the arrows,
  Home, End, Page Up and Down, Backspace, Enter, Escape and Delete do
  what their names say, and Tab completes at a prompt.
  While Dot's console is showing, Dot has the keyboard to itself, and
  Alt with F1 to F12 switch consoles; on another console it types as
  usual. It needs to report eight keys at once (N-key rollover) for
  eight-dot braille. Read when Dot starts."
  :type :string :nullable true :group :braille :safe true)

(defsetting keyboard-start-mode :typing
  "The mode a computer keyboard (the keyboard setting) starts in: typing,
  where its keys type their characters, or perkins, where f d s j k l a ;
  are dots 1 to 8 - for typing braille on a display without a braille
  keyboard of its own, say. Caps Lock switches between them."
  :type :choice :choices [:typing :perkins] :group :braille :safe true)

(defsetting require-chord-for-backspace? false
  "Whether backspace and return need space with dot 7 or dot 8 (on), so
  that dots 7 and 8 alone are typed as dots, or dots 7 and 8 alone are
  backspace and return (off). Off, in braille buffers, spc+7 and spc+8
  type dots 7 and 8; in print they are backspace and return as well."
  :type :boolean :group :braille :safe true)

(defsetting region-style :block
  "How the region shows: block puts dots 7-8 on every cell of it, mark
  only on the mark's cell."
  :type :choice :choices [:block :mark] :group :display :safe true)

(defsetting mark-blink nil
  "In mark region style: none keeps the mark steady; a number blinks it
  every that many half-second ticks."
  :type :number :nullable true :group :display :safe true)

(defsetting cursor-blink? true
  "Whether the cursor blinks. Off, it is a steady dots 7-8, and the
  display is written only when something on it changes: for a display
  slow to take each line."
  :type :boolean :group :display)

(defsetting display-write-interval 0
  "The least time between lines written to the display, in seconds.
  While changes come faster, only the newest is written once the time
  is up, so a display slow to take each line shows where you are rather
  than catching up with where you were. 0 writes every change at once."
  :type :number :group :display :check |(<= 0 $ 2))

(defsetting error-flash 0.1
  "When something goes wrong, the display shows every dot of every cell
  for this many seconds before saying what: a flash you feel. 0 for
  none."
  :type :number :group :display :safe true :check |(<= 0 $ 2))

(defsetting status-cells []
  "The status cells showing now, at one end of the line."
  :type :set :choices [:modified :region :time] :group :status :safe true)

(defsetting status-fields [:modified :region :time]
  "The status cells spc+b s turns on."
  :type :set :choices [:modified :region :time] :group :status :safe true)

(defsetting status-side :right
  "Which end of the line the status cells go."
  :type :choice :choices [:left :right] :group :status :safe true)

(defsetting message-timeout 3
  "Seconds a message stays on the line; none keeps it until a key."
  :type :number :nullable true :group :prompts :safe true)

(defsetting message-table "en-ueb-g2.ctb"
  "Table for messages."
  :type :table :group :tables :safe true)

(defsetting prompt-table "en-ueb-g1.ctb"
  "Table for names and numbers typed at prompts."
  :type :table :group :tables :safe true)

(defsetting code-table "en-us-comp8-ext.utb"
  "Table for file names, table names, rules and code typed at prompts."
  :type :table :group :tables :safe true)

(defsetting input-table nil
  "Table for typing into print buffers; none uses the mode's own (with
  any user rules)."
  :type :table :nullable true :group :tables :safe true)

(defsetting output-table nil
  "Table for showing print buffers; none uses the mode's own (with any
  user rules)."
  :type :table :nullable true :group :tables :safe true)

(defsetting isearch-table nil
  "Table for incremental search input; none uses the mode's own."
  :type :table :nullable true :group :tables :safe true)

(defn current
  "A setting's value for the current buffer."
  [name]
  (setting (buffer/current) name))

(defn show-value [v] (string/format "%j" v))

(defcommand change
  "Change a setting for this buffer, or for every buffer if a numeric
  argument (spc+u) was given. Typed, the value is Janet data, e.g.
  :expand, 5, [:modified :time]. Returns the value."
  [(name :setting "change") (value :data "value")]
  (if (editor/argument)
    (set-global name value)
    (set-local (buffer/current) name value))
  (when (called-as-command?)
    (message (string name " " (show-value value) (if (editor/argument) " everywhere" ""))))
  value)

(defcommand unset-local "Drop this buffer's own value of a setting, so it inherits again."
  [(name :setting "unset")]
  (kill-local (buffer/current) name)
  (message (string name " " (show-value (current name)) " from " (setting-source (buffer/current) name))))

(defcommand list "List every setting with its value here; return describes one." []
  (def buf (buffer/current))
  (list/open "settings" (sort (keys all-settings))
               (fn [k] (string k " " (show-value (setting buf k)) ", " (setting-source buf k)))
               (fn [k]
                 (buffer/show buf)
                 (call-command :help/describe-setting k))))

(defcommand reload-file-settings "Read this buffer's folder and file settings again." []
  (def buf (buffer/current))
  (unless (buf :file) (error "this buffer has no file"))
  (def problems (load-file-settings buf (buf :file) (string/join (map native/utf8-encode (take 3 (buf :lines))) "\n")))
  (message (if (empty? problems) "settings reloaded" (string/join problems "; "))))
