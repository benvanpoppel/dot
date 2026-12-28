# dot/commands.janet - Dot's commands, basic modes and default key
# bindings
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

# Dot's commands and default key bindings.
#
# This module gathers the core: the commands in editing.janet,
# evaluation.janet, visiting.janet and help.janet, those here (braille
# and translation, quitting), the default keymap and the basic modes.
# Everything they define is passed on, so an app imports only this, and
# code evaluated from a buffer (spc+2356) or in init.janet has it all in
# scope under plain names.

(import ./native)
(import spork/path)
(import spork/sh)
(import ./paths :export true)
(import ./cells)
(import ./keys)
(import ./buffer)
(import ./render)
(import ./tables)
(import ./formats)
(import ./editor :prefix "" :export true)
(import ./modes :prefix "" :export true)
(import ./editing :prefix "" :export true)
(import ./evaluation :prefix "" :export true)
(import ./visiting :prefix "" :export true)
(import ./help :prefix "" :export true)

# The editor's own commands are named in full here: text-mode and
# braille-mode keep the bare names their mode hooks use.
(setdyn :dot/command-prefix false)

# ------------------------------------------------------------------
# Braille and translation

(defcommand view/toggle-route-style
  "Switch between parking on a contraction and expanding the word under
  the cursor (spc+u first: for every buffer)." []
  (def v (settings/change :route-style
                         (if (= (settings/current :route-style) :park) :expand :park)))
  (message (string "routing " v)))

(defcommand view/toggle-wrap
  "Reflow paragraphs to fill the display, or keep every line of text on
  lines of its own (spc+u first: for every buffer)." []
  (def v (settings/change :wrap (if (= (render/wrap-mode (buffer/current)) :reflow) :lines :reflow)))
  (message (string "wrap " v)))

(defcommand view/toggle-region-style
  "Show the region as a block of dots 7-8, or only the mark's cell
  (spc+u first: for every buffer)." []
  (def v (settings/change :region-style
                         (if (= (settings/current :region-style) :block) :mark :block)))
  (message (string "region " v)))

(defcommand view/toggle-status-cells
  "Show or hide the status cells, everywhere. Which ones is the
  status-fields setting." []
  (def on (empty? (settings/current :status-cells)))
  (settings/set-global :status-cells (if on (settings/current :status-fields) []))
  (message (if on "status cells on" "status cells off")))

(defcommand view/switch
  "Show this buffer the other way: its braille, or its print in computer
  braille. Print derived from braille can be read and searched but not
  typed into." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (when (index-of :braille (settings/mode-chain (buf :mode)))
    (error "braille mode is braille only; text-mode gives this buffer a print view"))
  (def views (sort (keys ((formats/format-of buf) :views))))
  (def now (formats/view-name buf))
  (def next (in views (% (inc (index-of now views)) (length views))))
  (put buf :view next)
  (message (string next " view")))

(defcommand translation/translate-buffer
  "Make a braille copy of a print buffer, or a print copy of a braille
  buffer, using this buffer's tables." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (if (not (formats/braille-canonical? buf))
    (let [tl (buffer/table-for buf :out)
          lines (map |(get (native/louis-translate tl (native/utf8-encode $)) :braille) (buf :lines))]
      (buffer/add (buffer/make :name (string (buf :name) " braille") :format :braille :mode :braille
                                :text (string/join lines "\n"))))
    (let [tl (tables/table-list :text :in)
          lines (map |(get (native/louis-back-translate tl (native/utf8-encode $)) :text) (buf :lines))]
      (buffer/add (buffer/make :name (string (buf :name) " print")
                                :text (string/join lines "\n"))))))

(defn- read-table [lbl]
  (def name (paths/expand-home (string/trim (prompts/read-field lbl :tables (settings/current :code-table)
                                                  :completer tables/completer :history :table))))
  (when (empty? name) (break nil))
  (unless (native/louis-check-table name)
    (error (string "bad table: " (first (string/split "\n" (native/louis-messages))))))
  name)

