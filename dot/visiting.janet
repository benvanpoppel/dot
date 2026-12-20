# dot/visiting.janet - lists, buffers and files: completing, opening,
# saving and finding programs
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

# Lists, buffers and files: completers, list buffers, opening and saving files,
# running programs, the application menu.

(import ./native :as n)
(import spork/path)
(import spork/sh)
(import ./paths :prefix "" :export true)
(import ./cells)
(import ./buffer :as b)
(import ./render :as r)
(import ./tables)
(import ./formats :as f)
(import ./editor :prefix "" :export true)
(import ./modes :prefix "" :export true)
(import ./editing :prefix "" :export true)
(import ./evaluation :prefix "" :export true)

# ------------------------------------------------------------------
# Completers (spc+45 at a prompt)

(defn command-completer "Completer: every command's name." [_] (map string (keys commands)))

(defn buffer-completer
  "A completer for `ed`'s buffers by name."
  [ed]
  (fn [_] (map |($ :name) (ed :buffers))))

(defn path-typed
  "The path meant by what was typed after a folder already there: a
  second start (// or /~/) begins again from the root or the home
  folder, so the folder needn't be deleted first."
  [text]
  (var s (string/trim text))
  (when-let [i (last (string/find-all "//" s))] (set s (string/slice s (inc i))))
  (when-let [i (last (string/find-all "/~/" s))] (set s (string/slice s (inc i))))
  (expand-home s))

(defn file-completer
  "Paths that extend `text`; folders end in /. A leading ~ is kept."
  [text]
  (def slash (last (string/find-all "/" text)))
  (def dir-part (if slash (string/slice text 0 (inc slash)) ""))
  # What was typed may start again part way (// or /~/): look where
  # that leads, but offer the text as it was typed, carried on.
  (def real (path-typed dir-part))
  (def dir (if (empty? real) "." real))
  (def entries (or (try (os/dir dir) ([_] nil)) @[]))
  (def full |(string (if (= dir ".") "" real) $))
  (map |(string dir-part $ (if (= :directory (os/stat (full $) :mode)) "/" ""))
       (filter |(or (string/has-prefix? "." (string/slice text (length dir-part)))
                    (not (string/has-prefix? "." $)))
               entries)))

(defn table-completer
  "liblouis table names, your merged tables, or paths."
  [text]
  (if (string/find "/" text)
    (file-completer text)
    (let [base |(path/basename $)
          user (try (filter |(string/has-suffix? ".ctb" $) (os/dir (tables/folder))) ([_] @[]))]
      (array/concat (map base (n/louis-list-tables))
                    (map |(string (tables/folder) "/" $) user)))))

# ------------------------------------------------------------------
# List buffers
#
# A list buffer is read-only, one item per line. Return (dot 8, spc+8 or
# spc+e) acts on the item under the cursor.

(defed list-buffer
  "Show `items` in a read-only buffer called `name`, replacing any old
  one. `line-of` makes an item's line; `activate` is called with ed and
  the item when the reader presses return on it. Options:
  :braille  (fn [item]) making an item's line as braille cells (code
            points), to show as it is, in place of `line-of`
  :keys     more keys for this list: key -> (fn [ed item index]), as
            {(letter \"145\") (fn [ed item i] ...)}
  :at       the item to start on (its index)"
  [ed name items line-of activate &named braille keys at]
  (def old (find |(= ($ :name) name) (ed :buffers)))
  (when old (remove-buffer ed old))
  (def buf (b/new :name name :mode :list :read-only true
                  :text (if braille "" (string/join (map line-of items) "\n"))))
  (when braille
    (set-local buf :source-format :braille)
    (put buf :lines (if (empty? items) @[@[]] (map |(array ;(braille $)) items))))
  (put buf :items items)
  (put buf :activate activate)
  (when keys
    (put buf :key-handler
         (fn [ed ev]
           (when-let [f (get keys (event-key ev))]
             (fn [ed]
               (def i (buf :line))
               (when (< i (length (buf :items))) (f ed (in (buf :items) i) i)))))))
  (add-buffer ed buf)
  (when at (b/goto buf [(max 0 (min at (dec (b/line-count buf)))) 0]))
  buf)

(defn remove-list-item
  "Take the item at `index` out of list buffer `buf`, leaving the cursor
  on the one that follows."
  [buf index]
  (array/remove (buf :items) index)
  (array/remove (buf :lines) index)
  (when (empty? (buf :lines)) (array/push (buf :lines) @[]))
  (b/goto buf [(max 0 (min index (dec (length (buf :items))))) 0]))

(defcommand activate-item "Act on the list item under the cursor." [ed]
  (def buf (current ed))
  (def item (get-in buf [:items (buf :line)]))
  (when (and item (buf :activate))
    ((buf :activate) ed item)
    # A list that led somewhere else has done its job: it goes to the
    # back, so leaving where it led doesn't come back to it.
    (when (and (not= buf (current ed)) (index-of buf (ed :buffers)))
      (def now (current ed))
      (bury-buffer ed buf)
      (show-buffer ed now))))

(defed text-buffer
  "Show read-only text in a buffer called `name`, replacing any old one."
  [ed name text &opt mode]
  (def old (find |(= ($ :name) name) (ed :buffers)))
  (when old (remove-buffer ed old))
  (add-buffer ed (b/new :name name :mode (or mode :text) :read-only true :text text)))

# ------------------------------------------------------------------
# Buffers and files

# spc+23 and spc+56 walk the buffers in the order you last looked at
# them. Going back sends this buffer to the back of the queue, so
# pressing again goes further back; going forward brings the one at the
# back to the front, undoing it.
(defcommand previous-buffer
  "Show the buffer you were looking at before this one; again goes
  further back." :repeat []
  (commit-composition)
  (unless (bury-buffer (current)) (error "there's no other buffer"))
  (message ((current) :name)))

(defcommand next-buffer
  "Show the buffer at the back of the queue: the one spc+23 last left,
  or the one not looked at for longest." :repeat [ed]
  (commit-composition ed)
  (def recent (note-viewed ed))
  (def buf (last (filter |(and (not= $ (current ed)) (index-of $ (ed :buffers))) recent)))
  (unless buf (error "there's no other buffer"))
  (show-buffer ed buf)
  (note-viewed ed)
  (message ed (buf :name)))

(defcommand switch-to-buffer "Show a buffer by name." [(buf :buffer "buffer")]
  (show-buffer buf))

(defcommand create-buffer "Make a new empty buffer." [(name :string "name")]
  (def name (string/trim name))
  (add-buffer (b/new :name (if (empty? name) "untitled" name))))

(defcommand kill-buffer "Close this buffer." []
  (def buf (current))
  (when (and (buf :modified) (buf :file)
             (not (y-or-n? (string (buf :name) " is modified; close anyway?"))))
    (cancelled))
  (remove-buffer buf)
  # Where you are now, as when switching.
  (message ((current) :name)))

(defcommand bury-buffer
  "Leave this buffer without closing it, and go back to the one you
  were looking at before." []
  (commit-composition)
  (def buf (current))
  (unless (bury-buffer buf) (error "there's no other buffer"))
  (message ((current) :name)))

(defn buffer-folder
  "The folder a buffer is about: the one it shows, or its file's, or
  the one Dot was started in."
  [buf]
  (def dir (or (buf :directory)
               (when-let [f (or (buf :file) (get-in buf [:document :source]))]
                 (folder-of (absolute f)))))
  (if (and dir (= :directory (os/stat dir :mode))) dir (os/cwd)))

(defn short-home
  "A path with the home folder written ~."
  [p]
  (def home (os/getenv "HOME" ""))
  (cond (empty? home) p
        (= p home) "~"
        (string/has-prefix? (string home "/") p) (string "~" (string/slice p (length home)))
        p))

(defed read-path
  "Read a file path, starting from the current buffer's folder and
  completing with spc+45; ~ means the home folder."
  [ed lbl &opt completer]
  (def here (short-home (buffer-folder (current ed))))
  (path-typed (read-field ed lbl :tables (ed-setting ed :code-table)
                          :completer (or completer file-completer)
                          :initial (if (string/has-suffix? "/" here) here (string here "/"))
                          :history :file)))

(defcommand cd
  "Change the folder this buffer works in: where shell commands run,
  and where spc+f o and the like start. In the file manager, show that
  folder." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (when (buf :claude)
    (error "a conversation's folder can't change; spc+m n starts one in another"))
  (def typed (read-path ed "cd:"))
  (when (empty? typed) (cancelled))
  (def dir (string/trimr (if (string/has-prefix? "/" typed) typed (path/join (buffer-folder buf) typed)) "/"))
  (def dir (if (empty? dir) "/" dir))
  (unless (= :directory (os/stat dir :mode)) (error (string "no folder " (short-home dir))))
  (def dir (os/realpath dir))
  (if (= :files (buf :mode))
    ((get-in modes [:files :open]) ed dir)
    (do (put buf :directory dir)
        (message ed (short-home dir)))))

(defcommand pwd
  "Say the folder this buffer works in: where shell commands run, and
  where spc+f o and the like start." []
  (message (short-home (buffer-folder (current)))))

(defed visit-text
  "Show a file as text in a new buffer, reporting any folder or file
  settings that were ignored."
  [ed path]
  (def buf (add-buffer ed (b/load-file path)))
  (run-mode-hooks ed buf)
  (run-hooks :after-visit ed buf)
  (def problems (get buf :settings-problems []))
  (unless (empty? problems) (message ed (string/join problems "; ")))
  buf)

(defn run-program
  "Run a program (args: its name, then its arguments) and return what
  it printed; an error if it failed. `needed-for` finishes the message
  when the program isn't there: \"to view documents\"."
  [args needed-for]
  (def [ok res] (protect (sh/exec-slurp-all ;args)))
  (unless ok (error (string "can't run " (first args) "; Dot needs it " needed-for)))
  (unless (= 0 (res :status))
    (error (string (first args) ": "
                   (or (first (filter |(not (empty? $)) (string/split "\n" (res :err))))
                       (string "failed on " (last args))))))
  (res :out))

# Programs Dot has started
# ------------------------
# Every program Dot starts and doesn't wait for is kept here, so that
# none is left running when Dot quits: spawn-program does it, and so
# must anything that calls os/spawn itself (track-process). Most end of
# themselves once their input closes; stop-processes, further on, ends
# the rest.

(def- processes @[])

(defn- running?
  "Whether `proc` is still running: not reaped by Janet, and on Linux
  not a zombie either. A reaped process's pid may already be someone
  else's, so it's never signalled."
  [proc]
  (and (nil? (get proc :return-code))
       (let [stat (protect (slurp (string "/proc/" (proc :pid) "/stat")))]
         (if (in stat 0)
           # The state follows the name in brackets, which may itself
           # hold spaces or brackets.
           (let [s (in stat 1)
                 after (string/slice s (inc (last (string/find-all ")" s))))]
             (not= "Z" (string/slice (string/triml after) 0 1)))
           false))))

(defn track-process
  "Keep `proc`, as os/spawn returns it, to be stopped when Dot quits.
  Returns it."
  [proc]
  (def live (filter running? processes))
  (array/clear processes)
  (array/concat processes live)
  (array/push processes proc)
  proc)

(defn spawn-program
  "Start a program (args: its name, then its arguments) without waiting
  for it, and return the process, as os/spawn does. It never shares
  Dot's own input: unless :in says otherwise it has nothing to read (a
  program that waits for input it will never get hangs). :out and :err
  are pipes unless given (:err :out sends errors down the same pipe).
  :dir is the folder to start it in; :env, extra environment (name ->
  value). If it's still running when Dot quits, it's stopped then."
  [args &named in out err dir env]
  (def null (when (nil? in) (file/open "/dev/null" :r)))
  (def was (os/cwd))
  (def redirect {:in (or in null) :out (or out :pipe) :err (or err :pipe)})
  (when dir (os/cd dir))
  (defer (do (when dir (os/cd was)) (when null (:close null)))
    (track-process
      (if env
        (os/spawn args :pe (merge (os/environ) env redirect))
        (os/spawn args :p redirect)))))

