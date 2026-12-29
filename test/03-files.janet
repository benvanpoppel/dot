# test/03-files.janet - tests: the file manager, archives, and choosing
# a mode for a file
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

# Tests: the file manager, archives and compressed files, choosing a mode for a file.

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
(import ../dot/language)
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

(print "-- the file manager")


(let [root (string (os/getenv "TMPDIR" "/tmp") "/dot-fm")
      dir (string root "/here")
      home (string root "/home")]
  (sh/rm root)
  (os/mkdir root) (os/mkdir dir) (os/mkdir home)
  (os/setenv "DOT_HOME" home)
  (os/mkdir (string dir "/sub"))
  (spit (string dir "/a.txt") "hello file")
  (spit (string dir "/b.txt") "bee")
  (spit (string dir "/.hidden") "x")
  (def ed (editor-with ""))
  (put (buffer/current) :directory dir)
  (send (chord "124") (typed "134") (typed "124"))
  (def today (string ", " (files/date-text (os/time))))
  (check "spc+f m f lists the folder, folders first, hidden files hidden"
         (= (string "../\nsub/, 0 entries\na.txt, 10 bytes" today "\nb.txt, 3 bytes" today)
            (text-of)))
  (check "the buffer is in files mode" (= :files ((buffer/current) :mode)))
  (check "and named for its folder" (= "files: here" ((buffer/current) :name)))
  (send (typed "7"))
  (check "backspace goes up to the parent folder, the cursor on the one it came from"
         (and (= "files: dot-fm" ((buffer/current) :name))
              (= "here/" (first (string/split "," (line-at-cursor))))))
  # Back where it was, for what follows.
  (files/list-folder (buffer/current) dir)
  (check "spc+i says where and how much"
         (string/find (string dir ", 1 folder, 2 files, sorted by name")
                      (modes/line (buffer/current))))
  (check "dates are short" (and (= "1 jan 2020" (files/date-text (os/mktime {:year 2020 :month 0 :month-day 0 :hours 12})))
                                (string/has-prefix? "today " (files/date-text (os/time)))))
  # h shows hidden files; s sorts by size; again for date; once more for name.
  (send (typed "125"))
  (check "h shows hidden files" (string/find ".hidden" (text-of)))
  (send (typed "125") (typed "234"))
  (check "s sorts by size, largest first"
         (string/has-prefix? "../\nsub/, 0 entries\na.txt" (text-of)))
  (send (typed "234") (typed "234"))
  # x marks and moves on; u unmarks.
  (send (chord "123") (chord "4") (chord "4") (typed "1346"))
  (check "x marks the entry" (string/find "* a.txt" (text-of)))
  (check "and moves to the next" (= 3 ((buffer/current) :line)))
  (send (typed "136"))
  (check "u unmarks all" (not (string/find "*" (text-of))))
  # c copies the entry under the cursor (b.txt) into sub/.
  (send (typed "14") ;(type-braille "⠎⠥⠃") (typed "8"))
  (check "c copies into a folder" (= "bee" (string (slurp (string dir "/sub/b.txt")))))
  (check "the folder's count changes" (string/find "sub/, 1 entry" (text-of)))
  # c onto an existing file asks first.
  (send (typed "14") ;(type-braille "⠎⠥⠃") (typed "8"))
  (check "copying over a file asks" (not (nil? (editor/waiting))))
  (send (typed "1345"))
  (check "n leaves it" (nil? (editor/waiting)))
  # r renames b.txt to c.txt; the cursor follows it.
  (send (typed "1235") (typed "7") (typed "7") (typed "7") (typed "7") (typed "7")
        ;(type-braille "⠉⠨⠞⠭⠞") (typed "8"))
  (check "r renames" (and (os/stat (string dir "/c.txt")) (not (os/stat (string dir "/b.txt")))))
  (check "and the cursor stays on it"
         (string/has-prefix? "c.txt" (native/utf8-encode (buffer/line-at (buffer/current) ((buffer/current) :line)))))
  # m moves marked entries: a.txt and c.txt into sub.
  (send (chord "123") (chord "4") (chord "4") (typed "1346") (typed "1346"))
  (send (typed "134") ;(type-braille "⠎⠥⠃") (typed "8"))
  (check "m moves the marked entries"
         (and (os/stat (string dir "/sub/a.txt")) (os/stat (string dir "/sub/c.txt"))
              (not (os/stat (string dir "/a.txt")))))
  (check "and unmarks them" (= "../\nsub/, 3 entries" (text-of)))
  # n makes a folder.
  (send (typed "1345") ;(type-braille "⠝⠑⠺") (typed "8"))
  (check "n makes a folder" (files/dir? (string dir "/new")))
  # return goes in; return on ../ comes back to the folder you left.
  (send (chord "123") (chord "4") (chord "4") (typed "8"))
  (check "return enters a folder" (string/has-prefix? "../\na.txt" (text-of)))
  (send (chord "123") (typed "8"))
  (check "../ goes up, back onto the folder you left"
         (string/has-prefix? "sub/" (native/utf8-encode (buffer/line-at (buffer/current) ((buffer/current) :line)))))
  (send (typed "8") (chord "4") (typed "8"))
  (check "return opens a file" (= "hello file" (text-of)))
  (check "in the mode its name chooses" (= :text ((buffer/current) :mode)))
  # Back to the file manager: it opens on the file's folder.
  (send (chord "124") (typed "134") (typed "124") (chord "4"))
  (check "spc+f m f opens on the file's folder" (string/has-suffix? "/sub" ((buffer/current) :directory)))
  # d sends a.txt to the trash, after asking.
  (send (typed "145"))
  (check "d asks first" (not (nil? (editor/waiting))))
  (send (typed "13456"))
  (check "d moves to the trash"
         (and (not (os/stat (string dir "/sub/a.txt")))
              (= 1 (length (files/trash-index)))
              (= "hello file" (string (slurp (string (files/trash-dir) "/" (first (keys (files/trash-index)))))))))
  (command/start |(call-command :files/restore-from-trash))
  (check "restore-from-trash lists it" (string/has-prefix? "a.txt, from " (text-of)))
  (send (typed "8"))
  (check "return puts it back" (and (= "hello file" (string (slurp (string dir "/sub/a.txt"))))
                                    (empty? (files/trash-index))))
  (files/trash (string dir "/sub/c.txt"))
  (command/start |(call-command :files/empty-trash))
  (send ;(type-braille "⠽⠑⠎") (typed "8"))
  (check "empty-trash deletes for good"
         (and (empty? (files/trash-index)) (deep= @["index.jdn"] (os/dir (files/trash-dir)))))
  (os/setenv "DOT_HOME" test-home)
  (sh/rm root))

