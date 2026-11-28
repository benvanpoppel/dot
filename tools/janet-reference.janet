# tools/janet-reference.janet - writes the Janet reference:
# janet-lang.org's guide, then Janet's own docs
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

# Writes Dot's Janet reference: the language guide from the janet-lang.org
# site, then every function, macro and value from Janet's own
# documentation strings. Run from Dot's folder:
#
#   janet tools/janet-reference.janet SITE MENDOZA > doc/janet-reference.md
#   (or: make janet-reference, which fetches both)
#
# SITE is a checkout of github.com/janet-lang/janet-lang.org; its pages,
# content/docs/*.mdz, are mendoza markup. MENDOZA is a checkout of
# github.com/bakpakin/mendoza, whose parser reads them. Each page becomes
# HTML, and pandoc makes that Markdown. Without SITE, only the
# documentation strings are written.
#
# pandoc Markdown for Dot's viewer: c folds it to its sections, return
# opens one, o lists every entry.

(def out @"")
(defn line [& parts] (buffer/push out ;(map string parts) "\n"))
(defn para [& parts] (line ;parts) (line))

# ------------------------------------------------------------------
# The guide, from the site's mendoza pages.

(defn- front-matter
  "A page's front matter, the struct before ---, without evaluating its
  imports."
  [src]
  (def p (parser/new))
  (parser/consume p (string/slice src 0 (or (string/find "---" src) (length src))))
  (parser/eof p)
  (var found {})
  (while (parser/has-more p)
    (def v (parser/produce p))
    (when (dictionary? v) (set found v)))
  found)

(defn- pages
  "The guide's pages in the site's order: [path title depth], a folder's
  index page before the pages in it."
  [docs]
  (defn entry [path depth]
    (def fm (front-matter (slurp path)))
    {:path path :title (fm :title) :order (get fm :order 1000) :depth depth})
  (def top @[])
  (each name (os/dir docs)
    (def p (string docs "/" name))
    (cond
      # The site's docs start at their index, the introduction.
      (= name "index.mdz") (array/push top [(merge (entry p 0) {:order -1})])
      (string/has-suffix? ".mdz" name) (array/push top [(entry p 0)])
      (= :directory (os/stat p :mode))
      (when (os/stat (string p "/index.mdz"))
        (def index (entry (string p "/index.mdz") 0))
        (def inner (seq [n :in (os/dir p) :when (and (string/has-suffix? ".mdz" n) (not= n "index.mdz"))]
                     (entry (string p "/" n) 1)))
        (array/push top [index ;(sort-by |($ :order) inner)]))))
  (mapcat identity (sort-by |((first $) :order) top)))

(defn- plain-links
  "Links between the site's own pages are of no use here: keep their text."
  [node]
  (cond
    (bytes? node) node
    (indexed? node) (map plain-links node)
    (dictionary? node)
    (let [href (get node "href")]
      (if (and (= (node :tag) "a") href (not (string/has-prefix? "http" href)))
        (plain-links (node :content))
        (merge node (if (node :content) {:content (plain-links (node :content))} {}))))
    node))

