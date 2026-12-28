# test/07-documents.janet - tests: documents, places and bookmarks,
# writing tools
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

# Tests: documents, places and bookmarks, writing tools.

(import spork/sh)
(import ../dot/cells)
(import ../dot/keys)
(import ../dot/display)
(import ../dot/buffer)
(import ../dot/render)
(import ../dot/commands :prefix "")
(import ../dot/tables)
(import ../dot/formats)
(import ../dot/customise)
(import ../dot/janet)
(import ../dot/files)
(import ../dot/archives)
(import ../dot/document)
(import ../dot/places)
(import ../dot/writing)
(import ../dot/shell)
(import ../dot/mail)
(import ../dot/json)
(import ../dot/settings)
(import ../dot/config)
(import ../dot/native)
(use ./helpers)

(print "-- documents")




# document/code-table: a table of its own for code, blocks and inline.
# Contracted UEB shows it plainly: glutinous has IN and OU.
(let [ed (editor-with "")]
  (settings/set-global :document/code-table "en-ueb-g2.ctb")
  (call-command :document/view sample)
  (def ls (doc-lines))
  (check "with document/code-table set, code within a line uses it"
         (string/find "⠛⠇⠥⠞⠔⠳⠎" (in ls 2)))
  (check "and so do code blocks"
         (= (get (native/louis-translate "en-ueb-g2.ctb" "(def salad :crisp)") :braille) (in ls 20)))
  (put settings/global :document/code-table nil))

