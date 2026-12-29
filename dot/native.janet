# dot/native.janet - the native shim, with translation by liblouis or
# janet-braille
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

# The native shim, re-exported without a prefix, with translation routed
# between two engines by table name:
#
#   a name ending in .janet   janet-braille (installed as a library)
#   anything else             liblouis
#
# Other modules use (import ./native) and call native/louis-translate
# etc. as before; which engine runs is invisible to them.

(import ../build/dotnative :prefix "" :export true)
(import ../build/dotnative)
(import ./paths)
(import ./unhandled)

# Your own liblouis tables, in ~/.dot.d/tables, come before liblouis's:
# a table you put there (G3M's, say) is found by name. liblouis looks no
# further than LOUIS_TABLEPATH once it's set, so its own tables folder
# goes on the end.
(defn- louis-folder
  "liblouis's own tables folder: where it's usually installed, else
  where the tables it lists are."
  []
  (or (find |(os/stat (string $ "/en-us-comp8-ext.utb"))
            ["/usr/local/share/liblouis/tables" "/usr/share/liblouis/tables"
             "/opt/homebrew/share/liblouis/tables" "/opt/local/share/liblouis/tables"])
      (when-let [t (first (dotnative/louis-list-tables))] (paths/folder-of t))))

# Dot's own small tables (dot/tables: dot-undefined.uti), beside this file
(def- dot-tables
  (let [f (dyn :current-file)
        i (last (string/find-all "/" f))
        d (string (if i (string/slice f 0 i) ".") "/tables")]
    # realpath raises an error for a folder that isn't there
    (if (os/stat d) (os/realpath d) d)))

(let [own-tables (string (paths/dot-home) "/tables")
      now (filter |(not (empty? $)) (string/split "," (or (os/getenv "LOUIS_TABLEPATH") "")))]
  (unless (and (index-of own-tables now) (index-of dot-tables now))
    (def louis (louis-folder))
    (os/setenv "LOUIS_TABLEPATH"
               (string/join (distinct [own-tables ;now dot-tables ;(if louis [louis] [])]) ","))))

# janet-braille is optional, and installed for the whole system like any
# Janet library: without it, liblouis tables still work and only .janet
# tables fail, with a message saying why.
(def engine
  "janet-braille's Dot interface (braille/compat), or nil if it isn't installed."
  (try (require "braille/compat") ([_] nil)))

(defn- engine-fn [name]
  (unless engine
    (error "janet-braille isn't installed: sudo jpm install in its folder"))
  (get-in engine [(symbol name) :value]))

(defn cells->braille
  "Dot patterns as a string of Unicode braille."
  [cells]
  (utf8-encode (map |(+ 0x2800 (band $ 0xFF)) cells)))

(defn janet-table?
  "True if a table name is a janet-braille table (one file ending .janet)."
  [name]
  (and (string/has-suffix? ".janet" name) (not (string/find "," name))))

(defn janet-table-dirs
  "Where janet-braille tables are looked for by name: Dot's own tables
  folder, then the tables installed with janet-braille."
  []
  (def sys (dyn :syspath))
  [(string (paths/dot-home) "/tables") (string sys "/braille/tables")])

(defn resolve-janet-table
  "The path of a janet-braille table named `name`: as given if that
  exists, else found in janet-table-dirs."
  [name]
  (or (when (os/stat name) name)
      (find os/stat (map |(string $ "/" name) (janet-table-dirs)))
      (error (string "can't find table " name))))

(defn- with-unhandled
  "modes, with how a janet-braille table shows a character it has no
  braille for (liblouis tables: see liblouis-translate), from the
  dynamic :dot/unhandled (the buffer's setting
  show-unhandled-characters, bound while its text is translated): false
  leaves it out, :mark is the full cell, :code its Unicode value as the
  table writes one, :compact ⢥ and its value in three cells. Unbound, the
  table's own way (the value)."
  [modes]
  (def v (dyn :dot/unhandled))
  (if (or (nil? v) (some |(and (dictionary? $) (has-key? $ :unhandled)) (or modes [])))
    modes
    [;(or modes []) {:unhandled (if (= v false) :omit v)}]))

