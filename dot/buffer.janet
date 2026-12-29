# dot/buffer.janet - buffers in the editor: showing, visiting, saving
# and listing them. A buffer's text is text.janet's, passed on from here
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

(import ./text :prefix "" :export true)
(import spork/path)
(import ./hooks)
(import ./paths)
(import ./native)
(import ./command)
(import ./settings)
(import ./editor)
(import ./modes)
(import ./command :prefix "" :only [call-command called-as-command? defcommand])
(import ./editor :prefix "" :only [editor message])

(hooks/later prompts prompts/read-field prompts/read-path prompts/y-or-n?)
(hooks/later list list/open)
(hooks/later editing editing/ring-push)

(defn current "The buffer that is showing." [] ((editor) :buffer))

(defn- run-leave [buf] (hooks/run-hooks-safely :leave-buffer buf))

(defn note-viewed
  "Keep the record of which buffers were looked at most recently
  (ed :recent, newest first) up to date with the one showing now."
  []
  (def ed (editor))
  (unless (ed :recent) (put ed :recent @[]))
  (def recent (ed :recent))
  (def buf (ed :buffer))
  (when (and buf (not= buf (first recent)))
    (when-let [old (first recent)]
      (when (index-of old (editor/buffers)) (run-leave old)))
    (when-let [i (index-of buf recent)] (array/remove recent i))
    (array/insert recent 0 buf))
  recent)

(defn show
  "Make `buf` the buffer that is showing, and return it. The one that
  was showing is left as leaving a buffer always is (its place
  remembered)."
  [buf]
  (def ed (editor))
  (put ed :buffer buf)
  (note-viewed)
  buf)

(defn add "Add `buf` to the editor and show it." [buf]
  (def ed (editor))
  (note-viewed)
  (array/push (editor/buffers) buf)
  (put ed :buffer buf)
  (note-viewed)
  buf)

(defn notes
  "A new, empty notes buffer: print in text mode, or braille in braille
  mode if translate-notes-buffer? is off."
  []
  (if (settings/setting nil :translate-notes-buffer?)
    (make :name "notes")
    (make :name "notes" :format :braille :mode :braille)))

(defn remove
  "Close a buffer. If it was showing, show the one before it. A buffer's
  :on-close function, if it has one, runs first."
  [buf]
  (def ed (editor))
  (run-leave buf)
  (when-let [f (buf :on-close)] (put buf :on-close nil) (f))
  (def recent (note-viewed))
  (when-let [i (index-of buf (editor/buffers))] (array/remove (editor/buffers) i))
  (when-let [i (index-of buf recent)] (array/remove recent i))
  (when (= buf (current))
    (put ed :buffer nil)
    (if (empty? (editor/buffers))
      (add (notes))
      # Back to the buffer you were looking at before this one.
      (put ed :buffer (or (find |(index-of $ (editor/buffers)) recent) (last (editor/buffers)))))
    (note-viewed)))

(defn completer
  "A completer for the buffers by name."
  []
  (fn [_] (map |($ :name) (editor/buffers))))

(defcommand bury
  "Leave a buffer without closing it, this one if none is given: show
  the one you were looking at before, and put this one at the back of
  the queue. Returns the buffer now showing, or nil if there is no
  other." [buf]
  (when (called-as-command?) (editor/commit-composition))
  (def buf (or buf (current)))
  (def ed (editor))
  (def recent (note-viewed))
  (def other (find |(and (not= $ buf) (index-of $ (editor/buffers))) recent))
  (when other
    (when-let [i (index-of buf recent)] (array/remove recent i))
    (array/push recent buf)
    (when (= buf (current))
      (put ed :buffer other)
      (note-viewed)))
  (when (called-as-command?)
    (unless other (error "no other buffer"))
    (message ((current) :name)))
  other)

(defn show-text
  "Show read-only text in a buffer called `name`, replacing any old one."
  [name text &opt mode]
  (def old (find |(= ($ :name) name) (editor/buffers)))
  (when old (remove old))
  (add (make :name name :mode (or mode :text) :read-only true :text text)))

# ------------------------------------------------------------------
# Buffers and files

# spc+23 and spc+56 walk the buffers in the order you last looked at
# them. Going back sends this buffer to the back of the queue, so
# pressing again goes further back; going forward brings the one at the
# back to the front, undoing it.
(defcommand backward
  "Show the buffer you were looking at before this one; again goes
  further back." :repeat []
  (editor/commit-composition)
  (unless (bury (current)) (error "no other buffer"))
  (message ((current) :name)))

