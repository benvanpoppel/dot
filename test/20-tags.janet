# test/20-tags.janet - tests: tags tables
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

# Tests: tags tables, and going to definitions with them.

(import spork/sh)
(import ../dot/buffer :as b)
(import ../dot/commands :as e)
(import ../dot/settings :as s)
(import ../dot/native :as n)
(use ./helpers)

(print "-- tags")

(e/load-module "tags")
(def t (module/cache (first (filter |(and (string? $) (string/has-suffix? "dot/tags.janet" $))
                                    (keys module/cache)))))
(defn tf [name] (get-in t [name :value]))

(def root (string (os/getenv "TMPDIR" "/tmp") "/dot-tags-test"))
(when (os/stat root) (sh/rm root))
(def other (string root "-other"))
(when (os/stat other) (sh/rm other))
(each d ["" "/sub" "/.hidden" "/build"] (os/mkdir (string root d)))
(os/mkdir other)

(spit (string root "/one.janet")
      ``(defn time-text [t] t)

(def- x 1)
(defmacro twice [f] ~(do ,f ,f))

(defn caller []
  (time-text 5)
  (sw/time-text 6)
  :caller)
(defcommand caller "Doc." [] nil)
``)
(spit (string root "/sub/two.janet") "(var counter 0)\n(defn bump [] (++ counter))\n")
(spit (string root "/.hidden/no.janet") "(defn hidden [] 1)\n")
(spit (string root "/build/no.janet") "(defn built [] 1)\n")
(spit (string root "/notes.txt") "(defn not-source [] 1)\n")
(spit (string root "/sub/three.c")
      ``#define LIMIT 10
typedef struct Pair {
    int a;
} Pair;
typedef int (*cmp_fn)(int, int);
static int compare(int a,
                   int b) {
    return a - b;
}
int declared_only(int a);
static int table[] = {1, 2};
JANET_FN(cfun_thing,
         "(thing)", "Doc.") {
    return janet_wrap_nil();
}
``)
(spit (string other "/three.janet") "(defn elsewhere [] 1)\n")

# build-tags-file runs ctags (Universal Ctags): the tests that need it
# run where it is (DOT_TEST_CTAGS names another than ctags on the PATH)
(def ctags (or (os/getenv "DOT_TEST_CTAGS") "ctags"))
(def ctags? (let [[ok code] (protect (os/execute [ctags "--version"] :p {:out (sh/devnull)}))]
              (and ok (= code 0))))
(unless ctags? (print "   (no ctags: building tags tables not tested)"))
(s/set-global :ctags-program ctags)

(defn entry [line]
  (let [[name file] (string/split "\t" line)] [name file]))

