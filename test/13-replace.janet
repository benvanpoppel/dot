# test/13-replace.janet - tests: regexps, searching by them, and
# replacing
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

# Tests: regexps, searching by them, and replacing.

(import ../dot/buffer)
(import ../dot/commands :as e)
(import ../dot/native)
(import ../dot/regexp)
(use ./helpers)

(print "-- regexps")

(defn m [pattern text &opt from]
  (when-let [r (regexp/find-match (regexp/regexp pattern) (native/utf8-decode text) from)]
    (native/utf8-encode (array/slice (native/utf8-decode text) (r :start) (r :end)))))

(each [pattern text want]
      [["abc" "xxabcxx" "abc"]
       ["a.c" "xabc" "abc"]
       [".*foo" "a foo b foo c" "a foo b foo"]   # backtracks, as PEGs can't
       [".*?foo" "a foo b foo c" "a foo"]
       ["a*a" "aaa" "aaa"]
       ["(ab)+" "xababy" "abab"]
       ["(a|ab)c" "abc" "abc"]               # the second branch is tried
       ["colou?r" "my color" "color"]
       ["a{2}" "aaa" "aa"]
       ["a{2,}" "baaaa" "aaaa"]
       ["a{1,2}" "aaa" "aa"]
       ["a{1,2}?" "aaa" "a"]
       ["a{x}" "a{x}" "a{x}"]                # a brace that's only a brace
       ["[a-c]+" "xxbcay" "bca"]
       ["[^a-c]+" "abxyc" "xy"]
       ["[]a]+" "x]a]" "]a]"]
       [`[\d.]+` "v3.14 " "3.14"]
       [`\d+` "abc 123" "123"]
       [`\w+` "  héllo!" "héllo"]
       [`\s\S` "a b" " b"]
       [`\bcat\b` "concat cat" "cat"]
       [`\Bcat` "cat concat" "cat"]
       ["^a" "aa" "a"]
       ["a$" "aba" "a"]
       [`(\w)\1` "hello" "ll"]
       [`\.` "a.b" "."]
       ["(?:ab)+c" "ababc" "ababc"]
       ["é+" "caféé" "éé"]
       ["⠁+" "⠃⠁⠁" "⠁⠁"]
       # PCRE2's syntax beyond the basics
       ["foo(?=bar)" "foobaz foobar" "foo"]
       ["(?<!\\$)\\b\\d+" "$5 and 7" "7"]
       ["(?i)CAT" "a Cat" "Cat"]
       ["\\p{Lu}+" "abcDEFg" "DEF"]
       ["(?<y>\\d{4})-\\k<y>" "2026-2026" "2026-2026"]]
  (check (string pattern " in " text) (= want (m pattern text))))

(check "no match is nil" (nil? (m "z" "abc")))
(check "^ is the line's start, wherever the search starts" (nil? (m "^b" "ab" 1)))
(check "(a*)* doesn't loop forever" (= "aa" (m "(a*)*" "aa")))

