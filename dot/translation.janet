# dot/translation.janet - translating buffers, and their tables and
# rules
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
(import ./native)
(import ./settings)
(import ./tables)
(import ./text)
(import ./formats)
(import ./editor)
(import ./buffer)
(import ./prompts)
(import ./command :prefix "" :only [defcommand])
(import ./editor :prefix "" :only [message])

(defcommand translate-buffer
  "Make a braille copy of a print buffer, or a print copy of a braille
  buffer, using this buffer's tables." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (if (not (formats/braille-canonical? buf))
    (let [tl (text/table-for buf :out)
          lines (map |(get (native/louis-translate tl (native/utf8-encode $)) :braille) (buf :lines))]
      (buffer/add (text/make :name (string (buf :name) " braille") :format :braille :mode :braille
                                :text (string/join lines "\n"))))
    (let [tl (tables/table-list :text :in)
          lines (map |(get (native/louis-back-translate tl (native/utf8-encode $)) :text) (buf :lines))]
      (buffer/add (text/make :name (string (buf :name) " print")
                                :text (string/join lines "\n"))))))

(defn read-table [lbl]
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
     (message (string ,lbl " table " (text/table-for (buffer/current) ,dir)))))

(deftable-setter set-input-table :in "input")

(deftable-setter set-output-table :out "output")

(deftable-setter set-isearch-table :isearch "search")

(defcommand set-message-table "Set the table used for messages." [(table-name :table "message")]
  (if table-name (settings/set-global :message-table table-name) (put settings/global :message-table nil))
  (message (string "message table " (settings/current :message-table))))

(defn- rule-direction []
  (if (prompts/y-or-n? "output table? (n for input)") :out :in))

(defcommand add-rule
  "Add a liblouis rule to this mode's output or input table. It takes
  effect at once and is kept until saved or discarded."
  [(output :y-or-n "output table? (n for input)") (rule :code "rule")]
  (def buf (buffer/current))
  (def dir (if output :out :in))
  (when (native/janet-table? (text/table-for buf dir))
    (error (string "this buffer uses " (text/table-for buf dir)
                   "; janet-braille rules go in the table file itself")))
  (def [ok msg] (tables/add-rule (buf :mode) dir rule))
  (if ok
    (message "rule added")
    (error msg)))

(defn- each-direction [f verb]
  (def mode ((buffer/current) :mode))
  (def counts (map |(f mode $) [:out :in]))
  (message (string verb " " (+ ;counts) " rules for " mode " mode")))

(defcommand save-rules "Keep this mode's added rules for later sessions." []
  (each-direction tables/save-rules "saved"))

(defcommand discard-rules "Drop this mode's rules added since the last save." []
  (each-direction tables/discard-rules "discarded"))

(defcommand merge-rules
  "Fold this mode's saved rules into a table of its own that includes
  the base table." []
  (def mode ((buffer/current) :mode))
  (def dir (rule-direction))
  (when (prompts/yes-or-no? (string "merge " mode " " dir " rules into one table?"))
    (message (string "merged into " (tables/merge-rules mode dir)))))

(defcommand reload-tables
  "Read every braille table again from its file, so changes to a table
  take effect without restarting Dot." []
  (tables/reload)
  (def buf (buffer/current))
  (def bad (find |(not (native/louis-check-table $))
                 (distinct (filter truthy? (map |(text/table-for buf $) [:out :in])))))
  (if bad
    (error (string "bad table " bad ": "
                   (first (string/split "\n" (string/trim (native/louis-messages))))))
    (message "tables reloaded")))
