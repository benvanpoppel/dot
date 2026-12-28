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

(import ./native)
(import spork/path)
(import spork/sh)
(import ./paths :export true)
(import ./cells)
(import ./buffer)
(import ./render)
(import ./tables)
(import ./formats)
(import ./editor :prefix "" :export true)
(import ./modes :prefix "" :export true)
(import ./editing :prefix "" :export true)
(import ./evaluation :prefix "" :export true)

# ------------------------------------------------------------------
# Completers (spc+45 at a prompt)

(defn command/completer
  "Completer: every command's name, and each name after its prefix."
  [_]
  (def names (map string (keys command/defined)))
  (distinct [;names ;(keep |(when-let [i (string/find "/" $)] (string/slice $ (inc i))) names)]))

(defn buffer/completer
  "A completer for the buffers by name."
  []
  (fn [_] (map |($ :name) (editor/buffers))))

(defn paths/typed
  "The path meant by what was typed after a folder already there: a
  second start (// or /~/) begins again from the root or the home
  folder, so the folder needn't be deleted first."
  [text]
  (var s (string/trim text))
  (when-let [i (last (string/find-all "//" s))] (set s (string/slice s (inc i))))
  (when-let [i (last (string/find-all "/~/" s))] (set s (string/slice s (inc i))))
  (paths/expand-home s))

(defn paths/completer
  "Paths that extend `text`; folders end in /. A leading ~ is kept."
  [text]
  (def slash (last (string/find-all "/" text)))
  (def dir-part (if slash (string/slice text 0 (inc slash)) ""))
  # What was typed may start again part way (// or /~/): look where
  # that leads, but offer the text as it was typed, carried on.
  (def real (paths/typed dir-part))
  (def dir (if (empty? real) "." real))
  (def entries (or (try (os/dir dir) ([_] nil)) @[]))
  (def full |(string (if (= dir ".") "" real) $))
  (map |(string dir-part $ (if (= :directory (os/stat (full $) :mode)) "/" ""))
       (filter |(or (string/has-prefix? "." (string/slice text (length dir-part)))
                    (not (string/has-prefix? "." $)))
               entries)))

(defn tables/completer
  "liblouis table names, your merged tables, or paths."
  [text]
  (if (string/find "/" text)
    (paths/completer text)
    (let [base |(path/basename $)
          user (try (filter |(string/has-suffix? ".ctb" $) (os/dir (tables/folder))) ([_] @[]))]
      (array/concat (map base (native/louis-list-tables))
                    (map |(string (tables/folder) "/" $) user)))))

# ------------------------------------------------------------------
# List buffers
#
# A list buffer is read-only, one item per line. Return (dot 8, spc+8 or
# spc+e) acts on the item under the cursor.

(defn list/open
  "Show `items` in a read-only buffer called `name`, replacing any old
  one. `line-of` makes an item's line; `activate` is called with ed and
  the item when the reader presses return on it. Options:
  :braille  (fn [item]) making an item's line as braille cells (code
            points), to show as it is, in place of `line-of`
  :keys     more keys for this list: key -> (fn [item index]), as
            {(key/letter \"145\") (fn [item i] ...)}
  :at       the item to start on (its index)"
  [name items line-of activate &named braille keys at]
  (def old (find |(= ($ :name) name) (editor/buffers)))
  (when old (buffer/remove old))
  (def buf (buffer/make :name name :mode :list :read-only true
                  :text (if braille "" (string/join (map line-of items) "\n"))))
  (when braille
    (settings/set-local buf :source-format :braille)
    (put buf :lines (if (empty? items) @[@[]] (map |(array ;(braille $)) items))))
  (put buf :items items)
  (put buf :activate activate)
  (when keys
    (put buf :key-handler
         (fn [ev]
           (when-let [f (get keys (key/of-event ev))]
             (fn []
               (def i (buf :line))
               (when (< i (length (buf :items))) (f (in (buf :items) i) i)))))))
  (buffer/add buf)
  (when at (buffer/goto buf [(max 0 (min at (dec (buffer/line-count buf)))) 0]))
  buf)

(defn list/remove-item
  "Take the item at `index` out of list buffer `buf`, leaving the cursor
  on the one that follows."
  [buf index]
  (array/remove (buf :items) index)
  (array/remove (buf :lines) index)
  (when (empty? (buf :lines)) (array/push (buf :lines) @[]))
  (buffer/goto buf [(max 0 (min index (dec (length (buf :items))))) 0]))

(defcommand buffer/bury
  "Leave a buffer without closing it, this one if none is given: show
  the one you were looking at before, and put this one at the back of
  the queue. Returns the buffer now showing, or nil if there is no
  other." [buf]
  (when (called-as-command?) (editor/commit-composition))
  (def buf (or buf (buffer/current)))
  (def ed (editor))
  (def recent (buffer/note-viewed))
  (def other (find |(and (not= $ buf) (index-of $ (editor/buffers))) recent))
  (when other
    (when-let [i (index-of buf recent)] (array/remove recent i))
    (array/push recent buf)
    (when (= buf (buffer/current))
      (put ed :buffer other)
      (buffer/note-viewed)))
  (when (called-as-command?)
    (unless other (error "no other buffer"))
    (message ((buffer/current) :name)))
  other)

(defcommand list/activate "Act on the list item under the cursor." []
  (def buf (buffer/current))
  (def item (get-in buf [:items (buf :line)]))
  (when (and item (buf :activate))
    ((buf :activate) item)
    # A list that led somewhere else has done its job: it goes to the
    # back, so leaving where it led doesn't come back to it.
    (when (and (not= buf (buffer/current)) (index-of buf (editor/buffers)))
      (def now (buffer/current))
      (buffer/bury buf)
      (buffer/show now))))

(defn buffer/show-text
  "Show read-only text in a buffer called `name`, replacing any old one."
  [name text &opt mode]
  (def old (find |(= ($ :name) name) (editor/buffers)))
  (when old (buffer/remove old))
  (buffer/add (buffer/make :name name :mode (or mode :text) :read-only true :text text)))

# ------------------------------------------------------------------
# Buffers and files

# spc+23 and spc+56 walk the buffers in the order you last looked at
# them. Going back sends this buffer to the back of the queue, so
# pressing again goes further back; going forward brings the one at the
# back to the front, undoing it.
(defcommand buffer/backward
  "Show the buffer you were looking at before this one; again goes
  further back." :repeat []
  (editor/commit-composition)
  (unless (buffer/bury (buffer/current)) (error "no other buffer"))
  (message ((buffer/current) :name)))

(defcommand buffer/forward
  "Show the buffer at the back of the queue: the one spc+23 last left,
  or the one not looked at for longest." :repeat []
  (editor/commit-composition)
  (def recent (buffer/note-viewed))
  (def buf (last (filter |(and (not= $ (buffer/current)) (index-of $ (editor/buffers))) recent)))
  (unless buf (error "no other buffer"))
  (buffer/show buf)
  (buffer/note-viewed)
  (message (buf :name)))

(defcommand buffer/switch "Show a buffer by name." [(buf :buffer "buffer")]
  (buffer/show buf))

(defcommand buffer/create "Make a new empty buffer." [(name :string "name")]
  (def name (string/trim name))
  (buffer/add (buffer/make :name (if (empty? name) "untitled" name))))

(defcommand buffer/kill "Close this buffer." []
  (def buf (buffer/current))
  (when (and (buf :modified) (buf :file)
             (not (prompts/y-or-n? (string (buf :name) " is modified; close anyway?"))))
    (command/abandon))
  (buffer/remove buf)
  # Where you are now, as when switching.
  (message ((buffer/current) :name)))


(defn buffer/folder
  "The folder a buffer is about: the one it shows, or its file's, or
  the one Dot was started in."
  [buf]
  (def dir (or (buf :directory)
               (when-let [f (or (buf :file) (get-in buf [:document :source]))]
                 (paths/folder-of (paths/absolute f)))))
  (if (and dir (= :directory (os/stat dir :mode))) dir (os/cwd)))

(defn paths/short-home
  "A path with the home folder written ~."
  [p]
  (def home (os/getenv "HOME" ""))
  (cond (empty? home) p
        (= p home) "~"
        (string/has-prefix? (string home "/") p) (string "~" (string/slice p (length home)))
        p))

(defn prompts/read-path
  "Read a file path, starting from the current buffer's folder and
  completing with spc+45; ~ means the home folder."
  [lbl &opt completer]
  (def here (paths/short-home (buffer/folder (buffer/current))))
  (paths/typed (prompts/read-field lbl :tables (settings/current :code-table)
                          :completer (or completer paths/completer)
                          :initial (if (string/has-suffix? "/" here) here (string here "/"))
                          :history :file)))

(defcommand buffer/cd
  "Change the folder this buffer works in: where shell commands run,
  and where spc+f o and the like start. In the file manager, show that
  folder." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (when (buf :claude)
    (error "a conversation's folder can't change; spc+m n starts one in another"))
  (def typed (prompts/read-path "cd:"))
  (when (empty? typed) (command/abandon))
  (def dir (string/trimr (if (string/has-prefix? "/" typed) typed (path/join (buffer/folder buf) typed)) "/"))
  (def dir (if (empty? dir) "/" dir))
  (unless (= :directory (os/stat dir :mode)) (error (string "no folder " (paths/short-home dir))))
  (def dir (os/realpath dir))
  (if (= :files (buf :mode))
    ((get-in modes/defined [:files :open]) dir)
    (do (put buf :directory dir)
        (message (paths/short-home dir)))))

(defcommand buffer/pwd
  "Say the folder this buffer works in: where shell commands run, and
  where spc+f o and the like start." []
  (message (paths/short-home (buffer/folder (buffer/current)))))

(defn buffer/visit-text
  "Show a file as text in a new buffer, reporting any folder or file
  settings that were ignored."
  [path]
  (def buf (buffer/add (buffer/load-file path)))
  (modes/run-hooks buf)
  (hooks/run-hooks :after-visit buf)
  (def problems (get buf :settings-problems []))
  (unless (empty? problems) (message (string/join problems "; ")))
  buf)

(defn program/run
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
# none is left running when Dot quits: program/spawn does it, and so
# must anything that calls os/spawn itself (program/track). Most end of
# themselves once their input closes; program/stop-all, further on, ends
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

(defn program/track
  "Keep `proc`, as os/spawn returns it, to be stopped when Dot quits.
  Returns it."
  [proc]
  (def live (filter running? processes))
  (array/clear processes)
  (array/concat processes live)
  (array/push processes proc)
  proc)

(defn program/spawn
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
    (program/track
      (if env
        (os/spawn args :pe (merge (os/environ) env redirect))
        (os/spawn args :p redirect)))))

(defn program/result
  "Run a program to its end and return {:status :out :err}, whatever its
  status. `input`, if given, is put on its standard input, which other
  users can't see as they can its arguments. It waits without holding
  anything else up when called in a fiber of its own (ev/spawn)."
  [args &opt input]
  (def [ok proc] (protect (program/spawn args :in (when input :pipe))))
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

(defn list/set-items
  "Show other items in list buffer `buf`, keeping the cursor on the item
  it was on, as `key-of` knows it, if that's still there."
  [buf items line-of key-of]
  (def line (buf :line))
  (def here (when-let [it (get (buf :items) line)] (key-of it)))
  (put buf :items (array ;items))
  (put buf :lines (if (empty? items) @[@[]] (map |(array ;(native/utf8-decode (line-of $))) items)))
  (def at (or (find-index |(= here (key-of $)) items) (min line (max 0 (dec (length items))))))
  (buffer/goto buf [at 0]))

(defn program/stop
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

(defn program/stop-all
  "End every program Dot started that is still running: close each one's
  input, which is all most need, wait up to `grace` seconds (1) for them
  to go, then send what's left and everything it started SIGTERM
  (program/stop) and, half a second on, SIGKILL."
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
  (each p processes (when (running? p) (program/stop p)))
  (wait-for 0.5)
  (each p processes (when (running? p) (protect (os/proc-kill p false :kill))))
  (array/clear processes))

(def paths/dot-root
  "The folder Dot itself is in."
  (let [here (os/realpath (dyn :current-file))]
    (paths/folder-of (paths/folder-of here))))

(defn program/which
  "Where program `name` is: a path as given, else Dot's build/bin,
  ~/.dot.d/bin, then each folder on PATH. Nil if nowhere."
  [name]
  (def name (paths/expand-home name))
  (if (string/find "/" name)
    (when (os/stat name) name)
    (some |(let [p (string $ "/" name)] (when (= :file (os/stat p :mode)) p))
          (array/concat @[(string paths/dot-root "/build/bin") (string (paths/dot-home) "/bin")]
                        (string/split ":" (or (os/getenv "PATH") ""))))))

(defn- opener-for
  "How a file called `name` is shown, if not as text: the :open of the
  mode auto-modes gives it (loading the mode's module if need be)."
  [name]
  (when-let [mode (buffer/auto-mode name)]
    (modes/ensure mode)
    (get-in modes/defined [mode :open])))

(defn buffer/visit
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
      (buffer/visit-text path))))

(defn paths/doc-file
  "Where Dot's document `name` is: beside its source (Dot run from its
  repository), else in ~/.dot.d/doc, where make install puts them. Nil
  if neither has it."
  [name]
  (find os/stat [(string paths/dot-root "/doc/" name) (string (paths/dot-home) "/doc/" name)]))

(defn- read-doc [name missing]
  (def file (paths/doc-file name))
  (unless file (error missing))
  (modes/ensure :document)
  ((get-in modes/defined [:document :open]) file)
  (message "c folds it to sections, return opens one, o lists every heading"))

(defcommand help/manual
  "Read Dot's manual: its keys, its settings, and each thing it does." []
  (read-doc "manual.md" "the manual isn't here"))

(defcommand help/reference
  "Read Dot's reference: every command, setting, mode and function,
  from the descriptions in its source." []
  (read-doc "reference.md" "no reference here; make reference writes it"))

(defcommand help/janet-reference
  "Read the Janet reference: the language guide from janet-lang.org, then
  every function, macro and value Janet has, from its own documentation." []
  (read-doc "janet-reference.md" "no Janet reference here; make janet-reference writes it"))

(defcommand help/licence "Read Dot's licence, the GNU General Public License." []
  (def file (or (paths/doc-file "COPYING") (find os/stat [(string paths/dot-root "/COPYING")])))
  (unless file (error "the licence isn't here"))
  (buffer/visit-text file)
  (put (buffer/current) :read-only true))

(defcommand buffer/open-file "Open a file." [(path :file "file")]
  (buffer/visit path))

(defn buffer/for-file
  "Show the buffer of `file`, opening the file if no buffer has it, and
  return the buffer."
  [file]
  (def a (paths/absolute file))
  (if-let [buf (find |(when-let [f ($ :file)] (= a (paths/absolute f))) (editor/buffers))]
    (buffer/show buf)
    (do (buffer/visit a) (buffer/current))))

(defn paths/at-cursor
  "The file name under or just before the cursor in `buf`, or nil: the
  run of characters around it that aren't blanks, quotes or brackets,
  less any punctuation ending it."
  [buf]
  (def line (buffer/line-at buf (buf :line)))
  (def stops (string/bytes " \t\"'`()[]{}<>,;"))
  (def ok? |(not (index-of $ stops)))
  (var a (min (buf :col) (length line)))
  (var z a)
  (while (and (> a 0) (ok? (in line (dec a)))) (-- a))
  (while (and (< z (length line)) (ok? (in line z))) (++ z))
  (def text (string/trimr (native/utf8-encode (array/slice line a z)) ".:!?"))
  (unless (empty? text) text))

(defn paths/place-named
  "[path line col] for text naming a file, maybe with :line and
  :column after it as compilers, tests and grep write them
  (dot/tags.janet:12:5); line and col count from 0 and may be nil. A
  path not starting / or ~ is from `folder`. Nil if no such file."
  [folder text]
  (def parts (string/split ":" text))
  (defn whole [p] (if (or (string/has-prefix? "/" p) (string/has-prefix? "~" p))
                    (paths/absolute p)
                    (paths/absolute (string folder "/" p))))
  (defn number-at [i] (when-let [v (scan-number (get parts i ""))]
                        (when (and (= v (math/floor v)) (>= v 1)) (dec v))))
  (var found nil)
  (loop [k :down-to [(length parts) 1] :until found]
    (def p (whole (string/join (array/slice parts 0 k) ":")))
    (when (and (not (empty? (get parts 0))) (os/stat p))
      (def line (number-at k))
      (set found [p line (when line (number-at (inc k)))])))
  found)

(defcommand buffer/open-file-at-cursor
  "Open the file named at the cursor, its path from this buffer's folder
  if it doesn't start / or ~. Written file:line or file:line:column, as
  compilers, tests and grep give it, it goes to that line. A file
  already open is shown, not opened again." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def text (or (paths/at-cursor buf) (error "no file name at the cursor")))
  (def [file line col] (or (paths/place-named (buffer/folder buf) text)
                           (error (string "no file " text))))
  (if (= :directory (os/stat file :mode))
    (buffer/visit file)
    (let [there (buffer/for-file file)]
      (when line
        (def l (min line (dec (buffer/line-count there))))
        (buffer/goto there [l (min (or col 0) (buffer/line-length there l))])))))

(defcommand buffer/revert
  "Read this buffer's file again, as it is now, after asking if you've
  changes that would be lost. The cursor stays where it was, as near as
  it can." []
  (editor/commit-composition)
  (def buf (buffer/current))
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
      (def at (buffer/point buf))
      (buffer/remove buf)
      (buffer/visit path)
      (def new (buffer/current))
      (buffer/goto new at)
      (message (string "read " (new :name) " again")))))

