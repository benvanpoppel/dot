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
(import ../dot/key)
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

# Settings declared here keep the names given.
(setdyn :dot/name-prefix false)
(use ./helpers)

(print "-- settings")

(let [buf (buffer/make :text "x")]
  (check "a setting starts at its default"
         (and (= :park (settings/setting buf :route-style)) (= "default" (settings/setting-source buf :route-style))))
  (settings/set-global :route-style :expand)
  (check "global overrides the default" (= "global" (settings/setting-source buf :route-style)))
  (settings/set-for-mode :text :route-style :park)
  (check "the major mode overrides global" (= "text mode" (settings/setting-source buf :route-style)))
  (put settings/minor-mode-settings :wide @{:route-style :expand})
  (array/push (buf :minor-modes) :wide)
  (check "a minor mode overrides the major mode"
         (and (= :expand (settings/setting buf :route-style)) (= "wide mode" (settings/setting-source buf :route-style))))
  (settings/set-local buf :route-style :park)
  (check "the buffer's own value wins" (= "buffer" (settings/setting-source buf :route-style)))
  (settings/kill-local buf :route-style)
  (check "and can be dropped again" (= "wide mode" (settings/setting-source buf :route-style)))
  (check "bad values are refused" (not (first (protect (settings/set-local buf :route-style :sideways)))))
  (put settings/global :route-style nil)
  (put settings/mode-settings :text nil)
  (put settings/minor-mode-settings :wide nil))

(clean-setdir)
(os/mkdir setdir) (os/mkdir (string setdir "/sub"))
(settings/define-setting :secret-thing 1 "A test setting files may not set." :check number?)

(spit (string setdir "/.dot") "{:route-style :expand :region-style :mark :secret-thing 5}")
(spit (string setdir "/sub/.dot") "{:region-style :block :modes {:janet {:route-style :park}}}")
(spit (string setdir "/sub/notes.txt") "# dot: {:status-side :left}\nhello")
(spit (string setdir "/sub/code.janet") "(print 1)")
(spit (string setdir "/sub/song.brl") "⠓⠊")
(spit (string setdir "/sub/song.brl.dot") "{:status-side :left :route-style (os/exit 1)}")

(let [buf (buffer/load-file (string setdir "/sub/notes.txt"))]
  (check "folder settings apply" (= :expand (settings/setting buf :route-style)))
  (check "the nearest folder wins" (and (= :block (settings/setting buf :region-style))
                                       (= "folder" (settings/setting-source buf :region-style))))
  (check "a dot: line in the file sets file settings"
         (and (= :left (settings/setting buf :status-side)) (= "file" (settings/setting-source buf :status-side))))
  (check "unsafe settings in files are ignored and reported"
         (and (= 1 (settings/setting buf :secret-thing))
              (string/find "secret-thing" (string/join (buf :settings-problems) " ")))))

(let [buf (buffer/load-file (string setdir "/sub/code.janet"))]
  (check "folder settings can be per mode" (= :park (settings/setting buf :route-style))))

(let [buf (buffer/load-file (string setdir "/sub/song.brl"))]
  (check "a braille file takes settings from a sidecar"
         (and (= :braille (buffer/source-format buf)) (= :left (settings/setting buf :status-side))))
  (check "code in settings files is never run, only refused as a bad value"
         (and (= :expand (settings/setting buf :route-style))
              (string/find "route-style" (string/join (buf :settings-problems) " ")))))

(spit (string setdir "/sub/page.txt") "<!-- dot: {:mode :janet} -->\n(+ 1 2)")
(let [buf (buffer/load-file (string setdir "/sub/page.txt"))]
  (check "a file can choose its major mode" (= :janet (buf :mode))))
(clean-setdir)
(put settings/all-settings :secret-thing nil)

(let [ed (editor-with "abc")]
  (send (chord "125") (typed "1236") ;(type-braille "⠗⠕⠥⠞") (chord "45") (typed "8"))
  (check "spc+h v describes a setting, completing its name"
         (and (string/has-prefix? "route-style: :park\nfrom: default" (text-of))
              (string/find "contraction" (text-of)))))