# ------------------------------------------------------------------
# Connecting to BRLTTY

# Where BRLTTY keeps the key a program shows to be let in: its own place
# (a BRLTTY built from source), and Debian's. Dot may be built against
# one BrlAPI library and find the other BRLTTY running (a packaged Dot,
# with BRLTTY from source), and the library looks only in its own place.
(def- key-files ["/usr/local/etc/brlapi.key" "/etc/brlapi.key"])

(defn brlapi-open
  "Connect to BRLTTY at `host` (nil for the usual one), with `auth` if
  given (a BrlAPI auth string, keyfile:path, say). Refused for want of
  the right key, and with neither `auth` nor $BRLAPI_AUTH set, each of
  BRLTTY's usual key files is tried in turn."
  [&opt host auth]
  (def [ok res] (protect (dotnative/brlapi-open host auth)))
  (cond
    ok res
    (or auth (os/getenv "BRLAPI_AUTH") (not (string/find "uthentication" (string res)))) (error res)
    (or (some (fn [key]
                (when (os/stat key)
                  (def [ok2 h] (protect (dotnative/brlapi-open host (string "keyfile:" key))))
                  (when ok2 h)))
              key-files)
        (error res))))

# ------------------------------------------------------------------
# Characters a liblouis table has no braille for (dot/unhandled)

(defn- liblouis-translate
  "dotnative/louis-translate, with characters the table has no braille for
  shown as :dot/unhandled says (see with-unhandled): with
  dot-undefined.uti in the list, so they leave no cells, then filled in
  by dot/unhandled. Text all ASCII is translated as it is."
  [tables text cursor modes typeforms]
  (def v (dyn :dot/unhandled))
  (if (or (nil? v) (= v :code) (all |(< $ 128) text))
    (dotnative/louis-translate tables text cursor modes typeforms)
    (unhandled/fill (dotnative/louis-translate (string tables ",dot-undefined.uti") text cursor modes typeforms)
                    (utf8-decode text) (if (= v false) :omit v) cursor)))

(defn louis-translate
  "Translate text to braille. `typeforms`, for liblouis tables only,
  gives each code point's emphasis: 1 italic, 2 underline, 4 bold,
  0x1000 no contractions."
  [tables text &opt cursor modes typeforms]
  (if (janet-table? tables)
    ((engine-fn "louis-translate") (resolve-janet-table tables) text cursor (with-unhandled modes))
    (liblouis-translate tables text cursor modes typeforms)))

(defn louis-back-translate "Braille to print with `tables` (liblouis, or janet-braille for a .janet table): {:text :input-pos :output-pos :cursor}." [tables braille &opt cursor modes]
  (if (janet-table? tables)
    ((engine-fn "louis-back-translate") (resolve-janet-table tables) braille cursor modes)
    (dotnative/louis-back-translate tables braille cursor modes)))

(defn louis-check-table "Whether `tables` can be loaded; an error says why not." [tables]
  (if (janet-table? tables)
    (and engine
         (truthy? (try (resolve-janet-table tables) ([_] nil)))
         ((engine-fn "louis-check-table") (resolve-janet-table tables)))
    (dotnative/louis-check-table tables)))

(defn louis-compile-string "Add a liblouis rule to `tables` for this session." [tables rule]
  (if (janet-table? tables)
    (error "janet-braille tables are Janet: add rules to the table file itself")
    (dotnative/louis-compile-string tables rule)))

(defn louis-messages "liblouis's messages since last asked: why a table failed." []
  (string (dotnative/louis-messages)
          (if engine ((engine-fn "louis-messages")) "")))

(defn louis-free "Forget every table loaded, so they are read afresh." []
  (dotnative/louis-free)
  (when engine ((engine-fn "louis-free"))))

(defn louis-list-tables
  "liblouis's tables, then the janet-braille tables found by name."
  []
  (array/concat
    (dotnative/louis-list-tables)
    (if engine
      (seq [d :in (janet-table-dirs)
            :when (= :directory (os/stat d :mode))
            f :in (sort (os/dir d))
            :when (string/has-suffix? ".janet" f)]
        (string d "/" f))
      @[])))
