# test/06-modes.janet - tests: modes, Janet mode, files and JSON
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

# Tests: modes, Janet mode, files, JSON.

(import spork/sh)
(import ../dot/cells)
(import ../dot/keys)
(import ../dot/display)
(import ../dot/buffer)
(import ../dot/render)
(import ../dot/commands :prefix "")
(import ../dot/tables)
(import ../dot/formats)
(import ../dot/customise)
(import ../dot/janet)
(import ../dot/files)
(import ../dot/archives)
(import ../dot/document)
(import ../dot/places)
(import ../dot/writing)
(import ../dot/shell)
(import ../dot/mail)
(import ../dot/json)
(import ../dot/settings)
(import ../dot/config)
(import ../dot/native)
(use ./helpers)

(print "-- modes")

(let [log @[]]
  (defmode salad "Salad notes." :parent :text :files [".salad"] :title "Salad"
    :bindings {(key/chord "1256") :cursor/end-of-buffer}
    :settings {:route-style :expand}
    :info (fn [buf] "fresh"))
  (defmode caesar "Caesar salad notes." :parent :salad :files [".caesar.salad"]
    :settings {:region-style :mark})
  (hooks/add-hook :salad-mode (fn [buf] (array/push log :salad)))
  (hooks/add-hook :caesar-mode (fn [buf] (array/push log :caesar)))
  (def ed (editor-with "lettuce"))
  (def buf (buffer/current))
  (settings/set-local buf :wrap :lines)
  (settings/set-local buf :source-format :text)
  (array/push (buf :minor-modes) :customise)
  (send (chord "1346") ;(type-braille "⠉⠁⠑⠎⠁⠗⠤⠍⠕⠙⠑") (typed "8"))
  (check "a mode command switches the buffer's major mode" (= :caesar (buf :mode)))
  (check "hooks run for the mode's ancestors, oldest first" (deep= @[:salad :caesar] log))
  (check "changing mode clears the buffer's own settings"
         (and (= "caesar mode" (settings/setting-source buf :region-style)) (= :auto (settings/setting buf :wrap))))
  (check "but keeps permanent ones" (= "buffer" (settings/setting-source buf :source-format)))
  (check "and its minor modes" (empty? (buf :minor-modes)))
  (check "settings are inherited from the parent mode" (= "salad mode" (settings/setting-source buf :route-style)))
  (send (chord "1256"))
  (check "and keys" (= 7 (buf :col)))
  (send (chord "24") (chord "24"))
  (check "spc+i gives the mode line, with what the mode adds"
         (string/find "Caesar, fresh" (editor/message-text)))
  (check "files open in a mode by suffix, the longest suffix first"
         (and (= :salad (buffer/mode-for-file "lunch.salad")) (= :caesar (buffer/mode-for-file "x.caesar.salad"))))
  (defminor croutons "Crunchy." :title "crunchy" :settings {:status-side :left}
    :info (fn [buf] "3 croutons"))
  (send (chord "1346") ;(type-braille "⠉⠗⠕⠥⠞⠕⠝⠎⠤⠍⠕⠙⠑") (typed "8"))
  (check "a minor mode switches on" (and (= "crunchy on" (editor/message-text))
                                        (= :left (settings/setting buf :status-side))))
  (send (chord "24") (chord "24"))
  (check "and shows in the mode line" (string/find "Caesar crunchy, fresh, 3 croutons" (editor/message-text)))
  (send (chord "125") (typed "134"))
  (check "spc+h m describes the mode and its parents" (and (string/find "Caesar mode: Caesar salad notes." (text-of))
                                                          (string/find "inherits from: Salad, Text" (text-of))))
  (each m [:salad :caesar] (put modes/defined m nil) (put keymap/modes m nil) (put settings/mode-settings m nil) (put settings/mode-parents m nil))
  (put modes/minor :croutons nil)
  (put hooks/hooks :salad-mode nil) (put hooks/hooks :caesar-mode nil)
  (each sfx [".salad" ".caesar.salad"] (put buffer/auto-modes sfx nil)))

