# dot/man.janet - manual pages
#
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

# man/page shows a manual page, formatted by man itself with lines so
# long that each paragraph is one line, which the display then wraps.

(import spork/sh)
(import ./native)
(import ./buffer)
(import ./cells)
(import ./commands :prefix "")
(import ./manuals)

(def- man-folders ["/usr/share/man" "/usr/local/share/man"])

(var- man-names nil)
(defn- all-man-names []
  (unless man-names
    (def names @{})
    (each top man-folders
      (when (= :directory (os/stat top :mode))
        (each d (os/dir top)
          (when (and (string/has-prefix? "man" d) (= :directory (os/stat (string top "/" d) :mode)))
            (each f (os/dir (string top "/" d))
              (def base (string/replace ".gz" "" f))
              (def dot (last (string/find-all "." base)))
              (put names (if dot (string/slice base 0 dot) base) true))))))
    (set man-names (sort (keys names))))
  man-names)

(defn- man-completer [text] (filter |(string/has-prefix? text $) (all-man-names)))

(def- man-ref
  ~(* (<- (* (+ (range "az" "AZ" "09") "_") (any (+ (range "az" "AZ" "09") (set "_.:+-")))))
      "(" (<- (* (range "19") (any (range "az")))) ")"))

(defn- man-refs [text]
  (map (fn [[a z [name sec]]] [(manuals/byte->char text a) (manuals/byte->char text z) (string sec " " name)])
       (manuals/refs-in ~(/ ,man-ref ,(fn [& c] c)) text)))

(defn- tidy-man
  "Man's output made for a braille display: the outer indent gone,
  deeper ones two cells a step, the header's and footer's runs of blanks
  one. Returns [text heading-lines]."
  [text]
  (def heads @[])
  (def out @[])
  (each line (string/split "\n" (string/trimr text))
    (def t (string/trimr line))
    (def ind (- (length t) (length (string/triml t))))
    (when (and (not (empty? t)) (< ind 7) (not (empty? out)))
      (array/push heads (length out)))
    (array/push out
                (if (< ind 7)
                  (string/triml (peg/replace-all ~(at-least 3 " ") " " t))
                  (string (string/repeat "  " (div (- ind 4) 7)) (string/triml t)))))
  # The last line is the footer, not a heading.
  (when (= (last heads) (dec (length out))) (array/pop heads))
  [(string/join out "\n") heads])

(defn- man-page
  "Show the manual page for `topic`: a name, a name and section (\"3
  printf\", \"printf(3)\", \"printf.3\")."
  [topic]
  (def topic (string/trim topic))
  (def args (if-let [[name sec] (peg/match ~(* (<- (some (if-not "(" 1))) "(" (<- (some (if-not ")" 1))) ")" -1) topic)]
              [sec name]
              (string/split " " topic)))
  (def res (sh/exec-slurp-all "env" "MANWIDTH=2000" "MAN_KEEP_FORMATTING=" "man" "--" ;(filter |(not (empty? $)) args)))
  (when (empty? (string/trim (res :out)))
    (error (let [e (string/trim (res :err))] (if (empty? e) (string "no manual entry for " topic) (first (string/split "\n" e))))))
  (def [text heads] (tidy-man (res :out)))
  (def buf (manuals/show-page (string "man " topic) :man text {:headings heads}))
  (message (string "man " topic)))

(defcommand page
  "Show a manual page: a name (ls), or a section then a name (3 printf).
  spc+45 completes the name." []
  (editor/commit-composition)
  (def here (let [w (manuals/word-here (buffer/current))] (when (not (empty? w)) w)))
  (def topic (string/trim (prompts/read-field "man:" :tables (settings/current :code-table) :initial here
                                      :completer man-completer :history :man)))
  (when (empty? topic) (command/abandon))
  (man-page topic))

(defcommand follow "Show the page named under the cursor (ls(1))." []
  (def buf (buffer/current))
  (def r (manuals/ref-at man-refs buf))
  (unless r (error "no reference here"))
  (man-page (in r 2)))

(defcommand next-reference "Go to the next reference to another page." []
  (manuals/move-ref (buffer/current) man-refs 1))
(defcommand previous-reference "Go to the previous reference to another page." []
  (manuals/move-ref (buffer/current) man-refs -1))

(defmode man "A manual page." :parent :text :title "Man"
  :settings {:wrap :lines}
  :syntax manuals/heading-syntax
  :bindings {[:dots (cells/dots "8")] :man/follow
             (key/chord "8") :man/follow
             (key/letter "1345") :man/next-reference         # n
             (key/letter "1234") :man/previous-reference     # p
             (key/letter "7") :buffer/backward               # backspace
             (key/chord "35") :cursor/next-heading
             (key/chord "26") :cursor/previous-heading})

(apps/register "man" :man/page)