(let [root (string (os/getenv "TMPDIR" "/tmp") "/dot-links")
      home (string root "/home")]
  (sh/rm root)
  (sh/create-dirs (string root "/kept"))
  (sh/create-dirs (string root "/here/folder/inner"))
  (spit (string root "/kept/precious.txt") "keep me")
  (spit (string root "/here/folder/inner/a.txt") "a")
  (os/symlink (string root "/kept") (string root "/here/link"))
  (os/setenv "DOT_HOME" home)
  (files/trash (string root "/here/link"))
  (def ed (editor-with ""))
  (command/start |(call-command :files/empty-trash))
  (send ;(type-braille "⠽⠑⠎") (typed "8"))
  (check "deleting a link to a folder leaves the folder alone"
         (and (empty? (files/trash-index)) (= "keep me" (string (slurp (string root "/kept/precious.txt"))))))
  (files/move-path (string root "/here/folder") (string root "/here/moved"))
  (check "a folder moves with everything in it"
         (and (= "a" (string (slurp (string root "/here/moved/inner/a.txt")))) (not (os/stat (string root "/here/folder")))))
  (check "paths: folder, extension, stem, absolute"
         (and (= "/a/b" (paths/folder-of "/a/b/c.txt")) (= "/" (paths/folder-of "/a")) (= "." (paths/folder-of "c.txt"))
              (= "docx" (paths/extension "/x/Notes.DOCX")) (= "" (paths/extension "/x.d/Makefile")) (= "" (paths/extension ".hidden"))
              (= "/a.b/notes" (paths/stem "/a.b/notes.txt")) (= "/a.b/notes" (paths/stem "/a.b/notes"))
              (= "/a/c" (paths/absolute "/a/b/../c/")) (= (string (os/cwd) "/x") (paths/absolute "x"))))
  (os/setenv "DOT_HOME" test-home)
  (sh/rm root))

(print "-- archives and compressed files")