(let [ed (editor-with "")]
  (def buf (call-command :document/view sample))
  (def ls (doc-lines))
  (check "a document is a read-only braille buffer in document mode"
         (and (= :document (buf :mode)) (buf :read-only) (= :braille (buffer/source-format buf))))
  (check "the title, then the first heading straight above its text"
         (and (= "⠠⠎⠁⠇⠁⠙⠀⠠⠐⠙⠎" (in ls 0)) (= "⠠⠇⠂⠧⠑⠎" (in ls 1))
              (string/has-prefix? "⠠⠇⠑⠞⠞⠥⠉⠑⠀⠊⠎" (in ls 2))))
  (check "italics and bold get their indicators; code is uncontracted"
         (and (string/find "⠨⠂⠉⠗⠊⠎⠏" (in ls 2)) (string/find "⠘⠂⠞⠊⠗⠫" (in ls 2))
              (string/find "⠛⠇⠥⠞⠊⠝⠕⠥⠎" (in ls 2))))
  (check "blocks are separated by a blank line" (= "" (in ls 3)))
  (check "lists start in cell 1; lists inside them are indented"
         (deep= @["⠠⠅⠔⠙⠎" "⠸⠲⠀⠠⠉⠕⠎" "⠸⠲⠀⠠⠊⠉⠑⠃⠻⠛" "⠀⠀⠸⠲⠀⠠⠩⠗⠫⠙⠫" "⠀⠀⠸⠲⠀⠠⠱⠕⠇⠑" "⠸⠲⠀⠠⠗⠕⠉⠅⠑⠞"]
                (array/slice ls 4 10)))
  (check "numbered lists" (deep= @["⠼⠁⠲⠀⠠⠺⠁⠩" "⠼⠃⠲⠀⠠⠙⠗⠽"] (array/slice ls 11 13)))
  (check "a level 4 heading runs into its text after two cells"
         (string/has-prefix? "⠠⠌⠕⠗⠁⠛⠑⠀⠀⠠⠅⠑⠑⠏⠀⠭⠀⠉⠕⠇⠙⠲" (in ls 14)))
  (check "with nothing to run into, it stands alone" (= "⠠⠕⠗⠏⠓⠁⠝" (in ls 16)))
  (check "quotations are indented" (= "⠀⠀⠠⠁⠀⠟⠥⠕⠞⠫⠀⠇⠔⠑⠲" (in ls 18)))
  (check "code keeps its lines, in computer braille"
         (deep= @["⠷⠙⠑⠋⠀⠎⠁⠇⠁⠙⠀⠱⠉⠗⠊⠎⠏⠾" "⠀⠀⠷⠞⠕⠎⠎⠀⠎⠁⠇⠁⠙⠾"] (array/slice ls 20 22)))
  (check "a table is a row a line"
         (deep= @["⠠⠇⠂⠋⠀⠸⠀⠠⠌⠁⠞⠑" "⠠⠉⠕⠎⠀⠸⠀⠉⠗⠊⠎⠏" "⠠⠗⠕⠉⠅⠑⠞⠀⠸⠀⠞⠊⠗⠫"] (array/slice ls 23 26)))
  (check "a rule" (= "⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒" (in ls 27)))
  (check "a picture is its description, as a transcriber's note, once"
         (and (= "⠈⠨⠣⠠⠁⠀⠃⠪⠇⠀⠷⠀⠇⠂⠧⠑⠎⠈⠨⠜" (in ls 29)) (= "" (in ls 30))))
  (check "notes come at the end, numbered"
         (deep= @["⠠⠝⠕⠞⠑⠎" "⠼⠁⠀⠠⠋⠳⠗⠀⠙⠑⠛⠗⠑⠑⠎⠀⠊⠎⠀⠁⠃⠀⠐⠗⠲"] (array/slice ls -3)))
  # Getting about.
  (send (chord "35"))
  (check "spc+35 goes to the next heading" (= 1 (buf :line)))
  (send (chord "35") (chord "35"))
  (check "run-in headings count" (= 14 (buf :line)))
  (check "spc+i says where you are"
         (string/find "under Storage, heading 4 of 7, level 4" (modes/line buf)))
  (send (chord "26"))
  (check "spc+26 goes back" (= 4 (buf :line)))
  (send (typed "135"))
  (check "o lists the headings in the document's braille, indented by level"
         (and (= "outline" ((buffer/current) :name))
              (string/has-prefix? "⠠⠎⠁⠇⠁⠙⠀⠠⠐⠙⠎\n⠠⠇⠂⠧⠑⠎\n⠀⠀⠠⠅⠔⠙⠎\n⠀⠀⠀⠀⠀⠀⠠⠌⠕⠗⠁⠛⠑\n" (text-of))))
  (check "starting on the heading you were under" (= 2 ((buffer/current) :line)))
  (send (chord "456") (typed "8"))
  (check "return goes to one" (and (= buf (buffer/current)) (= "⠠⠝⠕⠞⠑⠎" (in ls (buf :line)))))
  (send (typed "123"))
  (check "l lists the links"
         (= "dressing: #dressing\nthe board: https://example.org/salad" (text-of)))
  (send (typed "8"))
  (check "return goes to the link" (deep= [2 61] (buffer/point buf)))
  (route-at [2 73])
  (check "a routing key on a link says where it goes"
         (= "https://example.org/salad" (editor/message-text)))
  (route-at [2 62])
  (check "or goes there, inside the document" (= "⠠⠙⠗⠑⠎⠎⠬" (in ls (buf :line))))
  (route-at [14 23])
  (check "a routing key on a note's number reads the note"
         (= "note 1: Four degrees is about right." (editor/message-text)))
  (send ;(type-braille "⠁"))
  (check "a document can't be typed into" (= (text-of) (string/join ls "\n")))
  # Saving makes it a braille file to edit.
  (def out (string (os/getenv "TMPDIR" "/tmp") "/dot-doc-saved.txt"))
  (buffer/save-file buf out)
  (hooks/run-hooks :after-save buf)
  (check "saving writes Unicode braille" (string/has-prefix? "⠠⠎⠁⠇⠁⠙⠀⠠⠐⠙⠎\n⠠⠇⠂⠧⠑⠎\n" (string (slurp out))))
  (check "and makes the buffer an editable braille file"
         (and (not (buf :read-only)) (= :text (buf :mode)) (= :braille (buffer/source-format buf))))
  (os/rm out))

(let [ed (editor-with "")]
  (buffer/visit (string (os/cwd) "/test/documents/sample.docx"))
  (check "Word files open as documents"
         (and (= :document ((buffer/current) :mode)) (string/find "⠠⠇⠑⠞⠞⠥⠉⠑⠀⠊⠎" (text-of)))))

(let [tree (document/text-tree "One line\nand the next, hyphen-\nated. Well-\nKnown.\n\nSecond.\fThird page.\n")]
  (check "plain text becomes paragraphs: lines joined, hyphenated words mended"
         (deep= @["One line and the next, hyphenated. Well- Known." "Second." "Third page."]
                (map |(get-in $ [:c 0 :c]) (tree :blocks)))))

