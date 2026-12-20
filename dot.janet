#!/usr/bin/env janet
# dot.janet - Dot's command: its options, the display, and starting the
# editor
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

# Dot - a braille notetaking environment.
#
#   janet dot.janet [options] [file ...]
#
# janet dot.janet --help lists the options. Needs spork (jpm install spork).

(import spork/argparse)
(import spork/netrepl)
(import ./dot/startup)
(import ./dot/display)
(import ./dot/buffer :as b)
(import ./dot/commands :as e)
(import ./dot/config)

(def- displays ["brlapi" "commands" "terminal"])

(defn- console-login?
  "Whether Dot was started by someone logged in at a Linux console, as
  BrlAPI itself tells: a console number, and no graphical session."
  []
  (and (= :linux (os/which))
       (truthy? (scan-number (or (os/getenv "XDG_VTNR") "")))
       (not (os/getenv "DISPLAY"))
       (not (os/getenv "WAYLAND_DISPLAY"))))

(defn- whole-number [what low high]
  (fn [text]
    (def v (scan-number text))
    (unless (and v (= v (math/floor v)) (<= low v high))
      (eprint "dot: " what " should be a whole number from " low " to " high ", not " text)
      (os/exit 2))
    v))

(defn- parse-args
  "The options given, or nil (with usage printed) if they're wrong or
  --help was asked for."
  [args]
  (def res
    (argparse/argparse
      "Dot, a braille notetaking environment. Files named are opened."
      :args ["dot" ;args]
      "display" {:kind :option :short "d" :default "brlapi"
                 :map (fn [v]
                        (unless (index-of v displays)
                          (eprint "dot: no display " v "; choose " (string/join displays ", "))
                          (os/exit 2))
                        v)
                 :help (string "The display: brlapi (BRLTTY through BRLAPI, raw driver keys), "
                               "commands (BRLAPI, BRLTTY's own key table) or terminal "
                               "(Unicode braille in this terminal, for development).")}
      "host" {:kind :option :short "H" :help "The BRLAPI host, e.g. localhost:0."}
      "tty" {:kind :option :short "t" :default "default"
             :map (fn [v]
                    (cond (= v "root") nil
                          (= v "auto") -1
                          # Logged in at a Linux console: that console.
                          # Anywhere else (SSH, a Mac, a terminal window): all.
                          (= v "default") (when (console-login?) -1)
                          (let [k (scan-number v)]
                            (unless (and k (= k (math/floor k)) (>= k 1))
                              (eprint "dot: --tty takes root, auto or a console number, not " v)
                              (os/exit 2))
                            k)))
             :help (string "Which console Dot takes the display on. auto: only the console Dot is "
                           "running on, so switching consoles gives BRLTTY the display back. root: every "
                           "console, until Dot quits. Or a console number. Left out, it is auto when you "
                           "are logged in at a Linux console and root otherwise (over SSH, on a Mac).")}
      "width" {:kind :option :short "w" :default "40" :map (whole-number "the width" 1 1000)
               :help "The width of the terminal display, in cells."}
      "repl" {:kind :option :short "r" :map (whole-number "the REPL port" 1 65535)
              :help "Also serve a network REPL on this port of this computer."}
      "no-init" {:kind :flag :short "n"
                 :help "Skip ~/.dot.d (custom.janet, apps, init.janet)."}
      :default {:kind :accumulate :help "Files to open."}))
  (when res
    @{:display (res "display") :host (res "host") :tty (res "tty") :width (res "width")
      :repl (res "repl") :no-init (res "no-init")
      :files (or (res :default) @[])}))

(defn- start-repl [port]
  (ev/spawn (netrepl/server "127.0.0.1" port e/eval-env)))

(defn main [_ & args]
  (def opts (parse-args args))
  # Wrong options, or --help: usage has been printed.
  (unless opts (os/exit (if (or (index-of "--help" args) (index-of "-h" args)) 0 2)))
  # Collect garbage after every 64 MB, not Janet's 4: each collection
  # walks all that stays loaded (a G3M table and its word list make it
  # 70 ms), and back-translating as you type would spend half its time
  # there. Halves the lag for some 70 MB more at most.
  (gcsetinterval (* 64 1024 1024))
  (def d (case (opts :display)
           "brlapi" (display/brlapi :host (opts :host) :tty (opts :tty) :raw true)
           "commands" (display/brlapi :host (opts :host) :tty (opts :tty) :raw false)
           "terminal" (display/terminal :width (opts :width))
           (error (string "unknown display " (opts :display)))))
  (def ed (e/new-editor d))
  # Your custom.janet, apps and init.janet, in ~/.dot.d.
  (e/expose-modules)
  # What the modules that load when first used provide.
  (def problems (array/concat @[] (e/index-modules)))
  (unless (opts :no-init) (array/concat problems (config/start)))
  (each f (opts :files)
    (try (e/visit ed f) ([err] (array/push problems (string f ": " err)))))
  (when (empty? (ed :buffers)) (e/add-buffer ed (e/notes-buffer)))
  (put ed :buffer (first (ed :buffers)))
  (unless (empty? problems) (e/message ed (string/join problems "; ")))
  (when (opts :repl) (start-repl (opts :repl)))
  # Whatever programs Dot started, none outlives it.
  (defer (e/stop-processes)
    (e/run ed))
  (os/exit 0))
