#!/usr/bin/env janet
# tools/keyboard-record.janet - records when each key goes down and up,
# to see why chords typed on a computer keyboard come out wrong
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

# Every key typed while it runs goes into the file: type nothing private.
# Escape twice quits. Run it on a console other than Dot's, as Dot keeps
# the keyboard to itself on its own.
#
#   janet tools/keyboard-record.janet keychron out.txt
#
# Each line: milliseconds since the first event (the kernel's time, not
# when it was read), the device, the key, and down or up. "dropped" is
# Linux saying it lost events.

(import ../dot/keyboard)

(def- event-size (if (index-of (os/arch) [:x64 :aarch64 :riscv64 :ppc64 :sparc]) 24 16))

(defn- number-at [b i n]
  (var out 0)
  (loop [k :down-to [(dec n) 0]] (set out (+ (* out 256) (in b (+ i k)))))
  out)

(defn parse
  "One struct input_event: {:ms :type :code :value}."
  [b]
  (def off (- event-size 8))
  (def long (/ off 2))
  {:ms (+ (* 1000 (number-at b 0 long)) (/ (number-at b long long) 1000))
   :type (number-at b off 2) :code (number-at b (+ off 2) 2)
   :value (number-at b (+ off 4) 4)})

(defn record
  "Record from `streams` ([name stream] each) to the file, until Escape
  twice or every stream ends."
  [streams out-file]
  (def f (file/open out-file :w))
  (def ch (ev/chan 64))
  (each [name s] streams
    (ev/spawn
      (while (def b (let [[ok b] (protect (ev/read s event-size))] (and ok b)))
        (when (= event-size (length b)) (ev/give ch [name (parse b)])))
      (ev/give ch :end)))
  (var start nil)
  (var left (length streams))
  (var escapes 0)
  (var presses 0)
  (var dropped 0)
  (while (and (> left 0) (< escapes 2))
    (def got (ev/take ch))
    (if (= got :end)
      (-- left)
      (let [[name {:ms ms :type type :code code :value value}] got]
        (unless start (set start ms))
        (def line (fn [what] (file/write f (string/format "%.1f %s %s\n" (- ms start) name what))))
        (cond
          (and (= type 0) (= code 3)) (do (++ dropped) (line "dropped"))
          (and (= type 1) (not= value 2))
          (let [key (keyboard/key-name code)]
            (line (string key (if (= value 0) " up" " down")))
            (if (= value 1)
              (do (++ presses) (unless (= key :escape) (set escapes 0)))
              (when (= key :escape) (++ escapes))))))))
  (file/close f)
  [presses dropped])

(defn main [_ &opt part out-file]
  (unless (and part out-file)
    (print "usage: janet tools/keyboard-record.janet KEYBOARD FILE")
    (os/exit 1))
  (def p (string/ascii-lower part))
  (def found (filter |(string/find p (string/ascii-lower ($ :name))) (keyboard/keyboards)))
  (when (empty? found)
    (print "no keyboard named like " part)
    (os/exit 1))
  # Let Enter come up, and Dot let go of the keyboard, first
  (ev/sleep 1)
  (def streams (seq [k :in found] [(last (string/split "/" (k :path))) (keyboard/open (k :path) true)]))
  (print "recording; Escape twice to stop")
  (flush)
  (def [presses dropped]
    (defer (each [_ s] streams (keyboard/release s))
      (record streams out-file)))
  (print presses " key presses, " dropped " losses, in " out-file)
  (flush)
  (os/exit 0))
