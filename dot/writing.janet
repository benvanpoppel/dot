# dot/writing.janet - tools for writing: counting words, checking
# spelling, finding text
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

# Tools for writing: counting words, checking spelling, finding text
# across a folder of notes, and exporting to Word and other formats.
#
#   spc+f w     count the words in the region, or the whole buffer
#   spc+ch      check spelling from the cursor on (spc+16)
#   spc+f g     find text in the files of this folder and those inside it
#   spc+f e     export this buffer: to Word, OpenDocument, HTML, EPUB...

(import spork/path)
(import ./native)
(import ./buffer)
(import ./cells)
(import ./json)
(import ./render)
(import ./commands :prefix "")
(import ./document)

(defgroup writing "Tools for writing." :parent :dot)

# ------------------------------------------------------------------
# Counting

(defn count-text
  "Words, characters and lines in code points: {:words :characters :lines}.
  A word is a run of anything but spaces (blank cells, in braille)."
  [cps]
  (var words 0)
  (var chars 0)
  (var lines (if (empty? cps) 0 1))
  (var in-word false)
  (each c cps
    (cond
      (= c 10) (do (++ lines) (set in-word false))
      (or (= c 32) (= c 9) (= c 0x2800)) (do (++ chars) (set in-word false))
      (do (++ chars) (unless in-word (++ words) (set in-word true)))))
  {:words words :characters chars :lines lines})

(defcommand writing/count-words
  "Count the words, characters and lines in the region, or in the whole
  buffer if there is no mark." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def [a z] (if (buf :mark)
               (buffer/ordered (buf :mark) (buffer/point buf))
               [[0 0] [(dec (buffer/line-count buf)) (buffer/line-length buf (dec (buffer/line-count buf)))]]))
  (def c (count-text (buffer/slice-range buf a z)))
  (defn n-of [k word] (string k " " word (if (= k 1) "" "s")))
  (message (string (n-of (c :words) "word") ", " (n-of (c :characters) "character") ", "
                   (n-of (c :lines) "line") (if (buf :mark) " in the region" ""))))

# ------------------------------------------------------------------
# Spelling
#
# The checker is aspell or hunspell, run with -a: Dot sends a line, it
# answers with the words it doesn't know and what it would suggest.

(defsetting writing/spell-program "aspell"
  "The spelling checker: aspell or hunspell, a name on your PATH or a
  full path."
  :type :string :group :writing)

(defsetting writing/spell-language "en_AU"
  "The dictionary the spelling checker uses: en_AU, en_GB, en_US..."
  :type :string :group :writing :safe true)

(defn- answer-seconds
  "How long the spelling program gets to answer before Dot gives up on
  it. A program that says nothing must never leave Dot waiting.
  (DOT_SPELL_SECONDS changes it, for the tests.)"
  []
  (or (scan-number (os/getenv "DOT_SPELL_SECONDS" "")) 10))

(defn- read-until
  "Read from a stream until what has come ends with `ending`, or, if
  `alone` is given, is exactly that."
  [stream ending &opt alone]
  (def got @"")
  (def [ok why]
    (protect
      (ev/with-deadline (answer-seconds)
        (while (not (or (string/has-suffix? ending got) (and alone (= alone (string got)))))
          (def chunk (ev/read stream 4096))
          (unless chunk (break))
          (buffer/push got chunk)))))
  (unless ok (error "the spelling program didn't answer"))
  (string got))

(defn start-speller
  "Start the spelling checker for a buffer's settings. Returns a table
  to pass to misspellings, learn and stop-speller."
  [buf]
  (def prog (settings/setting buf :writing/spell-program))
  (def lang (settings/setting buf :writing/spell-language))
  (def hunspell (string/find "hunspell" (path/basename prog)))
  (def [ok proc] (protect (program/spawn [prog "-a" (if hunspell "-d" "-l") lang] :in :pipe)))
  (unless ok (error (string "can't run " prog "; checking spelling needs aspell or hunspell")))
  (def banner (read-until (proc :out) "\n"))
  (unless (string/has-prefix? "@" banner)
    (def err (string/trim (string (or (ev/read (proc :err) 4096) ""))))
    (protect (os/proc-kill proc true))
    (error (string prog ": " (if (empty? err) (string "no dictionary for " lang "?")
                               (first (string/split "\n" err))))))
  @{:proc proc})

(defn stop-speller "Stop a spelling program started by start-speller." [sp]
  (protect (:close ((sp :proc) :in)))
  (protect (os/proc-kill (sp :proc) true)))

