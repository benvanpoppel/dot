# Shell commands.
#
#   spc+sh (spc+146)      run a shell command and wait for it
#   spc+and (spc+12346)   run a shell command in the background
#   spc+123467            show *Async Shell Output*, if there is one
#
# Both run in the folder of the current buffer (its file's folder, or
# the folder the file manager is showing), with your shell ($SHELL, or
# sh), and with nothing to read from: a command that waits for typing
# gets end of input.
#
# A command you wait for shows "running" until it's done; spc+z stops
# it. One line of output shows as a message; more goes to *Shell
# Output*, which is shown. With a numeric argument (spc+u first) the
# output is inserted at the cursor instead. If it fails, the message
# gives its exit code.
#
# A command in the background writes to *Async Shell Output*, which
# stays at the back of the queue until you ask for it. Each command's
# output starts with a line "$ " and the command. A message says when
# it's done, with its exit code if it failed. In that buffer, k stops
# the commands still running.

(import spork/sh)
(import ./native :as n)
(import ./buffer :as b)
(import ./cells)
(import ./commands :prefix "")

(def async-buffer-name "*Async Shell Output*")
(def output-buffer-name "*Shell Output*")

(defmode shell-output
  "What shell commands printed. Lines are kept, in computer braille."
  :parent :prog :title "Shell")

# ------------------------------------------------------------------
# Running

(defn folder-for
  "The folder a buffer's shell commands run in."
  [buf]
  (def dir (or (buf :directory)
               (when-let [f (or (buf :file) (get-in buf [:document :source]))]
                 (folder-of (absolute f)))))
  (if (and dir (= :directory (os/stat dir :mode))) dir (os/cwd)))

(defn- spawn-shell
  "Start `command` with the shell in folder `dir`, its output and
  errors together on one pipe."
  [command dir]
  (def shell (let [s (os/getenv "SHELL")] (if (and s (os/stat s)) s "sh")))
  (def null (file/open "/dev/null" :r))
  (def was (os/cwd))
  # A new process starts in the folder Dot is in at that moment.
  (os/cd dir)
  (defer (do (os/cd was) (:close null))
    (os/spawn [shell "-c" command] :p {:in null :out :pipe :err :out})))

