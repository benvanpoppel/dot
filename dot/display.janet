# dot/display.janet - display drivers: BRLAPI, a terminal, and a
# recording display for tests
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

# Display drivers.
#
# A display is a table with:
#   :width            number of cells
#   (:write d dots)   show a buffer of dot patterns
#   (:read d)         wait for the next Dot event (yields to the event loop)
#   (:close d)
#   :blink            false if the cursor should not blink (e.g. terminal)

(import ./native)
(import ./keys)
(import ./cells)

(def- poll-interval 0.02)

# With DOT_TIMING set to a file name, every key read from the display
# and every line written to it is noted there, with the time in seconds,
# to see where time goes on a display that seems slow.
(def- timing-file (os/getenv "DOT_TIMING"))
(def- timing-start (os/clock :monotonic))

(defn- timing [what]
  (when timing-file
    (with [f (file/open timing-file :a)]
      (file/write f (string/format "%9.3f %s\n" (- (os/clock :monotonic) timing-start) what)))))

# ------------------------------------------------------------------
# BRLAPI

(def- reconnect-interval 2)

(defn brlapi
  "Connect to BRLTTY and take the display.
  :raw true (default) asks for driver key codes so Dot sees every key;
  :raw false uses BRLTTY's key table and command codes.
  :tty nil takes the display at the root (headless BRLTTY).
  If the connection fails later, :read keeps trying to reconnect and
  returns {:kind :reconnected} when it does."
  [&named host auth raw tty]
  (default raw true)
  (var h nil)
  (var use-raw false)
  (var assemble nil)
  (var info nil)
  (var said nil)
  (var key-source nil)
  (defn connect []
    (set h (native/brlapi-open host auth))
    (set info (native/brlapi-info h))
    # Which display is this, and what are its keys? Asked afresh at
    # every connection, so another display can take this one's place.
    (def [keymap how] (if raw
                        (keys/keymap-for (info :driver) (info :model) (native/brlapi-driver-keys h))
                        [nil :commands]))
    (set use-raw (not (nil? keymap)))
    (def id (string (info :driver) "/" (info :model)))
    (unless (= id said)
      (set said id)
      (case how
        :names (eprintf "dot: %s has no key table of Dot's own; the braille keyboard and chords work, and its other keys have BRLTTY's names"
                        id)
        :commands (when raw
                    (eprintf "dot: BRLTTY can't name the keys of %s and Dot has no table for it; using BRLTTY's own key table"
                             id))
        nil)
      (when (and keymap (not (get keymap :braille true)))
        (eprintf "dot: %s reports no braille keyboard" id)))
    (set key-source how)
    (native/brlapi-enter-tty h tty use-raw)
    (set assemble (when use-raw (keys/chord-assembler keymap))))
  (defn drop-connection []
    (when h (protect (native/brlapi-close h)))
    (set h nil))
  (connect)
  # Why the display was lost, said once per reason, so a Dot that has
  # gone quiet says what it's waiting for.
  (var told nil)
  (defn tell [what why]
    (def text (string what ": " why))
    (unless (= text told)
      (set told text)
      (eprintf "dot: %s; trying again every %d seconds" text reconnect-interval)))
  (def self
    @{:info info
      :blink true
      :write (fn [self dots]
               # A failed write just drops the connection; :read reconnects.
               (when h
                 (timing (string "write " (native/cells->braille (buffer/slice dots)))))
               (when h
                 (def [ok why] (protect (native/brlapi-write-dots h dots)))
                 (unless ok
                   (tell "can't write to the display" why)
                   (drop-connection))))
      :read (fn [self]
              (var ev nil)
              (while (nil? ev)
                (if (nil? h)
                  (do
                    (ev/sleep reconnect-interval)
                    (def [ok why] (protect (connect)))
                    (if ok
                      (do (put self :width (info :width))
                          (put self :info info)
                          (put self :keys key-source)
                          (set told nil)
                          (eprint "dot: display reconnected")
                          (set ev {:kind :reconnected}))
                      (do (drop-connection)
                          (tell "can't reach the display" why))))
                  (let [[ok k] (protect (native/brlapi-read-key h 0))]
                    (cond
                      (not ok) (do (tell "display connection lost" k)
                                   (drop-connection))
                      k (do (timing (string/format "key %s %j" (if (k :press) "press" "release")
                                                   [(k :group) (k :number)]))
                            (set ev (if use-raw (assemble k) (keys/from-command k)))
                            (when ev (timing (string/format "event %j" ev))))
                      (ev/sleep poll-interval)))))
              ev)
      :close (fn [self]
               (when h
                 (protect (native/brlapi-leave-tty h))
                 (drop-connection)))})
  (put self :width (info :width))
  (put self :keys key-source)
  self)