(each [bad why] [["(a" "unclosed group"] ["a)" "unopened group"] ["[a" "unclosed set"]
                 ["*a" "nothing to repeat"] [`a\` "trailing backslash"] [`\1` "no such group"]
                 ["[z-a]" "backwards range"] ["a{3,1}" "backwards repeat"]]
  (check (string "a bad regexp is an error: " why) (not (first (protect (regexp/regexp bad))))))

(check "a pattern that would hang is stopped"
       (let [[ok err] (protect (regexp/find-match (regexp/regexp "(a+)+$")
                                              (native/utf8-decode (string (string/repeat "a" 40) "b"))))]
         (and (not ok) (string/find "too long" err))))

(check "a long run doesn't overflow the stack"
       (let [text (string/repeat "a" 50000)] (= 50000 (length (m "a*" text)))))

(print "-- searching")

(let [ed (editor-with "one two\nthree two\nfour")
      buf (e/current)]
  (e/call-command :re-search-forward "t[wh]")
  (check "re-search-forward goes to the start of the match" (= [0 4] (buffer/point buf)))
  (check "and leaves the mark where it began" (deep= [0 0] (buf :mark)))
  (e/call-command :re-search-forward "")
  (check "nothing typed searches again, past this match" (= [1 0] (buffer/point buf)))
  (check "the mark stays where the run began" (deep= [0 0] (buf :mark)))
  (e/call-command :re-search-forward "")
  (check "and on" (= [1 6] (buffer/point buf)))
  (e/call-command :re-search-forward "")
  (check "with none left it stays" (and (= [1 6] (buffer/point buf))
                                        (string/find "not found" (get-in ed [:message :text]))))
  (e/call-command :re-search-backward "t[wh]")
  (check "re-search-backward finds the one before" (= [1 0] (buffer/point buf)))
  (e/call-command :re-search-backward "")
  (check "across lines" (= [0 4] (buffer/point buf)))
  (e/call-command :re-search-backward "")
  (check "and stops at the first" (= [0 4] (buffer/point buf)))
  # From the keys: the name, the pattern in computer braille, return.
  (buffer/goto buf [0 0])
  (send (chord "1346") ;(comp "re-search-forward") (typed "8") ;(comp "f.u") (typed "8"))
  (check "it runs by name, the regexp typed in computer braille" (= [2 0] (buffer/point buf))))

(let [ed (editor-with "⠁⠃" :kind :braille)
      buf (e/current)]
  (when (= :braille (buffer/source-format buf))
    (check "a braille view says regexps search print"
           (not (first (protect (e/call-command :re-search-forward "a")))))))

(print "-- replacing")

(let [ed (editor-with "the cat sat\ncat cat\nno")
      buf (e/current)]
  (buffer/goto buf [1 2])
  (e/call-command :replace-string "cat" "dog")
  (check "replace-string replaces every one" (= "the dog sat\ndog dog\nno" (text-of)))
  (check "says how many" (= "3 replacements" (get-in ed [:message :text])))
  (check "the cursor stays" (= [1 2] (buffer/point buf)))
  (e/call-command :undo)
  (check "one undo puts them all back" (= "the cat sat\ncat cat\nno" (text-of)))
  (e/call-command :replace-string "zebra" "x")
  (check "none to replace says so" (= "nothing to replace" (get-in ed [:message :text])))
  (check "and changes nothing" (= "the cat sat\ncat cat\nno" (text-of)))
  (e/call-command :replace-string "." "!")
  (check "a plain string is plain" (= "the cat sat\ncat cat\nno" (text-of)))
  (e/call-command :replace-string "cat" `\1`)
  (check "and so is its replacement" (= "the \\1 sat\n\\1 \\1\nno" (text-of)))
  (e/call-command :undo)
  (check "an empty string can't be replaced"
         (not (first (protect (e/call-command :replace-string "" "x"))))))

(defn after [text pattern to]
  (def ed (editor-with text))
  (e/call-command :replace-regexp pattern to)
  (text-of))

(each [text pattern to want]
      [["cat sat" "[cs]at" "x" "x x"]
       ["john smith" `(\w+) (\w+)` `\2, \1` "smith, john"]
       ["ab" `\w` `<\0>` "<a><b>"]
       ["a b" " " `\n` "a\nb"]
       ["a" "a" `\\` "\\"]
       ["baaac" "a*" "x" "xbxcx"]
       ["abc" "" "-" "abc"]            # "" is the last regexp; see below
       ["one\ntwo" "^" "> " "> one\n> two"]
       ["one\ntwo" "$" ";" "one;\ntwo;"]
       ["aXbXc" "X" "" "abc"]
       ["caféé" "é+" "e" "cafe"]]
  (unless (empty? pattern)
    (check (string "replace-regexp " pattern " in " text) (= want (after text pattern to)))))

(let [ed (editor-with "a1 b2")]
  (e/call-command :replace-regexp `\d` "#")
  (e/call-command :undo)
  (e/call-command :replace-regexp "" "!")
  (check "nothing typed uses the last regexp" (= "a! b!" (text-of)))
  (check "a replacement naming no group is an error"
         (not (first (protect (e/call-command :replace-regexp "a" `\3`))))))

(let [ed (editor-with "cat cat\ncat cat\ncat cat")
      buf (e/current)]
  (put buf :mark [0 4])
  (buffer/goto buf [2 3])
  (put ed :arg 4)
  (e/call-command :replace-string "cat" "dog")
  (check "spc+u first replaces in the region"
         (= "cat dog\ndog dog\ndog cat" (text-of))))

(let [ed (editor-with "one\ntwo\nthree")
      buf (e/current)]
  (buffer/goto buf [2 1])
  (e/call-command :replace-regexp "o" `\n`)
  (check "a replacement can split lines" (= "\nne\ntw\n\nthree" (text-of)))
  (check "the cursor stays on its text" (= "three" (buffer/line-string buf (buf :line)))))

(let [ed (editor-with "read only")
      buf (e/current)]
  (put buf :read-only true)
  (check "a read-only buffer can't be replaced in"
         (not (first (protect (e/call-command :replace-string "read" "x"))))))

(let [ed (editor-with "cat")
      buf (e/current)]
  (put buf :lines @[(native/utf8-decode "cat") (native/utf8-decode "cat")])
  (put buf :input-start [1 0])
  (e/call-command :replace-string "cat" "dog")
  (check "with an input area, only what's being typed changes" (= "cat\ndog" (text-of))))

(let [ed (editor-with "x")
      buf (e/add-buffer (buffer/make :name "b" :format :braille :text "⠁⠃⠁"))]
  (e/call-command :replace-string "⠁" "⠉")
  (check "replace-string works on braille" (= "⠉⠃⠉" (buffer/text buf)))
  (check "replace-regexp says it can't"
         (not (first (protect (e/call-command :replace-regexp "a" "b")))))
  (send (chord "1346") ;(comp "replace-string") (typed "8")
        ;(type-braille "⠃") (typed "8") ;(type-braille "⠙") (typed "8"))
  (check "in a braille buffer a string is typed as its cells" (= "⠉⠙⠉" (buffer/text buf))))

(finish)
