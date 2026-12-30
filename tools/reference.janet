# tools/reference.janet - writes Dot's reference from what Dot itself
# knows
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

# Writes Dot's reference from what Dot itself knows: commands, settings,
# modes and the functions an app or init.janet can call, each with the
# description in its source. Run from Dot's folder:
#
#   janet tools/reference.janet > doc/reference.md      (or: make reference)
#
# The result is pandoc Markdown, laid out to read in Dot's own viewer:
# c folds it to its sections, return opens one, o lists every entry.

# Nobody's own configuration belongs in the reference.
(os/setenv "DOT_HOME" (string (os/getenv "TMPDIR" "/tmp") "/dot-reference-home"))

(import ../dot/startup)
(import ../dot/commands :prefix "")
(import ../dot/buffer)
(import ../dot/config)

# Apps that load when first used are part of Dot too.
(each problem (modules/index) (eprint problem))
(each problem (modules/load-all) (eprint problem))

(def out @"")
(defn line [& parts] (buffer/push out ;(map string parts) "\n"))
(defn para [& parts] (line ;parts) (line))

(defn code [s] (string "`" s "`"))
(defn one-line [s]
  (string/join (filter |(not (empty? $)) (string/split " " (string/replace-all "\n" " " (string s)))) " "))
# Text from a docstring, safe as Markdown prose.
(defn prose [s]
  (def s (one-line s))
  (string/join (map |(case $ (chr "*") "\\*" (chr "_") "\\_" (chr "<") "\\<" (chr "#") "\\#"
                       (chr "[") "\\[" (chr "|") "\\|" (string/from-bytes $)) s)))
(defn words [k] (string/replace-all "-" " " (string k)))

# ------------------------------------------------------------------
# Keys: every keymap's own bindings, prefixes followed.

(defn own-bindings [km &opt prefix]
  (def found @[])
  (eachp [k v] km
    (unless (= k :name)
      (def name (string (if prefix (string prefix " ") "") (key/to-text k)))
      (if (table? v)
        (array/concat found (own-bindings v name))
        (array/push found [name v]))))
  (sort-by first found))

(def keymaps
  (array/concat
    @[["everywhere" (own-bindings keymap/global)]]
    (seq [m :in (sort (keys keymap/modes))]
      [(string (modes/title-of m) " mode") (own-bindings (keymap/modes m))])
    (seq [m :in (sort (keys keymap/minor-modes))]
      [(string (words m) " (minor mode)") (own-bindings (keymap/minor-modes m))])))

(defn keys-of [command]
  (def found @[])
  (each [where pairs] keymaps
    (def ks (map first (filter |(= (last $) command) pairs)))
    (unless (empty? ks)
      (array/push found (string (string/join ks ", ") (if (= where "everywhere") "" (string " in " where))))))
  found)

# ------------------------------------------------------------------

(line "---")
(line "title: Dot reference")
(line "---")
(line)
(para "Everything here is written out by `make reference` from the descriptions in Dot's source, "
      "so it describes the Dot it was made from. "
      "Read it in Dot with `view-file`: c folds it to its sections, return opens the one you are on, "
      "o lists every entry, and search in that list finds a name.")

# Commands
(line "# Commands")
(line)
(para "Run any command by name with spc+123456. Keys are the ones Dot binds itself; "
      "a mode's keys work in buffers of that mode.")
(each name (sort (keys command/defined))
  (def c (command/defined name))
  (line "## " (code name))
  (line)
  (para (prose (c :doc)))
  (def ks (keys-of name))
  (unless (empty? ks) (para "Keys: " (string/join ks "; ") "."))
  (def args (seq [[i [kind _]] :pairs (get c :args []) :when kind]
              (string (get-in c [:arg-names i] "?") " (" (words kind) ")")))
  (unless (empty? args) (para "Asks for: " (string/join args ", ") "."))
  (when (c :repeat) (para "A number given first with spc+u repeats it.")))

# Settings
(line "# Settings")
(line)
(para "Change them in Customise, or from code with `(set-global :name value)`. "
      "Those marked safe may also be set in a file's `dot:` line or a folder's `.dot`.")
(defn group-out [g depth]
  (def [subgroups settings] (settings/group-members g))
  # The top group is the section itself; what's directly in it is General.
  (cond
    (> depth 0)
    (do (line (if (= depth 1) "##" "###") " " (string/ascii-upper (string/slice (words g) 0 1)) (string/slice (words g) 1))
        (line)
        (para (prose (get-in settings/groups [g :doc] ""))))
    (not (empty? settings))
    (do (line "## General") (line)))
  (each name settings
    (def s (settings/all-settings name))
    (line "#### " (code name))
    (line)
    (para (prose (s :doc)))
    (para "Type: " (words (s :type))
          (if (indexed? (s :choices)) (string " (" (string/join (map string (s :choices)) ", ") ")") "")
          (if (s :nullable) ", or nothing" "")
          ". Default: " (code (string/format "%j" (s :default))) "."
          (if (s :safe) " Safe in files." "")
          (if (s :permanent) " Kept when the mode changes." "")))
  (each sub subgroups (group-out sub (inc depth))))
(group-out :dot 0)

