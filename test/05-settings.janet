# test/05-settings.janet - tests: settings, formats and views, wrapping,
# translation engines, Customise, startup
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

# Tests: settings, source formats and views, layout and wrapping, translation engines, typed settings, prompt widgets, Customise, startup from ~/.dot.d.

(import spork/sh)
(import ../dot/cells)
(import ../dot/keys)
(import ../dot/display)
(import ../dot/buffer :as b)
(import ../dot/render :as r)
(import ../dot/commands :as e)
(import ../dot/tables)
(import ../dot/formats :as f)
(import ../dot/customise)
(import ../dot/janet :as jm)
(import ../dot/files :as fm)
(import ../dot/archives :as ar)
(import ../dot/document :as doc)
(import ../dot/places :as pl)
(import ../dot/writing :as w)
(import ../dot/shell)
(import ../dot/mail)
(import ../dot/json)
(import ../dot/settings :as s)
(import ../dot/config)
(import ../dot/native :as n)
(use ./helpers)

(print "-- settings")

(let [buf (b/new :text "x")]
  (check "a setting starts at its default"
         (and (= :park (e/setting buf :route-style)) (= "default" (e/setting-source buf :route-style))))
  (e/set-global :route-style :expand)
  (check "global overrides the default" (= "global" (e/setting-source buf :route-style)))
  (e/set-for-mode :text :route-style :park)
  (check "the major mode overrides global" (= "text mode" (e/setting-source buf :route-style)))
  (put e/minor-mode-settings :wide @{:route-style :expand})
  (array/push (buf :minor-modes) :wide)
  (check "a minor mode overrides the major mode"
         (and (= :expand (e/setting buf :route-style)) (= "wide mode" (e/setting-source buf :route-style))))
  (e/set-local buf :route-style :park)
  (check "the buffer's own value wins" (= "buffer" (e/setting-source buf :route-style)))
  (e/kill-local buf :route-style)
  (check "and can be dropped again" (= "wide mode" (e/setting-source buf :route-style)))
  (check "bad values are refused" (not (first (protect (e/set-local buf :route-style :sideways)))))
  (put e/global :route-style nil)
  (put e/mode-settings :text nil)
  (put e/minor-mode-settings :wide nil))

(clean-setdir)
(os/mkdir setdir) (os/mkdir (string setdir "/sub"))
(e/define-setting :secret-thing 1 "A test setting files may not set." :check number?)

(spit (string setdir "/.dot") "{:route-style :expand :region-style :mark :secret-thing 5}")
(spit (string setdir "/sub/.dot") "{:region-style :block :modes {:janet {:route-style :park}}}")
(spit (string setdir "/sub/notes.txt") "# dot: {:status-side :left}\nhello")
(spit (string setdir "/sub/code.janet") "(print 1)")
(spit (string setdir "/sub/song.brl") "⠓⠊")
(spit (string setdir "/sub/song.brl.dot") "{:status-side :left :route-style (os/exit 1)}")

(let [buf (b/load-file (string setdir "/sub/notes.txt"))]
  (check "folder settings apply" (= :expand (e/setting buf :route-style)))
  (check "the nearest folder wins" (and (= :block (e/setting buf :region-style))
                                       (= "folder" (e/setting-source buf :region-style))))
  (check "a dot: line in the file sets file settings"
         (and (= :left (e/setting buf :status-side)) (= "file" (e/setting-source buf :status-side))))
  (check "unsafe settings in files are ignored and reported"
         (and (= 1 (e/setting buf :secret-thing))
              (string/find "secret-thing" (string/join (buf :settings-problems) " ")))))

(let [buf (b/load-file (string setdir "/sub/code.janet"))]
  (check "folder settings can be per mode" (= :park (e/setting buf :route-style))))

(let [buf (b/load-file (string setdir "/sub/song.brl"))]
  (check "a braille file takes settings from a sidecar"
         (and (= :braille (b/source-format buf)) (= :left (e/setting buf :status-side))))
  (check "code in settings files is never run, only refused as a bad value"
         (and (= :expand (e/setting buf :route-style))
              (string/find "route-style" (string/join (buf :settings-problems) " ")))))

(spit (string setdir "/sub/page.txt") "<!-- dot: {:mode :janet} -->\n(+ 1 2)")
(let [buf (b/load-file (string setdir "/sub/page.txt"))]
  (check "a file can choose its major mode" (= :janet (buf :mode))))