(let [tree (document/structure-tree ``
H1 (block):
   /SpaceBefore 0.48
  "Leaves"
P (block):
  "Lettuce is "
  Span (inline)
    "crisp"
  " at first."
L (block):
  LI (block)
    Lbl (block)
      "•"
    LBody (block)
      P (block):
        "Cos"
L (block):
  LI (block)
    Lbl (block)
      "1."
    LBody (block)
      P (block):
        "Wash"
Table (block):
  TR:
    TH:
      P (block):
        "Leaf"
  TR:
    TD:
      P (block):
        "Cos"
``)
      blocks (tree :blocks)]
  (check "a tagged PDF's structure becomes headings, paragraphs, lists and tables"
         (deep= @["Header" "Para" "LabelledList" "Table"] (map |($ :t) blocks)))
  (check "with its heading levels and text"
         (and (= 1 (get-in blocks [0 :c 0])) (= "Leaves" (document/plain-text (blocks 0)))
              (= "Lettuce is crisp at first." (document/plain-text (blocks 1)))))
  (check "lists that follow one another are one list, labels kept"
         (deep= @["\xE2\x80\xA2" "1."] (map first (get-in blocks [2 :c]))))
  (check "a table's first row of headings is its head"
         (and (= 1 (length (get-in blocks [3 :c 3 1]))) (= 1 (length (get-in blocks [3 :c 4 0 3]))))))

(if (not (and (os/stat "/usr/bin/pdftotext") (os/stat "/usr/bin/pdfinfo")))
  (print "skipped: no pdfinfo")
  (let [ed (editor-with "")]
    (buffer/visit (string (os/cwd) "/test/documents/tagged.pdf"))
    (def buf (buffer/current))
    (def ls (doc-lines))
    (check "a tagged PDF opens with its structure"
           (and (find |(= "⠠⠇⠂⠧⠑⠎" $) ls) (find |(= "⠸⠲⠀⠠⠉⠕⠎" $) ls) (find |(= "⠼⠁⠲⠀⠠⠺⠁⠩" $) ls)
                (find |(= "⠠⠇⠂⠋⠀⠸⠀⠠⠌⠁⠞⠑" $) ls)))
    (send (chord "35") (chord "35"))
    (check "so headings can be moved between"
           (and (= "⠠⠅⠔⠙⠎" (in ls (buf :line)))
                (string/find "under Kinds, heading 2 of 5, level 2" (modes/line buf))))))

(if (not (os/stat "/usr/bin/pdftotext"))
  (print "skipped: no pdftotext")
  (let [ed (editor-with "")]
    (buffer/visit (string (os/cwd) "/test/documents/sample.pdf"))
    (def ls (doc-lines))
    (check "a PDF opens as plain paragraphs"
           (and (= :document ((buffer/current) :mode))
                (string/has-prefix? "⠠⠎⠁⠇⠁⠙⠀⠠⠐⠙⠎⠀⠠⠇⠑⠞⠞⠥⠉⠑⠀⠊⠎" (in ls 0))
                (= "" (in ls 1))
                (= "⠠⠁⠀⠝⠑⠺⠀⠏⠁⠛⠑⠲" (in ls 2))))))