(defn misspellings
  "The words in `line` the checker doesn't know, in order:
  [{:word :suggestions}]."
  [sp line]
  (if (empty? (string/trim line))
    @[]
    (do
      (def proc (sp :proc))
      # ^ stops a line being taken as a command to the checker.
      (:write (proc :in) (string "^" (string/replace-all "\n" " " line) "\n"))
      # A line of answers, then a blank line. A line with no words in
      # it (a rule of dashes, say) gets the blank line and nothing else.
      (def reply (read-until (proc :out) "\n\n" "\n"))
      (def out @[])
      (each l (string/split "\n" reply)
        (cond
          (string/has-prefix? "& " l)
          (let [[head tail] (string/split ": " l 0 2)]
            (array/push out {:word (get (string/split " " head) 1)
                             :suggestions (map string/trim (string/split "," (or tail "")))}))
          (string/has-prefix? "# " l)
          (array/push out {:word (get (string/split " " l) 1) :suggestions []})))
      out)))

(defn learn
  "Add a word to your own dictionary, for good."
  [sp word]
  (:write ((sp :proc) :in) (string "*" word "\n#\n")))

(defn- col-of
  "The code point column of byte offset `at` in a line's text."
  [text at]
  (length (native/utf8-decode (string/slice text 0 at))))

(defcommand writing/check-spelling
  "Check spelling from the cursor to the end of the buffer. At each
  word the checker doesn't know you are shown it where it stands, with
  the suggestions on the lines after: return on one replaces the word.
  From any line, s skips it, the full cell skips it everywhere, a adds
  it to your dictionary and n asks for a correction." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (when (= :braille (buffer/source-format buf))
    (error "spelling is checked in print buffers; spc+b t b makes a print copy"))
  (when (buf :read-only) (error (string (buf :name) " is read-only")))
  (def sp (start-speller buf))
  (def skipped @{})
  (var changes 0)
  (var found 0)
  (defer (stop-speller sp)
    (var l (buf :line))
    (var from-col (buf :col))
    (while (< l (buffer/line-count buf))
      (def text (buffer/line-string buf l))
      (var at 0)                        # byte offset to look for the next word from
      (each miss (misspellings sp text)
        (def word (miss :word))
        (def i (string/find word text at))
        (when i
          (set at (+ i (length word)))
          (def col (col-of text i))
          (when (and (>= col from-col) (not (skipped word)))
            (++ found)
            (buffer/goto buf [l col])
            (def around (string/slice text (max 0 (- i 30)) (min (length text) (+ i (length word) 30))))
            # The word where it stands comes first; the suggestions
            # follow. s, the full cell, a and n act from any line.
            (def choice
              (prompts/choose word
                      [{:text (string word ", in: " around) :selectable false}
                       ;(map |{:text $ :value [:replace $]} (take 9 (miss :suggestions)))
                       {:text "s: skip" :value [:skip]}
                       {:text "full cell: skip everywhere" :value [:skip-all]}
                       {:text "a: add to dictionary" :value [:add]}
                       {:text "n: type a correction" :value [:type]}]
                      :at 0
                      :keys {(key/letter "234") [:skip]
                             (key/letter "123456") [:skip-all]
                             (key/letter "1") [:add]
                             (key/letter "1345") [:type]}))
            (def [what arg] (or choice [:skip]))
            (def fix (case what
                       :replace arg
                       :type (string/trim (prompts/read-field "correction:" :initial word))
                       nil))
            (case what
              :skip-all (put skipped word true)
              :add (do (learn sp word) (put skipped word true)))
            (when (and fix (not= fix word) (not (empty? fix)))
              (def end (+ col (length (native/utf8-decode word))))
              (buffer/delete-range buf [l col] [l end])
              (buffer/insert-string buf fix)
              (buffer/undo-boundary buf)
              (++ changes)
              # The line changed under us: check the rest of it afresh.
              (set from-col (+ col (length (native/utf8-decode fix))))
              (break)))))
      # Next line, unless this one was changed and needs another look.
      (if (= text (buffer/line-string buf l))
        (do (++ l) (set from-col 0))
        nil)))
  (message (cond (= found 0) "no spelling mistakes found"
                 (string "spelling checked: " changes (if (= changes 1) " change" " changes")))))

# ------------------------------------------------------------------
# Finding text across files

(defsetting writing/search-limit 2000000
  "Files bigger than this many bytes are skipped when searching a folder."
  :type :number :group :writing)

(defn search-folder
  "Lines containing `text` (case ignored) in the files under `dir`:
  [{:path :line :text}]. Hidden files, binary files and very big ones
  are skipped."
  [dir text &opt limit]
  (def needle (string/ascii-lower text))
  (def out @[])
  (defn walk [d depth]
    (when (< depth 8)
      (each name (sort (os/dir d))
        (def p (string d "/" name))
        (def st (os/stat p))
        (cond
          (or (nil? st) (string/has-prefix? "." name)) nil
          (= (st :mode) :directory) (walk p (inc depth))
          (and (= (st :mode) :file) (<= (st :size) (or limit 2000000)))
          (let [data (slurp p)]
            (unless (string/find "\0" data)
              (when (string/find needle (string/ascii-lower data))
                (eachp [i line] (string/split "\n" data)
                  (when (string/find needle (string/ascii-lower line))
                    (array/push out {:path p :line i :text (string/trim line)}))))))))))
  (walk dir 0)
  out)