(defmacro- deftable-setter [name dir lbl]
  ~(defcommand ,name ,(string "Set this buffer's " lbl " table (spc+u first: every buffer's); empty for the mode's own.")
     [(table-name :table ,lbl)]
     (settings/change ,({:in :input-table :out :output-table :isearch :isearch-table} dir) table-name)
     (message (string ,lbl " table " (buffer/table-for (buffer/current) ,dir)))))

(deftable-setter translation/set-input-table :in "input")
(deftable-setter translation/set-output-table :out "output")
(deftable-setter translation/set-isearch-table :isearch "search")

(defcommand translation/set-message-table "Set the table used for messages." [(table-name :table "message")]
  (if table-name (settings/set-global :message-table table-name) (put settings/global :message-table nil))
  (message (string "message table " (settings/current :message-table))))

(defn- rule-direction []
  (if (prompts/y-or-n? "output table? (n for input)") :out :in))

(defcommand translation/add-rule
  "Add a liblouis rule to this mode's output or input table. It takes
  effect at once and is kept until saved or discarded."
  [(output :y-or-n "output table? (n for input)") (rule :code "rule")]
  (def buf (buffer/current))
  (def dir (if output :out :in))
  (when (native/janet-table? (buffer/table-for buf dir))
    (error (string "this buffer uses " (buffer/table-for buf dir)
                   "; janet-braille rules go in the table file itself")))
  (def [ok msg] (tables/add-rule (buf :mode) dir rule))
  (if ok
    (message "rule added")
    (error msg)))

(defn- each-direction [f verb]
  (def mode ((buffer/current) :mode))
  (def counts (map |(f mode $) [:out :in]))
  (message (string verb " " (+ ;counts) " rules for " mode " mode")))

(defcommand translation/save-rules "Keep this mode's added rules for later sessions." []
  (each-direction tables/save-rules "saved"))

(defcommand translation/discard-rules "Drop this mode's rules added since the last save." []
  (each-direction tables/discard-rules "discarded"))

(defcommand translation/merge-rules
  "Fold this mode's saved rules into a table of its own that includes
  the base table." []
  (def mode ((buffer/current) :mode))
  (def dir (rule-direction))
  (when (prompts/yes-or-no? (string "merge " mode " " dir " rules into one table?"))
    (message (string "merged into " (tables/merge-rules mode dir)))))

(defcommand translation/reload-tables
  "Read every braille table again from its file, so changes to a table
  take effect without restarting Dot." []
  (tables/reload)
  (def buf (buffer/current))
  (def bad (find |(not (native/louis-check-table $))
                 (distinct (filter truthy? (map |(buffer/table-for buf $) [:out :in])))))
  (if bad
    (error (string "bad table " bad ": "
                   (first (string/split "\n" (string/trim (native/louis-messages))))))
    (message "tables reloaded")))

# ------------------------------------------------------------------
# Control

(defcommand command/back-out
  "Back out one level: pending input, then the mark." []
  (def buf (buffer/current))
  (cond
    (not (empty? (buf :composition))) (array/clear (buf :composition))
    (buf :mark) (do (put buf :mark nil) (message "mark cleared"))
    nil))

(defn- unsaved [] (filter |(and ($ :modified) ($ :file)) (editor/buffers)))

(defcommand buffer/save-some
  "Save the files with unsaved changes: each, y saves it and n leaves it." []
  (editor/commit-composition)
  (def bufs (unsaved))
  (when (empty? bufs) (error "nothing to save"))
  (var saved 0)
  (each buf bufs
    (when (prompts/y-or-n? (string "save " (buf :name) "?"))
      (hooks/run-hooks :before-save buf)
      (buffer/save-file buf)
      (hooks/run-hooks :after-save buf)
      (++ saved)))
  (message (case saved 0 "nothing saved" 1 "1 file saved" (string saved " files saved"))))