# Tables.
(let [ed (editor-with "")]
  (def shown (call-command :document/view sample))
  (check "a document is in your usual braille" (find |(= "⠠⠅⠔⠙⠎" $) (doc-lines)))
  (buffer/goto shown [14 0])
  (send (typed "2345"))
  (check "t asks for a table" (and (editor/waiting) (string/has-prefix? (label-braille "document table:") (prompt-text))))
  (send ;(comp "en-ueb-g1.ctb") (typed "8"))
  (def again (buffer/current))
  (check "and shows the document again with it"
         (and (not= again shown) (not (index-of shown (editor/buffers)))
              (find |(= "⠠⠅⠊⠝⠙⠎" $) (doc-lines))
              (= "shown with en-ueb-g1.ctb" (editor/message-text))))
  (check "where you were" (= 14 (again :line)))
  (send (typed "1245"))
  (check "g shows it again, table kept" (and (not= again (buffer/current)) (find |(= "⠠⠅⠊⠝⠙⠎" $) (doc-lines))))
  (send (chord "12") (typed "2345") (typed "135"))
  (check "spc+b t o in a document is its table too"
         (and (editor/waiting) (string/has-prefix? (label-braille "document table:") (prompt-text))))
  (send (typed "8"))
  (check "an empty answer goes back to the usual table" (find |(= "⠠⠅⠔⠙⠎" $) (doc-lines)))
  (buffer/remove (buffer/current))
  (settings/set-global :output-table "en-ueb-g1.ctb")
  (call-command :document/view sample)
  (check "your output table, if you've set one, is the usual table" (find |(= "⠠⠅⠊⠝⠙⠎" $) (doc-lines)))
  (settings/set-global :output-table nil)
  (buffer/remove (buffer/current))
  (when native/engine
    (def g3 (call-command :document/view sample "g3m.janet"))
    (check "a janet-braille table can show a document"
           (and (> (buffer/line-count g3) 30) (not (find |(= "⠠⠅⠔⠙⠎" $) (doc-lines)))
                (= "g3m.janet" (document/table-for g3))))))

# Styles.
(let [ed (editor-with "")]
  (settings/set-global :document/paragraphs :indent)
  (settings/set-global :document/run-in-headings 7)
  (settings/set-global :document/emphasis? false)
  (settings/set-global :document/tables :cells)
  (settings/set-global :document/styles {:heading-2 {:prefix "⠿⠀"} :quote {:indent 4}})
  (call-command :document/view sample)
  (def ls (doc-lines))
  (check "paragraphs can be marked by two cells instead of a blank line"
         (string/has-prefix? "⠀⠀⠠⠇⠑⠞⠞⠥⠉⠑⠀⠊⠎" (in ls 2)))
  (check "emphasis can be left out" (string/find "⠊⠎⠀⠉⠗⠊⠎⠏⠀⠁⠞" (in ls 2)))
  (check "your styles change an element" (find |(= "⠿⠀⠠⠅⠔⠙⠎" $) ls))
  (check "and its fields" (find |(= "⠀⠀⠀⠀⠀⠀⠠⠁⠀⠟⠥⠕⠞⠫⠀⠇⠔⠑⠲" $) ls))
  (check "headings needn't run in" (find |(= "⠠⠌⠕⠗⠁⠛⠑" $) ls))
  (check "a table can be a cell a line, after its column's heading"
         (and (find |(= "⠠⠇⠂⠋⠒⠀⠠⠉⠕⠎" $) ls) (find |(= "⠠⠌⠁⠞⠑⠒⠀⠞⠊⠗⠫" $) ls)))
  (each k [:document/paragraphs :document/run-in-headings :document/emphasis? :document/tables :document/styles]
    (settings/set-global k ((settings/all-settings k) :default)))
  (def old-rule (document/renderers "HorizontalRule"))
  # The bullet is print, so each table writes its own.
  (def [ok g3m] (protect (native/louis-translate "en-g3m.ctb" "•")))
  (when ok
    (settings/set-global :document/table "en-g3m.ctb")
    (def g (call-command :document/view sample))
    (check "a bullet is written as the document's table writes one"
           (some |(string/has-prefix? (string (g3m :braille) "⠀") (native/utf8-encode $)) (g :lines)))
    (settings/set-global :document/table nil))
  (document/define-style :bullet-item {:prefix "⠤⠀"})
  (document/define-renderer "HorizontalRule" (fn [ctx c] (document/emit ctx (document/braille ctx "* * *") {:kind :rule})))
  (call-command :document/view sample)
  (def ls2 (doc-lines))
  (check "defstyle changes a style from Janet" (find |(= "⠤⠀⠠⠉⠕⠎" $) ls2))
  (check "define-renderer replaces how an element is shown" (find |(= "⠐⠔⠀⠐⠔⠀⠐⠔" $) ls2))
  (document/define-style :bullet-item {:prefix "⠸⠲⠀"})
  (document/define-renderer "HorizontalRule" old-rule)
  (eval/expose-modules)
  (check "init.janet can reach every module's names by its name"
         (and (= document/define-style (eval-string "document/define-style" eval/env))
              (= buffer/goto (eval-string "buffer/goto" eval/env))
              (= files/open-folder (eval-string "files/open-folder" eval/env))
              (= mail/account (eval-string "mail/account" eval/env))
              (= native/utf8-encode (eval-string "native/utf8-encode" eval/env))))
  (eval/use-module "places")
  (check "use-module brings a module's names in bare"
         (= places/key-for (eval-string "key-for" eval/env)))
  (eval/use-module "buffer" "bf/")
  (check "or under a prefix of your own" (= buffer/goto (eval-string "bf/goto" eval/env))))


