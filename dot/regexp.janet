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

# Regular expressions over a line of code points, with backtracking.
#
# Janet's PEGs don't backtrack (.*foo never matches) and spork/regex is
# built on them, in bytes. Buffers hold code points, so this works in
# those, and a match's positions are columns.
#
#   .  [abc] [^a-z]       any character, a set, a set left out
#   \d \w \s  \D \W \S    digit, word character, space, and not those
#   ^ $  \b \B            line start and end, word boundary and not
#   * + ? {2} {2,} {2,5}  repeats, longest first; add ? for shortest
#   a|b  (x)  (?:x)  \1   either, a group, one that isn't kept, its text
#   \n \t  \.             newline, tab, a character as itself
#
# In a replacement, \0 is the whole match, \1 to \9 the groups, \n and \t
# as above, and \\ a backslash.

(import ./native :as n)

(def- step-limit
  "How many steps one line may take: enough for any sensible pattern,
  and it stops one that would otherwise hang the editor."
  1000000)

(defn- word-cp? [c]
  (or (<= 48 c 57) (<= 65 c 90) (<= 97 c 122) (= c 95)
      (and (>= c 0xC0) (not (<= 0x2000 c 0x2BFF)))))

(defn- space-cp? [c] (truthy? (index-of c [32 9 10 11 12 13 0xA0 0x2800])))
(defn- digit-cp? [c] (<= 48 c 57))

(defn- tick [ctx]
  (def s (inc (ctx :steps)))
  (put ctx :steps s)
  (when (> s step-limit) (error "this regexp is taking too long")))

# ------------------------------------------------------------------
# Nodes: {:m (fn [ctx pos k])}, which calls k with each end position it
# can reach, best first, until k returns something truthy. A node for
# one character also has :one, its test.

(defn- char-node [pred]
  {:one pred
   :m (fn [ctx p k]
        (tick ctx)
        (def c (get (ctx :cps) p))
        (and c (pred c) (k (inc p))))})

(defn- seq-node [nodes]
  (def ms (map |($ :m) nodes))
  (def n (length ms))
  (case n
    0 {:m (fn [ctx p k] (k p))}
    1 (first nodes)
    {:m (fn [ctx p k]
          (defn go [i q]
            (if (= i n) (k q) ((in ms i) ctx q (fn [e] (go (inc i) e)))))
          (go 0 p))}))

(defn- alt-node [nodes]
  (if (= 1 (length nodes))
    (first nodes)
    (let [ms (map |($ :m) nodes)]
      {:m (fn [ctx p k] (some |($ ctx p k) ms))})))

(defn- group-node [i node]
  (def m (node :m))
  {:m (fn [ctx p k]
        (m ctx p (fn [e]
                   (def caps (ctx :caps))
                   (def old (in caps i))
                   (put caps i [p e])
                   (or (k e) (do (put caps i old) false)))))})

(defn- backref-node [i]
  {:m (fn [ctx p k]
        (when-let [[a z] (in (ctx :caps) i)]
          (def cps (ctx :cps))
          (def n (- z a))
          (and (<= (+ p n) (length cps))
               (all |(= (in cps (+ a $)) (in cps (+ p $))) (range n))
               (k (+ p n)))))})

(defn- assert-node [test]
  {:m (fn [ctx p k] (and (test (ctx :cps) p) (k p)))})

(defn- at-boundary? [cps p]
  (def before (and (> p 0) (word-cp? (in cps (dec p)))))
  (def after (and (< p (length cps)) (word-cp? (in cps p))))
  (not= (truthy? before) (truthy? after)))

(defn- repeat-one
  "A repeat of a single character: no recursion, however long the run."
  [pred lo hi lazy]
  {:m (fn [ctx p k]
        (def cps (ctx :cps))
        (var run 0)
        (while (and (< run hi) (< (+ p run) (length cps)) (pred (in cps (+ p run))))
          (tick ctx)
          (++ run))
        (var r nil)
        (if lazy
          (do (var j lo)
            (while (and (not r) (<= j run)) (tick ctx) (set r (k (+ p j))) (++ j)))
          (do (var j run)
            (while (and (not r) (>= j lo)) (tick ctx) (set r (k (+ p j))) (-- j))))
        r)})