(defcommand editor/exit
  "Leave Dot. For each file with unsaved changes, y saves it and n
  leaves it; if any are still unsaved, asks yes or no before leaving." []
  (def ed (editor))
  (editor/commit-composition)
  (each buf (unsaved)
    (when (prompts/y-or-n? (string "save " (buf :name) "?"))
      (hooks/run-hooks :before-save buf)
      (buffer/save-file buf)
      (hooks/run-hooks :after-save buf)))
  (def left (unsaved))
  (when (or (empty? left)
            (prompts/yes-or-no? (string "unsaved: " (string/join (map |($ :name) left) ", ")
                                   "; really quit?")))
    (put ed :quit true)))

(defcommand editor/exit-silently "Leave Dot at once, saving nothing and asking nothing." []
  (def ed (editor))
  (put ed :quit true))

# ------------------------------------------------------------------
# Key bindings

(defn- install-global-keymap []
  (table/clear keymap/global)
  (merge-into keymap/global
    @{# Motion
      (key/chord "1") :cursor/previous-line
      (key/chord "4") :cursor/next-line
      # On every display with a braille keyboard, whatever else it has.
      (key/chord "2") :view/pan-backward
      (key/chord "5") :view/pan-forward
      (key/chord "3") :cursor/previous-character
      (key/chord "6") :cursor/next-character
      (key/chord "13") :cursor/beginning-of-line          # k
      (key/chord "46") :cursor/end-of-line
      # At a prompt, and straight after completing a name, these step
      # through completions (keymap/completion).
      (key/chord "17") :cursor/previous-paragraph
      (key/chord "48") :cursor/next-paragraph
      (key/chord "123") :cursor/beginning-of-buffer       # l
      (key/chord "456") :cursor/end-of-buffer
      # Editing
      [:dots (cells/dots "7")] :editing/backspace
      [:dots (cells/dots "8")] :editing/newline
      # q leaves a read-only buffer (typed letters only reach keys there).
      [:dots (cells/dots "12345")] :buffer/bury
      (key/chord "7") :editing/chord-7
      (key/chord "8") :editing/chord-8
      (key/chord "15") :editing/newline                    # e
      (key/chord "145") :editing/delete                    # d
      (key/chord "357") :editing/delete-indentation
      (key/chord "12356") :editing/insert-parentheses      # ( in computer braille
      (key/chord "23456") :editing/move-past-close-and-reindent   # )
      (key/chord "1356") :editing/undo                     # z
      (key/chord "2346") :editing/redo                     # the
      # Mark, region and copy ring
      [:route-space] :region/set-mark-at-route
      (key/chord "36") :region/set-mark
      (key/chord "3678") :region/whole-buffer
      (key/chord "1457") :editing/cut-line-up
      (key/chord "1458") :editing/cut-line-down
      (key/chord "14") :editing/copy                       # c
      (key/chord "2578") :editing/cut
      (key/chord "1234") :editing/paste                    # p
      (key/chord "12347") :editing/paste-older
      (key/chord "12348") :editing/paste-newer
      # Search
      (key/chord "234") :search/incremental                   # s
      (key/chord "1235") :search/incremental-backward          # r
      # Control
      (key/chord "123456") :command/back-out
      (key/chord "1346") :command/execute          # x
      (key/chord "136") :command/universal-argument        # u
      (key/chord "12345")                          # q
      (keymap/prefix "quit"
        "12345" :editor/exit               #   q
        "1234578" :editor/exit-silently)
      (key/chord "2356") :eval/last-form
      (key/chord "23568") :eval/print-last-form
      (key/chord "24")                             # i
      (let [km (keymap/prefix "info"
                 "24" :buffer/info               #   i: the summary
                 "123" :position/line                #   l
                 "14" :position/column               #   c
                 "1" :position/percent              #   a: within any narrowing
                 "17" :position/whole-percent       #   17: of the whole buffer
                 "2456" :writing/count-words)]   #   w: buffer, or region
        # spc+i twice: the summary.
        (put km (key/chord "24") :buffer/info)
        km)
      (key/chord "134578") :region/narrow
      (key/chord "245678") :region/widen
      (key/chord "2345") :help/time                # t
      (key/chord "23") :buffer/backward
      (key/chord "56") :buffer/forward
      (key/chord "25") :view/toggle-route-style
      # spc+m is kept for each mode's own commands (modes/prefix-key).
      (key/chord "13478") :apps/menu
      # Prefixes
      (key/chord "12")                             # b
      (keymap/prefix "braille"
        "1235" :view/toggle-route-style             #   r
        "134" :view/toggle-region-style             #   m (mark)
        "1236" :view/switch                    #   v
        "2456" :view/toggle-wrap                    #   w
        "234" :view/toggle-status-cells             #   s
        "2345" (keymap/prefix "translation"    #   t
                 "12" :translation/translate-buffer        #     b
                 "134" :translation/set-message-table      #     m
                 "24" :translation/set-input-table         #     i
                 "135" :translation/set-output-table       #     o
                 "234" :translation/set-isearch-table      #     s
                 "1" :translation/add-rule     #     a
                 "1235" :translation/save-rules     # r (record)
                 "145" :translation/discard-rules   # d
                 "245" :translation/merge-rules))   # j (join)
      (key/chord "124")                            # f
      (keymap/prefix "file"
        "135" :buffer/open-file                       #   o
        "13578" :buffer/open-file-at-cursor                #   ⣕: the file named at the cursor
        "24" :buffer/insert-file                      #   i
        "14" :buffer/create                    #   c
        "234" :buffer/save                            #   s
        "1" :buffer/save-as                           #   a
        "12" :buffer/switch                 #   b
        "13" :buffer/kill                      #   k
        "12345" :buffer/bury                   #   q
        "134" (keymap/prefix "manager"         #   m
                "124" :files/open            #     f
                "134" :mail/open             #     m
                "12" :buffer/manager))         #     b
      (key/chord "245")                            # j
      (keymap/prefix "jump"
        "1234" :cursor/to-position               #   p
        "123" :cursor/to-line                    #   l
        "134" :cursor/to-mark                    #   m
        "145" :tags/goto-definition                 #   d: asks for a name
        "14578" :tags/goto-this-definition          #   ⣙: the name at the cursor
        "7" :tags/go-back)          #   backspace: back again
      (key/chord "125")                            # h
      (keymap/prefix "help"
        "1" :help/apropos                           #   a
        "12" :keymap/list-local          #   b
        "14" :help/describe-command                 #   c
        "16" :help/describe-char                    #   ⠡ (ch): the character at the cursor
        "124" :help/describe-function               #   f
        "12478" :janet/describe-this-function        #   ⣋: the one named at the cursor
        "13" :help/describe-key                     #   k
        "134" :help/describe-mode                   #   m
        "1236" :help/describe-setting               #   v
        "2456" :help/where-is                       #   w
        "145" (keymap/prefix "documents"       #   d
                "145" :help/manual              #     d
                "123" :help/licence             #     l
                "245" :help/janet-reference))       #     j
      # Display controls: outer thumb keys pan, inner ones move by line.
      [:route] :cursor/to-route
      [:key :thumb-previous] :view/pan-backward
      [:key :thumb-next] :view/pan-forward
      [:key :thumb-left] :cursor/previous-line
      [:key :thumb-right] :cursor/next-line
      # Displays with a scroll pair at each end (HIMS): the left one
      # pans, the right one moves by line.
      [:key :left-scroll-up] :view/pan-backward
      [:key :left-scroll-down] :view/pan-forward
      [:key :right-scroll-up] :cursor/previous-line
      [:key :right-scroll-down] :cursor/next-line
      # The Focus: its pan buttons, and the 80's bumpers, pan; the rockers
      # move by line.
      [:key :pan-left] :view/pan-backward
      [:key :pan-right] :view/pan-forward
      [:key :left-bumper-up] :view/pan-backward
      [:key :left-bumper-down] :view/pan-forward
      [:key :right-bumper-up] :view/pan-backward
      [:key :right-bumper-down] :view/pan-forward
      [:key :left-rocker-up] :cursor/previous-line
      [:key :left-rocker-down] :cursor/next-line
      [:key :right-rocker-up] :cursor/previous-line
      [:key :right-rocker-down] :cursor/next-line
      # A computer keyboard's own keys (the keyboard setting)
      [:key :up] :cursor/previous-line
      [:key :down] :cursor/next-line
      [:key :left] :cursor/previous-character
      [:key :right] :cursor/next-character
      [:key :home] :cursor/beginning-of-line
      [:key :end] :cursor/end-of-line
      [:key :page-up] :view/pan-backward
      [:key :page-down] :view/pan-forward
      [:key :backspace] :editing/backspace
      [:key :enter] :editing/newline
      [:key :escape] :command/back-out
      [:key :delete] :editing/delete
      # F3 with a letter is a mode's own command (defmode's :mode-keys);
      # F4 with one is left for you.
      [:key :f3] :cursor/previous-heading
      [:key :f4] :cursor/next-heading}))

