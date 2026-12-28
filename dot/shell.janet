# dot/shell.janet - running shell commands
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
# A command you wait for shows "running" until it's done; spc+123456 stops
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
(import ./native)
(import ./buffer)
(import ./cells)
(import ./commands :prefix "")

(def- async-buffer-name "*Async Shell Output*")
(def- output-buffer-name "*Shell Output*")

(defmode shell-output
  "What shell commands printed. Lines are kept, in computer braille."
  :parent :program :title "Shell")

# ------------------------------------------------------------------
# Running

(def folder-for "The folder a buffer's shell commands run in." buffer/folder)

(defn- spawn-shell
  "Start `command` with the shell in folder `dir`, its output and
  errors together on one pipe."
  [command dir]
  (def shell (let [s (os/getenv "SHELL")] (if (and s (os/stat s)) s "sh")))
  (program/spawn [shell "-c" command] :err :out :dir dir))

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
  event loop, spc+123456 stops it (an error, as cancelling is)."
  [command dir]
  (def ed (editor))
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
                          (prompts/cancel? v)
                          (do (program/stop proc)
                              # It should end now; don't wait for ever.
                              (protect (ev/with-deadline 3 (ev/take done)))
                              (protect (:close proc))
                              (error "stopped"))))
      (set result (ev/take done))))
  (:close proc)
  result)

(defn- output-buffer
  "The buffer called `name`, made (at the back of the queue) if need be."
  [name]
  (or (find |(= ($ :name) name) (editor/buffers))
      (let [buf (buffer/make :name name :mode :shell-output :read-only true)]
        (array/push (editor/buffers) buf)
        (array/push (buffer/note-viewed) buf)
        buf)))

(defn- status-text [command status]
  (def short (if (> (length command) 40) (string (string/slice command 0 40) "...") command))
  (if (= status 0) (string "done: " short) (string short " failed, exit code " status)))

(defcommand shell/command
  "Run a shell command and wait for it. Its output is shown: one line
  as a message, more in *Shell Output*. With a numeric argument, the
  output is inserted at the cursor." []
  (editor/commit-composition)
  (def insert (editor/argument))
  (def buf (buffer/current))
  (def command (string/trim (prompts/read-field "shell:" :tables (settings/current :code-table)
                                        :completer paths/completer :history :shell)))
  (when (empty? command) (command/abandon))
  (when (and insert (buf :read-only)) (error (string (buf :name) " is read-only")))
  (message (string "running " command))
  (editor/redraw)
  (def {:out out :status status} (run-and-wait command (folder-for buf)))
  (def text (string/trimr out))
  (cond
    insert (do (buffer/insert-string buf text)
               (message (status-text command status)))
    (empty? text) (message (status-text command status))
    (and (not (string/find "\n" text)) (<= (length text) 200))
    (message (if (= status 0) text (string text "; exit code " status))
             (settings/current :code-table))
    (let [o (output-buffer output-buffer-name)]
      (put o :lines (map native/utf8-decode (string/split "\n" text)))
      (put o :directory (folder-for buf))
      (buffer/goto o [0 0])
      (buffer/show o)
      (unless (= status 0) (message (status-text command status))))))

# ------------------------------------------------------------------
# Commands in the background

(defn- append-output
  "Add text to the end of an output buffer. The last line may be part
  of a line, to be carried on by what comes next."
  [buf text]
  (def at-end (= (buf :line) (dec (buffer/line-count buf))))
  (def parts (string/split "\n" text))
  (def lines (buf :lines))
  (array/concat (last lines) (native/utf8-decode (first parts)))
  (each p (slice parts 1) (array/push lines (native/utf8-decode p)))
  # Reading the end, you keep up with it.
  (when at-end (buffer/goto buf [(dec (buffer/line-count buf)) 0])))

(defn start-async
  "Run a shell command in the background, its output going to *Async
  Shell Output*. Returns the process."
  [command dir]
  (def out (output-buffer async-buffer-name))
  (unless (out :running) (put out :running @[]))
  (def proc (spawn-shell command dir))
  (array/push (out :running) proc)
  (put out :on-close (fn [] (each p (out :running) (program/stop p))))
  (unless (empty? (last (out :lines))) (append-output out "\n"))
  (append-output out (string "$ " command "\n"))
  (ev/spawn
    (while true
      (def chunk (ev/read (proc :out) 4096))
      (unless chunk (break))
      (def text (tidy (string chunk)))
      (editor/post (fn [] (append-output out text))))
    (def status (os/proc-wait proc))
    (:close proc)
    (editor/post (fn []
               (when-let [i (index-of proc (out :running))] (array/remove (out :running) i))
               (unless (empty? (last (out :lines))) (append-output out "\n"))
               (message (cond (out :stopping) (string "stopped: " command)
                                 (status-text command status)))
               (when (empty? (out :running)) (put out :stopping nil)))))
  proc)

(defcommand shell/async-command
  "Run a shell command in the background. Its output goes to *Async
  Shell Output*; a message says when it's done." []
  (editor/commit-composition)
  (def command (string/trim (prompts/read-field "shell, in background:" :tables (settings/current :code-table)
                                        :completer paths/completer :history :shell)))
  (when (empty? command) (command/abandon))
  (start-async command (folder-for (buffer/current)))
  (message (string "started " command)))

(defcommand shell/show-async-output "Show *Async Shell Output*, if there is one." []
  (editor/commit-composition)
  (def out (find |(= ($ :name) async-buffer-name) (editor/buffers)))
  (unless out (error "no background commands have run"))
  (buffer/show out)
  (message (let [k (length (get out :running []))]
             (if (= k 0) "nothing running" (string k " running")))))

(defcommand shell/stop "Stop the background commands still running." []
  (def out (find |(= ($ :name) async-buffer-name) (editor/buffers)))
  (def running (if out (get out :running []) []))
  (when (empty? running) (error "nothing is running"))
  (put out :stopping true)
  (each p (array/slice running) (program/stop p)))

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

(defn- step-console [step]
  (editor/commit-composition)
  (def now (or (current-console) (error "there are no consoles to change here")))
  (def to (+ now step))
  (when (< to 1) (error "this is the first console"))
  (switch-console to))

(defcommand shell/next-console "Show the next Linux console." [] (step-console 1))
(defcommand shell/previous-console "Show the previous Linux console." [] (step-console -1))

(defcommand shell/goto-console "Show a Linux console by number." [(k :number "console")]
  (editor/commit-composition)
  (switch-console k))

(keymap/bind (key/chord "12367") :shell/previous-console)
(keymap/bind (key/chord "12368") :shell/next-console)

(keymap/bind (key/chord "146") :shell/command)                     # sh
(keymap/bind (key/chord "12346") :shell/async-command)             # and
(keymap/bind (key/chord "123467") :shell/show-async-output)
(keymap/bind (key/letter "13") :shell/stop (keymap/modes :shell-output))   # k