(defn- repeat-node [node lo hi lazy]
  (if-let [pred (node :one)]
    (repeat-one pred lo hi lazy)
    (let [m (node :m)]
      {:m (fn [ctx p k]
            (defn go [count q]
              (tick ctx)
              (defn more []
                (and (< count hi)
                     (m ctx q (fn [e]
                                # A turn that takes nothing can't help,
                                # once the minimum is met.
                                (and (or (> e q) (< count lo))
                                     (go (inc count) e))))))
              (defn stop [] (and (>= count lo) (k q)))
              (if lazy (or (stop) (more)) (or (more) (stop))))
            (go 0 p))})))

# ------------------------------------------------------------------
# Parsing

(defn- class-test
  "The test for \\d and its like, or nil."
  [c]
  (case c
    (chr "d") digit-cp?
    (chr "D") (complement digit-cp?)
    (chr "w") word-cp?
    (chr "W") (complement word-cp?)
    (chr "s") space-cp?
    (chr "S") (complement space-cp?)
    nil))

(defn- escaped-char [c]
  (case c (chr "n") 10 (chr "t") 9 (chr "r") 13 c))

(defn- parse
  "A pattern (a string) as [node group-count]."
  [pattern]
  (def cs (n/utf8-decode pattern))
  (def len (length cs))
  (var i 0)
  (var groups 0)
  (var parse-alt nil)
  (defn at? [c] (= (get cs i) c))

  (defn parse-class []
    # After the [.
    (def negated (at? (chr "^")))
    (when negated (++ i))
    (def tests @[])
    (var first-item true)
    (defn one-char []
      # A character here, or a test for \d and its like.
      (def c (in cs i))
      (++ i)
      (if (= c (chr `\`))
        (do (when (>= i len) (error "regexp: [ has no ]"))
          (def e (in cs i))
          (++ i)
          (or (class-test e) (escaped-char e)))
        c))
    (while true
      (when (>= i len) (error "regexp: [ has no ]"))
      (when (and (at? (chr "]")) (not first-item)) (++ i) (break))
      (set first-item false)
      (def a (one-char))
      (if (function? a)
        (array/push tests a)
        (if (and (at? (chr "-")) (< (inc i) len) (not= (in cs (inc i)) (chr "]")))
          (do (++ i)
            (def z (one-char))
            (when (function? z) (error "regexp: a range can't end in a class"))
            (when (> a z) (error "regexp: a range is backwards"))
            (array/push tests (fn [c] (<= a c z))))
          (array/push tests (fn [c] (= c a))))))
    (def in-set (fn [c] (truthy? (some |($ c) tests))))
    (char-node (if negated (complement in-set) in-set)))

  (defn parse-escape []
    # After the backslash.
    (when (>= i len) (error "regexp: a backslash with nothing after it"))
    (def c (in cs i))
    (++ i)
    (cond
      (<= (chr "1") c (chr "9"))
      (let [g (- c 48)]
        (when (> g groups) (error (string "regexp: no group " g " yet")))
        (backref-node g))
      (= c (chr "b")) (assert-node at-boundary?)
      (= c (chr "B")) (assert-node (fn [cps p] (not (at-boundary? cps p))))
      (if-let [t (class-test c)]
        (char-node t)
        (let [e (escaped-char c)] (char-node (fn [x] (= x e)))))))

  (defn parse-atom []
    (def c (in cs i))
    (++ i)
    (cond
      (= c (chr "("))
      (if (and (at? (chr "?")) (= (get cs (inc i)) (chr ":")))
        (do (+= i 2)
          (def node (parse-alt))
          (unless (at? (chr ")")) (error "regexp: ( has no )"))
          (++ i)
          node)
        (do (++ groups)
          (def g groups)
          (def node (parse-alt))
          (unless (at? (chr ")")) (error "regexp: ( has no )"))
          (++ i)
          (group-node g node)))
      (= c (chr "[")) (parse-class)
      (= c (chr ".")) (char-node (fn [_] true))
      (= c (chr "^")) (assert-node (fn [_ p] (= p 0)))
      (= c (chr "$")) (assert-node (fn [cps p] (= p (length cps))))
      (= c (chr `\`)) (parse-escape)
      (index-of c [(chr "*") (chr "+") (chr "?")]) (error "regexp: nothing to repeat")
      (char-node (fn [x] (= x c)))))

  (defn parse-braces []
    # {m} {m,} {m,n} at i: [lo hi], moving past it, or nil, for a { that
    # is only a brace.
    (var j (inc i))
    (defn number []
      (var v nil)
      (while (and (< j len) (digit-cp? (in cs j)))
        (set v (+ (* (or v 0) 10) (- (in cs j) 48)))
        (++ j))
      v)
    (def lo (number))
    (when (nil? lo) (break nil))
    (var hi lo)
    (when (= (get cs j) (chr ","))
      (++ j)
      (set hi (or (number) math/inf)))
    (unless (= (get cs j) (chr "}")) (break nil))
    (when (> lo hi) (error "regexp: a repeat is backwards"))
    (set i (inc j))
    [lo hi])

  (defn parse-repeat [node]
    (def bounds
      (cond
        (at? (chr "*")) (do (++ i) [0 math/inf])
        (at? (chr "+")) (do (++ i) [1 math/inf])
        (at? (chr "?")) (do (++ i) [0 1])
        (at? (chr "{")) (parse-braces)))
    (if bounds
      (let [lazy (at? (chr "?"))]
        (when lazy (++ i))
        (repeat-node node (first bounds) (last bounds) lazy))
      node))

  (defn parse-seq []
    (def nodes @[])
    (while (and (< i len) (not (at? (chr "|"))) (not (at? (chr ")"))))
      (array/push nodes (parse-repeat (parse-atom))))
    (seq-node nodes))

  (set parse-alt
       (fn []
         (def nodes @[(parse-seq)])
         (while (at? (chr "|"))
           (++ i)
           (array/push nodes (parse-seq)))
         (alt-node nodes)))

  (def node (parse-alt))
  (when (< i len) (error "regexp: ) has no ("))
  [node groups])

# ------------------------------------------------------------------
# Matching

(defn regexp
  "Compile a pattern (a string): {:m :groups}. An error says what's wrong."
  [pattern]
  (def [node groups] (parse pattern))
  {:m (node :m) :groups groups})

(defn literal
  "A plain string as something the functions here can search for."
  [text]
  (def nodes (map (fn [c] (char-node (fn [x] (= x c)))) (n/utf8-decode text)))
  {:m ((seq-node nodes) :m) :groups 0})

(defn- attempt [re ctx s limit]
  (put ctx :caps (array/new-filled (inc (re :groups)) nil))
  (var end nil)
  ((re :m) ctx s (fn [p] (when (<= p limit) (set end p) true)))
  (when end {:start s :end end :caps (ctx :caps)}))

(defn find-match
  "The first match in `cps` starting at `from` or later and ending by
  `limit` (default: the whole line): {:start :end :caps}, or nil."
  [re cps &opt from limit]
  (default from 0)
  (def stop (min (or limit (length cps)) (length cps)))
  (def ctx @{:cps cps :steps 0})
  (var s from)
  (var r nil)
  (while (and (nil? r) (<= s stop))
    (set r (attempt re ctx s stop))
    (++ s))
  r)

(defn find-last-match
  "The last match in `cps` starting before `before`, or nil."
  [re cps before]
  (def ctx @{:cps cps :steps 0})
  (def stop (length cps))
  (var s (min (dec before) stop))
  (var r nil)
  (while (and (nil? r) (>= s 0))
    (set r (attempt re ctx s stop))
    (-- s))
  r)

# ------------------------------------------------------------------
# Replacing

(defn template
  "A replacement for regexp `re`: code points and [group] references.
  \\0 to \\9 are groups, \\n and \\t as usual, \\\\ a backslash."
  [re text]
  (def cs (n/utf8-decode text))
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

(defn literal-template "A replacement that is just this text." [text] (n/utf8-decode text))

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