(clean-setdir)
(put e/all-settings :secret-thing nil)

(let [ed (editor-with "abc")]
  (send ed (chord "125") (typed "1236") ;(type-braille "⠗⠕⠥⠞") (chord "45") (typed "8"))
  (check "spc+h v describes a setting, completing its name"
         (and (string/has-prefix? "route-style: :park\nfrom: default" (text-of ed))
              (string/find "contraction" (text-of ed)))))

(let [ed (editor-with "abc")]
  (def code |(get (n/louis-translate "en-us-comp8-ext.utb" $) :braille))
  (send ed (chord "1346") ;(type-braille (code "change-setting")) (typed "8")
        ;(type-braille (code "status-cells")) (typed "8") ;(type-braille (code "[:modified]")) (typed "8"))
  (check "change-setting sets a value for this buffer"
         (and (deep= [:modified] (e/setting (e/current ed) :status-cells))
              (= "buffer" (e/setting-source (e/current ed) :status-cells))))
  (send ed (chord "1346") ;(type-braille "⠅⠊⠇⠇⠤⠇") (chord "45") (typed "8")
        ;(type-braille (code "status-cells")) (typed "8"))
  (check "kill-local-setting drops it" (= "default" (e/setting-source (e/current ed) :status-cells)))
  (send ed (chord "136") (chord "12") (typed "1235"))
  (check "spc+u before a toggle sets it for every buffer"
         (and (= :expand (e/setting (b/new) :route-style))
              (= "global" (e/setting-source (e/current ed) :route-style))))
  (put e/global :route-style nil)
  (send ed (chord "12") (typed "1235"))
  (check "without it, just this buffer" (and (= "buffer" (e/setting-source (e/current ed) :route-style))
                                            (= :park (e/setting (b/new) :route-style))))
  (send ed (chord "1346") ;(type-braille "⠇⠊⠎⠞⠤⠎⠑⠞⠞⠊⠝⠛⠎") (typed "8"))
  (check "list-settings lists them with where each comes from"
         (string/find "route-style :expand, buffer" (text-of ed))))

(print "-- source formats and views")

(let [ed (editor-with "⠮⠀⠅⠀⠷⠀⠺⠕⠗⠇⠙" :kind :braille)]
  (check "a braille buffer shows its braille" (string/has-prefix? "⠮⠀⠅⠀⠷" (line-shown ed)))
  (send ed (chord "12") (typed "1236"))
  (put ed :message nil) (e/redraw ed)
  (check "spc+b v shows its print, back-translated, in computer braille"
         (string/has-prefix? "⠞⠓⠑⠀⠅⠝⠕⠺⠇⠑⠙⠛⠑⠀⠕⠋⠀⠺⠕⠗⠇⠙" (line-shown ed)))
  (send ed (route 8))
  (check "routing in the print view lands on the braille cell it came from"
         (= 2 ((e/current ed) :col)))
  (check "and the cursor shows on the print word"
         (= cells/dots-7-8 (band 0xC0 (in ((ed :frame) :dots) 4))))
  (send ed (typed "1"))
  (check "derived print can't be typed into"
         (and (= "⠮⠀⠅⠀⠷⠀⠺⠕⠗⠇⠙" (text-of ed)) (string/find "spc+b v" (get-in ed [:message :text]))))
  (send ed (chord "123") (chord "234") ;(type-braille "⠺⠕⠗"))
  (check "isearch in the print view searches the print"
         (deep= [0 6] (b/point (e/current ed))))
  (send ed (typed "8") (chord "12") (typed "1236"))
  (put ed :message nil) (e/redraw ed)
  (check "and spc+b v goes back to braille" (string/has-prefix? "⠮⠀⠅⠀⠷" (line-shown ed))))

(let [ed (editor-with "Hi")]
  (send ed (chord "12") (typed "1236"))
  (put ed :message nil) (e/redraw ed)
  (send ed (chord "456"))
  (check "a print buffer's print view shows the exact text in computer braille"
         (string/has-prefix? "⡓⠊" (braille-of (frame-dots ed))))
  (send ed ;(type-braille "⠠⠀⠲⠆⠮"))
  (check "and takes typing in computer braille, a character per cell" (= "Hi, 42!" (text-of ed)))
  (send ed (typed "7"))
  (check "with dot 7 still backspace" (= "Hi, 42" (text-of ed))))