(defn program-result
  "Run a program to its end and return {:status :out :err}, whatever its
  status. `input`, if given, is put on its standard input, which other
  users can't see as they can its arguments. It waits without holding
  anything else up when called in a fiber of its own (ev/spawn)."
  [args &opt input]
  (def [ok proc] (protect (spawn-program args :in (when input :pipe))))
  (unless ok (error (string "can't run " (first args))))
  (def out @"")
  (def err @"")
  (ev/gather
    (when input
      (protect (:write (proc :in) input))
      (protect (:close (proc :in))))
    (while (:read (proc :out) 4096 out))
    (while (:read (proc :err) 4096 err)))
  (def status (os/proc-wait proc))
  (protect (:close proc))
  {:status status :out (string out) :err (string err)})

(defn set-list-items
  "Show other items in list buffer `buf`, keeping the cursor on the item
  it was on, as `key-of` knows it, if that's still there."
  [buf items line-of key-of]
  (def line (buf :line))
  (def here (when-let [it (get (buf :items) line)] (key-of it)))
  (put buf :items (array ;items))
  (put buf :lines (if (empty? items) @[@[]] (map |(array ;(n/utf8-decode (line-of $))) items)))
  (def at (or (find-index |(= here (key-of $)) items) (min line (max 0 (dec (length items))))))
  (b/goto buf [at 0]))

