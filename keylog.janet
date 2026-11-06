#!/usr/bin/env janet
# Show every raw key event from the display, to check key tables.
#
#   janet keylog.janet          press keys; C-c to stop
#
# Each press and release prints its group and number, the name Dot gives
# it, and, when all keys are up, the Dot event the chord makes.

(import ./dot/native :as n)
(import ./dot/keys)
(import ./dot/render :as r)

(def h (n/brlapi-open (os/getenv "BRLAPI_HOST")))
(def info (n/brlapi-info h))
(printf "driver %s, model %s, %d cells" (info :driver) (info :model) (info :width))
(def keymap (get keys/driver-keymaps (info :driver)))
(unless keymap (printf "no Dot key table for driver %s" (info :driver)))
(n/brlapi-enter-tty h nil true)
(n/brlapi-write-dots h (r/render-text "dot key log" (info :width)))
(def assemble (when keymap (keys/chord-assembler keymap)))
(forever
  (if-let [k (n/brlapi-read-key h 100)]
    (do
      (def g (k :group))
      (def num (k :number))
      (def name (when keymap
                  (if (= g (keymap :routing-group))
                    [:route num]
                    (get-in keymap [:groups g num]))))
      (printf "%s group %d number %d -> %q"
              (if (k :press) "press  " "release") g num name)
      (when assemble
        (when-let [e (assemble k)] (printf "  event %q" e))))
    nil))