(let [dir (string (os/getenv "TMPDIR" "/tmp") "/dot-formats")]
  (os/mkdir dir)
  (spit (string dir "/.dot") "{:source-format :braille}")
  (spit (string dir "/plain.txt") "hello")
  (def buf (b/load-file (string dir "/plain.txt")))
  (check "folder settings can choose the source format" (= :braille (b/source-format buf)))
  (os/rm (string dir "/plain.txt")) (os/rm (string dir "/.dot")) (os/rmdir dir))

(let [ed (editor-with "abc")]
  (f/define :shout
    {:canonical :print :default-view :braille
     :views @{:braille {:render (fn [buf text cursor]
                                  (f/translate "en-ueb-g1.ctb" (string/ascii-upper text)))
                        :input :code :search :print}}})
  (e/set-local (e/current ed) :source-format :shout)
  (e/redraw ed)
  (check "new source formats can be defined" (string/has-prefix? "⠠⠠⠁⠃⠉" (line-shown ed)))
  (put f/formats :shout nil))

(print "-- layout and wrapping")

# Words that don't contract, so a line of print is a line of cells.


(let [buf (b/new :text prose)]
  (e/set-local buf :wrap :lines)
  (def lw (display-widths buf 40))
  (check "keeping lines gives long, short, long, short" (deep= @[40 11 40 11 40 11 40 11] lw))
  (e/set-local buf :wrap :reflow)
  (def rw (display-widths buf 40))
  (check "reflowing fills every display line but the last"
         (and (all |(>= $ 36) (slice rw 0 -2)) (< (length rw) (length lw)))))

(let [ed (editor-with "one two\nthree four" :width 40)]
  (check "a paragraph shows as one display line" (string/has-prefix? "⠐⠕⠀⠞⠺⠕⠀⠹⠗⠑⠑⠀⠋⠳⠗" (line-shown ed)))
  (send ed (route 8))
  (check "routing into the second line of text lands there" (deep= [1 2] (b/point (e/current ed))))
  (send ed (chord "123456") (route 0 true) (route 12))
  (e/redraw ed)
  (check "the region runs across the joined lines"
         (and (= cells/dots-7-8 (band 0xC0 (in ((ed :frame) :dots) 0)))
              (= cells/dots-7-8 (band 0xC0 (in ((ed :frame) :dots) 10))))))

(let [ed (editor-with (string prose "\n\nend") :width 40)]
  (send ed (chord "4"))
  (check "spc+4 moves by display line when reflowing"
         (let [[l c] (b/point (e/current ed))] (and (= 0 l) (> c 30))))
  (send ed (chord "12") (typed "2456"))
  (put ed :message nil)
  (send ed (chord "123") (chord "4"))
  (check "spc+b w keeps lines instead; spc+4 then moves by line of text"
         (deep= [1 0] (b/point (e/current ed))))
  (send ed {:kind :key :name :thumb-next :space false :dots 0})
  (check "the thumb keys still move by display line" (deep= [1 40] (b/point (e/current ed)))))

(let [ed (editor-with "(defn f []\n  1)" :mode :janet)]
  (check "Janet buffers keep their lines" (= :lines (r/wrap-mode (e/current ed)))))

(let [ed (editor-with "⠁⠃\n⠉⠙" :kind :braille)]
  (check "braille keeps its lines by default" (= :lines (r/wrap-mode (e/current ed)))))

(print "-- translation engines")

(let [ed (editor-with "Café, 42% understanding.")]
  (e/set-local (e/current ed) :route-style :expand)
  (b/goto (e/current ed) [0 7])
  (e/redraw ed)
  (check "expand writes the word uncontracted with liblouis too, not computer braille"
         (string/has-prefix? "⠠⠉⠁⠋⠘⠌⠑⠂⠀⠼⠙⠃⠨⠴⠀⠐⠥⠌⠯⠬⠲" (line-shown ed))))

(check "a paragraph splits into sentences for translation"
       (= 3 (length (r/sentence-units (n/utf8-decode "One. Two? THREE. FOUR. Five.")))))
(check "but not inside a capitals passage"
       (deep= @[[0 10] [10 28]] (r/sentence-units (n/utf8-decode "It ended. THE END. BOOK TWO."))))

