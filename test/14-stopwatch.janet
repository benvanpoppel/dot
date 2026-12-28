# test/14-stopwatch.janet - tests: the stopwatch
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

# Tests: the stopwatch.

(import ../dot/buffer)
(import ../dot/commands :prefix "")
(import ../dot/settings)
(import ../dot/native)
(use ./helpers)

(print "-- stopwatch")

(modules/load "stopwatch")
(def sw (module/cache (first (filter |(and (string? $) (string/has-suffix? "dot/stopwatch.janet" $))
                                     (keys module/cache)))))
(def time-text (get-in sw ['time-text :value]))

(each [t places want] [[0 0 "0:00"] [5.9 0 "0:05"] [65.4321 3 "1:05.432"] [65.4329 3 "1:05.432"]
                       [3725.5 1 "1:02:05.5"] [59.999 2 "0:59.99"] [0.05 2 "0:00.05"]]
  (check (string t " seconds to " places " places is " want) (= want (time-text t places))))

(check "it refreshes every second unless told otherwise"
       (= 1 (settings/setting nil :stopwatch/refresh-interval)))

(let [ed (editor-with "notes")]
  (call-command :stopwatch/start)
  (editor/redraw)
  (check "stopwatch/start runs from the command line, and waits for a key"
         (and (editor/modal) (nil? ((editor/modal) :start))
              (= (label-braille "stopwatch: press any key to start") (prompt-text))))
  (send (typed "14"))
  (check "a key starts it, and does nothing else"
         (and ((editor/modal) :start) (= "notes" (text-of))
              (= (label-braille "0:00") (prompt-text))))
  # Pretend it has run a while.
  (put-in ed [:modal :start] (- ((editor/modal) :start) 65.4321))
  (editor/redraw)
  (check "the display follows the time" (= (label-braille "1:05") (prompt-text)))
  (settings/set-global :stopwatch/refresh-interval 0.1)
  (send (typed "1"))
  (check "any key stops it, saying the time to three places"
         (and (nil? (editor/modal))
              (string/has-prefix? "stopwatch: 1:05.43" (editor/message-text))))
  (check "and puts it in the copy ring"
         (string/has-prefix? "1:05.43" (native/utf8-encode (first (ed :copy-ring)))))
  (check "the key that stopped it does nothing else" (= "notes" (text-of)))
  (call-command :stopwatch/start)
  (send (typed "1"))
  (check "a finer refresh interval shows finer times" (= (label-braille "0:00.0") (prompt-text)))
  (send (chord "123456"))
  (settings/set-global :stopwatch/refresh-interval 1)
  (def ring (length (ed :copy-ring)))
  (call-command :stopwatch/start)
  (send (chord "123456"))
  (check "spc+123456 before it starts cancels it, copying nothing"
         (and (nil? (editor/modal)) (= "stopwatch cancelled" (editor/message-text))
              (= ring (length (ed :copy-ring))))))

(finish)