# ------------------------------------------------------------------
# Typing mode's keys: a computer keyboard's Alt layers
#
# A copy of spc+letter's bindings, made as Dot starts, with Alt for
# space and the typed letter for the cell: spc+f s is Alt+f then s (or
# Alt+s, Alt still held); a letter with dots 7 and 8 is its capital
# (spc+h ⣋ is Alt+h then F). After that they're bindings of their own:
# rebinding a chord doesn't move them, nor the other way round.

(def- letter-dots
  {"1" "a" "12" "b" "14" "c" "145" "d" "15" "e" "124" "f" "1245" "g" "125" "h"
   "24" "i" "245" "j" "13" "k" "123" "l" "134" "m" "1345" "n" "135" "o"
   "1234" "p" "12345" "q" "1235" "r" "234" "s" "2345" "t" "136" "u"
   "1236" "v" "2456" "w" "1346" "x" "13456" "y" "1356" "z"})

(defn- letter-of
  "The letter typed cell m is (a capital with dots 7 and 8), or nil."
  [m]
  (def base (band m 0x3F))
  (def l (letter-dots (cells/dots->string base)))
  (cond
    (nil? l) nil
    (= (band m 0xC0) 0) l
    (= (band m 0xC0) 0xC0) (string/ascii-upper l)))

