#!/usr/bin/env janet
# Dot - a braille notetaking environment.
#
#   janet dot.janet [options] [file ...]
#
#   --display brlapi     BRLTTY via BRLAPI, raw driver keys (default)
#   --display commands   BRLTTY via BRLAPI, BRLTTY's own key table
#   --display terminal   Unicode braille in this terminal (development)
#   --host HOST          BRLAPI host, e.g. localhost:0
#   --width N            width of the terminal display (default 40)
#   --repl PORT          also serve a network REPL (needs spork)
#   --no-init            skip ~/.dot.d (custom.janet, apps, init.janet)

(import ./dot/display)
(import ./dot/buffer :as b)
(import ./dot/commands :as e)
(import ./dot/customise)
(import ./dot/janet-mode)
(import ./dot/files)
(import ./dot/fiction)
(import ./dot/document)
(import ./dot/places)
(import ./dot/writing)
(import ./dot/config)

(defn- parse-args [args]
  (def opts @{:display "brlapi" :files @[]})
  (var i 0)
  (while (< i (length args))
    (def a (in args i))
    (case a
      "--display" (do (++ i) (put opts :display (in args i)))
      "--host" (do (++ i) (put opts :host (in args i)))
      "--width" (do (++ i) (put opts :width (scan-number (in args i))))
      "--repl" (do (++ i) (put opts :repl (scan-number (in args i))))
      "--no-init" (put opts :no-init true)
      (array/push (opts :files) a))
    (++ i))
  opts)

(defn- start-repl [port]
  (def nr (try (require "spork/netrepl") ([err] nil)))
  (if nr
    (ev/spawn ((get-in nr ['server :value]) "127.0.0.1" port e/eval-env))
    (eprint "dot: spork is not installed; no network REPL")))

(defn main [_ & args]
  (def opts (parse-args args))
  (def d (case (opts :display)
           "brlapi" (display/brlapi-display :host (opts :host) :raw true)
           "commands" (display/brlapi-display :host (opts :host) :raw false)
           "terminal" (display/terminal-display :width (opts :width))
           (error (string "unknown display " (opts :display)))))
  (def ed (e/new-editor d))
  # Your custom.janet, apps and init.janet, in ~/.dot.d.
  (def problems (unless (opts :no-init) (config/start)))
  (def problems (array/concat @[] (or problems [])))
  (each f (opts :files)
    (try (e/visit ed f) ([err] (array/push problems (string f ": " err)))))
  (when (empty? (ed :buffers)) (e/add-buffer ed (b/new-buffer :name "notes")))
  (put ed :buffer (first (ed :buffers)))
  (unless (empty? problems) (e/message ed (string/join problems "; ")))
  (when (opts :repl) (start-repl (opts :repl)))
  (e/run ed)
  (os/exit 0))