(let [log @[] ed (editor-with "")]
  (def path (string (os/getenv "TMPDIR" "/tmp") "/dot-hooks.txt"))
  (spit path "soup")
  (def f1 (fn [buf] (array/push log [:visit (buf :name)])))
  (def f2 (fn [buf] (array/push log :before)))
  (def f3 (fn [buf] (array/push log :after)))
  (hooks/add-hook :after-visit f1) (hooks/add-hook :before-save f2) (hooks/add-hook :after-save f3)
  (call-command :buffer/open-file path)
  (send (chord "124") (typed "234"))
  (check "hooks run on visiting and saving" (deep= @[[:visit "dot-hooks.txt"] :before :after] log))
  (hooks/remove-hook :after-visit f1) (hooks/remove-hook :before-save f2) (hooks/remove-hook :after-save f3)
  (os/rm path))

(print "-- Janet mode")


(let [forms (janet/scan (native/utf8-decode jsrc))]
  (check "the scanner skips brackets in strings and comments"
         (= 2 (length (filter |(and (= 0 ($ :depth)) ($ :list)) forms)))))

(let [ed (editor-with jsrc :mode :janet)]
  (def buf (buffer/current))
  (check "Janet buffers use computer braille and keep lines"
         (and (= "en-us-comp8-ext.utb" (buffer/table-for buf :out)) (= :lines (render/wrap-mode buf))))
  (send (chord "48"))
  (check "spc+48 goes to the next definition" (deep= [3 0] (buffer/point buf)))
  (send (chord "4") (chord "4"))
  (buffer/goto buf [5 4])
  (send (chord "24") (chord "24"))
  (check "spc+i says which definition and how deep"
         (string/find "Janet, in defn render, depth 3" (editor/message-text)))
  (send (chord "236"))
  (check "spc+236 goes up to the enclosing form" (deep= [4 7] (buffer/point buf)))
  (send (chord "35"))
  (check "spc+35 moves past a form" (deep= [5 18] (buffer/point buf)))
  (send (chord "26"))
  (check "spc+26 moves back over one" (deep= [4 7] (buffer/point buf)))
  (send (chord "17") (chord "17"))
  (check "spc+17 goes back a definition" (deep= [0 0] (buffer/point buf)))
  (buffer/goto buf [6 6])
  (send (chord "125") (typed "124"))
  (send (typed "8"))
  (check "spc+h f starts from the name under the cursor" (string/has-prefix? "+\n" (text-of)))
  (buffer/show buf)
  (send (chord "125") (typed "12478"))
  (check "spc+h ⣋ shows the one under the cursor, asking nothing"
         (and (nil? (editor/modal)) (string/has-prefix? "+\n" (text-of)))))

(let [ed (editor-with "see :open-file and string/trim and nothing-defined-here, then  ")]
  (at [0 6])
  (send (chord "125") (typed "12478"))
  (check "spc+h ⣋ works in any buffer, and on a command's keyword describes the command"
         (string/find "buffer/open-file" (text-of)))
  (buffer/show (first (editor/buffers)))
  (at [0 22])
  (call-command :janet/describe-this-function)
  (check "a module/name function" (string/has-prefix? "string/trim\n" (text-of)))
  (buffer/show (first (editor/buffers)))
  (at [0 40])
  (check "a name that isn't defined says so"
         (= "no function nothing-defined-here" (get-in (protect (call-command :janet/describe-this-function)) [1])))
  (at [0 64])
  (check "no name at the cursor says so"
         (= "no name at the cursor" (get-in (protect (call-command :janet/describe-this-function)) [1]))))

# With Unicode's lists on the system (unicode-data), names; without, code points.
(import ../dot/charnames)
(def names? (charnames/available?))
(let [ed (editor-with "A\u00e9 \U01f44d\U01f3fd!")]
  (at [0 0])
  (send (chord "125") (typed "16"))
  (check "spc+h ⠡ says what the character at the cursor is"
         (= (if names? "latin capital letter a, U+0041"
              "U+0041 (no Unicode names here: install unicode-data, or set unicode-data-path)")
            (editor/message-text)))
  (at [0 3])
  (call-command :help/describe-char)
  (def thumbs (if names? "thumbs up: medium skin tone, U+1F44D U+1F3FD"
                "U+1F44D (no Unicode names here: install unicode-data, or set unicode-data-path)"))
  (check "on an emoji, its name and every code point" (= thumbs (editor/message-text)))
  (at [0 4])
  (call-command :help/describe-char)
  (check "on its skin tone, the whole emoji"
         (= (if names? thumbs "U+1F3FD (no Unicode names here: install unicode-data, or set unicode-data-path)")
            (editor/message-text)))
  (at [0 6])
  (call-command :help/describe-char)
  (check "at the end of the line, says so" (= "end of line" (editor/message-text))))