(if (nil? n/engine)
  (print "     (janet-braille isn't installed: skipping its checks)")
  (do
    (let [ed (editor-with "the knowledge of the world")]
      (e/set-local (e/current ed) :output-table "g3m.janet")
      (b/goto (e/current ed) [0 26])
      (e/redraw ed)
      (check "a .janet table translates with janet-braille" (string/has-prefix? "⠮⠐⠅⠀⠷⠮⠸⠺" (line-shown ed)))
      (e/set-local (e/current ed) :output-table "ueb-g2.janet")
      (e/redraw ed)
      (check "and UEB through it matches liblouis" (string/has-prefix? "⠮⠀⠅⠀⠷⠀⠮⠀⠸⠺" (line-shown ed)))
      (check "its tables are offered for completion"
             (find |(string/has-suffix? "/g3m.janet" $) (n/louis-list-tables)))
      (send ed (chord "12") (typed "2345") (typed "1") (typed "13456")
            ;(type-braille "⠺⠕⠗⠙⠀⠭⠀⠂") (typed "8"))
      (check "liblouis rules aren't added for a janet-braille table"
             (string/find "table file itself" (get-in ed [:message :text]))))
    (let [ed (editor-with "⠮⠐⠅" :kind :braille)]
      (e/set-local (e/current ed) :input-table "g3m.janet")
      (send ed (chord "12") (typed "1236"))
      (put ed :message nil) (e/redraw ed)
      (check "a braille buffer's print view reads back through janet-braille (G3M by search)"
             (string/has-prefix? "⠞⠓⠑⠀⠅⠝⠕⠺⠇⠑⠙⠛⠑" (line-shown ed))))))

(print "-- typed settings")

(check "settings check their type" (not (first (protect (e/set-global :region-style :sideways)))))
(check "nullable settings take nil" (do (e/set-global :mark-blink nil) true))
(check "values read as words" (= "modified, time" (e/value-text [:modified :time])))
(check "settings sit in nested groups"
       (let [[gs ss] (e/group-members :display)]
         (and (index-of :status gs) (index-of :wrap ss) (index-of :status-side (last (e/group-members :status))))))
(table/clear e/global)

(print "-- prompt widgets")


(let [ed (editor-with "")]
  (def result (run-in-command ed |(e/read-field ed "name:" :initial "abc" :history :test)))
  (send ed (typed "7") (typed "1245") (typed "8"))
  (check "an edit field starts from its value" (= "abg" (result)))
  (def r2 (run-in-command ed |(e/read-field ed "name:" :history :test)))
  (send ed (chord "1") (typed "8"))
  (check "spc+1 brings back the last answer" (= "abg" (r2))))

(let [ed (editor-with "")]
  (def result (run-in-command ed |(e/choose ed "salad" [{:text "dressing" :selectable false} :crisp :tired :glutinous])))
  (e/redraw ed)
  (check "a menu starts on its first selectable line" (string/has-prefix? "⠉⠗⠊⠎⠏" (braille-of (last ((ed :display) :frames)))))
  (send ed (chord "4") (typed "8"))
  (check "spc+4 moves, return picks" (= :tired (result)))
  (def r2 (run-in-command ed |(e/choose ed "salad" [:crisp :tired :glutinous])))
  (send ed (typed "1245") (typed "8"))
  (check "a typed letter jumps to the line starting with it" (= :glutinous (r2)))
  (def r3 (run-in-command ed |(e/choose-many ed "cells" [:modified :region :time] :chosen [:time])))
  (send ed (typed "8") (chord "4") (chord "4") (typed "8") (chord "8"))
  (check "a multi-select menu ticks with dot 8, finishes with spc+8" (deep= [:modified] (r3))))

(print "-- Customise")

(clean-custom)
(os/setenv "DOT_HOME" custom-home)

