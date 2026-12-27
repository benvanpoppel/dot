# dot/regexp.janet - regular expressions over a line of code points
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

# Regular expressions over a line of code points, by PCRE2 (the system's
# libpcre2, its 32-bit library, through the native shim): Perl's syntax,
# with \w, \d and \b knowing Unicode, and a match's positions in columns.
#
#   .  [abc] [^a-z]       any character, a set, a set left out
#   \d \w \s  \D \W \S    digit, word character, space, and not those
#   ^ $  \b \B            line start and end, word boundary and not
#   * + ? {2} {2,} {2,5}  repeats, longest first; add ? for shortest
#   a|b  (x)  (?:x)  \1   either, a group, one that isn't kept, its text
#   (?=x) (?!x) (?i)      look ahead, not ahead, ignore case; and the rest
#                         of PCRE2's syntax
#   \n \t  \.             newline, tab, a character as itself
#
# In a replacement, \0 is the whole match, \1 to \9 the groups, \n and \t
# as above, and \\ a backslash.

(import ./native)

(defn- escaped-char [c]
  (case c (chr "n") 10 (chr "t") 9 (chr "r") 13 c))

# ------------------------------------------------------------------
# Matching

(defn regexp
  "Compile a pattern (a string): {:re :groups}. An error says what's wrong."
  [pattern]
  (def re (native/regexp-compile pattern))
  {:re re :groups (native/regexp-groups re)})

(defn literal
  "A plain string as something the functions here can search for."
  [text]
  {:re (native/regexp-compile text true) :groups 0})

(defn- match-at
  "PCRE2's match from `from` (at it, if anchored), ending by `limit`:
  {:start :end :caps}, caps holding [start end] for each group that took
  part, by number."
  [re cps from limit anchored]
  (def [ok r] (protect (native/regexp-match (re :re) cps from limit anchored)))
  (unless ok
    (error (if (string/find "backtracking" r)
             "regexp: searching this line takes too long (too much backtracking)"
             r)))
  (when r
    (def caps (array/new-filled (inc (re :groups)) nil))
    (for g 1 (inc (re :groups))
      (when-let [s (in r (* 2 g))] (put caps g [s (in r (inc (* 2 g)))])))
    {:start (in r 0) :end (in r 1) :caps caps}))

(defn find-match
  "The first match in `cps` starting at `from` or later and ending by
  `limit` (default: the whole line): {:start :end :caps}, or nil."
  [re cps &opt from limit]
  (default from 0)
  (match-at re cps from (min (or limit (length cps)) (length cps)) false))

(defn find-last-match
  "The last match in `cps` starting before `before`, or nil."
  [re cps before]
  (var s (min (dec before) (length cps)))
  (var r nil)
  (while (and (nil? r) (>= s 0))
    (set r (match-at re cps s (length cps) true))
    (-- s))
  r)

# ------------------------------------------------------------------
# Replacing

(defn template
  "A replacement for regexp `re`: code points and [group] references.
  \\0 to \\9 are groups, \\n and \\t as usual, \\\\ a backslash."
  [re text]
  (def cs (native/utf8-decode text))
  (def out @[])
  (var i 0)
  (while (< i (length cs))
    (def c (in cs i))
    (++ i)
    (if (and (= c (chr `\`)) (< i (length cs)))
      (let [e (in cs i)]
        (++ i)
        (if (<= 48 e 57)
          (let [g (- e 48)]
            (when (> g (re :groups)) (error (string "regexp: no group " g)))
            (array/push out [g]))
          (array/push out (escaped-char e))))
      (array/push out c)))
  out)

(defn literal-template "A replacement that is just this text." [text] (native/utf8-decode text))

(defn- expand [parts cps m]
  (def out @[])
  (each p parts
    (if (number? p)
      (array/push out p)
      (let [g (first p)
            span (if (= g 0) [(m :start) (m :end)] (in (m :caps) g))]
        (when span (array/concat out (array/slice cps (first span) (last span)))))))
  out)

(defn replace-in-line
  "Replace every match of `re` in `cps` between columns `lo` and `hi`
  (default: all of it): {:from :to :text :count}, the span from the first
  match to the end of the last and what goes there; nil if none matched.
  An empty match straight after another match doesn't count."
  [re parts cps &opt lo hi]
  (default lo 0)
  (default hi (length cps))
  (def out @[])
  (var pos lo)
  (var from nil)
  (var prev nil)
  (var count 0)
  (while (<= pos hi)
    (def m (find-match re cps pos hi))
    (unless m (break))
    (def s (m :start))
    (def e (m :end))
    (if (and (= s e) (= s prev))
      (set pos (inc s))
      (do
        (if prev
          (array/concat out (array/slice cps prev s))
          (set from s))
        (array/concat out (expand parts cps m))
        (set prev e)
        (++ count)
        (set pos (if (= s e) (inc s) e)))))
  (when (> count 0) {:from from :to prev :text out :count count}))