(defn- guide [site mendoza]
  (array/insert module/paths 0 [(string mendoza "/:all:.janet") :source])
  (def markup (require "mendoza/markup"))
  (def render (require "mendoza/render"))
  # Code shows as code, without the site's colouring.
  (def menv (require "mendoza/markup-env"))
  (put (menv 'codeblock) :value
       (fn [lang &opt source]
         {:tag "pre" :content {:tag "code" "class" (if source lang "") :content (or source lang)}}))
  (def markup-fn ((markup 'markup) :value))
  # Pages name the site's HTML template; here it does nothing.
  (put module/loaders :no-template (fn [path &] @{}))
  (array/insert module/paths 0 [(fn [p] (when (string/has-suffix? ".html" p) p)) :no-template])
  (def render-fn ((render 'render) :value))
  (each pg (pages (string site "/content/docs"))
    (def page (with-dyns [:current-file (pg :path)] (markup-fn (slurp (pg :path)))))
    (def html @"")
    (buffer/push html "<h1>" (pg :title) "</h1>\n")
    (render-fn (plain-links (page :content)) html)
    (def p (os/spawn ["pandoc" "-f" "html" "-t" "markdown-raw_html-native_divs-native_spans-header_attributes-link_attributes-inline_code_attributes-fenced_divs-bracketed_spans-smart"
                      "--wrap=none" (string "--shift-heading-level-by=" (pg :depth))]
                     :px {:in :pipe :out :pipe}))
    (ev/spawn (:write (p :in) html) (:close (p :in)))
    (def md (:read (p :out) :all))
    (os/proc-wait p)
    (buffer/push out md "\n")))

# ------------------------------------------------------------------
# The documentation strings.

(defn one-line [s]
  (string/join (filter |(not (empty? $)) (string/split " " (string/replace-all "\n" " " (string s)))) " "))

# Text from a docstring, safe as Markdown prose; `code` spans kept.
(defn- escape [s]
  (string/join (map |(case $ (chr "*") "\\*" (chr "_") "\\_" (chr "<") "\\<" (chr "#") "\\#"
                       (chr "[") "\\[" (chr "|") "\\|" (chr "\\") "\\\\" (string/from-bytes $)) s)))
(defn prose [s]
  (def parts (string/split "`" (one-line s)))
  # Odd parts are inside backticks, if they pair up.
  (if (odd? (length parts))
    (string/join (seq [[i p] :pairs parts] (if (odd? i) (string "`" p "`") (escape p))))
    (escape (one-line s))))

(defn paragraphs [text]
  (filter |(not (empty? (string/trim $))) (string/split "\n\n" text)))

(defn kind [entry]
  (def v (get entry :value))
  (cond
    (get entry :macro) "macro"
    (get entry :ref) "variable"
    (function? v) "function"
    (cfunction? v) "function"
    (type v)))

(defn capitalised [s] (string (string/ascii-upper (string/slice s 0 1)) (string/slice s 1)))

(defn entry-text [name entry]
  (para "## `" name "`")
  (def ps (paragraphs (or (get entry :doc) "")))
  (def v (get entry :value))
  # The first paragraph of a function's docs is how it's called.
  (cond
    (and (not (empty? ps)) (string/has-prefix? "(" (string/trim (first ps))))
    (do (para (capitalised (kind entry)) ": `" (one-line (first ps)) "`")
        (each p (slice ps 1) (para (prose p))))
    # *name* is the keyword dyn and setdyn use.
    (keyword? v)
    (do (para "Dynamic binding: `(dyn :" v ")`")
        (each p ps (para (prose p))))
    (do (para (capitalised (kind entry)) ".")
        (each p ps (para (prose p))))))

(defn- api []
  (def names (filter |(get-in root-env [$ :doc]) (all-bindings root-env)))
  (def core @[])
  (def modules @{})
  (each n names
    (def s (string n))
    (def i (string/find "/" s))
    (if (and i (> i 0) (< i (dec (length s))))
      (let [m (string/slice s 0 i)]
        (unless (modules m) (put modules m @[]))
        (array/push (modules m) s))
      (array/push core s)))
  (para "# Core functions")
  (para "What every Janet program has, from Janet's own documentation strings.")
  (each n (sort core)
    (entry-text n (get root-env (symbol n))))
  (each m (sort (keys modules))
    (para "# The " m " module")
    (each n (sort (get modules m))
      (entry-text n (get root-env (symbol n))))))

# ------------------------------------------------------------------

(defn main [_ &opt site mendoza]
  (line "---")
  (line "title: Janet reference")
  (para "---")
  (para "Janet " janet/version ". "
        (if site
          (string "First the language guide from the janet-lang.org site (copyright Calvin Rose and contributors, MIT licence), "
                  "then every function, macro and value from Janet's own documentation strings. ")
          "Every function, macro and value, from Janet's own documentation strings. ")
        "Written out by `make janet-reference`. c folds it to its sections, return opens the one you are on, "
        "o lists every entry, and search in that list finds a name.")
  (when site (guide site mendoza))
  (api)
  (prin out))