(defcommand writing/search-files
  "Find text in the files of this buffer's folder and the folders
  inside it; return on a line opens the file there."
  [(text :string "find in files")]
  (def text (string/trim text))
  (when (empty? text) (error "nothing to find"))
  (def buf (buffer/current))
  (def dir (or (buf :directory)
               (when-let [f (or (buf :file) (get-in buf [:document :source]))]
                 (paths/folder-of (os/realpath f)))
               (os/cwd)))
  (def found (search-folder dir text (settings/setting buf :writing/search-limit)))
  (when (empty? found) (error (string "no " text " in " dir)))
  (list/open "found" found
               (fn [m] (string (string/slice (m :path) (inc (length dir))) ", line " (inc (m :line)) ": " (m :text)))
               (fn [m]
                 (def open (find |(and ($ :file) (os/stat ($ :file)) (= (os/realpath ($ :file)) (os/realpath (m :path))))
                                 (editor/buffers)))
                 (def target (if open (do (buffer/show open) open) (buffer/visit (m :path))))
                 (when (and target (not (target :document)))
                   (buffer/goto target [(min (m :line) (dec (buffer/line-count target))) 0]))))
  (message (string (length found) (if (= 1 (length found)) " line" " lines") " found")))

# ------------------------------------------------------------------
# Exporting
#
# Pandoc again, the other way: the buffer's text in, a Word file (or
# whatever the name you give ends in) out. Markdown, HTML, Org, LaTeX
# and reStructuredText files are read as what they are. Anything else
# is plain text: each paragraph - lines up to a blank line, or every
# line where lines are kept - becomes a paragraph, with nothing read
# into its characters.

(def- source-formats
  {"md" "markdown" "markdown" "markdown" "mkd" "markdown" "html" "html" "htm" "html"
   "org" "org" "tex" "latex" "rst" "rst" "textile" "textile"})

(defn- plain-tree
  "A pandoc tree for a buffer of plain text."
  [buf]
  (def blocks @[])
  (def para @[])
  (defn end-para []
    (unless (empty? para)
      (array/push blocks {:t "Para" :c [{:t "Str" :c (string/join para " ")}]})
      (array/clear para)))
  (def reflow (= :reflow (render/wrap-mode buf)))
  (for l 0 (buffer/line-count buf)
    (def text (string/trim (buffer/line-string buf l)))
    (cond (empty? text) (end-para)
          reflow (array/push para text)
          (do (end-para) (array/push para text) (end-para))))
  (end-para)
  blocks)

(defn export-to
  "Write buffer `buf` to `path` in the format its name ends in."
  [buf path]
  (when (= :braille (buffer/source-format buf))
    (error "exporting is for print buffers; a braille buffer saves as it is (.brf for braille ASCII)"))
  (def pandoc (settings/setting buf :pandoc-program))
  (def from (get source-formats (paths/extension (or (buf :file) ""))))
  (def tmp (string path ".dot-export"))
  (defer (when (os/stat tmp) (os/rm tmp))
    (if from
      (do (spit tmp (buffer/text buf))
          (program/run [pandoc "-f" from "-s" "-o" path tmp] "to export"))
      (do
        # Pandoc wants its own version on a tree it's handed.
        (def version (get (json/decode (program/run [pandoc "-f" "markdown" "-t" "json" "/dev/null"] "to export"))
                          :pandoc-api-version))
        (spit tmp (json/encode {:pandoc-api-version version :meta {} :blocks (plain-tree buf)}))
        (program/run [pandoc "-f" "json" "-s" "-o" path tmp] "to export"))))
  path)

(defcommand writing/export
  "Export this buffer to another format: the name you give decides
  which (.docx Word, .odt OpenDocument, .html, .epub, .rtf...)." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def base (paths/stem (or (buf :file) (path/join (os/cwd) (buf :name)))))
  (def path (paths/expand-home (string/trim (prompts/read-field "export to:"
                                               :tables (settings/current :code-table)
                                               :completer paths/completer
                                               :initial (string base ".docx")
                                               :history :export))))
  (when (= path (buf :file)) (error "that's this file; choose another name"))
  (when (and (os/stat path) (not (prompts/y-or-n? (string (path/basename path) " is there; replace it?"))))
    (command/abandon))
  (export-to buf path)
  (message (string "exported to " path)))

(keymap/bind (key/letter "2456") :writing/count-words (keymap/global (key/chord "124")))      # spc+f w
(keymap/bind (key/letter "1245") :writing/search-files (keymap/global (key/chord "124")))     # spc+f g
(keymap/bind (key/letter "15") :writing/export (keymap/global (key/chord "124")))        # spc+f e
(keymap/bind (key/chord "16") :writing/check-spelling)                                    # spc+ch
