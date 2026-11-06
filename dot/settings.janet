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

(def registry "Declared settings: name -> {:default :doc :check :safe}." @{})

(def global "Global values, over the declared defaults." @{})

(def mode-settings "Values by major mode: mode -> table." @{})

(def minor-mode-settings "Values by minor mode: mode -> table." @{})

(defn- squash [s]
  (string/join (filter |(not (empty? $)) (string/split " " (string/replace-all "\n" " " s))) " "))

(defn declare-setting
  "Declare a setting. Options: :check, a function returning true for an
  acceptable value; :safe, true if folder and file settings may set it."
  [name dflt docstring &named check safe]
  (put registry name {:default dflt :doc (squash docstring)
                      :check check :safe (truthy? safe)})
  name)

(defmacro defsetting
  "(defsetting name default \"doc\" :check pred :safe true)"
  [name dflt docstring & opts]
  ~(,declare-setting ,(keyword name) ,dflt ,docstring ,;opts))

(defn one-of "A check accepting only the given values." [& vals] (fn [v] (truthy? (index-of v vals))))
(defn boolean-value? [v] (or (= v true) (= v false)))
(defn table-name? [v] (or (nil? v) (string? v)))
(defn number-or-nil? [v] (or (nil? v) (number? v)))

(defn check-value
  "Error unless `value` is acceptable for setting `name`."
  [name value]
  (def s (get registry name))
  (unless s (error (string "no setting " name)))
  (when-let [c (s :check)]
    (unless (c value) (error (string/format "%q is not a valid value for %s" value name))))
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
    @[[(string (get buf :mode) " mode") (get mode-settings (get buf :mode))]
      ["global" global]]))

(defn setting
  "The value of setting `name` for `buf` (buf may be nil for global)."
  [buf name]
  (def s (get registry name))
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
  (or (some (fn [[where t]] (when (has? t name) where)) (sources buf))
      "default"))

(defn set-local
  "Give `buf` its own value of a setting."
  [buf name value]
  (check-value name value)
  (unless (buf :locals) (put buf :locals @{}))
  (put (buf :locals) name value)
  value)

(defn kill-local
  "Drop `buf`'s own value, so it inherits again."
  [buf name]
  (when-let [l (buf :locals)] (put l name nil))
  nil)

(defn set-global [name value]
  (check-value name value)
  (put global name value)
  value)

(defn set-for-mode
  "Set a value for every buffer in major mode `mode`."
  [mode name value]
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
      (unless (index-of k [:modes :mode])
        (def s (get registry k))
        (cond
          (nil? s) (array/push ignored k)
          (not (s :safe)) (array/push ignored k)
          (try (do (check-value k v) true) ([_] false)) (put out k v)
          (array/push ignored k)))))
  (take-from d)
  (when-let [m (get-in d [:modes mode])] (take-from m))
  [out ignored])

(defn- dirname [path]
  (def parts (string/split "/" path))
  (if (> (length parts) 1) (string/join (slice parts 0 (dec (length parts))) "/") "."))

(defn- absolute [path]
  (if (string/has-prefix? "/" path) path (string (os/cwd) "/" path)))

(defn folder-files
  "The .dot files that apply to `path`, nearest folder first."
  [path]
  (def out @[])
  (var dir (dirname (absolute path)))
  (var last-dir nil)
  (while (and dir (not= dir last-dir) (not (empty? dir)))
    (def f (string dir "/.dot"))
    (when (= :file (os/stat f :mode)) (array/push out f))
    (set last-dir dir)
    (set dir (if (= dir "/") nil (let [d (dirname dir)] (if (= d ".") "/" d)))))
  out)

(defn header-settings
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

(defn load-file-settings
  "Read the settings that apply to a buffer visiting `path` from its
  sidecar or header and its folders. Sets :file-settings,
  :folder-settings and maybe :mode on `buf`. `text` is the file's
  contents (for the header). Returns a list of problems, if any."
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
  (when-let [m (and file-data (file-data :mode))]
    (if (keyword? m) (put buf :mode m) (array/push problems "file: :mode must be a keyword")))
  (when file-data
    (def [t ignored] (select file-data (buf :mode)))
    (put buf :file-settings t)
    (report "file settings" ignored))
  # Folders.
  (put buf :folder-settings
       (seq [f :in (folder-files path)
             :let [d (try (parse-data (slurp f))
                          ([err] (array/push problems (string f ": " err)) nil))]
             :when d]
         (def [t ignored] (select d (buf :mode)))
         (report f ignored)
         t))
  problems)

# ------------------------------------------------------------------
# Dot's own settings

(defn- keyword-list? [v] (and (indexed? v) (all keyword? v)))

(defsetting source-format :text
  "What a buffer's text is: :text for print, :braille for Unicode
  braille, or another format defined in formats.janet."
  :check keyword? :safe true)

(defsetting wrap :auto
  "How text fills the display: :reflow joins each paragraph (lines up to
  a blank line) and wraps it to fill every display line; :lines keeps
  each line of text on display lines of its own, for code and
  preformatted text. :auto reflows print and keeps braille's lines."
  :check (one-of :auto :reflow :lines) :safe true)

(defsetting route-style :park
  "Routing into contracted braille: :park puts the cursor on the first
  print letter of the contraction; :expand shows the word under the
  cursor in computer braille."
  :check (one-of :park :expand) :safe true)

(defsetting dots78-keys :auto
  "Whether dots 7 and 8 alone are backspace and return (true) or type
  dots (false). :auto means true in print buffers, false in braille
  buffers."
  :check (one-of true false :auto) :safe true)

(defsetting region-style :block
  "How the region shows: :block puts dots 7-8 on every cell of it,
  :mark only on the mark's cell."
  :check (one-of :block :mark) :safe true)

(defsetting mark-blink nil
  "In :mark region style: nil keeps the mark steady; a number blinks it
  every that many half-second ticks."
  :check number-or-nil? :safe true)

(defsetting status-cells []
  "Status cell fields shown at one end of the line, e.g.
  [:modified :region :time]; empty for none."
  :check keyword-list? :safe true)

(defsetting status-fields [:modified :region :time]
  "The fields toggle-status-cells turns on."
  :check keyword-list? :safe true)

(defsetting status-side :right
  "Which end of the line the status cells go: :left or :right."
  :check (one-of :left :right) :safe true)

(defsetting message-timeout 3
  "Seconds a message stays on the line, or nil to keep it until a key."
  :check number-or-nil? :safe true)

(defsetting message-table "en-ueb-g2.ctb"
  "liblouis table for messages."
  :check string? :safe true)

(defsetting prompt-table "en-ueb-g1.ctb"
  "liblouis table for names and numbers typed at prompts."
  :check string? :safe true)

(defsetting code-table "en-us-comp8-ext.utb"
  "liblouis table for file names, table names, rules and code typed at
  prompts."
  :check string? :safe true)

(defsetting input-table nil
  "liblouis table list for typing into print buffers; nil uses the
  mode's own (with any user rules)."
  :check table-name? :safe true)

(defsetting output-table nil
  "liblouis table list for showing print buffers; nil uses the mode's
  own (with any user rules)."
  :check table-name? :safe true)

(defsetting isearch-table nil
  "liblouis table list for incremental search input; nil uses the
  mode's own."
  :check table-name? :safe true)