(print "-- places and bookmarks")

(let [dir (string (os/getenv "TMPDIR" "/tmp") "/dot-places")
      file (string dir "/notes.txt")]
  (sh/rm dir)
  (os/mkdir dir)
  (spit file "one\ntwo\nthree\nfour\nfive")
  (def ed (editor-with ""))
  (def buf (buffer/visit file))
  (buffer/goto buf [3 2])
  (buffer/remove buf)
  (check "leaving a file remembers the place"
         (= 3 (get-in (places/known) [(os/realpath file) :line])))
  (def again (buffer/visit file))
  (check "opening it again goes back there" (deep= [3 2] (buffer/point again)))
  (settings/set-global :places/remember? false)
  (check "unless you'd rather it didn't" (deep= [0 0] (buffer/point (buffer/visit file))))
  (settings/set-global :places/remember? true)
  (buffer/remove (buffer/current))
  # Bookmarks.
  (put ed :buffer again)
  (buffer/goto again [1 0])
  (send (chord "245") (typed "1"))
  (buffer/goto again [4 1])
  (send (chord "245") (typed "1"))
  (check "spc+j a adds bookmarks" (= "bookmark 2 added" (editor/message-text)))
  (send (chord "245") (typed "12"))
  (check "spc+j b lists them" (= "line 2: two\nline 5: five" (text-of)))
  (send (chord "4") (typed "8"))
  (check "return goes to one" (and (= again (buffer/current)) (deep= [4 1] (buffer/point again))))
  (send (chord "245") (typed "12") (typed "145"))
  (check "d removes one" (= "line 5: five" (text-of)))
  (check "and they're kept in places.jdn, as data"
         (deep= [{:line 4 :col 1 :total 5}]
                (get-in (parse (slurp (places/file))) [(os/realpath file) :bookmarks])))
  (send (typed "12345"))
  # A document.
  (def d (call-command :document/view sample))
  (buffer/goto d [14 5])
  (buffer/remove d)
  (def d2 (call-command :document/view sample))
  (check "a document opens where you left it" (deep= [14 5] (buffer/point d2)))
  (send (chord "245") (typed "1") (chord "245") (typed "12"))
  (check "a document's bookmarks are in its braille"
         (string/has-prefix? "⠠⠌⠕⠗⠁⠛⠑⠀⠀⠠⠅⠑⠑⠏" (text-of)))
  (send (typed "12345"))
  (buffer/remove d2)
  (settings/set-global :document/tables :cells)
  (def d3 (call-command :document/view sample))
  (check "shown differently, it's as far through"
         (and (not= (buffer/line-count d3) 39) (= (d3 :line) (math/floor (* (buffer/line-count d3) (/ 14 39))))))
  (settings/set-global :document/tables :rows)
  (buffer/remove d3)
  (send (chord "124") (typed "1235"))
  (check "spc+f r lists recent files, newest first, with how far through"
         (and (string/has-prefix? "notes.txt, 100 percent, today" (text-of))
              (string/find "\nsample.md, " (text-of))))
  (send (chord "4") (typed "8"))
  (check "return opens one where you left it"
         (and (= sample (get-in (buffer/current) [:document :source])) (<= 13 ((buffer/current) :line) 15)))
  (sh/rm dir))

(print "-- writing tools")

(let [ed (editor-with "one two  three\nfour")]
  (send (chord "124") (typed "2456"))
  (check "spc+f w counts the buffer" (= "4 words, 18 characters, 2 lines" (editor/message-text)))
  (send (chord "36"))
  (words-forward 2)
  (send (chord "124") (typed "2456"))
  (check "or the region" (= "2 words, 9 characters, 1 line in the region" (editor/message-text))))