(defn- typing-copy
  "A binding for typing mode: a prefix keymap copied with typed letters
  for its cells (and Alt with them, for a lower-case letter); anything
  else as it is."
  [v]
  (if (table? v)
    (let [km @{:name (v :name)}]
      (eachp [k b] v
        (when (and (indexed? k) (= :dots (first k)))
          (when-let [l (letter-of (in k 1))]
            (def c (typing-copy b))
            (put km [:char l] c)
            (when (= l (string/ascii-lower l)) (put km [:alt (keyword l)] c)))))
      km)
    v))

(defn- install-typing-keys []
  (each [k v] (pairs keymap/global)
    (when (and (indexed? k) (= :chord (first k)))
      (when-let [l (letter-of (in k 1))]
        (when (= l (string/ascii-lower l))
          (put keymap/global [:alt (keyword l)] (typing-copy v))))))
  (merge-into keymap/global
    @{[:alt :x] :editing/cut
      [:alt :a] :region/whole-buffer
      [:key :menu] :command/execute
      [:key :capslock] :keyboard/toggle-mode}))

(install-global-keymap)
(install-typing-keys)

(defcommand keyboard/toggle-mode
  "Switch a computer keyboard between typing mode, where keys type their
  characters, and Perkins mode, where f d s j k l a ; are dots 1 to 8
  (Caps Lock does this). Switching to typing mode in a braille buffer
  asks first, as typing there does." []
  (if (= (keys/keyboard-mode) :typing)
    (do (keys/set-keyboard-mode :perkins) (message "Perkins"))
    (let [buf (buffer/current)]
      (if (and (= ((formats/view-of buf) :input) :cells) (not (buf :type-print)) (not (buf :input-start)))
        (if (prompts/y-or-n? "type print into this braille buffer, in text mode?")
          (do (call-command :text-mode)
              (put buf :type-print true)
              (keys/set-keyboard-mode :typing)
              (message "typing"))
          (message "Perkins"))
        (do (keys/set-keyboard-mode :typing) (message "typing"))))))