(let [ed (editor-with "")]
  (send ed (chord "1346") ;(type-braille "⠉⠥⠎⠞⠕⠍⠊⠎⠑") (typed "8"))
  (check "Customise opens on the top groups"
         (and (= "customise" ((e/current ed) :name))
              (string/has-prefix? "save for future sessions: nothing to save\nbraille: group\ndisplay: group" (text-of ed))))
  (send ed (chord "4") (chord "4") (typed "8"))
  (check "return opens a group" (string/find "region style: block" (text-of ed)))
  (b/goto (e/current ed) [(index-of "region style: block" (string/split "\n" (text-of ed))) 0])
  (send ed (typed "8"))
  (check "dot 8 cycles a choice of a few states"
         (and (= :mark (e/setting nil :region-style)) (string/find "region style: mark" (text-of ed))))
  (b/goto (e/current ed) [(index-of "mark blink: none" (string/split "\n" (text-of ed))) 0])
  (send ed (typed "8") ;(type-braille "⠼⠃") (typed "8"))
  (check "a number gets an edit field after the colon" (= 2 (e/setting nil :mark-blink)))
  (b/goto (e/current ed) [0 0])
  (send ed (typed "8"))
  (b/goto (e/current ed) [(index-of "status cells: none" (string/split "\n" (text-of ed))) 0])
  (send ed (typed "8") (typed "8") (chord "4") (typed "8") (chord "8"))
  (check "a set gets a menu with ticks" (deep= [:modified :region] (e/setting nil :status-cells)))
  (send ed (chord "123456"))
  (check "spc+123456 goes up a group" (string/find "status: group" (text-of ed)))
  (send ed (chord "123456"))
  (check "and up to the top, which counts the unsaved changes"
         (string/has-prefix? "save for future sessions: 3 changes" (text-of ed)))
  (send ed (chord "123456"))
  (check "leaving asks whether to save" (not (nil? (ed :waiting))))
  (send ed (typed "13456"))
  (def saved (parse (slurp (config/custom-file))))
  (check "and saves to custom.janet, as data"
         (and (= :mark (saved :region-style)) (= 2 (saved :mark-blink))
              (deep= [:modified :region] (saved :status-cells)))))

(let [ed (editor-with "")]
  (e/defsetting salad-preference :crisp "How you like your salad."
    :type :choice :choices [:crisp :tired :glutinous] :group :display)
  (e/defsetting dressing :oil "Dressing." :type :choice :choices [:oil :vinegar :mayo :none-at-all :tahini])
  (send ed (chord "1346") ;(type-braille "⠉⠥⠎⠞⠕⠍⠊⠎⠑") (typed "8") (chord "4") (chord "4") (typed "8"))
  (b/goto (e/current ed) [(index-of "salad preference: crisp" (string/split "\n" (text-of ed))) 0])
  (send ed (typed "8") (typed "8"))
  (check "salad preference cycles crisp, tired, glutinous" (= :glutinous (e/setting nil :salad-preference)))
  (send ed (chord "123456"))
  (b/goto (e/current ed) [(index-of "dressing: oil" (string/split "\n" (text-of ed))) 0])
  (send ed (typed "8"))
  (check "a choice of many opens a menu instead" (not (nil? (ed :waiting))))
  (send ed (chord "4") (chord "4") (typed "8"))
  (check "which picks from it" (= :mayo (e/setting nil :dressing)))
  (put e/all-settings :salad-preference nil) (put e/all-settings :dressing nil)
  (table/clear config/customised))
(table/clear e/global)

(print "-- startup from ~/.dot.d")

(os/mkdir (string custom-home "/apps"))
(spit (config/custom-file) "{:wrap :lines :not-a-setting 3}")
(spit (string custom-home "/apps/salad.janet")
      "(defcommand salad \"Salad.\" [ed] (message ed \"salad\"))\n(register-application \"salad\" :salad)")
(spit (config/init-file) "(set-global :status-side :left)\n(error \"oops\")")
(let [problems (config/start)]
  (check "custom.janet applies first" (= :lines (e/setting nil :wrap)))
  (check "apps load and can join the menu" (find |(= ($ :name) "salad") e/applications))
  (check "init.janet runs, with the last word" (= :left (e/setting nil :status-side)))
  (check "problems are reported, not fatal" (find |(string/find "oops" $) problems))
  # A setting nothing has declared may belong to an app not loaded yet.
  (check "a value for a setting not declared yet waits for it"
         (= 3 (config/waiting :not-a-setting)))
  (config/save-custom)
  (check "and is saved again meanwhile" (string/find ":not-a-setting 3" (slurp (config/custom-file))))
  (e/define-setting :not-a-setting 1 "For the test." :type :number)
  (check "declaring it applies the value"
         (and (= 3 (e/setting nil :not-a-setting)) (nil? (config/waiting :not-a-setting))))
  (put e/all-settings :not-a-setting nil)
  (put config/customised :not-a-setting nil))