(if (not (os/stat "/usr/local/bin/hunspell"))
  (print "skipped: no hunspell to test spelling with")
  (let [ed (editor-with "teh quick\nthsi fox")]
    (settings/set-global :writing/spell-program "hunspell")
    (settings/set-global :writing/spell-language "en_US")
    (def sp (writing/start-speller (buffer/current)))
    (check "the checker names the words it doesn't know, with suggestions"
           (let [ms (writing/misspellings sp "A colour wors than thsi, naive")]
             (and (deep= @["colour" "wors" "thsi"] (map |($ :word) ms))
                  (index-of "this" ((in ms 2) :suggestions)))))
    (check "a line with no words in it is answered, not waited on"
           (and (empty? (writing/misspellings sp "---")) (empty? (writing/misspellings sp "* * *"))
                (= 1 (length (writing/misspellings sp "and thsi after")))))
    (writing/stop-speller sp)
    # A spelling program that stops answering mustn't hang Dot.
    (def mute (string (os/getenv "TMPDIR" "/tmp") "/dot-mute-speller"))
    (spit mute "#!/bin/sh\necho '@(#) mute'\nsleep 60\n")
    (os/chmod mute 8r755)
    (settings/set-global :writing/spell-program mute)
    (os/setenv "DOT_SPELL_SECONDS" "1")
    (def t (os/clock))
    (def ed2 (editor-with "some words"))
    (send (chord "16"))
    (check "a checker that stops answering is given up on"
           (and (= "the spelling program didn't answer" (get-in ed2 [:message :text]))
                (nil? (ed2 :waiting)) (< (- (os/clock) t) 20)))
    (os/rm mute)
    (os/setenv "DOT_SPELL_SECONDS" nil)
    (settings/set-global :writing/spell-program "hunspell")
    (def ed3 (editor-with "all good\n---\nhere too\n***"))
    (send (chord "16"))
    (check "a buffer with rules of dashes in it is checked to the end"
           (= "no spelling mistakes found" (get-in ed3 [:message :text])))
    (send (chord "16"))
    (check "spc+ch stops at the first unknown word and shows it where it stands"
           (and (editor/waiting) (string/has-prefix? "⠞⠑⠓⠂⠀⠊⠝⠒⠀⠞⠑⠓⠀⠟⠅" (prompt-text))))
    (send (chord "4"))
    (check "the suggestions are on the lines after" (= "⠮" (prompt-text)))
    (send (typed "8"))
    (check "choosing one replaces the word, and it moves on"
           (and (= "the quick\nthsi fox" (text-of)) (editor/waiting)
                (deep= [1 0] (buffer/point (buffer/current)))))
    (send (typed "234"))
    (check "s skips the word" (and (nil? (editor/waiting)) (= "the quick\nthsi fox" (text-of))
                                   (string/find "spelling checked" (editor/message-text))))
    (def ed4 (editor-with "thsi and thsi and teh"))
    (send (chord "16") (typed "123456"))
    (check "the full cell skips it everywhere: the next stop is another word"
           (and (ed4 :waiting) (string/has-prefix? "⠞⠑⠓" (prompt-text))))
    (send (typed "1345") (chord "7") (chord "7") (chord "7") ;(type-braille "⠞⠓⠑") (typed "8"))
    (check "n asks for a correction, starting from the word"
           (= "thsi and thsi and the" (text-of)))
    (def ed5 (editor-with "teh"))
    (send (chord "16") (typed "24"))
    (check "other letters do nothing there" (and (ed5 :waiting) (string/has-prefix? "⠞⠑⠓" (prompt-text))))
    (send (chord "123456"))
    (send (chord "16"))
    (send (chord "123456"))
    (check "spc+123456 stops" (and (nil? (editor/waiting)) (= "the quick\nthsi fox" (text-of))))
    (settings/set-global :writing/spell-program "aspell")
    (settings/set-global :writing/spell-language "en_AU")))