(let [ed (editor-with "abc")]
  (def code |(get (native/louis-translate "en-us-comp8-ext.utb" $) :braille))
  (send (chord "1346") ;(type-braille (code "change")) (typed "8")
        ;(type-braille (code "status-cells")) (typed "8") ;(type-braille (code "[:modified]")) (typed "8"))
  (check "settings/change sets a value for this buffer"
         (and (deep= [:modified] (settings/setting (buffer/current) :status-cells))
              (= "buffer" (settings/setting-source (buffer/current) :status-cells))))
  (send (chord "1346") ;(type-braille "⠥⠝⠎⠑⠞⠤⠇") (chord "45") (typed "8")
        ;(type-braille (code "status-cells")) (typed "8"))
  (check "settings/unset-local drops it" (= "default" (settings/setting-source (buffer/current) :status-cells)))
  (send (chord "136") (chord "12") (typed "1235"))
  (check "spc+u before a toggle sets it for every buffer"
         (and (= :expand (settings/setting (buffer/make) :route-style))
              (= "global" (settings/setting-source (buffer/current) :route-style))))
  (put settings/global :route-style nil)
  (send (chord "12") (typed "1235"))
  (check "without it, just this buffer" (and (= "buffer" (settings/setting-source (buffer/current) :route-style))
                                            (= :park (settings/setting (buffer/make) :route-style))))
  (send (chord "1346") ;(type-braille "⠇⠊⠎⠞⠤⠎⠑⠞⠞⠊⠝⠛⠎") (typed "8"))
  (check "settings/list lists them with where each comes from"
         (string/find "route-style :expand, buffer" (text-of))))

(print "-- source formats and views")

(let [ed (editor-with "⠮⠀⠅⠀⠷⠀⠺⠕⠗⠇⠙" :kind :braille)]
  (check "a braille buffer shows its braille" (string/has-prefix? "⠮⠀⠅⠀⠷" (line-shown)))
  (send (chord "12") (typed "1236"))
  (put ed :message nil) (editor/redraw)
  (check "spc+b v shows its print, back-translated, in computer braille"
         (string/has-prefix? "⠞⠓⠑⠀⠅⠝⠕⠺⠇⠑⠙⠛⠑⠀⠕⠋⠀⠺⠕⠗⠇⠙" (line-shown)))
  (send (route 8))
  (check "routing in the print view lands on the braille cell it came from"
         (= 2 ((buffer/current) :col)))
  (check "and the cursor shows on the print word"
         (= cells/dots-7-8 (band 0xC0 (in ((ed :frame) :dots) 4))))
  (send (typed "1"))
  (check "derived print can't be typed into"
         (and (= "⠮⠀⠅⠀⠷⠀⠺⠕⠗⠇⠙" (text-of)) (string/find "spc+b v" (editor/message-text))))
  (send (chord "123") (chord "234") ;(type-braille "⠺⠕⠗"))
  (check "isearch in the print view searches the print"
         (deep= [0 6] (buffer/point (buffer/current))))
  (send (typed "8") (chord "12") (typed "1236"))
  (put ed :message nil) (editor/redraw)
  (check "and spc+b v goes back to braille" (string/has-prefix? "⠮⠀⠅⠀⠷" (line-shown))))

(let [ed (editor-with "Hi")]
  (send (chord "12") (typed "1236"))
  (put ed :message nil) (editor/redraw)
  (send (chord "456"))
  (check "a print buffer's print view shows the exact text in computer braille"
         (string/has-prefix? "⡓⠊" (braille-of (frame-dots))))
  (send ;(type-braille "⠠⠀⠲⠆⠮"))
  (check "and takes typing in computer braille, a character per cell" (= "Hi, 42!" (text-of)))
  (send (typed "7"))
  (check "with dot 7 still backspace" (= "Hi, 42" (text-of))))

(let [dir (string (os/getenv "TMPDIR" "/tmp") "/dot-formats")]
  (os/mkdir dir)
  (spit (string dir "/.dot") "{:source-format :braille}")
  (spit (string dir "/plain.txt") "hello")
  (def buf (buffer/load-file (string dir "/plain.txt")))
  (check "folder settings can choose the source format" (= :braille (buffer/source-format buf)))
  (os/rm (string dir "/plain.txt")) (os/rm (string dir "/.dot")) (os/rmdir dir))