(defn stop-program
  "Stop a process and everything it started: a shell command is often
  a shell with the real work running under it."
  [proc]
  (def pid (proc :pid))
  (def [ok listing] (protect (sh/exec-slurp "ps" "-A" "-o" "pid=,ppid=")))
  (def kids @{})
  (when ok
    (each line (string/split "\n" listing)
      (def [p pp] (map scan-number (filter |(not (empty? $)) (string/split " " line))))
      (when (and p pp) (put kids pp (array/push (get kids pp @[]) p)))))
  (def all @[])
  (defn gather [p] (each k (get kids p []) (gather k)) (array/push all p))
  (gather pid)
  (protect (os/execute ["kill" ;(map string all)] :p)))

(defn stop-processes
  "End every program Dot started that is still running: close each one's
  input, which is all most need, wait up to `grace` seconds (1) for them
  to go, then send what's left and everything it started SIGTERM
  (stop-program) and, half a second on, SIGKILL."
  [&opt grace]
  (def grace (or grace 1))
  (defn wait-for [seconds]
    (def until (+ (os/clock :monotonic) seconds))
    (while (and (some running? processes) (< (os/clock :monotonic) until))
      (os/sleep 0.05)))
  (each p processes
    (when (running? p)
      (def in (p :in))
      (when (and in (not (number? in))) (protect (:close in)))))
  (wait-for grace)
  (each p processes (when (running? p) (stop-program p)))
  (wait-for 0.5)
  (each p processes (when (running? p) (protect (os/proc-kill p false :kill))))
  (array/clear processes))