(defcommand forward
  "Show the buffer at the back of the queue: the one spc+23 last left,
  or the one not looked at for longest." :repeat []
  (editor/commit-composition)
  (def recent (note-viewed))
  (def buf (last (filter |(and (not= $ (current)) (index-of $ (editor/buffers))) recent)))
  (unless buf (error "no other buffer"))
  (show buf)
  (note-viewed)
  (message (buf :name)))

(defcommand switch "Show a buffer by name." [(buf :buffer "buffer")]
  (show buf))

(defcommand create "Make a new empty buffer." [(name :string "name")]
  (def name (string/trim name))
  (add (make :name (if (empty? name) "untitled" name))))

(defcommand kill "Close this buffer." []
  (def buf (current))
  (when (and (buf :modified) (buf :file)
             (not (prompts/y-or-n? (string (buf :name) " is modified; close anyway?"))))
    (command/abandon))
  (remove buf)
  # Where you are now, as when switching.
  (message ((current) :name)))

(defn folder
  "The folder a buffer is about: the one it shows, or its file's, or
  the one Dot was started in."
  [buf]
  (def dir (or (buf :directory)
               (when-let [f (or (buf :file) (get-in buf [:document :source]))]
                 (paths/folder-of (paths/absolute f)))))
  (if (and dir (= :directory (os/stat dir :mode))) dir (os/cwd)))

(defcommand cd
  "Change the folder this buffer works in: where shell commands run,
  and where spc+f o and the like start. In the file manager, show that
  folder." []
  (editor/commit-composition)
  (def buf (current))
  (when (buf :claude)
    (error "a conversation's folder can't change; spc+m n starts one in another"))
  (def typed (prompts/read-path "cd:"))
  (when (empty? typed) (command/abandon))
  (def dir (string/trimr (if (string/has-prefix? "/" typed) typed (path/join (folder buf) typed)) "/"))
  (def dir (if (empty? dir) "/" dir))
  (unless (= :directory (os/stat dir :mode)) (error (string "no folder " (paths/short-home dir))))
  (def dir (os/realpath dir))
  (if (= :files (buf :mode))
    ((get-in modes/defined [:files :open]) dir)
    (do (put buf :directory dir)
        (message (paths/short-home dir)))))

(defcommand pwd
  "Say the folder this buffer works in: where shell commands run, and
  where spc+f o and the like start." []
  (message (paths/short-home (folder (current)))))

(defn visit-text
  "Show a file as text in a new buffer, reporting any folder or file
  settings that were ignored."
  [path]
  (def buf (add (load-file path)))
  (modes/run-hooks buf)
  (hooks/run-hooks :after-visit buf)
  (def problems (get buf :settings-problems []))
  (unless (empty? problems) (message (string/join problems "; ")))
  buf)