(when ctags? (do

(check "Janet, by ctags: top-level defs of every kind, each by kind and line"
       # (the file's last line has no newline, so its pattern no $)
       (deep= @["caller\tone.janet\t/^(defcommand caller \"Doc.\" [] nil)/;\"\tcommand\tline:10"
                "caller\tone.janet\t/^(defn caller []$/;\"\tfunction\tline:6"
                "time-text\tone.janet\t/^(defn time-text [t] t)$/;\"\tfunction\tline:1"
                "twice\tone.janet\t/^(defmacro twice [f] ~(do ,f ,f))$/;\"\tmacro\tline:4"
                "x\tone.janet\t/^(def- x 1)$/;\"\tvariable\tline:3"]
              (sorted ((tf 'ctags-lines) ctags root ["one.janet"] false))))
(check "C, by ctags: defines, types, functions over two lines"
       (let [names (map |(first (entry $)) ((tf 'ctags-lines) ctags root ["sub/three.c"] false))]
         (all |(index-of $ names) ["LIMIT" "Pair" "cmp_fn" "compare"])))

(s/set-global :tags-table nil)
(def ed (editor-with "notes"))
(def tags (string root "/tags"))

(run-in-command ed |(e/call-command ed :build-tags-file root))
(send ed (typed "13456"))
(def names ((tf 'read-tags) tags))
(check "build-tags-file on a folder, the folders inside too: what's in sub"
       (and (names "bump") (names "counter") (names "compare") (names "time-text")))
(check "but not hidden folders, build, or files of other kinds"
       (not (or (names "hidden") (names "built") (names "not-source"))))
(check "it says how much it found, and the table becomes the global one"
       (and (peg/match ~(* (some (range "09")) " definitions from 3 files in ") (get-in ed [:message :text]))
            (= tags (s/setting nil :tags-table))))
(check "the file is sorted, in ctags' format, paths from its folder"
       (let [lines (filter |(not (string/has-prefix? "!_" $)) (string/split "\n" (string/trim (slurp tags))))]
         (and (deep= lines (sorted lines))
              (index-of "bump\tsub/two.janet\t/^(defn bump [] (++ counter))$/;\"\tfunction\tline:2" lines))))

(run-in-command ed |(e/call-command ed :build-tags-file root))
(send ed (typed "1345"))
(check "no to the question: only the folder's own files"
       (let [n ((tf 'read-tags) tags)] (and (n "time-text") (nil? (n "bump")))))

(spit (string root "/one.janet") "(defn renamed [] 1)\n")
(e/call-command ed :build-tags-file (string root "/sub/two.janet"))
(let [n ((tf 'read-tags) tags)]
  (check "a single file under the table in use: updated there, the rest kept"
         (and (n "bump") (n "time-text")))
  (check "and the message doesn't claim the table again"
         (= (string "2 definitions from 1 file in " (e/short-home tags)) (get-in ed [:message :text]))))
(e/call-command ed :build-tags-file (string root "/one.janet"))
(let [n ((tf 'read-tags) tags)]
  (check "building a file again replaces what the table said of it"
         (and (n "renamed") (nil? (n "time-text")) (n "bump"))))
(spit (string root "/one.janet")
      ``(defn time-text [t] t)

(def- x 1)
(defmacro twice [f] ~(do ,f ,f))

(defn caller []
  (time-text 5)
  (sw/time-text 6)
  :caller)
(defcommand caller "Doc." [] nil)
``)
(run-in-command ed |(e/call-command ed :build-tags-file root))
(send ed (typed "13456"))

# Going to definitions.
(e/visit ed (string root "/one.janet"))
(def one (e/current ed))
(at ed [6 5])
(put ed :message nil)
(e/call-command ed :goto-this-definition)
(check "goto-this-definition: the name at the cursor, to its line, on the name, saying nothing"
       (and (= one (e/current ed)) (deep= [0 6] (b/point one)) (nil? (ed :message))))
(at ed [7 6])
(e/call-command ed :goto-this-definition)
(check "a module prefix that isn't defined is dropped" (deep= [0 6] (b/point one)))

(at ed [8 3])
(put ed :message nil)
(run-in-command ed |(e/call-command ed :goto-this-definition))
(e/redraw ed)
(check "a name defined twice: a menu asks which, each choice its file, kind and line"
       (string/has-prefix? (label-braille "one.janet function line 6") (braille-of (last ((ed :display) :frames)))))
(send ed (chord "4") (typed "8"))
(check "and the one chosen is gone to" (deep= [9 12] (b/point one)))

(at ed [1 0])
(check "no name at the cursor: says so"
       (= "no name at the cursor" (get-in (protect (e/call-command ed :goto-this-definition)) [1])))

(def r (run-in-command ed |(e/call-command ed :goto-definition)))
(send ed ;(comp "bump") (typed "8"))
(def two (e/current ed))
(check "goto-definition asks for a name and opens its file"
       (and (= "two.janet" (two :name)) (deep= [1 6] (b/point two))))
(def count (length (ed :buffers)))
(e/show-buffer ed one)
(run-in-command ed |(e/call-command ed :goto-definition))
(send ed ;(comp "counter") (typed "8"))
(check "a file already open is used, not opened again"
       (and (= two (e/current ed)) (= count (length (ed :buffers))) (deep= [0 5] (b/point two))))

(run-in-command ed |(e/call-command ed :goto-definition))
(send ed ;(comp "nothing-here") (typed "8"))
(check "a name not in the table: says so"
       (= "no definition of nothing-here in the tags table" (get-in ed [:message :text])))

# Choosing tables.
(run-in-command ed |(e/call-command ed :build-tags-file other))
(send ed (typed "1345"))
(check "with a global table already, a new one doesn't replace it"
       (= tags (s/setting nil :tags-table)))
(e/call-command ed :set-local-tags-table other)
(check "set-local-tags-table takes a folder, for this buffer only"
       (and (= (string other "/tags") (s/setting two :tags-table))
            (= tags (s/setting one :tags-table))))
(run-in-command ed |(e/call-command ed :goto-definition))
(send ed ;(comp "elsewhere") (typed "8"))
(check "and that buffer finds its definitions there"
       (= "three.janet" ((e/current ed) :name)))
(e/show-buffer ed one)
(run-in-command ed |(e/call-command ed :goto-definition))
(send ed ;(comp "elsewhere") (typed "8"))
(check "while the others use the global one"
       (and (= one (e/current ed)) (= "no definition of elsewhere in the tags table" (get-in ed [:message :text]))))
(e/call-command ed :set-global-tags-table (string other "/tags"))
(check "set-global-tags-table sets it for all" (= (string other "/tags") (s/setting one :tags-table)))
(check "a table that isn't there is refused"
       (not (first (protect (e/call-command ed :set-global-tags-table (string root "/sub"))))))

# Coming back, and the keys.
(e/call-command ed :set-global-tags-table tags)
(table/clear (two :locals))
(put ed :definition-trail nil)
(e/show-buffer ed two)
(at ed [1 18])
(send ed (chord "245") (typed "14578"))
(check "spc+j ⣙: the definition at the cursor"
       (and (= two (e/current ed)) (deep= [0 5] (b/point two))))
(send ed (chord "245") (typed "145") ;(comp "time-text") (typed "8"))
(check "spc+j d: asks for one" (and (= one (e/current ed)) (deep= [0 6] (b/point one))))
(put ed :message nil)
(send ed (chord "245") (typed "7"))
(check "spc+j backspace: back to where you were before the last, saying nothing"
       (and (= two (e/current ed)) (deep= [0 5] (b/point two)) (nil? (ed :message))))
(send ed (chord "245") (typed "7"))
(check "and again, to before the one before" (and (= two (e/current ed)) (deep= [1 18] (b/point two))))
(send ed (chord "245") (typed "7"))
(check "and then says there's nowhere"
       (= "no definition to come back from" (get-in ed [:message :text])))
(at ed [1 18])
(send ed (chord "245") (typed "14578"))
(e/remove-buffer ed two)
(e/show-buffer ed one)
(send ed (chord "245") (typed "7"))
(check "a buffer closed since is opened again, at the place"
       (and (= "two.janet" ((e/current ed) :name)) (not= two (e/current ed))
            (deep= [1 18] (b/point (e/current ed)))))

# A table ctags made: search patterns rather than line numbers.
(spit tags (string "!_TAG_FILE_SORTED\t1\t//\n"
                   "twice\tone.janet\t/^(defmacro twice [f] ~(do ,f ,f))$/;\"\tf\n"
                   "x\tone.janet\t/^(def- x 1)$/;\"\tf\n"))
(e/call-command ed :set-global-tags-table tags)
(run-in-command ed |(e/call-command ed :goto-definition))
(send ed ;(comp "twice") (typed "8"))
(check "a ctags table with search patterns works too" (deep= [3 10] (b/point one)))

))  # end of the tests that need ctags

# Opening the file named at the cursor.
(def ed2 (editor-with (string "see sub/two.janet:2:7, or " root "/one.janet, ~/nowhere.txt (gone) "
                              "and sub/two.janet. Then sub; and sub/three.c:1")))
(put (e/current ed2) :directory root)
(at ed2 [0 6])
(send ed2 (chord "124") (typed "13578"))
(def two2 (e/current ed2))
(check "spc+f ⣕: the file named at the cursor, from the buffer's folder, at file:line:column"
       (and (= "two.janet" (two2 :name)) (deep= [1 6] (b/point two2))))
(def notes2 (first (ed2 :buffers)))
(e/show-buffer ed2 notes2)
(at ed2 [0 90])
(e/call-command ed2 :open-this-file)
(check "a file already open is shown, not opened again; ending punctuation left off"
       (and (= two2 (e/current ed2)) (= 2 (length (ed2 :buffers)))))
(e/show-buffer ed2 notes2)
(at ed2 [0 35])
(e/call-command ed2 :open-this-file)
(check "a whole path" (= "one.janet" ((e/current ed2) :name)))
(e/show-buffer ed2 notes2)
(def gone-at (string/find "~/nowhere" (b/text notes2)))
(at ed2 [0 (+ 2 (length (n/utf8-decode (string/slice (b/text notes2) 0 gone-at))))])
(check "a file that isn't there says so"
       (= "no file ~/nowhere.txt" (get-in (protect (e/call-command ed2 :open-this-file)) [1])))
(def c-at (length (n/utf8-decode (string/slice (b/text notes2) 0 (string/find "sub/three.c" (b/text notes2))))))
(at ed2 [0 (+ c-at 2)])
(e/call-command ed2 :open-this-file)
(check "file:line alone" (and (= "three.c" ((e/current ed2) :name)) (deep= [0 0] (b/point (e/current ed2)))))
(check "the helpers: a place from text, a path at the cursor"
       (and (deep= [(string root "/sub/two.janet") 1 nil] (e/place-named root "sub/two.janet:2"))
            (deep= [(string root "/sub/two.janet") 1 nil] (e/place-named root "sub/two.janet:2:"))
            (deep= [(string root "/sub/two.janet") nil nil] (e/place-named root "sub/two.janet"))
            (nil? (e/place-named root "nothing.txt:3"))))

(sh/rm root)
(sh/rm other)
(s/set-global :tags-table nil)
(finish)
