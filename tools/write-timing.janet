#!/usr/bin/env janet
# How long BRLTTY takes to show a line on the display: writes a few
# patterns of random dots, half a second apart, and says how long each
# write held things up. Run it with Dot closed, as Dot holds the display.
#
#   janet tools/write-timing.janet              five writes, to the screen
#   janet tools/write-timing.janet 10 out.txt   ten writes, also to out.txt
#
# A write that takes most of a second holds up every key Dot handles,
# since Dot redraws after each one.

(import ../dot/native :as n)

(defn main [_ &opt count-arg out-file]
  (def times (or (and count-arg (scan-number count-arg)) 5))
  (def h (n/brlapi-open (os/getenv "BRLAPI_HOST")))
  (def info (n/brlapi-info h))
  (def lines @[])
  (defn say [line]
    (print line)
    (flush)
    (array/push lines line))
  (say (string/format "driver %s, model %s, %d cells" (info :driver) (info :model) (info :width)))
  (n/brlapi-enter-tty h nil true)
  (for i 0 times
    (def dots (buffer/new-filled (info :width) (math/floor (* 255 (math/random)))))
    (def t (os/clock :monotonic))
    (n/brlapi-write-dots h dots)
    (say (string/format "write %d took %.3f seconds" (inc i) (- (os/clock :monotonic) t)))
    (os/sleep 0.5))
  (n/brlapi-leave-tty h)
  (n/brlapi-close h)
  (when out-file (spit out-file (string (string/join lines "\n") "\n"))))