(def dot-root
  "The folder Dot itself is in."
  (let [here (os/realpath (dyn :current-file))]
    (folder-of (folder-of here))))

(defn find-program
  "Where program `name` is: a path as given, else Dot's build/bin,
  ~/.dot.d/bin, then each folder on PATH. Nil if nowhere."
  [name]
  (def name (expand-home name))
  (if (string/find "/" name)
    (when (os/stat name) name)
    (some |(let [p (string $ "/" name)] (when (= :file (os/stat p :mode)) p))
          (array/concat @[(string dot-root "/build/bin") (string (dot-home) "/bin")]
                        (string/split ":" (or (os/getenv "PATH") ""))))))

(defn- opener-for
  "How a file called `name` is shown, if not as text: the :open of the
  mode auto-modes gives it (loading the mode's module if need be)."
  [name]
  (when-let [mode (b/auto-mode name)]
    (ensure-mode mode)
    (get-in modes [mode :open])))

(defed visit
  "Show a file: as text in a new buffer, or the way its mode's :open
  says."
  [ed path]
  (def name (path/basename path))
  (cond
    # A folder opens in the file manager.
    (and (= :directory (os/stat path :mode)) (get-in modes [:files :open]))
    ((get-in modes [:files :open]) ed path)
    (if-let [open (opener-for name)]
      (open ed path)
      (visit-text ed path))))

(defn doc-file
  "Where Dot's document `name` is: beside its source (Dot run from its
  repository), else in ~/.dot.d/doc, where make install puts them. Nil
  if neither has it."
  [name]
  (find os/stat [(string dot-root "/doc/" name) (string (dot-home) "/doc/" name)]))

