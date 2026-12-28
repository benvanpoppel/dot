# test/helpers.janet - what every test file shares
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

# What every test file shares: the modules under their usual names,
# a Dot folder of the tests' own, and helpers for driving an editor
# through events on a recording display.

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

# Tests keep their Dot files out of your own ~/.dot.d.
(def test-home (string (os/getenv "TMPDIR" "/tmp") "/dot-test-home"))
(sh/rm test-home)
(os/mkdir test-home)
(os/setenv "DOT_HOME" test-home)

# An error's flash would stand where tests read the message; the test
# of the flash turns it on.
(put-in settings/all-settings [:error-flash :default] 0)

(defn import-lazy
  "Load Dot's module `name`, one that loads when first used, and keymap/bind
  what it makes public in the file calling this as `prefix`/name:
  (import-lazy \"chess\" \"chess\") makes chess/san. The module is the
  one Dot loads, not a second copy."
  [name prefix]
  (modules/load name)
  (def m (module/cache (find |(and (string? $) (string/has-suffix? (string "dot/" name ".janet") $))
                             (keys module/cache))))
  (def env (curenv))
  (eachp [k v] m
    (when (and (symbol? k) (table? v) (not (v :private)) (not (v :macro)) (has-key? v :value))
      (put env (symbol prefix "/" k) @{:value (v :value)}))))

(var failures 0)
(defn check [what ok]
  (unless ok (++ failures) (eprint "FAIL: " what))
  (when ok (print "ok   " what)))

(defn d [s] (cells/dots s))
(defn braille-of [dots] (native/utf8-encode (map cells/cell->cp dots)))

(defn editor-with [text &named kind mode width]
  (def ed (editor/new (display/test :width (or width 40))))
  (buffer/add (buffer/make :text text :format (if (= kind :braille) :braille nil) :mode (or mode :text)))
  (editor/redraw)
  ed)

(defn send [& evs]
  (def ed (editor))
  (each ev evs (editor/handle-event ev) (editor/redraw))
  ed)

(defn typed [s] {:kind :dots :dots (d s)})
(defn chord [s] {:kind :chord :dots (d s)})
(def space {:kind :dots :dots 0})
(defn route [c &opt sp] {:kind :route :cell c :space (truthy? sp)})

(defn type-braille
  "Events for typing a Unicode braille string."
  [s]
  (map |(if (= $ 0x2800) space {:kind :dots :dots (cells/cp->cell $)})
       (native/utf8-decode s)))

(defn label-braille [text] (get (native/louis-translate "en-ueb-g2.ctb" text) :braille))

# Key events for typing `text` in computer braille (replaces Janet's comp).
(defn comp [text] (type-braille (get (native/louis-translate "en-us-comp8-ext.utb" text) :braille)))

(defn text-of [] (buffer/text (buffer/current)))
(defn line-shown [] (def ed (editor)) (braille-of (map |(band $ 0x3F) ((ed :frame) :dots))))


(defn words-forward [n] (repeat n (call-command :cursor/next-word)) (editor/redraw) (editor))

(defn prompt-text
  "The last frame, without trailing blank cells (dots 7-8 kept)."
  []
  (def cs (seq [x :in (last ((editor/display) :frames))] x))
  (while (and (not (empty? cs)) (= 0 (last cs))) (array/pop cs))
  (braille-of cs))

(defn frame-dots [] (seq [x :in (last ((editor/display) :frames))] x))

(defn has78? [k] (= cells/dots-7-8 (band 0xC0 (in (frame-dots) k))))

(def setdir (string (os/getenv "TMPDIR" "/tmp") "/dot-settings"))

(defn clean-setdir []
  (when (os/stat setdir)
    (each f (os/dir (string setdir "/sub")) (os/rm (string setdir "/sub/" f)))
    (os/rmdir (string setdir "/sub"))
    (each f (os/dir setdir) (os/rm (string setdir "/" f)))
    (os/rmdir setdir)))

(def word "qzx")

(defn words [n] (string/join (seq [_ :range [0 n]] word) " "))

(def prose (string/join [(words 13) (words 13) (words 13) (words 13)] "\n"))

(defn display-widths [buf width]
  (def out @[])
  (var l 0)
  (while (< l (buffer/line-count buf))
    (def [a z] (render/block-of buf l))
    (each dl (render/layout-block buf [a z] width) (array/push out (length (dl :cells))))
    (set l (inc z)))
  out)

(defn run-in-command
  "Start `f` as a command and return a function giving its result."
  [f]
  (def box @{})
  (command/start (fn [] (put box :v (f))))
  (fn [] (box :v)))

(def custom-home (string (os/getenv "TMPDIR" "/tmp") "/dot-custom"))

(defn clean-custom
  "Remove the folder the settings tests use for their Dot files, with
  whatever an earlier run that stopped part way left in it."
  []
  (when (os/stat custom-home) (sh/rm custom-home)))

(def jsrc ``(def x "a ( string" # a comment (
  `long ) string`)

(defn render [buf width]
  (let [a @[1 2]
        b {:k 'q}]
    (+ a b)))
``)

(def tmp (string (os/getenv "TMPDIR" "/tmp") "/dot-test.brf"))

(defn doc-lines [] (string/split "\n" (text-of)))

(defn route-at
  "Press the routing key over buffer position `pos`."
  [pos]
  (def ed (editor))
  (buffer/goto (buffer/current) pos)
  (editor/redraw)
  (def cell (find-index |(deep= $ pos) ((ed :frame) :positions)))
  (send (route (+ cell (get ed :text-offset 0)))))

(def sample (string (os/cwd) "/test/documents/sample.md"))

(defn settle
  "Let the story's interpreter answer, and show what it said."
  []
  (var quiet 0)
  (var t 0)
  (while (and (< quiet 15) (< t 800))
    (ev/sleep 0.01) (++ t)
    (if (> (editor/run-posted) 0) (set quiet 0) (++ quiet)))
  (editor/redraw))

(defn line-at-cursor []
  (def buf (buffer/current))
  (native/utf8-encode (buffer/line-at buf (buf :line))))

(defn play-command [s] (send ;(type-braille s) (typed "8")) (settle))


(defn at [pos] (buffer/goto (buffer/current) pos) (editor/redraw) (editor))

(defn name-command [name & keys]
  (send (chord "1346") ;(type-braille name) (typed "8") ;keys))

(defn synced
  "Wait for a mail sync to finish and report."
  []
  (var t 0)
  (while (and (mail/status :syncing) (< t 3000))
    (ev/sleep 0.01) (++ t)
    (editor/run-posted))
  (settle))

(defn true-line-of [buf]
  (if-let [vis (get-in buf [:document :visible])] (in vis (buf :line)) (buf :line)))

(defn finish
  "Say how the file's tests went, and leave with 1 if any failed."
  []
  (if (> failures 0)
    (do (eprint failures " failure(s)") (os/exit 1))
    (print "all passed")))