(let [ed (editor-with "abc")]
  (formats/define :shout
    {:canonical :print :default-view :braille
     :views @{:braille {:render (fn [buf text cursor]
                                  (formats/translate "en-ueb-g1.ctb" (string/ascii-upper text)))
                        :input :code :search :print}}})
  (settings/set-local (buffer/current) :source-format :shout)
  (editor/redraw)
  (check "new source formats can be defined" (string/has-prefix? "⠠⠠⠁⠃⠉" (line-shown)))
  (put formats/formats :shout nil))

(print "-- layout and wrapping")

# Words that don't contract, so a line of print is a line of cells.


(let [buf (buffer/make :text prose)]
  (settings/set-local buf :wrap :lines)
  (def lw (display-widths buf 40))
  (check "keeping lines gives long, short, long, short" (deep= @[40 11 40 11 40 11 40 11] lw))
  (settings/set-local buf :wrap :reflow)
  (def rw (display-widths buf 40))
  (check "reflowing fills every display line but the last"
         (and (all |(>= $ 36) (slice rw 0 -2)) (< (length rw) (length lw)))))

(let [ed (editor-with "one two\nthree four" :width 40)]
  (check "a paragraph shows as one display line" (string/has-prefix? "⠐⠕⠀⠞⠺⠕⠀⠹⠗⠑⠑⠀⠋⠳⠗" (line-shown)))
  (send (route 8))
  (check "routing into the second line of text lands there" (deep= [1 2] (buffer/point (buffer/current))))
  (send (chord "123456") (route 0 true) (route 12))
  (editor/redraw)
  (check "the region runs across the joined lines"
         (and (= cells/dots-7-8 (band 0xC0 (in ((ed :frame) :dots) 0)))
              (= cells/dots-7-8 (band 0xC0 (in ((ed :frame) :dots) 10))))))

(let [ed (editor-with (string prose "\n\nend") :width 40)]
  (send (chord "4"))
  (check "spc+4 moves by display line when reflowing"
         (let [[l c] (buffer/point (buffer/current))] (and (= 0 l) (> c 30))))
  (send (chord "12") (typed "2456"))
  (put ed :message nil)
  (send (chord "123") (chord "4"))
  (check "spc+b w keeps lines instead; spc+4 then moves by line of text"
         (deep= [1 0] (buffer/point (buffer/current))))
  (send {:kind :key :name :thumb-next :space false :dots 0})
  (check "the thumb keys still move by display line" (deep= [1 40] (buffer/point (buffer/current)))))

(let [ed (editor-with "(defn f []\n  1)" :mode :janet)]
  (check "Janet buffers keep their lines" (= :lines (render/wrap-mode (buffer/current)))))

(let [ed (editor-with "⠁⠃\n⠉⠙" :kind :braille)]
  (check "braille keeps its lines by default" (= :lines (render/wrap-mode (buffer/current)))))

(print "-- translation engines")

(let [ed (editor-with "Café, 42% understanding.")]
  (settings/set-local (buffer/current) :route-style :expand)
  (buffer/goto (buffer/current) [0 7])
  (editor/redraw)
  (check "expand writes the word uncontracted with liblouis too, not computer braille"
         (string/has-prefix? "⠠⠉⠁⠋⠘⠌⠑⠂⠀⠼⠙⠃⠨⠴⠀⠐⠥⠌⠯⠬⠲" (line-shown))))

(check "a paragraph splits into sentences for translation"
       (= 3 (length (render/sentence-units (native/utf8-decode "One. Two? THREE. FOUR. Five.")))))
(check "but not inside a capitals passage"
       (deep= @[[0 10] [10 28]] (render/sentence-units (native/utf8-decode "It ended. THE END. BOOK TWO."))))