# set-global for a setting nothing has declared yet.
(check "without :declare, an undeclared setting is an error"
       (not (first (protect (e/set-global :ahead-plain 1)))))
(e/set-global :ahead-number 5 :declare)
(check "with :declare, it isn't declared by that" (nil? (e/all-settings :ahead-number)))
(e/define-setting :ahead-number 1 "For the test." :type :number)
(check "declaring it applies the value" (= 5 (e/setting nil :ahead-number)))
(e/set-global :ahead-number 6 :declare)
(check ":declare on a declared setting sets it" (= 6 (e/setting nil :ahead-number)))
(check "and still checks it" (not (first (protect (e/set-global :ahead-number "x" :declare)))))
(e/set-global :ahead-bad "x" :declare)
(e/define-setting :ahead-bad 1 "For the test." :type :number)
(check "a value the setting can't take is dropped" (= 1 (e/setting nil :ahead-bad)))
(put config/waiting :ahead-saved 2)
(e/set-global :ahead-saved 3 :declare)
(e/define-setting :ahead-saved 1 "For the test." :type :number)
(check "it beats a value saved in custom.janet" (= 3 (e/setting nil :ahead-saved)))
(each k [:ahead-number :ahead-bad :ahead-saved]
  (put e/all-settings k nil)
  (put e/global k nil)
  (put config/customised k nil))

# Settings saved under their names from before they were named by module.
(spit (config/custom-file) "{:document-table \"en-us-g2.ctb\" :places-kept 50}")
(config/load-custom)
(check "a custom.janet with the old setting names is read as the new"
       (and (= "en-us-g2.ctb" (e/setting nil :document/table)) (= 50 (e/setting nil :places/limit))))
(config/save-custom)
(check "and saved with the new" (string/find ":document/table" (slurp (config/custom-file))))
(each k [:document/table :places/limit] (put e/global k nil) (put config/customised k nil))
(os/rm (config/custom-file))

# Modules that load when first used: found, read once, loaded when used.
(let [dir (string custom-home "/autoload")
      ed (editor-with "")]
  (os/mkdir dir)
  (spit (string dir "/soup.janet")
        (string "(defsetting soup/salt 1 \"Salt.\" :type :number)\n"
                "(defcommand soup/make \"Make soup.\" [ed (n :number \"bowls\")] (message ed (string \"soup \" n)))\n"
                "(defcommand soup/stir \"Stir.\" [ed] (message ed \"stirred\"))\n"
                "(defmode soup \"Soup notes.\" :parent :text :settings {:wrap :lines} :files [\".soup\"])\n"
                "(defmode stew \"Stew.\" :parent :list :files [\".stew\"]\n"
                "  :open (fn [ed path] (list-buffer ed \"stew\" [path] string (fn [ed it] nil))))\n"
                "(register-application \"soup\" :soup/make)\n"))
  (spit (string dir "/broth.janet") "(error \"burnt\")\n")
  (def problems (e/index-modules))
  (check "a lazy module's commands are known without loading it"
         (and (= "soup" (get-in e/commands [:soup/make :autoload]))
              (= "Make soup." (get-in e/commands [:soup/make :doc]))
              (nil? (e/modes :soup)) (nil? (e/all-settings :soup/salt))
              (find |(= ($ :name) "soup") e/applications)))
  (check "its file patterns are in auto-modes" (= :soup (b/mode-for-file "/x/pea.soup")))
  (check "what was found is kept" (string/find ":soup/make" (slurp (string custom-home "/cache/lazy.jdn"))))
  (check "a module that can't be read is a problem, not a crash"
         (find |(and (string/find "broth couldn't be read" $) (string/find "burnt" $)) problems))
  (e/call-command ed :soup/make 2)
  (check "running a command loads the module and runs the real one, with its arguments"
         (and (= "soup 2" (get-in ed [:message :text])) (e/modes :soup) (e/all-settings :soup/salt)
              (nil? (get-in e/commands [:soup/make :autoload]))))
  (check "the module loads once" (true? (e/autoloads "soup")))
  (check "a command in a module that couldn't be read still tries it"
         (string/find "couldn't load broth" (string (try (e/call-command ed :broth/boil) ([err] err)))))
  # By file. (Forgetting it was loaded, so that it loads again.)
  (defn unload-soup []
    (put e/autoloads "soup" false)
    (put module/cache (string dir "/soup.janet") nil)
    (each m [:soup :stew] (put e/modes m nil)))
  (unload-soup)
  (spit (string custom-home "/pea.soup") "peas\n")
  (e/visit ed (string custom-home "/pea.soup"))
  (check "opening a file its mode claims loads it"
         (and (= :soup ((e/current ed) :mode)) (= :lines (r/wrap-mode (e/current ed)))))
  (unload-soup)
  (e/visit ed (string custom-home "/beef.stew"))
  (check "and a mode with :open shows such files its own way" (= "stew" ((e/current ed) :name)))
  # A module that changes is read again.
  (spit (string dir "/broth.janet") "(defcommand broth/boil \"Boil it.\" [ed] (message ed \"boiling\"))\n")
  (check "a changed module is read again" (empty? (e/index-modules)))
  (e/call-command ed :broth/boil)
  (check "and its commands run" (= "boiling" (get-in ed [:message :text])))
  (each c [:soup/make :soup/stir :broth/boil :soup-mode :stew-mode] (put e/commands c nil))
  (each m [:soup :stew] (put e/modes m nil) (put e/mode-keymaps m nil) (put e/mode-autoloads m nil))
  (each g [".soup" ".stew"] (put b/auto-modes g nil))
  (each a ["soup" "broth"] (put e/autoloads a nil))
  (put e/all-settings :soup/salt nil)
  (array/remove e/applications (find-index |(= ($ :name) "soup") e/applications))
  (sh/rm dir)
  (sh/rm (string custom-home "/cache"))
  (each f ["pea.soup" "beef.stew"] (when (os/stat (string custom-home "/" f)) (os/rm (string custom-home "/" f)))))