# Modes
(line "# Modes")
(line)
(line "## Major modes")
(line)
(each name (sort (keys modes/defined))
  (def m (modes/defined name))
  (line "### " (code name))
  (line)
  (para (prose (m :doc)))
  (def facts @[])
  (when-let [p (m :parent)]
    (array/push facts (if (indexed? p)
                        (string "Parents: " (string/join (map code p) ", "))
                        (string "Parent: " (code p)))))
  (def globs (sort (seq [[g mode] :pairs buffer/auto-modes :when (= mode name)] g)))
  (unless (empty? globs) (array/push facts (string "Files: " (string/join (map code globs) " "))))
  (when (m :open) (array/push facts "Shows its files its own way"))
  (when (modes/autoloads name) (array/push facts (string "Loaded when first used, from " (code (modes/autoloads name)))))
  (def own (get settings/mode-settings name))
  (when (and own (not (empty? own)))
    (array/push facts (string "Settings: " (string/join (seq [k :in (sort (keys own))] (code (string/format "%j %j" k (own k)))) ", "))))
  (unless (empty? facts) (para (string/join facts ". ") "."))
  (def pairs (filter |(keyword? (last $)) (own-bindings (keymap/modes name))))
  (unless (empty? pairs)
    (line "Keys:")
    (line)
    (each [k c] pairs (line "- " k ": " (code c)))
    (line)))
(unless (empty? modes/minor) (line "## Minor modes") (line))
(each name (sort (keys modes/minor))
  (line "### " (code name))
  (line)
  (para (prose (get-in modes/minor [name :doc] "")))
  (def pairs (filter |(keyword? (last $)) (own-bindings (get keymap/minor-modes name @{}))))
  (unless (empty? pairs)
    (line "Keys:")
    (line)
    (each [k c] pairs (line "- " k ": " (code c)))
    (line)))

# Functions
(line "# Functions, macros and tables")
(line)
(para "What code can use: in `init.janet`, in an app, or evaluated in a Janet buffer. "
      "Each is under the file that defines it, by the name `init.janet` knows it by: "
      "bare for the core, otherwise its module's name and a slash. "
      "`(use-module \"files\")` brings a module's names in bare. "
      "Mail and Claude load when first used, so their names are there once they have, "
      "or after `(use-module \"mail\")`.")

(eval/expose-modules)

# The name evaluated code has for each value: bare if it has one, else
# under its module's name.
(defn rank [sym]
  (def i (string/find "/" sym))
  (cond (nil? i) 0 (> i 2) 1 2))
(def visible @{})
(var env eval/env)
(while (and env (not= env root-env))
  (eachp [sym binding] env
    (when (and (symbol? sym) (table? binding))
      (def v (if (binding :ref) (binding :ref) (binding :value)))
      (def root (do (var t binding) (while (table/getproto t) (set t (table/getproto t))) t))
      (unless (or (nil? v) (root :private))
        (def old (visible v))
        # The shortest name wins: bind rather than e/bind.
        (when (or (nil? old) (< (rank sym) (rank old))
                  (and (= (rank sym) (rank old)) (< (length sym) (length old))))
          (put visible v sym)))))
  (set env (table/getproto env)))

(def by-file @{})
(defn note [file entry]
  (unless (by-file file) (put by-file file @[]))
  (array/push (by-file file) entry))

(each [path module] (pairs module/cache)
  (when (and (string? path) (table? module)
             (or (and (string/find "dot/" path) (string/has-suffix? ".janet" path))
                 (string/find "dotnative" path)))
    (def file (if (string/find "dotnative" path)
                "native/dotnative.c"
                (string "dot/" (last (string/split "dot/" path)))))
    (eachp [sym binding] module
      (when (and (symbol? sym) (table? binding) (not (binding :private))
                 # Defined here, not passed on from another file.
                 (nil? (table/getproto binding)))
        (def v (if (binding :ref) (binding :ref) (binding :value)))
        # The shim's translation functions are reached through the
        # wrappers in native.janet, which have their names.
        (unless (and (= file "native/dotnative.c") (nil? (visible v)))
        (note file {:name (or (visible v) sym) :own sym :reachable (truthy? (visible v))
                    :doc (binding :doc) :macro (binding :macro) :value v}))))))

(def undocumented @[])
(each file (sort (keys by-file))
  (line "## " (code file))
  (line)
  (each it (sort-by |(string ($ :own)) (by-file file))
    (def parts (string/split "\n\n" (or (it :doc) "") 0 2))
    (def sig? (and (> (length parts) 1) (string/has-prefix? "(" (first parts))))
    (if (and (it :doc) (not (empty? (string/trim (if sig? (last parts) (it :doc))))))
      (do
        (line "#### " (code (it :name)))
        (line)
        (def kind (cond (it :macro) "Macro" (or (function? (it :value)) (cfunction? (it :value))) "Function"
                        (array? (it :value)) "Variable" "Table or value"))
        (para kind
              (if sig? (string ": " (code (string/replace (string "(" (it :own)) (string "(" (it :name)) (one-line (first parts))))) "")
              "."
              (if (it :reachable) "" " Not reachable from `init.janet`."))
        (para (prose (if sig? (last parts) (it :doc)))))
      (array/push undocumented (string (it :name) " (" file ")")))))

(unless (empty? undocumented)
  (line "# Not yet described")
  (line)
  (para "Names code can reach that have no description in the source yet.")
  (each u (sort undocumented) (line "- " (code u))))

(prin out)
(os/exit 0)
