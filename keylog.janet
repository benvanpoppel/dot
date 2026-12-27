#!/usr/bin/env janet
# keylog.janet - shows every raw key event from the display, to check
# key tables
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

# Show every raw key event from the display, to check key tables.
#
#   janet keylog.janet          press keys; C-c to stop
#
# It says which display BRLTTY reports and how Dot knows its keys, lists
# them, then for each press and release prints when it came (seconds
# since the log began), its group and number and the name Dot gives it,
# and, when all keys are up, the Dot event the chord makes.

(import ./dot/native)
(import ./dot/keys)
(import ./dot/render)

(def h (native/brlapi-open (os/getenv "BRLAPI_HOST")))
(def info (native/brlapi-info h))
(printf "driver %s, model %s, %d cells" (info :driver) (info :model) (info :width))
(printf "Dot's key table for it would be \"%s/%s\" or \"%s\"" (info :driver) (info :model) (info :driver))
(def named (native/brlapi-driver-keys h))
(def [keymap how] (keys/keymap-for (info :driver) (info :model) named))
(print (case how
         :names "keys named by BRLTTY; Dot has no table of its own for this display"
         :table "keys named by BRLTTY, renamed by Dot's table"
         :numbers "BRLTTY can't name the keys; using the numbers in Dot's table"
         "BRLTTY can't name the keys and Dot has no table: nothing to show"))
(when named
  (each [g num name] (sort-by |[(first $) (get $ 1)] named)
    (printf "  group %d number %d: %s" g num name)))
(unless keymap (os/exit 1))
(native/brlapi-enter-tty h nil true)
(native/brlapi-write-dots h (render/render-text "dot key log" (info :width)))
(def assemble (keys/chord-assembler keymap))
(def start (os/clock :monotonic))
(forever
  (if-let [k (native/brlapi-read-key h 100)]
    (do
      (def g (k :group))
      (def num (k :number))
      (def name (if (= g (keymap :routing-group))
                  [:route num]
                  (get-in keymap [:groups g num])))
      (printf "%8.3f %s group %d number %d -> %q" (- (os/clock :monotonic) start)
              (if (k :press) "press  " "release") g num name)
      (flush)
      (when-let [e (assemble k)] (printf "  event %q" e)))
    nil))