(if (nil? native/engine)
  (print "     (janet-braille isn't installed: skipping its checks)")
  (do
    (let [ed (editor-with "the knowledge of the world")]
      (settings/set-local (buffer/current) :output-table "g3m.janet")
      (buffer/goto (buffer/current) [0 26])
      (editor/redraw)
      (check "a .janet table translates with janet-braille" (string/has-prefix? "⠮⠐⠅⠀⠷⠮⠸⠺" (line-shown)))
      (settings/set-local (buffer/current) :output-table "ueb-g2.janet")
      (editor/redraw)
      (check "and UEB through it matches liblouis" (string/has-prefix? "⠮⠀⠅⠀⠷⠀⠮⠀⠸⠺" (line-shown)))
      (check "its tables are offered for completion"
             (find |(string/has-suffix? "/g3m.janet" $) (native/louis-list-tables)))
      (send (chord "12") (typed "2345") (typed "1") (typed "13456")
            ;(type-braille "⠺⠕⠗⠙⠀⠭⠀⠂") (typed "8"))
      (check "liblouis rules aren't added for a janet-braille table"
             (string/find "table file itself" (editor/message-text))))
    (let [ed (editor-with "⠮⠐⠅" :kind :braille)]
      (settings/set-local (buffer/current) :input-table "g3m.janet")
      (send (chord "12") (typed "1236"))
      (put ed :message nil) (editor/redraw)
      (check "a braille buffer's print view reads back through janet-braille (G3M by search)"
             (string/has-prefix? "⠞⠓⠑⠀⠅⠝⠕⠺⠇⠑⠙⠛⠑" (line-shown))))))

(print "-- typed settings")

(check "settings check their type" (not (first (protect (settings/set-global :region-style :sideways)))))
(check "nullable settings take nil" (do (settings/set-global :mark-blink nil) true))
(check "values read as words" (= "modified, time" (settings/value-text [:modified :time])))
(check "settings sit in nested groups"
       (let [[gs ss] (settings/group-members :display)]
         (and (index-of :status gs) (index-of :wrap ss) (index-of :status-side (last (settings/group-members :status))))))
(table/clear settings/global)

(print "-- prompt widgets")


(let [ed (editor-with "")]
  (def result (run-in-command |(prompts/read-field "name:" :initial "abc" :history :test)))
  (send (typed "7") (typed "1245") (typed "8"))
  (check "an edit field starts from its value" (= "abg" (result)))
  (def r2 (run-in-command |(prompts/read-field "name:" :history :test)))
  (send (chord "1") (typed "8"))
  (check "spc+1 brings back the last answer" (= "abg" (r2))))

(let [ed (editor-with "")]
  (def result (run-in-command |(prompts/choose "salad" [{:text "dressing" :selectable false} :crisp :tired :glutinous])))
  (editor/redraw)
  (check "a menu starts on its first selectable line" (string/has-prefix? "⠉⠗⠊⠎⠏" (braille-of (last ((editor/display) :frames)))))
  (send (chord "4") (typed "8"))
  (check "spc+4 moves, return picks" (= :tired (result)))
  (def r2 (run-in-command |(prompts/choose "salad" [:crisp :tired :glutinous])))
  (send (typed "1245") (typed "8"))
  (check "a typed letter jumps to the line starting with it" (= :glutinous (r2)))
  (def r3 (run-in-command |(prompts/choose-many "cells" [:modified :region :time] :chosen [:time])))
  (send (typed "8") (chord "4") (chord "4") (typed "8") (chord "8"))
  (check "a multi-select menu ticks with dot 8, finishes with spc+8" (deep= [:modified] (r3))))

(print "-- Customise")

(clean-custom)
(os/setenv "DOT_HOME" custom-home)

