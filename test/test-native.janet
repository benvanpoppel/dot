# test/test-native.janet - tests for the native shim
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

# Tests for the native shim (liblouis and UTF-8; BRLAPI needs BRLTTY).

(import ../dot/native)

(var failures 0)
(defn check [what ok]
  (unless ok (++ failures) (eprint "FAIL: " what))
  (when ok (print "ok   " what)))

(def g1 "en-ueb-g1.ctb")
(def g2 "en-ueb-g2.ctb")

(check "UEB tables compile" (and (native/louis-check-table g1) (native/louis-check-table g2)))

(check "utf8 round trip"
  (= "Café 😀 ⠓⠊" (native/utf8-encode (native/utf8-decode "Café 😀 ⠓⠊"))))
(check "utf8 length counts code points" (= 6 (native/utf8-length "Café 😀")))

(let [r (native/louis-translate g2 "the knowledge")]
  (check "contracted 'the knowledge'" (= "⠮⠀⠅" (r :braille)))
  (check "one output-pos per code point" (= 13 (length (r :output-pos))))
  (check "one input-pos per cell" (= (length (r :dots)) (length (r :input-pos))))
  (check "cell 0 comes from code point 0" (= 0 (get-in r [:input-pos 0])))
  (check "'k' of knowledge lands on cell 2" (= 2 (get-in r [:output-pos 4]))))

(let [r (native/louis-translate g2 "the knowledge" 7 [:compbrl-at-cursor])]
  (check "compbrl-at-cursor expands the word under the cursor"
         (string/has-suffix? "⠅⠝⠕⠺⠇⠑⠙⠛⠑" (r :braille))))

(let [r (native/louis-back-translate g2 "⠮⠀⠅")]
  (check "back-translation" (= "the knowledge" (r :text))))

(let [r (native/louis-translate g1 "a😀b")]
  (check "positions stay in code points past non-BMP text"
         (= 3 (length (r :output-pos)))))

# liblouis leaves the cursor unset for empty input; the shim used it as
# an index, and crashed now and then.
(let [t (native/louis-translate g2 "" 0)
      b (native/louis-back-translate g2 "" 0)]
  (check "empty text with a cursor translates to nothing, cursor 0"
         (and (= "" (t :braille)) (= 0 (t :cursor)) (empty? (t :dots))))
  (check "and back-translates to nothing, cursor 0"
         (and (= "" (b :text)) (= 0 (b :cursor)))))

(let [r (protect (native/brlapi-open "localhost:99"))]
  (check "BRLAPI reports a failed connection as an error, not a crash"
         (= false (first r))))

(if (> failures 0)
  (do (eprint failures " failure(s)") (os/exit 1))
  (print "all native tests passed"))
