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
# Other modules use (import ./native :as n) and call n/louis-translate
# etc. as before; which engine runs is invisible to them.

(import ../build/dotnative :prefix "" :export true)
(import ../build/dotnative :as raw)
(import ./paths)

# What's installed for you alone, in ~/.dot.d, comes before what's
# installed for everyone: Janet modules in ~/.dot.d/janet (janet-braille's
# make install puts it there), liblouis tables in ~/.dot.d/tables (the
# G3M tables' make install).
(def- own-janet (string (paths/dot-home) "/janet"))
(unless (find |(= $ [(string own-janet "/:all:.janet") :source]) module/paths)
  (array/insert module/paths 0 [(string own-janet "/:all:.janet") :source]))
#
# liblouis looks no further than LOUIS_TABLEPATH once it's set, so its
# own tables folder goes on the end.
(defn- louis-folder
  "liblouis's own tables folder: where it's usually installed, else
  where the tables it lists are."
  []
  (or (find |(os/stat (string $ "/en-us-comp8-ext.utb"))
            ["/usr/local/share/liblouis/tables" "/usr/share/liblouis/tables"
             "/opt/homebrew/share/liblouis/tables" "/opt/local/share/liblouis/tables"])
      (when-let [t (first (raw/louis-list-tables))] (paths/folder-of t))))

(let [own-tables (string (paths/dot-home) "/tables")
      now (filter |(not (empty? $)) (string/split "," (or (os/getenv "LOUIS_TABLEPATH") "")))]
  (unless (index-of own-tables now)
    (def louis (louis-folder))
    (os/setenv "LOUIS_TABLEPATH"
               (string/join (distinct [own-tables ;now ;(if louis [louis] [])]) ","))))

# janet-braille is optional: without it, liblouis tables still work and
# only .janet tables fail, with a message saying why.
(def engine
  "janet-braille's Dot interface (braille/compat), or nil if it isn't installed."
  (try (require "braille/compat") ([_] nil)))

(defn- engine-fn [name]
  (unless engine
    (error "janet-braille isn't installed: run make install in its folder"))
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
  folder, then the tables installed with janet-braille, for you
  (~/.dot.d/janet) or for everyone."
  []
  (def sys (dyn :syspath))
  [(string (paths/dot-home) "/tables") (string own-janet "/tables")
   (string sys "/braille/tables") (string sys "/tables")])

(defn resolve-janet-table
  "The path of a janet-braille table named `name`: as given if that
  exists, else found in janet-table-dirs."
  [name]
  (or (when (os/stat name) name)
      (find os/stat (map |(string $ "/" name) (janet-table-dirs)))
      (error (string "can't find table " name))))

(defn louis-translate
  "Translate text to braille. `typeforms`, for liblouis tables only,
  gives each code point's emphasis: 1 italic, 2 underline, 4 bold,
  0x1000 no contractions."
  [tables text &opt cursor modes typeforms]
  (if (janet-table? tables)
    ((engine-fn "louis-translate") (resolve-janet-table tables) text cursor modes)
    (raw/louis-translate tables text cursor modes typeforms)))

(defn louis-back-translate "Braille to print with `tables` (liblouis, or janet-braille for a .janet table): {:text :input-pos :output-pos :cursor}." [tables braille &opt cursor modes]
  (if (janet-table? tables)
    ((engine-fn "louis-back-translate") (resolve-janet-table tables) braille cursor modes)
    (raw/louis-back-translate tables braille cursor modes)))

(defn louis-check-table "Whether `tables` can be loaded; an error says why not." [tables]
  (if (janet-table? tables)
    (and engine
         (truthy? (try (resolve-janet-table tables) ([_] nil)))
         ((engine-fn "louis-check-table") (resolve-janet-table tables)))
    (raw/louis-check-table tables)))

(defn louis-compile-string "Add a liblouis rule to `tables` for this session." [tables rule]
  (if (janet-table? tables)
    (error "janet-braille tables are Janet: add rules to the table file itself")
    (raw/louis-compile-string tables rule)))

(defn louis-messages "liblouis's messages since last asked: why a table failed." []
  (string (raw/louis-messages)
          (if engine ((engine-fn "louis-messages")) "")))

(defn louis-free "Forget every table loaded, so they are read afresh." []
  (raw/louis-free)
  (when engine ((engine-fn "louis-free"))))

(defn louis-list-tables
  "liblouis's tables, then the janet-braille tables found by name."
  []
  (array/concat
    (raw/louis-list-tables)
    (if engine
      (seq [d :in (janet-table-dirs)
            :when (= :directory (os/stat d :mode))
            f :in (sort (os/dir d))
            :when (string/has-suffix? ".janet" f)]
        (string d "/" f))
      @[])))