(let [root (string (os/getenv "TMPDIR" "/tmp") "/dot-archives")
      dir (string root "/here")]
  (sh/rm root)
  (sh/create-dirs (string dir "/notes/deep"))
  (spit (string dir "/a.txt") "alpha\n")
  (spit (string dir "/b.txt") "beta\n")
  (spit (string dir "/notes/n.txt") "a note\n")
  (spit (string dir "/notes/deep/d.md") "# Deep\n")
  (check "names say what's packed"
         (deep= @[:tar :tar :tar :zip :single :single nil nil]
                (map archives/kind-of ["x.tar" "x.tar.gz" "X.TGZ" "x.zip" "x.txt.gz" "x.xz" "x.txt" ".gz"])))
  (def ed (editor-with ""))
  (def files (files/open-folder dir))
  (defn names [] (map |($ :name) (filter |(not ($ :up)) (files :items))))
  (defn on [name] (buffer/goto files [(find-index |(= ($ :name) name) (files :items)) 0]) (editor/redraw))
  # z packs one file as a zip, and unpacks it again.
  (on "a.txt")
  (send (typed "1356"))
  (check "z packs a file as a zip, and the cursor is on it"
         (and (index-of "a.zip" (names)) (= "a.zip" (get-in files [:items (files :line) :name]))
              (= "made a.zip" (editor/message-text))))
  (send (typed "1356"))
  (check "z on a packed file won't replace what's there" (= "a.txt is there already" (editor/message-text)))
  (os/rm (string dir "/a.txt"))
  (on "a.zip")
  (send (typed "1356"))
  (check "z unpacks it" (= "alpha\n" (string (slurp (string dir "/a.txt")))))
  (check "and keeps the zip" (os/stat (string dir "/a.zip")))
  # A folder.
  (on "notes")
  (send (typed "1356"))
  (os/rename (string dir "/notes") (string dir "/notes-was"))
  (files/relist)
  (on "notes.zip")
  (send (typed "1356"))
  (check "a folder packs and unpacks whole" (= "# Deep\n" (string (slurp (string dir "/notes/deep/d.md")))))
  # Several marked entries get a folder of their own when unpacked.
  (on "a.txt") (send (typed "1346"))
  (on "b.txt") (send (typed "1346"))
  (send (typed "1356"))
  (check "packing several asks for a name, offering the folder's" (string/has-suffix? "⠓⠑⠗⠑⣀" (prompt-text)))
  (send (typed "7") (typed "7") (typed "7") (typed "7") ;(type-braille "⠃⠕⠞⠓") (typed "8"))
  (check "and packs them" (and (index-of "both.zip" (names)) (empty? (files :marks))))
  (on "both.zip")
  (send (typed "1356"))
  (check "several things unpack into a folder named after the archive"
         (and (= "beta\n" (string (slurp (string dir "/both/b.txt")))) (= "both" (get-in files [:items (files :line) :name]))))
  # Other formats.
  (each [fmt one many] [[:gz "b.txt.gz" "notes.tar.gz"] [:bz2 "b.txt.bz2" "notes.tar.bz2"] [:xz "b.txt.xz" "notes.tar.xz"]]
    (settings/set-global :archives/format fmt)
    (on "b.txt") (send (typed "1356"))
    (on "notes") (send (typed "1356"))
    (check (string fmt ": a file becomes " one ", a folder " many) (and (index-of one (names)) (index-of many (names))))
    (os/rm (string dir "/b.txt"))
    (sh/rm (string dir "/notes"))
    (files/relist)
    (on one) (send (typed "1356"))
    (on many) (send (typed "1356"))
    (check (string fmt ": and both come back")
           (and (= "beta\n" (string (slurp (string dir "/b.txt"))))
                (= "a note\n" (string (slurp (string dir "/notes/n.txt")))))))
  (settings/set-global :archives/format :zip)
  # Looking inside a tar archive.
  (on "notes.tar.gz")
  (send (typed "8"))
  (def arch (buffer/current))
  (check "return on a tar archive looks inside" (and (= :archive (arch :mode)) (= "../\nnotes/" (text-of))))
  (send (chord "4") (typed "8"))
  (check "return goes into a folder" (= "../\ndeep/\nn.txt" (text-of)))
  (check "spc+i says where" (string/find "notes.tar.gz, in notes, 1 folder, 1 file" (modes/line arch)))
  (send (chord "4") (chord "4") (typed "8"))
  (check "return on a file opens a copy to read"
         (and (= "a note\n" (text-of)) ((buffer/current) :read-only) (nil? ((buffer/current) :file))))
  (put ed :buffer arch) (editor/redraw)
  (send (chord "123") (typed "8"))
  (check "../ goes up, onto the folder you left" (and (= "../\nnotes/" (text-of)) (= 1 (arch :line))))
  (send (typed "1356"))
  (check "z inside unpacks the whole archive, replacing nothing" (= "notes is there already" (editor/message-text)))
  (send (chord "123") (typed "8"))
  (check "../ at the top goes back to the folder, on the archive"
         (and (= files (buffer/current)) (= "notes.tar.gz" (get-in files [:items (files :line) :name]))
              (not (index-of arch (editor/buffers)))))
  # An archive that would write outside is refused.
  (spit (string root "/outside.txt") "x")
  (os/execute ["tar" "-cf" (string dir "/evil.tar") "-C" dir "-P" "../outside.txt"] :p)
  (files/relist)
  (on "evil.tar") (send (typed "1356"))
  (check "an archive that would write outside the folder is refused"
         (string/has-prefix? "not unpacking: ../outside.txt" (editor/message-text)))
  (sh/rm root))