(let [dir (string (os/getenv "TMPDIR" "/tmp") "/dot-search")]
  (sh/rm dir)
  (os/mkdir dir) (os/mkdir (string dir "/sub"))
  (spit (string dir "/a.txt") "salad days\nnothing here\nmore Salad")
  (spit (string dir "/sub/b.md") "x\nA SALAD")
  (spit (string dir "/c.bin") "salad\0\0")
  (spit (string dir "/.hidden") "salad")
  (check "search-folder finds lines in text files, whatever the case"
         (deep= @[["a.txt" 0] ["a.txt" 2] ["sub/b.md" 1]]
                (map |[(string/slice ($ :path) (inc (length dir))) ($ :line)] (writing/search-folder dir "salad"))))
  (def ed (editor-with ""))
  (put (buffer/current) :directory dir)
  (send (chord "124") (typed "1245") ;(type-braille "⠎⠁⠇⠁⠙") (typed "8"))
  (check "spc+f g lists them"
         (= "a.txt, line 1: salad days\na.txt, line 3: more Salad\nsub/b.md, line 2: A SALAD" (text-of)))
  (send (chord "4") (typed "8"))
  (check "return opens the file at the line"
         (and (string/has-suffix? "/a.txt" ((buffer/current) :file)) (= 2 ((buffer/current) :line))))
  # Exporting.
  (def plain (buffer/make :text "Para one\nline two\n\n*Starred* two" :file (string dir "/p.txt")))
  (def out (string dir "/p.docx"))
  (writing/export-to plain out)
  (def back (document/read plain out))
  (check "plain text exports as paragraphs, its characters left alone"
         (deep= @["Para one line two" "*Starred* two"] (map document/plain-text (back :blocks))))
  (def md (buffer/make :text "# Head\n\nSome *starred* text." :file (string dir "/m.md")))
  (writing/export-to md (string dir "/m.docx"))
  (def back2 (document/read md (string dir "/m.docx")))
  (check "Markdown exports as what it means"
         (and (= "Header" (get-in back2 [:blocks 0 :t]))
              (find |(= "Emph" ($ :t)) (get-in back2 [:blocks 1 :c]))))
  (buffer/add md)
  (editor/redraw)
  (send (chord "124") (typed "15"))
  (check "spc+f e offers the file's name as a Word file"
         (string/has-suffix? "⠍⠨⠙⠕⠉⠭⣀" (prompt-text)))
  (send (typed "8"))
  (check "and asks before replacing one" (editor/waiting))
  (send (typed "1345"))
  (sh/rm dir))

# spc+h 16 in a document says what print the cell came from.
(let [ed (editor-with "")
      dir (string (os/getenv "TMPDIR" "/tmp") "/dot-doc-char")]
  (os/mkdir dir)
  (spit (string dir "/c.md") "# Café\n\nAn arrow → and [é](http://x).\n\n```\nx → y\n```\n")
  (def buf (call-command :document/view (string dir "/c.md")))
  (defn line-with [cells] (find-index |(string/find cells (native/utf8-encode $)) (buf :lines)))
  (defn said [l cells]
    (def l (or l (line-with cells)))
    (def c (string/find cells (native/utf8-encode (buffer/line-at buf l))))
    (buffer/goto buf [l (length (native/utf8-decode (string/slice (native/utf8-encode (buffer/line-at buf l)) 0 c)))])
    (call-command :help/describe-char)
    (editor/message-text))
  (def arrow (get (native/louis-translate (document/table-for buf) "→") :braille))
  (check "spc+h 16 on a symbol's cells in a document says the print character"
         (string/has-prefix? "rightwards arrow, U+2192" (said nil arrow)))
  (check "in a heading" (string/has-prefix? "latin small letter e with acute" (said 0 (get (native/louis-translate (document/table-for buf) "é") :braille))))
  (check "in a link" (string/has-prefix? "latin small letter e with acute"
                                         (said (line-with arrow) (get (native/louis-translate (document/table-for buf) "é") :braille))))
  (buffer/goto buf [(dec (buffer/line-count buf)) 2])
  (call-command :help/describe-char)
  (check "in code" (string/has-prefix? "rightwards arrow" (editor/message-text)))
  (buffer/goto buf [(inc (line-with arrow)) 0])
  (call-command :help/describe-char)
  (check "a blank line is still the end of the line" (= "end of line" (editor/message-text)))
  (sh/rm dir))

(finish)