# show-unhandled-characters with a liblouis table: Dot does it itself
(let [r |(with-dyns [:dot/unhandled $] ((native/louis-translate "en-ueb-g2.ctb" "a \U01f389\U01f3fd b \u00a9\ufe0f \U01f1e6\U01f1fa") :braille))]
  (check "liblouis, code: its own escape" (truthy? (string/find "⠄⡳⠭" (r :code))))
  (check "liblouis, mark: one full cell an emoji, with its skin tone or a flag"
         (= "⠁⠀⣿⠀⠰⠃⠀⠘⠉⠀⣿" (r :mark)))
  (check "liblouis, false: left out" (= "⠁⠀⠀⠰⠃⠀⠘⠉⠀" (r false)))
  (check "liblouis, compact: ⢥ and three bytes each"
         (= "⠁⠀⢥⠁⣳⢉⢥⠁⣳⣽⠀⠰⠃⠀⠘⠉⢥⠀⣾⠏⠀⢥⠁⣱⣦⢥⠁⣱⣺" (r :compact)))
  (def m (with-dyns [:dot/unhandled :mark] (native/louis-translate "en-ueb-g2.ctb" "a \U01f389\U01f3fd b")))
  (check "liblouis, mark: the position maps follow"
         (and (deep= (m :input-pos) @[0 1 2 4 5 5]) (= 6 (length (m :output-pos))))))

# show-unhandled-characters, for a janet-braille table that knows the modes
(when (let [[ok r] (protect (with-dyns [:dot/unhandled :mark]
                               (native/louis-translate "g3m.janet" "\U01f389")))]
        (and ok (= "⣿" (r :braille))))
  (let [ed (editor-with "a \U01f389 b")
        buf (buffer/current)]
    (settings/set-global :output-table "g3m.janet")
    (defn cells-of [] (native/cells->braille ((formats/render-text buf "a \U01f389 b") :cells)))
    (settings/set-local buf :show-unhandled-characters :mark)
    (check "mark: an emoji is the full cell" (string/find "⠀⣿⠀" (cells-of)))
    (settings/set-local buf :show-unhandled-characters false)
    (check "false: left out" (string/find "⠁⠀⠀" (cells-of)))
    (settings/set-local buf :show-unhandled-characters :compact)
    (check "compact: ⢥ and the value's bytes" (string/find "⠀⢥⠁⣳⢉⠀" (cells-of)))
    (settings/set-global :output-table nil)))

(let [ed (editor-with "")]
  (call-command :buffer/open-file "dot/render.janet")
  (send (chord "48") (chord "48") (chord "48"))
  (send (chord "24") (chord "24"))
  (check "Dot's own source opens in Janet mode and reads by definition"
         (and (= :janet ((buffer/current) :mode))
              (string/find "in import" (editor/message-text)))))

(let [ed (editor-with "abc" :width 20)]
  (message "this message is rather longer than twenty cells")
  (editor/redraw)
  (def first-part (braille-of (last ((editor/display) :frames))))
  (send {:kind :key :name :thumb-next :space false :dots 0})
  (check "the outer thumb key pans a long message"
         (and (ed :message) (not= first-part (braille-of (last ((editor/display) :frames)))) (= 1 (get-in ed [:message :segment]))))
  (send {:kind :key :name :thumb-previous :space false :dots 0})
  (check "and back" (= first-part (braille-of (last ((editor/display) :frames)))))
  (send (chord "6"))
  (check "any other key dismisses it and does its own job" (and (nil? (ed :message)) (= 1 ((buffer/current) :col)))))

(print "-- files")

(spit tmp "HELLO ,WORLD\nABC")
(let [buf (buffer/load-file tmp)]
  (check "BRF loads as a braille buffer" (= :braille (buffer/source-format buf)))
  (check "BRF text becomes Unicode braille" (= "⠓⠑⠇⠇⠕⠀⠠⠺⠕⠗⠇⠙\n⠁⠃⠉" (buffer/text buf)))
  (buffer/save-file buf)
  (check "and saves back as BRF" (= "HELLO ,WORLD\nABC" (string (slurp tmp)))))