(print "-- choosing a mode for a file")

(let [root (string (os/getenv "TMPDIR" "/tmp") "/dot-modes")]
  (sh/rm root)
  (os/mkdir root)
  (os/mkdir (string root "/src"))
  (check "by extension" (= :janet (buffer/mode-for-file "x/y.janet")))
  (check "unknown names are text" (= :text (buffer/mode-for-file "notes")))
  (check "build files, source and configuration keep their lines"
         (deep= @[:program :program :program :c :program :program :program :markdown :text]
                (map buffer/mode-for-file ["/x/Makefile" "makefile" "rules.mk" "a.c" "conf.toml" "data.csv" "Makefile.in"
                                      "notes.md" "Makefiles and me.txt"])))
  (check "a script with no mode of its own is a program" (= :program (buffer/mode-for-file "run" "#!/usr/bin/perl\nprint 1")))
  (check "a shell script opens in Shell mode by its #! line" (= :sh (buffer/mode-for-file "run" "#!/bin/sh\necho hi")))
  (check "by #! line" (= :janet (buffer/mode-for-file "tool" "#!/usr/bin/env janet\n(print 1)")))
  (check "#! with a path" (= :janet (buffer/mode-for-file "tool" "#!/usr/local/bin/janet -s\n")))
  (check "#! beats the name" (= :janet (buffer/mode-for-file "tool.txt" "#!/usr/bin/env janet\n")))
  (check "globs" (and (settings/glob-match? "README*" "README.md") (settings/glob-match? "*.txt" "a.txt")
                      (not (settings/glob-match? "*.txt" "a.txt.bak")) (settings/glob-match? "Makefile" "Makefile")))
  (check "a whole name outweighs a pattern" (> (settings/glob-weight "Makefile") (settings/glob-weight "*.txt")))
  (put buffer/auto-modes "notes-*" :list)
  (check "user patterns" (= :list (buffer/mode-for-file "/a/notes-2026")))
  (put buffer/auto-modes "notes-*" nil)
  (array/push buffer/content-modes [(fn [text] (string/has-prefix? "LIST:" text)) :list])
  (check "content can decide" (= :list (buffer/mode-for-file "x" "LIST:\na")))
  (array/pop buffer/content-modes)
  # Folder settings map names to modes; the file's own setting wins.
  (spit (string root "/.dot") "{:file-modes {\"*.log\" :list \"*.txt\" :program}}")
  (spit (string root "/src/run.log") "a\nb")
  (spit (string root "/src/own.txt") "dot: {:mode :text}\nhi")
  (def ed (editor-with ""))
  (buffer/visit (string root "/src/run.log"))
  (check "a folder's :file-modes chooses" (= :list ((buffer/current) :mode)))
  (buffer/visit (string root "/src/own.txt"))
  (check "the file's own :mode wins" (= :text ((buffer/current) :mode)))
  (spit (string root "/src/s.janet") "(def x 1)")
  (buffer/visit (string root "/src/s.janet"))
  (check "names the folder doesn't map keep their mode" (= :janet ((buffer/current) :mode)))
  (sh/rm root))