(let [ed (editor-with "")]
  (send (chord "1346") ;(type-braille "⠉⠥⠎⠞⠕⠍⠊⠎⠑") (typed "8"))
  (check "Customise opens on the top groups"
         (and (= "customise" ((buffer/current) :name))
              (string/has-prefix? "save for future sessions: nothing to save\nbraille: group\ndisplay: group" (text-of))))
  (send (chord "4") (chord "4") (typed "8"))
  (check "return opens a group" (string/find "region style: block" (text-of)))
  (buffer/goto (buffer/current) [(index-of "region style: block" (string/split "\n" (text-of))) 0])
  (send (typed "8"))
  (check "dot 8 cycles a choice of a few states"
         (and (= :mark (settings/setting nil :region-style)) (string/find "region style: mark" (text-of))))
  (buffer/goto (buffer/current) [(index-of "mark blink: none" (string/split "\n" (text-of))) 0])
  (send (typed "8") ;(type-braille "⠼⠃") (typed "8"))
  (check "a number gets an edit field after the colon" (= 2 (settings/setting nil :mark-blink)))
  (buffer/goto (buffer/current) [0 0])
  (send (typed "8"))
  (buffer/goto (buffer/current) [(index-of "status cells: none" (string/split "\n" (text-of))) 0])
  (send (typed "8") (typed "8") (chord "4") (typed "8") (chord "8"))
  (check "a set gets a menu with ticks" (deep= [:modified :region] (settings/setting nil :status-cells)))
  (send (chord "123456"))
  (check "spc+123456 goes up a group" (string/find "status: group" (text-of)))
  (send (chord "123456"))
  (check "and up to the top, which counts the unsaved changes"
         (string/has-prefix? "save for future sessions: 3 changes" (text-of)))
  (send (chord "123456"))
  (check "leaving asks whether to save" (not (nil? (editor/waiting))))
  (send (typed "13456"))
  (def saved (parse (slurp (config/custom-file))))
  (check "and saves to custom.janet, as data"
         (and (= :mark (saved :region-style)) (= 2 (saved :mark-blink))
              (deep= [:modified :region] (saved :status-cells)))))

(let [ed (editor-with "")]
  (defsetting salad-preference :crisp "How you like your salad."
    :type :choice :choices [:crisp :tired :glutinous] :group :display)
  (defsetting dressing :oil "Dressing." :type :choice :choices [:oil :vinegar :mayo :none-at-all :tahini])
  (send (chord "1346") ;(type-braille "⠉⠥⠎⠞⠕⠍⠊⠎⠑") (typed "8") (chord "4") (chord "4") (typed "8"))
  (buffer/goto (buffer/current) [(index-of "salad preference: crisp" (string/split "\n" (text-of))) 0])
  (send (typed "8") (typed "8"))
  (check "salad preference cycles crisp, tired, glutinous" (= :glutinous (settings/setting nil :salad-preference)))
  (send (chord "123456"))
  (buffer/goto (buffer/current) [(index-of "dressing: oil" (string/split "\n" (text-of))) 0])
  (send (typed "8"))
  (check "a choice of many opens a menu instead" (not (nil? (editor/waiting))))
  (send (chord "4") (chord "4") (typed "8"))
  (check "which picks from it" (= :mayo (settings/setting nil :dressing)))
  (put settings/all-settings :salad-preference nil) (put settings/all-settings :dressing nil)
  (table/clear config/customised))
(table/clear settings/global)

(print "-- startup from ~/.dot.d")

(os/mkdir (string custom-home "/apps"))
(spit (config/custom-file) "{:wrap :lines :not-a-setting 3}")
(spit (string custom-home "/apps/salad.janet")
      "(defcommand salad \"Salad.\" [] (message \"salad\"))\n(apps/register \"salad\" :salad)")
(spit (config/init-file) "(settings/set-global :status-side :left)\n(error \"oops\")")
(let [problems (config/start)]
  (check "custom.janet applies first" (= :lines (settings/setting nil :wrap)))
  (check "apps load and can join the menu" (find |(= ($ :name) "salad") apps/registered))
  (check "init.janet runs, with the last word" (= :left (settings/setting nil :status-side)))
  (check "problems are reported, not fatal" (find |(string/find "oops" $) problems))
  # A setting nothing has declared may belong to an app not loaded yet.
  (check "a value for a setting not declared yet waits for it"
         (= 3 (config/waiting :not-a-setting)))
  (config/save-custom)
  (check "and is saved again meanwhile" (string/find ":not-a-setting 3" (slurp (config/custom-file))))
  (settings/define-setting :not-a-setting 1 "For the test." :type :number)
  (check "declaring it applies the value"
         (and (= 3 (settings/setting nil :not-a-setting)) (nil? (config/waiting :not-a-setting))))
  (put settings/all-settings :not-a-setting nil)
  (put config/customised :not-a-setting nil))

# set-global for a setting nothing has declared yet.
(check "without :declare, an undeclared setting is an error"
       (not (first (protect (settings/set-global :ahead-plain 1)))))