(defn- read-doc [ed name missing]
  (def file (doc-file name))
  (unless file (error missing))
  (ensure-mode :document)
  ((get-in modes [:document :open]) ed file)
  (message ed "c folds it to sections, return opens one, o lists every heading"))

(defcommand dot-manual
  "Read Dot's manual: its keys, its settings, and each thing it does." [ed]
  (read-doc ed "manual.md" "the manual isn't here"))

(defcommand dot-reference
  "Read Dot's reference: every command, setting, mode and function,
  from the descriptions in its source." [ed]
  (read-doc ed "reference.md" "no reference here; make reference writes it"))

(defcommand janet-reference
  "Read the Janet reference: the language guide from janet-lang.org, then
  every function, macro and value Janet has, from its own documentation." [ed]
  (read-doc ed "janet-reference.md" "no Janet reference here; make janet-reference writes it"))

(defcommand dot-licence "Read Dot's licence, the GNU General Public License." []
  (def file (or (doc-file "COPYING") (find os/stat [(string dot-root "/COPYING")])))
  (unless file (error "the licence isn't here"))
  (visit-text file)
  (put (current) :read-only true))

(defcommand open-file "Open a file." [(path :file "file")]
  (visit path))

(defed buffer-for-file
  "Show the buffer of `file`, opening the file if no buffer has it, and
  return the buffer."
  [ed file]
  (def a (absolute file))
  (if-let [buf (find |(when-let [f ($ :file)] (= a (absolute f))) (ed :buffers))]
    (show-buffer ed buf)
    (do (visit ed a) (current ed))))

(defn path-at
  "The file name under or just before the cursor in `buf`, or nil: the
  run of characters around it that aren't blanks, quotes or brackets,
  less any punctuation ending it."
  [buf]
  (def line (b/line-at buf (buf :line)))
  (def stops (string/bytes " \t\"'`()[]{}<>,;"))
  (def ok? |(not (index-of $ stops)))
  (var a (min (buf :col) (length line)))
  (var z a)
  (while (and (> a 0) (ok? (in line (dec a)))) (-- a))
  (while (and (< z (length line)) (ok? (in line z))) (++ z))
  (def text (string/trimr (n/utf8-encode (array/slice line a z)) ".:!?"))
  (unless (empty? text) text))

(defn place-named
  "[path line col] for text naming a file, maybe with :line and
  :column after it as compilers, tests and grep write them
  (dot/tags.janet:12:5); line and col count from 0 and may be nil. A
  path not starting / or ~ is from `folder`. Nil if no such file."
  [folder text]
  (def parts (string/split ":" text))
  (defn whole [p] (if (or (string/has-prefix? "/" p) (string/has-prefix? "~" p))
                    (absolute p)
                    (absolute (string folder "/" p))))
  (defn number-at [i] (when-let [v (scan-number (get parts i ""))]
                        (when (and (= v (math/floor v)) (>= v 1)) (dec v))))
  (var found nil)
  (loop [k :down-to [(length parts) 1] :until found]
    (def p (whole (string/join (array/slice parts 0 k) ":")))
    (when (and (not (empty? (get parts 0))) (os/stat p))
      (def line (number-at k))
      (set found [p line (when line (number-at (inc k)))])))
  found)

(defcommand open-this-file
  "Open the file named at the cursor, its path from this buffer's folder
  if it doesn't start / or ~. Written file:line or file:line:column, as
  compilers, tests and grep give it, it goes to that line. A file
  already open is shown, not opened again." [ed]
  (commit-composition)
  (def buf (current ed))
  (def text (or (path-at buf) (error "no file name at the cursor")))
  (def [file line col] (or (place-named (buffer-folder buf) text)
                           (error (string "no file " text))))
  (if (= :directory (os/stat file :mode))
    (visit ed file)
    (let [there (buffer-for-file ed file)]
      (when line
        (def l (min line (dec (b/line-count there))))
        (b/goto there [l (min (or col 0) (b/line-length there l))])))))