(let [ed (editor-with "beta\nalpha beta\ngamma")]
  (send (chord "456") (chord "1235") ;(type-braille "⠃⠑"))
  (check "spc+r searches backward" (deep= [1 6] (buffer/point (buffer/current))))
  (send (chord "1235"))
  (check "R chord again finds the previous match" (deep= [0 0] (buffer/point (buffer/current))))
  (send (typed "8")))

(let [ed (editor-with "x")]
  (put (buffer/current) :file "/nonexistent/x.txt")
  (send ;(type-braille "⠁⠀") (chord "12345") (typed "12345"))
  (check "spc+q q asks whether to save each unsaved file" (and (not (ed :quit)) (editor/waiting)))
  (send (typed "1345"))
  (check "n leaves it, and then asks to really quit" (and (not (ed :quit)) (editor/waiting)))
  (send (typed "13456") (typed "8"))
  (check "and wants a whole word" (and (not (ed :quit)) (= "please type yes or no" (editor/message-text))))
  (send ;(type-braille "⠽⠑⠎") (typed "8"))
  (check "yes quits" (ed :quit)))

(let [root (string (os/getenv "TMPDIR" "/tmp") "/dot-quit")
      f (string root "/q.txt")]
  (os/mkdir root)
  (spit f "old")
  (def ed (editor-with "new"))
  (put (buffer/current) :file f)
  (put (buffer/current) :modified true)
  (send (chord "12345") (typed "12345") (typed "13456"))
  (check "y saves it, and with nothing left unsaved Dot quits"
         (and (ed :quit) (= "new" (string/trim (slurp f)))))
  (os/rm f) (os/rmdir root))

(let [ed (editor-with "x")]
  (put (buffer/current) :file "/nonexistent/x.txt")
  (put (buffer/current) :modified true)
  (send (chord "12345") (typed "1234578"))
  (check "spc+q 1234578 quits at once, saving nothing" (and (ed :quit) (not (editor/waiting)))))

# cd: the folder a buffer works in.
(let [dir (string (os/getenv "TMPDIR" "/tmp") "/dot-cd")
      ed (editor-with "notes")]
  (sh/rm dir)
  (sh/create-dirs (string dir "/inner"))
  (def buf (buffer/current))
  # Typed after the folder offered: a second / starts again from the top.
  (defn cd [where]
    (put ed :message nil)
    (command/start (fn [] (call-command :buffer/cd)))
    (send ;(comp where) (typed "8")))
  (cd (string "/" dir))
  (check "cd sets the folder a buffer works in" (= (os/realpath dir) (buffer/folder buf)))
  (check "and says where" (string/has-suffix? "/dot-cd" (editor/message-text)))
  (cd "inner")
  (check "a folder within it is taken from there" (= (os/realpath (string dir "/inner")) (buffer/folder buf)))
  (call-command :buffer/pwd)
  (check "pwd says which" (string/has-suffix? "/dot-cd/inner" (editor/message-text)))
  (cd "nowhere")
  (check "one that isn't there is refused" (and (string/find "no folder" (editor/message-text))
                                                (string/has-suffix? "/inner" (buffer/folder buf))))
  (sh/rm dir))

# Closing or leaving a buffer says where you are now.
(let [ed (editor-with "one")
      first-name ((buffer/current) :name)]
  (buffer/add (buffer/make :name "two" :text "two"))
  (call-command :buffer/kill)
  (check "closing a buffer names the one you're in now" (= first-name (editor/message-text)))
  (buffer/add (buffer/make :name "three" :text "three"))
  (call-command :buffer/bury)
  (check "and so does leaving one" (= first-name (editor/message-text))))

# A buffer saved to a file takes the file's name, unless you named it.
(let [ed (editor-with "notes")
      dir (string (os/getenv "TMPDIR" "/tmp") "/dot-save-as")]
  (sh/rm dir)
  (os/mkdir dir)
  (def buf (buffer/current))
  (buffer/save-as (string dir "/list.txt"))
  (check "a buffer with no file takes the name of the file it's saved to" (= "list.txt" (buf :name)))
  (buffer/save-as (string dir "/other.txt"))
  (check "and so does one still named after its old file" (= "other.txt" (buf :name)))
  (put buf :name "my list")
  (buffer/save-as (string dir "/third.txt"))
  (check "a name you gave it is kept" (and (= "my list" (buf :name)) (= (string dir "/third.txt") (buf :file))))
  (sh/rm dir))

(finish)