(settings/set-global :ahead-number 5 :declare)
(check "with :declare, it isn't declared by that" (nil? (settings/all-settings :ahead-number)))
(settings/define-setting :ahead-number 1 "For the test." :type :number)
(check "declaring it applies the value" (= 5 (settings/setting nil :ahead-number)))
(settings/set-global :ahead-number 6 :declare)
(check ":declare on a declared setting sets it" (= 6 (settings/setting nil :ahead-number)))
(check "and still checks it" (not (first (protect (settings/set-global :ahead-number "x" :declare)))))
(settings/set-global :ahead-bad "x" :declare)
(settings/define-setting :ahead-bad 1 "For the test." :type :number)
(check "a value the setting can't take is dropped" (= 1 (settings/setting nil :ahead-bad)))
(put config/waiting :ahead-saved 2)
(settings/set-global :ahead-saved 3 :declare)
(settings/define-setting :ahead-saved 1 "For the test." :type :number)
(check "it beats a value saved in custom.janet" (= 3 (settings/setting nil :ahead-saved)))
(each k [:ahead-number :ahead-bad :ahead-saved]
  (put settings/all-settings k nil)
  (put settings/global k nil)
  (put config/customised k nil))

# Settings saved under their names from before they were named by module.
(spit (config/custom-file) "{:document-table \"en-us-g2.ctb\" :places-kept 50}")
(config/load-custom)
(check "a custom.janet with the old setting names is read as the new"
       (and (= "en-us-g2.ctb" (settings/setting nil :document/table)) (= 50 (settings/setting nil :places/limit))))
(config/save-custom)
(check "and saved with the new" (string/find ":document/table" (slurp (config/custom-file))))
(each k [:document/table :places/limit] (put settings/global k nil) (put config/customised k nil))
(os/rm (config/custom-file))

# Modules that load when first used: found, read once, loaded when used.
(let [dir (string custom-home "/autoload")
      ed (editor-with "")]
  (os/mkdir dir)
  (spit (string dir "/soup.janet")
        (string "(defsetting salt 1 \"Salt.\" :type :number)\n"
                "(defcommand make \"Make soup.\" [(n :number \"bowls\")] (message (string \"soup \" n)))\n"
                "(defcommand stir \"Stir.\" [] (message \"stirred\"))\n"
                "(defmode soup \"Soup notes.\" :parent :text :settings {:wrap :lines} :files [\".soup\"])\n"
                "(defmode stew \"Stew.\" :parent :list :files [\".stew\"]\n"
                "  :open (fn [path] (list/open \"stew\" [path] string (fn [it] nil))))\n"
                "(apps/register \"soup\" :soup/make)\n"))
  (spit (string dir "/broth.janet") "(error \"burnt\")\n")
  (def problems (modules/index))
  (check "a lazy module's commands are known without loading it"
         (and (= "soup" (get-in command/defined [:soup/make :autoload]))
              (= "Make soup." (get-in command/defined [:soup/make :doc]))
              (nil? (modes/defined :soup)) (nil? (settings/all-settings :soup/salt))
              (find |(= ($ :name) "soup") apps/registered)))
  (check "its file patterns are in auto-modes" (= :soup (buffer/mode-for-file "/x/pea.soup")))
  (check "what was found is kept" (string/find ":soup/make" (slurp (string custom-home "/cache/lazy.jdn"))))
  (check "a module that can't be read is a problem, not a crash"
         (find |(and (string/find "broth couldn't be read" $) (string/find "burnt" $)) problems))
  (call-command :soup/make 2)
  (check "running a command loads the module and runs the real one, with its arguments"
         (and (= "soup 2" (editor/message-text)) (modes/defined :soup) (settings/all-settings :soup/salt)
              (nil? (get-in command/defined [:soup/make :autoload]))))
  (check "the module loads once" (true? (modules/autoloads "soup")))
  (check "a command in a module that couldn't be read still tries it"
         (string/find "couldn't load broth" (string (try (call-command :broth/boil) ([err] err)))))
  # By file. (Forgetting it was loaded, so that it loads again.)
  (defn unload-soup []
    (put modules/autoloads "soup" false)
    (put module/cache (string dir "/soup.janet") nil)
    (each m [:soup :stew] (put modes/defined m nil)))
  (unload-soup)
  (spit (string custom-home "/pea.soup") "peas\n")
  (buffer/visit (string custom-home "/pea.soup"))
  (check "opening a file its mode claims loads it"
         (and (= :soup ((buffer/current) :mode)) (= :lines (render/wrap-mode (buffer/current)))))
  (unload-soup)
  (buffer/visit (string custom-home "/beef.stew"))
  (check "and a mode with :open shows such files its own way" (= "stew" ((buffer/current) :name)))
  # A module that changes is read again.
  (spit (string dir "/broth.janet") "(defcommand boil \"Boil it.\" [] (message \"boiling\"))\n")
  (check "a changed module is read again" (empty? (modules/index)))
  (call-command :broth/boil)
  (check "and its commands run" (= "boiling" (editor/message-text)))
  (each c [:soup/make :soup/stir :broth/boil :soup-mode :stew-mode] (put command/defined c nil))
  (each m [:soup :stew] (put modes/defined m nil) (put keymap/modes m nil) (put modes/autoloads m nil))
  (each g [".soup" ".stew"] (put buffer/auto-modes g nil))
  (each a ["soup" "broth"] (put modules/autoloads a nil))
  (put settings/all-settings :soup/salt nil)
  (array/remove apps/registered (find-index |(= ($ :name) "soup") apps/registered))
  (sh/rm dir)
  (sh/rm (string custom-home "/cache"))
  (each f ["pea.soup" "beef.stew"] (when (os/stat (string custom-home "/" f)) (os/rm (string custom-home "/" f)))))