# ------------------------------------------------------------------
# Dot's basic modes. Janet mode is in janet.janet.

(defmode text "Print text: prose and notes. Paragraphs reflow."
  :title "Text")

(defn- empty-buffer? [buf] (all |(all cells/blank? $) (buf :lines)))

# The command defmode made would leave a buffer's own format as it was:
# an empty braille buffer (the notes buffer in braille mode) would go on
# taking braille.
(defcommand text-mode
  "Switch this buffer to text mode: print, typed through your input table.
  An empty buffer that held braille becomes print; one with braille in
  it keeps its braille (spc+b v shows its print, spc+b t b makes a print
  copy)." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def was-braille (formats/braille-canonical? buf))
  (modes/set-major buf :text)
  (cond
    (not was-braille) (message "text mode")
    (empty-buffer? buf)
    (do (settings/kill-local buf :source-format)
        (put buf :view nil)
        (message "text mode"))
    (message "text mode; this buffer holds braille: spc+b v shows its print, spc+b t b makes a print copy")))

(defmode braille
  "Braille and nothing else: the buffer holds braille cells, shows them
  as they are, and takes what you type as the cells you typed. No
  translation table has any part in it. Dots 7 and 8 alone are backspace
  and return, and spc+7 and spc+8 type them; require-chord-for-backspace?
  on swaps them round."
  :parent :text :title "Braille"
  :files [".brf"]
  :settings {:source-format :braille})

# The command defmode made would leave a buffer's own format as it was,
# and a buffer of print can't simply be called braille.
(defcommand braille-mode
  "Switch this buffer to braille mode: braille cells in, braille cells
  out, no translation. For an empty buffer or one already in braille; a
  print buffer has spc+b t b to make a braille copy." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def print-here (some (fn [line] (some |(not (or (cells/braille-cp? $) (cells/blank? $))) line))
                        (buf :lines)))
  (when print-here
    (error "this buffer holds print; spc+b t b makes a braille copy of it"))
  (modes/set-major buf :braille)
  (settings/set-local buf :source-format :braille)
  (put buf :view nil)
  (message "braille mode"))

(defmode program
  "Program source. Lines are kept as they are, in computer braille, so
  every character shows exactly. The parent of the modes for particular
  languages."
  :parent :text :title "Program"
  :info (fn [buf] (string "indent " (length (take-while |(= $ 32) (buffer/line-at buf (buf :line))))))
  # Files where every line and character matters: build files, scripts,
  # source in languages with no mode of their own, configuration, data.
  # (A file starting #! is a script whatever it's called; see
  # mode-for-file.)
  :files ["Makefile" "Makefile.*" "GNUmakefile" "*.mk" "*.mak" "CMakeLists.txt" "Dockerfile"
          ".gitignore" ".gitattributes" ".editorconfig"
          ".zsh" ".fish" ".rb" ".pl" ".lua" ".awk" ".sed"
          ".cc" ".cpp" ".hpp" ".go" ".java" ".js" ".ts" ".css"
          ".el" ".lisp" ".scm" ".clj" ".sql" ".inf" ".tex"
          ".html" ".htm" ".xml" ".json" ".toml" ".ini" ".cfg" ".conf"
          ".csv" ".tsv" ".diff" ".patch"]
  :settings {:wrap :lines}
  :tables {:in "en-us-comp8-ext.utb" :out "en-us-comp8-ext.utb" :isearch "en-us-comp8-ext.utb"})