# Your modules are modules of their own, and can import Dot's and each other.
(let [dir (string custom-home "/autoload")
      ed (editor-with "")]
  (os/mkdir dir)
  (spit (string dir "/pot.janet")
        (string "(import dot/buffer :as b)\n"
                "(defn- secret [] 42)\n"
                "(defn boil [] (secret))\n"
                "(def same-buffer (= b/goto (get-in (curenv) ['buffer/goto :value])))\n"
                "(defcommand pot/fill \"Fill the pot.\" [ed] (message ed \"filled\"))\n"
                "(defmode pot \"A pot.\" :parent :text :files [\".pot\"])\n"
                "(register-application \"pot\" :pot/fill)\n"))
  (spit (string dir "/kettle.janet")
        (string "(import pot)\n"
                "(defn whistle [] (pot/boil))\n"
                "(defcommand kettle/boil \"Boil the kettle.\" [ed] (message ed (string \"boiled \" (whistle))))\n"))
  (def problems (e/index-modules))
  (check "a module that imports another is read without trouble" (empty? problems))
  (check "and the other's commands, modes and menu entries stay the other's"
         (and (= "pot" (get-in e/commands [:pot/fill :autoload]))
              (= "kettle" (get-in e/commands [:kettle/boil :autoload]))
              (= "pot" (e/mode-autoloads :pot))))
  (e/call-command ed :kettle/boil)
  (check "running its command loads both, the one importing the other by name"
         (and (= "boiled 42" (get-in ed [:message :text])) (true? (e/autoloads "kettle"))))
  (e/load-module "pot")
  (def pot (module/cache (string dir "/pot.janet")))
  (check "an import of the same module is the same module" (= pot (get (require "pot") :env pot)))
  (check "dot/buffer is the buffer module Dot itself uses"
         (get-in pot ['same-buffer :value]))
  (check "a module's private names stay its own"
         (and (nil? (get e/eval-env 'secret)) (nil? (get e/eval-env 'boil))))
  (check "its public ones are there for evaluated code, by module"
         (and (get e/eval-env 'pot/boil) (get e/eval-env 'kettle/whistle)))
  (each c [:pot/fill :kettle/boil :pot-mode] (put e/commands c nil))
  (put e/modes :pot nil) (put e/mode-keymaps :pot nil) (put e/mode-autoloads :pot nil)
  (put b/auto-modes ".pot" nil)
  (each a ["pot" "kettle"] (put e/autoloads a nil) (put module/cache (string dir "/" a ".janet") nil))
  (each s ['pot/boil 'pot/same-buffer 'kettle/whistle] (put e/eval-env s nil))
  (when-let [i (find-index |(= ($ :name) "pot") e/applications)] (array/remove e/applications i))
  (sh/rm dir)
  (sh/rm (string custom-home "/cache")))

# Dot itself starts without mail or Claude, and loads each when asked.
(let [script (string "(import ./dot/startup) (import ./dot/commands :as e)"
                     "(assert (deep= @[\"backgammon\" \"bluetooth\" \"chess\" \"claude\" \"codebreaker\" \"fourfall\" \"gutenberg\" \"mail\" \"manuals\" \"stopwatch\" \"tags\" \"web\" \"wifi\"] (map |($ :name) (e/lazy-modules))))"
                     "(assert (empty? (e/index-modules)))"
                     "(assert (nil? (e/modes :claude))) (assert (nil? (e/modes :mail)))"
                     "(assert (get-in e/commands [:claude/open :autoload]))"
                     "(assert (find |(= ($ :name) \"mail\") e/applications))"
                     "(e/command-entry :claude/open) (e/ensure-mode :mail-compose)"
                     "(assert (e/modes :claude)) (assert (e/modes :mail))"
                     "(assert (nil? (get-in e/commands [:mail/open :autoload])))"
                     "(assert (deep= @[\"backgammon\" \"bluetooth\" \"chess\" \"codebreaker\" \"fourfall\" \"gutenberg\" \"manuals\" \"stopwatch\" \"tags\" \"web\" \"wifi\"] (map |($ :name) (e/lazy-modules))))"
                     "(print \"lazy ok\")")
      out (sh/exec-slurp "janet" "-e" script)]
  (check "mail and Claude are found, and load when first used, into the same Dot" (string/find "lazy ok" out))
  (when (os/stat (string custom-home "/cache")) (sh/rm (string custom-home "/cache"))))
(os/setenv "DOT_HOME" test-home)
(table/clear e/global)
(table/clear config/customised)
(put e/applications (find-index |(= ($ :name) "salad") e/applications) nil)
(array/remove e/applications (dec (length e/applications)))
(clean-custom)

# translate-notes-buffer?: the notes buffer is print, or braille only.
(let [ed (editor-with "a")]
  (def notes (e/notes-buffer))
  (check "the notes buffer is print by default"
         (and (= :text (notes :mode)) (not (f/braille-canonical? notes))))
  (e/set-global :translate-notes-buffer? false)
  (e/remove-buffer ed (e/current ed))
  (def after (e/current ed))
  (check "with translate-notes-buffer? off, closing the last buffer gives braille notes"
         (and (= "notes" (after :name)) (= :braille (after :mode)) (f/braille-canonical? after)))
  (send ed (chord "1346") ;(type-braille "⠞⠑⠭⠞⠤⠍⠕⠙⠑") (typed "8"))
  (check "text-mode makes the empty braille notes print"
         (and (= :text (after :mode)) (not (f/braille-canonical? after))))
  (send ed ;(type-braille "⠮⠀"))
  (check "so what's typed is translated" (= "the " (text-of ed)))
  (put e/global :translate-notes-buffer? nil))

# On/off settings end in ?; their old names still work wherever they're named.
(let [buf (b/new :text "x")]
  (e/set-global :cursor-blink false)
  (check "an on/off setting's old name sets it" (= false (e/setting nil :cursor-blink?)))
  (check "and reads it" (= false (e/setting nil :cursor-blink)))
  (e/set-local buf :split-sequences false)
  (check "for a buffer too" (= false (e/setting buf :split-sequences?)))
  (def dir (string (os/getenv "TMPDIR" "/tmp") "/dot-old-names"))
  (sh/rm dir)
  (os/mkdir dir)
  (spit (string dir "/.dot") "{:split-sequences false}")
  (spit (string dir "/a.txt") "salad")
  (def fbuf (b/new :text "salad"))
  (e/load-file-settings fbuf (string dir "/a.txt") "salad")
  (check "and in a folder's settings" (= false (e/setting fbuf :split-sequences?)))
  (sh/rm dir)
  (put e/global :cursor-blink? nil))

(finish)