(defcommand buffer/copy-file-name
  "Put the whole path of this buffer's file (or the folder it shows) in
  the copy ring, for spc+p." []
  (def buf (buffer/current))
  (def p (or (when-let [f (or (buf :file) (get-in buf [:document :source]))] (paths/absolute f))
             (buf :directory)
             (error "this buffer has no file")))
  (editing/ring-push (native/utf8-decode p))
  (message (string "copied " (paths/short-home p))))

(defcommand buffer/rename "Give this buffer another name. Its file keeps its own." []
  (def buf (buffer/current))
  (def name (string/trim (prompts/read-field "new name:" :initial (buf :name))))
  (when (empty? name) (command/abandon))
  (when (find |(and (not= $ buf) (= name ($ :name))) (editor/buffers))
    (error (string "there's a buffer called " name " already")))
  (put buf :name name)
  (message name))

(defcommand buffer/insert-file "Insert a file's contents at the cursor." [(path :file "insert file")]
  (unless (os/stat path) (error (string "no file " path)))
  (def other (buffer/load-file path))
  (def buf (buffer/current))
  (def contents (buffer/text other))
  (if (= (buffer/source-format other) (buffer/source-format buf))
    (buffer/insert-string buf contents)
    (error "can't mix braille and print files yet; translate first")))