(defcommand revert-buffer
  "Read this buffer's file again, as it is now, after asking if you've
  changes that would be lost. The cursor stays where it was, as near as
  it can." []
  (commit-composition)
  (def buf (current))
  (cond
    # A document is shown afresh from its file.
    (buf :document) (call-command :document/redisplay)
    (nil? (buf :file)) (error "this buffer has no file")
    (do
      (def path (buf :file))
      (unless (os/stat path) (error (string (short-home path) " isn't there any more")))
      (when (and (buf :modified)
                 (not (y-or-n? (string "throw away your changes to " (buf :name) "?"))))
        (cancelled))
      (def at (b/point buf))
      (remove-buffer buf)
      (visit path)
      (def new (current))
      (b/goto new at)
      (message (string "read " (new :name) " again")))))

(defcommand copy-file-name
  "Put the whole path of this buffer's file (or the folder it shows) in
  the copy ring, for spc+p." [ed]
  (def buf (current ed))
  (def p (or (when-let [f (or (buf :file) (get-in buf [:document :source]))] (absolute f))
             (buf :directory)
             (error "this buffer has no file")))
  (ring-push ed (n/utf8-decode p))
  (message ed (string "copied " (short-home p))))

(defcommand rename-buffer "Give this buffer another name. Its file keeps its own." [ed]
  (def buf (current ed))
  (def name (string/trim (read-field ed "new name:" :initial (buf :name))))
  (when (empty? name) (cancelled))
  (when (find |(and (not= $ buf) (= name ($ :name))) (ed :buffers))
    (error (string "there's a buffer called " name " already")))
  (put buf :name name)
  (message ed name))

(defcommand insert-file "Insert a file's contents at the cursor." [(path :file "insert file")]
  (unless (os/stat path) (error (string "no file " path)))
  (def other (b/load-file path))
  (def buf (current))
  (def text (b/text other))
  (if (= (b/source-format other) (b/source-format buf))
    (b/insert-string buf text)
    (error "can't mix braille and print files yet; translate first")))

(defcommand save-as "Save the buffer to a new file." [ed (path :file "save as")]
  (def buf (current ed))
  (run-hooks :before-save ed buf)
  (def p (b/save-file buf path))
  (message ed (string "saved " p))
  (run-hooks :after-save ed buf))

(defcommand save "Save the buffer to its file." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (if (buf :file)
    (do (run-hooks :before-save ed buf)
        (def p (b/save-file buf))
        (message ed (string "saved " p))
        (run-hooks :after-save ed buf))
    (call-command ed :save-as)))

(defcommand buffer-manager "List buffers; return shows one." [ed]
  (commit-composition ed)
  (def bufs (filter |(not= ($ :name) "buffers") (ed :buffers)))
  (list-buffer ed "buffers" bufs
               (fn [buf] (string/join (filter truthy? [(buf :name)
                                                       (when (buf :modified) "modified")
                                                       (buf :file)])
                                      ", "))
               (fn [ed buf] (show-buffer ed buf))))

(defcommand janet "Show the Janet interaction buffer." [ed]
  (commit-composition ed)
  (if-let [buf (find |(= ($ :name) "janet") (ed :buffers))]
    (show-buffer ed buf)
    (let [buf (add-buffer ed (b/new :name "janet"))]
      (set-major-mode ed buf :janet))))

# ------------------------------------------------------------------
# Applications

(def applications
  "Registered applications for the menu (spc+13478): {:name :doc :command}."
  @[])

(defn register-application
  "Add an application to the menu, run by command `command`."
  [name command &opt docstring]
  (def old (find-index |(= ($ :name) name) applications))
  (def entry {:name name :command command :file (dyn :current-file)
              :doc (or docstring (get-in commands [command :doc]) "")})
  (if old (put applications old entry) (array/push applications entry)))

(put wiring :add-application (fn [title command] (register-application title command)))

(defcommand application-menu "Choose an application to run." []
  (commit-composition)
  (list-buffer "applications" applications
            |($ :name)
            (fn [ed app]
              (remove-buffer ed (current ed))
              (call-command ed (app :command)))))

(register-application "file manager" :files/open)
(register-application "buffer manager" :buffer-manager)
(register-application "janet" :janet)
(register-application "messages" :view-messages)
(register-application "manual" :dot-manual)
(register-application "reference" :dot-reference)