(defn- opener-for
  "How a file called `name` is shown, if not as text: the :open of the
  mode auto-modes gives it (loading the mode's module if need be)."
  [name]
  (when-let [mode (auto-mode name)]
    (modes/ensure mode)
    (get-in modes/defined [mode :open])))

(defn visit
  "Show a file: as text in a new buffer, or the way its mode's :open
  says."
  [path]
  (def name (path/basename path))
  (cond
    # A folder opens in the file manager.
    (and (= :directory (os/stat path :mode)) (get-in modes/defined [:files :open]))
    ((get-in modes/defined [:files :open]) path)
    (if-let [open (opener-for name)]
      (open path)
      (visit-text path))))

(defcommand open-file "Open a file." [(path :file "file")]
  (visit path))

(defn for-file
  "Show the buffer of `file`, opening the file if no buffer has it, and
  return the buffer."
  [file]
  (def a (paths/absolute file))
  (if-let [buf (find |(when-let [f ($ :file)] (= a (paths/absolute f))) (editor/buffers))]
    (show buf)
    (do (visit a) (current))))

(defcommand open-file-at-cursor
  "Open the file named at the cursor, its path from this buffer's folder
  if it doesn't start / or ~. Written file:line or file:line:column, as
  compilers, tests and grep give it, it goes to that line. A file
  already open is shown, not opened again." []
  (editor/commit-composition)
  (def buf (current))
  (def text (or (paths/at-cursor buf) (error "no file name at the cursor")))
  (def [file line col] (or (paths/place-named (folder buf) text)
                           (error (string "no file " text))))
  (if (= :directory (os/stat file :mode))
    (visit file)
    (let [there (for-file file)]
      (when line
        (def l (min line (dec (line-count there))))
        (goto there [l (min (or col 0) (line-length there l))])))))

(defcommand revert
  "Read this buffer's file again, as it is now, after asking if you've
  changes that would be lost. The cursor stays where it was, as near as
  it can." []
  (editor/commit-composition)
  (def buf (current))
  (cond
    # A document is shown afresh from its file.
    (buf :document) (call-command :document/redisplay)
    (nil? (buf :file)) (error "this buffer has no file")
    (do
      (def path (buf :file))
      (unless (os/stat path) (error (string (paths/short-home path) " isn't there any more")))
      (when (and (buf :modified)
                 (not (prompts/y-or-n? (string "throw away your changes to " (buf :name) "?"))))
        (command/abandon))
      (def at (point buf))
      (remove buf)
      (visit path)
      (def new (current))
      (goto new at)
      (message (string "read " (new :name) " again")))))

(defcommand copy-file-name
  "Put the whole path of this buffer's file (or the folder it shows) in
  the copy ring, for spc+p." []
  (def buf (current))
  (def p (or (when-let [f (or (buf :file) (get-in buf [:document :source]))] (paths/absolute f))
             (buf :directory)
             (error "this buffer has no file")))
  (editing/ring-push (native/utf8-decode p))
  (message (string "copied " (paths/short-home p))))

(defcommand rename "Give this buffer another name. Its file keeps its own." []
  (def buf (current))
  (def name (string/trim (prompts/read-field "new name:" :initial (buf :name))))
  (when (empty? name) (command/abandon))
  (when (find |(and (not= $ buf) (= name ($ :name))) (editor/buffers))
    (error (string "there's a buffer called " name " already")))
  (put buf :name name)
  (message name))

(defcommand insert-file "Insert a file's contents at the cursor." [(path :file "insert file")]
  (unless (os/stat path) (error (string "no file " path)))
  (def other (load-file path))
  (def buf (current))
  (def contents (text other))
  (if (= (source-format other) (source-format buf))
    (insert-string buf contents)
    (error "can't mix braille and print files yet; translate first")))

(defcommand save-as
  "Save the buffer to a new file. A buffer with no file, or still named
  after the file it had, takes the new file's name."
  [(path :file "save as")]
  (def buf (current))
  (hooks/run-hooks :before-save buf)
  (def old (buf :file))
  (def p (save-file buf path))
  (when (or (nil? old) (= (buf :name) (path/basename old)))
    (put buf :name (path/basename p)))
  (message (string "saved " p))
  (hooks/run-hooks :after-save buf))

(defcommand save "Save the buffer to its file." []
  (editor/commit-composition)
  (def buf (current))
  (if (buf :file)
    (do (hooks/run-hooks :before-save buf)
        (def p (save-file buf))
        (message (string "saved " p))
        (hooks/run-hooks :after-save buf))
    (call-command :buffer/save-as)))

(defcommand manager "List buffers; return shows one." []
  (editor/commit-composition)
  (def bufs (filter |(not= ($ :name) "buffers") (editor/buffers)))
  (list/open "buffers" bufs
               (fn [buf] (string/join (filter truthy? [(buf :name)
                                                       (when (buf :modified) "modified")
                                                       (buf :file)])
                                      ", "))
               (fn [buf] (show buf))))

(defcommand info
  "Say where you are and what the buffer is: its name, position, state,
  modes, and whatever the modes add (like Emacs's mode line)." []
  (message (modes/line (current))))

(defn unsaved [] (filter |(and ($ :modified) ($ :file)) (editor/buffers)))

(defcommand save-some
  "Save the files with unsaved changes: each, y saves it and n leaves it." []
  (editor/commit-composition)
  (def bufs (unsaved))
  (when (empty? bufs) (error "nothing to save"))
  (var saved 0)
  (each buf bufs
    (when (prompts/y-or-n? (string "save " (buf :name) "?"))
      (hooks/run-hooks :before-save buf)
      (save-file buf)
      (hooks/run-hooks :after-save buf)
      (++ saved)))
  (message (case saved 0 "nothing saved" 1 "1 file saved" (string saved " files saved"))))