(defcommand buffer/save-as "Save the buffer to a new file." [(path :file "save as")]
  (def buf (buffer/current))
  (hooks/run-hooks :before-save buf)
  (def p (buffer/save-file buf path))
  (message (string "saved " p))
  (hooks/run-hooks :after-save buf))

(defcommand buffer/save "Save the buffer to its file." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (if (buf :file)
    (do (hooks/run-hooks :before-save buf)
        (def p (buffer/save-file buf))
        (message (string "saved " p))
        (hooks/run-hooks :after-save buf))
    (call-command :buffer/save-as)))

(defcommand buffer/manager "List buffers; return shows one." []
  (editor/commit-composition)
  (def bufs (filter |(not= ($ :name) "buffers") (editor/buffers)))
  (list/open "buffers" bufs
               (fn [buf] (string/join (filter truthy? [(buf :name)
                                                       (when (buf :modified) "modified")
                                                       (buf :file)])
                                      ", "))
               (fn [buf] (buffer/show buf))))

(defcommand help/janet "Show the Janet interaction buffer." []
  (editor/commit-composition)
  (if-let [buf (find |(= ($ :name) "janet") (editor/buffers))]
    (buffer/show buf)
    (let [buf (buffer/add (buffer/make :name "janet"))]
      (modes/set-major buf :janet))))

# ------------------------------------------------------------------
# Applications

(def apps/registered
  "Registered applications for the menu (spc+13478): {:name :doc :command}."
  @[])

(defn apps/register
  "Add an application to the menu, run by command `command`."
  [name command &opt docstring]
  (def old (find-index |(= ($ :name) name) apps/registered))
  (def entry {:name name :command command :file (dyn :current-file)
              :doc (or docstring (get-in command/defined [command :doc]) "")})
  (if old (put apps/registered old entry) (array/push apps/registered entry)))

(put hooks/wiring :add-application (fn [title command] (apps/register title command)))

(defcommand apps/menu "Choose an application to run." []
  (editor/commit-composition)
  (list/open "applications" apps/registered
            |($ :name)
            (fn [app]
              (buffer/remove (buffer/current))
              (call-command (app :command)))))

(apps/register "file manager" :files/open)
(apps/register "buffer manager" :buffer/manager)
(apps/register "janet" :help/janet)
(apps/register "messages" :help/messages)
(apps/register "manual" :help/manual)
(apps/register "reference" :help/reference)