# ------------------------------------------------------------------
# Terminal, for development without a display.
#
# The line is printed as Unicode braille whenever it changes. Input is
# typed as lines of space-separated tokens:
#   d145   cell with dots 1-4-5      _      a plain space
#   c14    space + dots 1-4 (chord)  r5     routing key over cell 5
#   sr5    space + routing key 5     k:thumb-left   a named key
#   ⠓⠊     Unicode braille, typed cell by cell
#   t:hello   print text typed through computer braille

(defn parse-terminal-tokens
  "Turn one input line into a list of Dot events."
  [line]
  (def out @[])
  (each tok (string/split " " (string/trim line))
    (cond
      (= tok "") nil
      (= tok "_") (array/push out {:kind :dots :dots 0})
      (string/has-prefix? "t:" tok)
      (each d (get (native/louis-translate "en-us-comp8-ext.utb" (string/slice tok 2)) :dots)
        (array/push out {:kind :dots :dots d}))
      (string/has-prefix? "k:" tok)
      (array/push out {:kind :key :name (keyword (string/slice tok 2)) :space false :dots 0})
      (string/has-prefix? "sr" tok)
      (array/push out {:kind :route :cell (scan-number (string/slice tok 2)) :space true})
      (string/has-prefix? "r" tok)
      (array/push out {:kind :route :cell (scan-number (string/slice tok 1)) :space false})
      (string/has-prefix? "d" tok)
      (array/push out {:kind :dots :dots (cells/dots (string/slice tok 1))})
      (string/has-prefix? "c" tok)
      (array/push out {:kind :chord :dots (cells/dots (string/slice tok 1))})
      (each cp (native/utf8-decode tok)
        (when (cells/braille-cp? cp)
          (array/push out {:kind :dots :dots (cells/cp->cell cp)})))))
  out)

(defn terminal "A display for working without one: the line is printed as braille, keys are typed as words (see the top of the file)." [&named width]
  (default width 40)
  (def input (os/open "/dev/stdin" :r))
  (def queue @[])
  (var last nil)
  (var partial @"")
  @{:width width
    :blink false
    :write (fn [self dots]
             (def s (native/cells->braille dots))
             (unless (= s last)
               (set last s)
               # Always to this process's stdout, even when called from a
               # network REPL session (whose output goes to the client).
               (file/write stdout (string "|" s (string/repeat "⠀" (max 0 (- width (length dots)))) "|\n"))
               (file/flush stdout)))
    :read (fn [self]
            (while (empty? queue)
              (def chunk (ev/read input 1024))
              (if (nil? chunk)
                (array/push queue {:kind :eof})
                (do
                  (buffer/push partial chunk)
                  (while (def i (string/find "\n" partial))
                    (array/concat queue (parse-terminal-tokens (string/slice partial 0 i)))
                    (set partial (buffer/slice partial (inc i)))))))
            (def e (first queue))
            (array/remove queue 0)
            e)
    :close (fn [self] (:close input))})

# ------------------------------------------------------------------
# Recording display, for tests.

(defn test "A display for tests: keeps every frame written in :frames." [&named width]
  (default width 40)
  @{:width width
    :blink true
    :frames @[]
    :write (fn [self dots] (array/push (self :frames) (buffer/slice dots)))
    :read (fn [self] (ev/sleep 3600))
    :close (fn [self] nil)})