# Your modules are modules of their own, and can import Dot's and each other.
(let [dir (string custom-home "/autoload")
      ed (editor-with "")]
  (os/mkdir dir)
  (spit (string dir "/pot.janet")
        (string "(import dot/buffer)\n"
                "(defn- secret [] 42)\n"
                "(defn boil [] (secret))\n"
                "(def same-buffer (= buffer/goto (get-in (curenv) ['buffer/goto :value])))\n"
                "(defcommand fill \"Fill the pot.\" [] (message \"filled\"))\n"
                "(defmode pot \"A pot.\" :parent :text :files [\".pot\"])\n"
                "(apps/register \"pot\" :pot/fill)\n"))
  (spit (string dir "/kettle.janet")
        (string "(import pot)\n"
                "(defn whistle [] (pot/boil))\n"
                "(defcommand boil \"Boil the kettle.\" [] (message (string \"boiled \" (whistle))))\n"))
  (def problems (modules/index))
  (check "a module that imports another is read without trouble" (empty? problems))
  (check "and the other's commands, modes and menu entries stay the other's"
         (and (= "pot" (get-in command/defined [:pot/fill :autoload]))
              (= "kettle" (get-in command/defined [:kettle/boil :autoload]))
              (= "pot" (modes/autoloads :pot))))
  (call-command :kettle/boil)
  (check "running its command loads both, the one importing the other by name"
         (and (= "boiled 42" (editor/message-text)) (true? (modules/autoloads "kettle"))))
  (modules/load "pot")
  (def pot (module/cache (string dir "/pot.janet")))
  (check "an import of the same module is the same module" (= pot (get (require "pot") :env pot)))
  (check "dot/buffer is the buffer module Dot itself uses"
         (get-in pot ['same-buffer :value]))
  (check "a module's private names stay its own"
         (and (nil? (get eval/env 'secret)) (nil? (get eval/env 'boil))))
  (check "its public ones are there for evaluated code, by module"
         (and (get eval/env 'pot/boil) (get eval/env 'kettle/whistle)))
  (each c [:pot/fill :kettle/boil :pot-mode] (put command/defined c nil))
  (put modes/defined :pot nil) (put keymap/modes :pot nil) (put modes/autoloads :pot nil)
  (put buffer/auto-modes ".pot" nil)
  (each a ["pot" "kettle"] (put modules/autoloads a nil) (put module/cache (string dir "/" a ".janet") nil))
  (each s ['pot/boil 'pot/same-buffer 'kettle/whistle] (put eval/env s nil))
  (when-let [i (find-index |(= ($ :name) "pot") apps/registered)] (array/remove apps/registered i))
  (sh/rm dir)
  (sh/rm (string custom-home "/cache")))

# Dot itself starts without mail or Claude, and loads each when asked.
(let [script (string "(import ./dot/startup) (import ./dot/commands :prefix \"\")"
                     "(assert (deep= @[\"backgammon\" \"bluetooth\" \"chess\" \"claude\" \"codebreaker\" \"fourfall\" \"gutenberg\" \"info\" \"mail\" \"man\" \"manuals\" \"stopwatch\" \"tags\" \"web\" \"wifi\"] (map |($ :name) (modules/lazy))))"
                     "(assert (empty? (modules/index)))"
                     "(assert (nil? (modes/defined :claude))) (assert (nil? (modes/defined :mail)))"
                     "(assert (get-in command/defined [:claude/open :autoload]))"
                     "(assert (find |(= ($ :name) \"mail\") apps/registered))"
                     "(command/entry :claude/open) (modes/ensure :mail-compose)"
                     "(assert (modes/defined :claude)) (assert (modes/defined :mail))"
                     "(assert (nil? (get-in command/defined [:mail/open :autoload])))"
                     "(assert (deep= @[\"backgammon\" \"bluetooth\" \"chess\" \"codebreaker\" \"fourfall\" \"gutenberg\" \"info\" \"man\" \"manuals\" \"stopwatch\" \"tags\" \"web\" \"wifi\"] (map |($ :name) (modules/lazy))))"
                     "(print \"lazy ok\")")
      out (sh/exec-slurp "janet" "-e" script)]
  (check "mail and Claude are found, and load when first used, into the same Dot" (string/find "lazy ok" out))
  (when (os/stat (string custom-home "/cache")) (sh/rm (string custom-home "/cache"))))
(os/setenv "DOT_HOME" test-home)
(table/clear settings/global)
(table/clear config/customised)
(put apps/registered (find-index |(= ($ :name) "salad") apps/registered) nil)
(array/remove apps/registered (dec (length apps/registered)))
(clean-custom)

# translate-notes-buffer?: the notes buffer is print, or braille only.
(let [ed (editor-with "a")]
  (def notes (buffer/notes))
  (check "the notes buffer is print by default"
         (and (= :text (notes :mode)) (not (formats/braille-canonical? notes))))
  (settings/set-global :translate-notes-buffer? false)
  (buffer/remove (buffer/current))
  (def after (buffer/current))
  (check "with translate-notes-buffer? off, closing the last buffer gives braille notes"
         (and (= "notes" (after :name)) (= :braille (after :mode)) (formats/braille-canonical? after)))
  (send (chord "1346") ;(type-braille "⠞⠑⠭⠞⠤⠍⠕⠙⠑") (typed "8"))
  (check "text-mode makes the empty braille notes print"
         (and (= :text (after :mode)) (not (formats/braille-canonical? after))))
  (send ;(type-braille "⠮⠀"))
  (check "so what's typed is translated" (= "the " (text-of)))
  (put settings/global :translate-notes-buffer? nil))

# On/off settings end in ?; their old names still work wherever they're named.
(let [buf (buffer/make :text "x")]
  (settings/set-global :cursor-blink false)
  (check "an on/off setting's old name sets it" (= false (settings/setting nil :cursor-blink?)))
  (check "and reads it" (= false (settings/setting nil :cursor-blink)))
  (settings/set-local buf :split-sequences false)
  (check "for a buffer too" (= false (settings/setting buf :split-sequences?)))
  (def dir (string (os/getenv "TMPDIR" "/tmp") "/dot-old-names"))
  (sh/rm dir)
  (os/mkdir dir)
  (spit (string dir "/.dot") "{:split-sequences false}")
  (spit (string dir "/a.txt") "salad")
  (def fbuf (buffer/make :text "salad"))
  (settings/load-file-settings fbuf (string dir "/a.txt") "salad")
  (check "and in a folder's settings" (= false (settings/setting fbuf :split-sequences?)))
  (sh/rm dir)
  (put settings/global :cursor-blink? nil))

(finish)