(defn stop-process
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

(def- escape-sequence
  (peg/compile ~(% (any (+ (* "\e[" (any (range "09" ";;" "??")) (range "@~"))
                           (* "\e" (set "()") 1)
                           "\r"
                           (<- 1))))))

(defn tidy
  "Output without colour codes and carriage returns."
  [text]
  (or (first (peg/match escape-sequence text)) text))

# ------------------------------------------------------------------
# Waiting for a command

(defn run-and-wait
  "Run a shell command in `dir` and wait: {:out :status}. From the
  event loop, spc+z stops it (an error, as cancelling is)."
  [ed command dir]
  (def proc (spawn-shell command dir))
  (def done (ev/chan 1))
  (ev/spawn
    (def out (ev/read (proc :out) :all))
    (ev/give done {:out (tidy (string (or out ""))) :status (os/proc-wait proc)}))
  (var result nil)
  (while (nil? result)
    (if-let [keys (ed :channel)]
      # Keys still arrive while it runs; only cancel does anything.
      (match (ev/select done keys)
        [:take c v] (cond (= c done) (set result v)
                          (and (= (v :kind) :chord) (= (v :dots) cancel-key))
                          (do (stop-process proc)
                              # It should end now; don't wait for ever.
                              (protect (ev/with-deadline 3 (ev/take done)))
                              (protect (:close proc))
                              (error "stopped"))))
      (set result (ev/take done))))
  (:close proc)
  result)

(defn- output-buffer
  "The buffer called `name`, made (at the back of the queue) if need be."
  [ed name]
  (or (find |(= ($ :name) name) (ed :buffers))
      (let [buf (b/new-buffer :name name :mode :shell-output :read-only true)]
        (array/push (ed :buffers) buf)
        (array/push (note-viewed ed) buf)
        buf)))

(defn- status-text [command status]
  (def short (if (> (length command) 40) (string (string/slice command 0 40) "...") command))
  (if (= status 0) (string "done: " short) (string short " failed, exit code " status)))

(defcommand shell-command
  "Run a shell command and wait for it. Its output is shown: one line
  as a message, more in *Shell Output*. With a numeric argument, the
  output is inserted at the cursor." [ed]
  (commit-composition ed)
  (def insert (ed :arg))
  (def buf (current ed))
  (def command (string/trim (read-field ed "shell:" :tables (ed-setting ed :code-table)
                                        :completer file-completer :history :shell)))
  (when (empty? command) (cancelled))
  (when (and insert (buf :read-only)) (error (string (buf :name) " is read-only")))
  (message ed (string "running " command))
  (redraw ed)
  (def {:out out :status status} (run-and-wait ed command (folder-for buf)))
  (def text (string/trimr out))
  (cond
    insert (do (b/insert-string buf text)
               (message ed (status-text command status)))
    (empty? text) (message ed (status-text command status))
    (and (not (string/find "\n" text)) (<= (length text) 200))
    (message ed (if (= status 0) text (string text "; exit code " status))
             (ed-setting ed :code-table))
    (let [o (output-buffer ed output-buffer-name)]
      (put o :lines (map n/utf8-decode (string/split "\n" text)))
      (put o :directory (folder-for buf))
      (b/goto o [0 0])
      (put ed :buffer o)
      (unless (= status 0) (message ed (status-text command status))))))

# ------------------------------------------------------------------
# Commands in the background

(defn- append-output
  "Add text to the end of an output buffer. The last line may be part
  of a line, to be carried on by what comes next."
  [buf text]
  (def at-end (= (buf :line) (dec (b/line-count buf))))
  (def parts (string/split "\n" text))
  (def lines (buf :lines))
  (array/concat (last lines) (n/utf8-decode (first parts)))
  (each p (slice parts 1) (array/push lines (n/utf8-decode p)))
  # Reading the end, you keep up with it.
  (when at-end (b/goto buf [(dec (b/line-count buf)) 0])))

(defn start-async
  "Run a shell command in the background, its output going to *Async
  Shell Output*. Returns the process."
  [ed command dir]
  (def out (output-buffer ed async-buffer-name))
  (unless (out :running) (put out :running @[]))
  (def proc (spawn-shell command dir))
  (array/push (out :running) proc)
  (put out :on-close (fn [] (each p (out :running) (stop-process p))))
  (unless (empty? (last (out :lines))) (append-output out "\n"))
  (append-output out (string "$ " command "\n"))
  (ev/spawn
    (while true
      (def chunk (ev/read (proc :out) 4096))
      (unless chunk (break))
      (def text (tidy (string chunk)))
      (post ed (fn [ed] (append-output out text))))
    (def status (os/proc-wait proc))
    (:close proc)
    (post ed (fn [ed]
               (when-let [i (index-of proc (out :running))] (array/remove (out :running) i))
               (unless (empty? (last (out :lines))) (append-output out "\n"))
               (message ed (cond (out :stopping) (string "stopped: " command)
                                 (status-text command status)))
               (when (empty? (out :running)) (put out :stopping nil)))))
  proc)

(defcommand async-shell-command
  "Run a shell command in the background. Its output goes to *Async
  Shell Output*; a message says when it's done." [ed]
  (commit-composition ed)
  (def command (string/trim (read-field ed "shell, in background:" :tables (ed-setting ed :code-table)
                                        :completer file-completer :history :shell)))
  (when (empty? command) (cancelled))
  (start-async ed command (folder-for (current ed)))
  (message ed (string "started " command)))

(defcommand switch-to-async-shell-output "Show *Async Shell Output*, if there is one." [ed]
  (commit-composition ed)
  (def out (find |(= ($ :name) async-buffer-name) (ed :buffers)))
  (unless out (error "no background commands have run"))
  (put ed :buffer out)
  (message ed (let [k (length (get out :running []))]
                (if (= k 0) "nothing running" (string k " running")))))

(defcommand stop-shell-commands "Stop the background commands still running." [ed]
  (def out (find |(= ($ :name) async-buffer-name) (ed :buffers)))
  (def running (if out (get out :running []) []))
  (when (empty? running) (error "nothing is running"))
  (put out :stopping true)
  (each p (array/slice running) (stop-process p)))

# ------------------------------------------------------------------
# Linux consoles
#
# While Dot has the display it has every key too, so BRLTTY's own keys
# for changing console don't reach BRLTTY. These do the same job from
# inside Dot, on the same keys. Started with --tty auto, Dot gives the
# display up while another console is showing and takes it back when
# you return; BRLTTY's keys work on the other consoles as usual.

(def console
  "How consoles are found and changed: the file naming the one showing,
  and the program that changes it."
  @{:active "/sys/class/tty/tty0/active" :program "chvt"})

(defn current-console
  "The number of the console showing, or nil where there are none."
  []
  (def [ok text] (protect (slurp (console :active))))
  (when ok
    (first (peg/match ~(* "tty" (number (some (range "09")))) (string/trim text)))))

(defn switch-console
  "Show console `k`."
  [k]
  (unless (and (number? k) (= k (math/floor k)) (<= 1 k 63)) (error "consoles are numbered from 1 to 63"))
  (def [ok res] (protect (sh/exec-slurp-all (console :program) (string k))))
  (unless ok (error (string "can't run " (console :program) " to change console")))
  (unless (= 0 (res :status))
    (error (string "can't change console: "
                   (let [why (string/trim (res :err))] (if (empty? why) (string "exit code " (res :status)) why)))))
  k)

(defn- step-console [ed step]
  (commit-composition ed)
  (def now (or (current-console) (error "there are no consoles to change here")))
  (def to (+ now step))
  (when (< to 1) (error "this is the first console"))
  (switch-console to))

(defcommand next-console "Show the next Linux console." [ed] (step-console ed 1))
(defcommand previous-console "Show the previous Linux console." [ed] (step-console ed -1))

(defcommand goto-console "Show a Linux console by number." [ed (k :number "console")]
  (commit-composition ed)
  (switch-console k))

(bind (chord "12367") :previous-console)
(bind (chord "12368") :next-console)

(bind (chord "146") :shell-command)                     # sh
(bind (chord "12346") :async-shell-command)             # and
(bind (chord "123467") :switch-to-async-shell-output)
(bind (letter "13") :stop-shell-commands (mode-keymaps :shell-output))   # k
