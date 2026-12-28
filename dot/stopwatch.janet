# dot/stopwatch.janet - a stopwatch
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

# A stopwatch.
#
#   stopwatch/start (spc+x, then stopwatch)
#
# It waits for a key to start (spc+123456 instead cancels). The display then
# shows the time going by, changing every
# stopwatch/refresh-interval seconds. Any key stops it: the time, to a
# thousandth of a second, is said as a message and put in the copy
# ring, so spc+p pastes it.

(import ./native)
(import ./commands :prefix "")

(defgroup stopwatch "The stopwatch." :parent :dot)

(defsetting stopwatch/refresh-interval 1
  "How often the stopwatch's display changes, in seconds: 1 shows whole
  seconds, 0.1 tenths, 0.01 hundredths."
  :type :number :group :stopwatch :check |(<= 0.01 $ 60))

(defn time-text
  "Seconds `t` as m:ss, or h:mm:ss past an hour, with `places` decimal
  places of the seconds."
  [t places]
  (def scale (math/pow 10 places))
  # Truncated, not rounded: a stopwatch never shows a time not yet reached.
  (def units (math/floor (* t scale)))
  (def whole (math/floor (/ units scale)))
  (def h (math/floor (/ whole 3600)))
  (def m (math/floor (/ (% whole 3600) 60)))
  (def s (% whole 60))
  (def frac (if (> places 0)
              (string "." (string/format (string "%0" places "d") (math/floor (- units (* whole scale)))))
              ""))
  (if (> h 0)
    (string/format "%d:%02d:%02d%s" h m s frac)
    (string/format "%d:%02d%s" m s frac)))

(defn- places-for [interval]
  (cond (>= interval 1) 0 (>= interval 0.1) 1 2))

(defn- now [] (os/clock :monotonic))

(defcommand stopwatch/start
  "Get the stopwatch ready: any key starts it (spc+123456 instead cancels),
  and any key then stops it, saying the time to a thousandth of a
  second and putting it in the copy ring." []
  (def ed (editor))
  (editor/commit-composition)
  (def interval (settings/current :stopwatch/refresh-interval))
  # :start is nil until a key starts it.
  (def watch @{:start nil})
  (defn elapsed [] (- (now) (watch :start)))
  (defn run-display []
    # The display changes only when something happens: have it redrawn
    # every interval while this stopwatch runs.
    (when (ed :channel)
      (ev/spawn
        (while (= (editor/modal) watch)
          (ev/sleep interval)
          (when (= (editor/modal) watch) (editor/post (fn [] nil)))))))
  (put ed :message nil)
  (put watch :render
       (fn [width blink]
         (prompts/show-text (if (watch :start)
                         (time-text (elapsed) (places-for interval))
                         "stopwatch: press any key to start")
                    width)))
  (put watch :handle
       (fn [ev]
         (def ed (editor))
         (cond
           (watch :start)
           (let [t (elapsed)
                 text (time-text t 3)]
             (put ed :modal nil)
             (editing/ring-push (native/utf8-decode text))
             (message (string "stopwatch: " text ", copied")))
           (prompts/cancel? ev)
           (do (put ed :modal nil) (message "stopwatch cancelled"))
           (do (put watch :start (now)) (run-display)))))
  (put ed :modal watch))