(os/rm tmp)

(print "-- JSON")

(check "JSON reads objects, arrays, escapes"
       (deep= @{:a @[1 2.5 true "xé\n\xF0\x9F\x98\x80"] :b @{}}
              (json/decode "{\"a\": [1, 2.5, true, \"x\\u00e9\\n\\ud83d\\ude00\"], \"b\": {}}")))
(check "null can be kept" (= :null ((json/decode "{\"t\":null}" :null) :t)))
(check "JSON writes" (deep= @{:type "line" :gen 3 :value "a \"b\""}
                            (json/decode (json/encode {:type "line" :gen 3 :value "a \"b\""}))))
(let [sp (json/splitter)]
  (check "a stream splits into values"
         (and (deep= @["{\"a\":\"}\"}"] (sp "{\"a\":\"}\"}\n\n{\"b\":"))
              (deep= @["{\"b\":[1]}" "[2]"] (sp "[1]} [2]")))))

# A mode's own commands go after spc+m.
(let [ed (editor-with "abc")]
  (modes/define :soup "Soup notes." :parent :text :title "Soup"
                 :mode-keys {"234" :cursor/end-of-buffer "15" :cursor/beginning-of-buffer})
  (modes/define :broth "Broth notes." :parent :soup :mode-keys {"12" :cursor/next-character})
  (modes/set-major (buffer/current) :broth)
  (send (chord "134") (typed "234"))
  (check "a key after spc+m runs the mode's command, its parent's included"
         (= 3 ((buffer/current) :col)))
  (send (chord "134") (typed "15") (chord "134") (typed "12"))
  (check "and the mode's own" (= 1 ((buffer/current) :col)))
  (send (chord "134") (chord "125"))
  (check "spc+m spc+h lists them"
         (and (= "keys" ((buffer/current) :name))
              (string/find "spc+m b cursor/next-character" (text-of))
              (string/find "spc+m s cursor/end-of-buffer" (text-of))))
  (each m [:soup :broth] (put modes/defined m nil) (put keymap/modes m nil) (put command/defined (keyword m "-mode") nil)))

# F3 with a letter is what's after spc+m, each a binding of its own.
(let [ed (editor-with "notes")
      f3 (fn [m] {:kind :key :name :f3 :space false :dots (d m)})
      f4 {:kind :key :name :f4 :space false :dots 0}]
  (command/define :test/one @{:doc "" :repeat false :args [] :arg-names [] :fn (fn [] (message "one"))})
  (command/define :test/two @{:doc "" :repeat false :args [] :arg-names [] :fn (fn [] (message "two"))})
  (modes/define :held "Held keys." :parent :text :mode-keys {"135" :test/one "2345" :test/two "1" :test/one}
                 :bindings {[:key :f3 (d "1")] :test/two})
  (modes/define :held-child "More." :parent :held :mode-keys {"135" :test/two})
  (defn say [ev] (put ed :message nil) (send ev) (editor/message-text))
  (modes/set-major (buffer/current) :held)
  (check "F3 with a letter is spc+m then the letter" (= ["one" "two"] [(say (f3 "135")) (say (f3 "2345"))]))
  (check "a mode's own binding for it comes first" (= "two" (say (f3 "1"))))
  (check "spc+m still works" (do (send (chord "134")) (= "one" (say (typed "135")))))
  (keymap/bind [:key :f3 (d "135")] nil (keymap/modes :held))
  (check "one can be taken away, leaving the rest and spc+m"
         (and (= "f3+o is not bound" (say (f3 "135"))) (= "two" (say (f3 "2345")))
              (do (send (chord "134")) (= "one" (say (typed "135"))))))
  (modes/set-major (buffer/current) :held-child)
  (check "a mode built on it has its own, and the rest of its parent's"
         (= ["two" "two"] [(say (f3 "135")) (say (f3 "2345"))]))
  (check "F3 and F4 alone are the headings either way"
         (= [:cursor/previous-heading :cursor/next-heading] [(keymap/global [:key :f3]) (keymap/global [:key :f4])]))
  (check "F4 with a letter is free" (= "f4+o is not bound" (say {:kind :key :name :f4 :space false :dots (d "135")}))))

(finish)