# Markdown: prose, so contracted like text, but a line break means
# something (a list item, a table row, a line of code), so lines are kept.

(defn- md-heading?
  "Is this line (an array of characters) a Markdown heading?"
  [line]
  (var n 0)
  (while (and (< n (length line)) (= (in line n) (chr "#"))) (++ n))
  (and (<= 1 n 6) (or (= n (length line)) (= (in line n) (chr " ")))))

(defn- md-headings
  "The lines of `buf` that are headings, leaving out fenced code."
  [buf]
  (var fenced false)
  (def out @[])
  (eachp [i line] (buf :lines)
    (def fence (and (>= (length line) 3)
                    (or (all |(= $ (chr "`")) (array/slice line 0 3))
                        (all |(= $ (chr "~")) (array/slice line 0 3)))))
    (cond fence (set fenced (not fenced))
          (and (not fenced) (md-heading? line)) (array/push out i)))
  out)

(def- markdown-syntax
     {:move-heading
      (fn [dir]
        (editor/commit-composition)
        (def buf (buffer/current))
        (def here (buffer/point buf))
        (if-let [l (if (> dir 0)
                     (find |(> $ (buf :line)) (md-headings buf))
                     (last (filter |(buffer/pos< [$ 0] here) (md-headings buf))))]
          (buffer/goto buf [l 0])
          (error (if (> dir 0) "no more headings" "no heading before this"))))})

(defmode markdown
  "Markdown, to write. Contracted like text, but every line stays a line
  of its own, so lists, tables and code keep their shape. view-file
  shows the finished document."
  :parent :text :title "Markdown"
  :files [".md" ".markdown" ".mdown" ".mkd"]
  :settings {:wrap :lines}
  :syntax markdown-syntax
  :bindings {(key/chord "35") :cursor/next-heading
             (key/chord "26") :cursor/previous-heading})

(defmode list
  "A read-only list, one item a line: menus, file and buffer lists, help.
  Return acts on the item."
  :parent :text :title "List"
  :settings {:wrap :lines}
  :tables {:in "en-us-comp8-ext.utb" :out "en-us-comp8-ext.utb" :isearch "en-us-comp8-ext.utb"}
  :bindings {[:dots (cells/dots "8")] :list/activate
             (key/chord "8") :list/activate
             (key/chord "15") :list/activate})

# Readers for the argument kinds that complete.
(merge-into command/arg-readers
  @{:setting (fn [p]
               (def name (string/trim (prompts/read-string p nil (fn [_] (map string (keys settings/all-settings))))))
               (def k (keyword name))
               (unless (settings/all-settings k) (error (string "no setting " name)))
               k)
    :data (fn [p]
            (def text (prompts/read-string p (settings/current :code-table)))
            (def parsed (protect (parse text)))
            (unless (first parsed) (error (string "can't read " text)))
            (get parsed 1))
    :file (fn [p] (prompts/read-path p))
    :symbol (fn [p] (string/trim (prompts/read-string p (settings/current :code-table) eval/completer)))
    :table (fn [p] (read-table p))
    :command (fn [p]
               (def name (string/trim (string/ascii-lower (prompts/read-string p nil command/completer))))
               (def matches (command/complete name))
               (case (length matches)
                 0 (error (string "no command " name))
                 1 (first matches)
                 (error (string/join (map string (take 5 matches)) " "))))
    :buffer (fn [p]
              (def name (string/ascii-lower (string/trim (prompts/read-string p nil (buffer/completer)))))
              (or (find |(string/has-prefix? name (string/ascii-lower ($ :name))) (editor/buffers))
                  (error (string "no buffer " name))))})

# Evaluated code and init.janet see everything gathered here.
(table/setproto eval/env (curenv))
