# dot/program.janet - running programs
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

(import spork/sh)
(import ./paths)

(defn run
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

(defn track
  "Keep `proc`, as os/spawn returns it, to be stopped when Dot quits.
  Returns it."
  [proc]
  (def live (filter running? processes))
  (array/clear processes)
  (array/concat processes live)
  (array/push processes proc)
  proc)

(defn spawn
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
    (track
      (if env
        (os/spawn args :pe (merge (os/environ) env redirect))
        (os/spawn args :p redirect)))))

(defn result
  "Run a program to its end and return {:status :out :err}, whatever its
  status. `input`, if given, is put on its standard input, which other
  users can't see as they can its arguments. It waits without holding
  anything else up when called in a fiber of its own (ev/spawn)."
  [args &opt input]
  (def [ok proc] (protect (spawn args :in (when input :pipe))))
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

(defn stop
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

(defn stop-all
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
  (each p processes (when (running? p) (stop p)))
  (wait-for 0.5)
  (each p processes (when (running? p) (protect (os/proc-kill p false :kill))))
  (array/clear processes))

(defn which
  "Where program `name` is: a path as given, else Dot's build/bin,
  ~/.dot.d/bin, then each folder on PATH. Nil if nowhere."
  [name]
  (def name (paths/expand-home name))
  (if (string/find "/" name)
    (when (os/stat name) name)
    (some |(let [p (string $ "/" name)] (when (= :file (os/stat p :mode)) p))
          (array/concat @[(string paths/dot-root "/build/bin") (string (paths/dot-home) "/bin")]
                        (string/split ":" (or (os/getenv "PATH") ""))))))
