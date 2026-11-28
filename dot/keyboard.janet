# dot/keyboard.janet - reading a computer keyboard's keys, presses and
# releases, from Linux's input devices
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

# A terminal only sees characters, never a key let go, so it can't tell
# a chord from keys typed one after another. Linux's input devices
# (/dev/input/event*) report every press and release; reading one needs
# membership of the input group, not sudo.
#
#   (keyboards)              the keyboards there are: [{:path :name}]
#   (open path &opt grab)    a stream of the device; grab takes it for
#                            Dot alone, so the console and BRLTTY don't
#                            see its keys as well
#   (read-key stream)        the next key event: {:key :press :repeat},
#                            :key a name like :f or :space; nil at the end
#   (release stream)         give a grabbed device back

(import ./native :as n)

# Linux's key codes (linux/input-event-codes.h), by name.
(def- code-names
  {1 :escape 2 :1 3 :2 4 :3 5 :4 6 :5 7 :6 8 :7 9 :8 10 :9 11 :0
   12 :minus 13 :equal 14 :backspace 15 :tab
   16 :q 17 :w 18 :e 19 :r 20 :t 21 :y 22 :u 23 :i 24 :o 25 :p
   26 :leftbrace 27 :rightbrace 28 :enter 29 :leftctrl
   30 :a 31 :s 32 :d 33 :f 34 :g 35 :h 36 :j 37 :k 38 :l
   39 :semicolon 40 :apostrophe 41 :grave 42 :leftshift 43 :backslash
   44 :z 45 :x 46 :c 47 :v 48 :b 49 :n 50 :m 51 :comma 52 :dot 53 :slash
   54 :rightshift 55 :kpasterisk 56 :leftalt 57 :space 58 :capslock
   59 :f1 60 :f2 61 :f3 62 :f4 63 :f5 64 :f6 65 :f7 66 :f8 67 :f9 68 :f10
   87 :f11 88 :f12 97 :rightctrl 100 :rightalt
   102 :home 103 :up 104 :pageup 105 :left 106 :right 107 :end 108 :down
   109 :pagedown 110 :insert 111 :delete 125 :leftmeta 126 :rightmeta 127 :compose})

(defn key-name
  "A key code's name, or :code-N for one without."
  [code]
  (or (code-names code) (keyword (string "code-" code))))

# struct input_event: a timeval, then type (u16), code (u16) and value
# (s32). The timeval is two longs: 16 bytes on 64-bit Linux, 8 on 32.
(def- event-size (if (index-of (os/arch) [:x64 :aarch64 :riscv64 :ppc64 :sparc]) 24 16))
(def- ev-key 1)

(defn- u16 [b i] (+ (in b i) (* 256 (in b (inc i)))))
(defn- s32 [b i]
  (def u (+ (in b i) (* 256 (in b (+ i 1))) (* 65536 (in b (+ i 2))) (* 16777216 (in b (+ i 3)))))
  (if (>= u 2147483648) (- u 4294967296) u))

(defn- has-letter-keys?
  "Whether an input device has the A key: a keyboard, not a power button
  or a jack."
  [event-dir]
  (def caps (try (string/trim (slurp (string event-dir "/device/capabilities/key"))) ([_] "")))
  # Hex words, most significant first; KEY_A is bit 30 of the last, in
  # its low eight hex digits. Arithmetic, as Janet's bit operations are
  # for signed 32-bit numbers.
  (def w (last (string/split " " caps)))
  (def low (scan-number (string "0x" (string/slice w (max 0 (- (length w) 8))))))
  (and low (= 1 (mod (math/floor (/ low (math/pow 2 30))) 2))))

(defn keyboards
  "The keyboards Linux has: [{:path :name}], leaving out BRLTTY's own."
  []
  (def out @[])
  (each e (sort (or (try (os/dir "/sys/class/input") ([_] nil)) @[]))
    (when (string/has-prefix? "event" e)
      (def dir (string "/sys/class/input/" e))
      (def name (try (string/trim (slurp (string dir "/device/name"))) ([_] "")))
      (when (and (has-letter-keys? dir) (not (string/find "BRLTTY" name)))
        (array/push out {:path (string "/dev/input/" e) :name name}))))
  out)

(defn find-keyboard
  "The first keyboard whose name has `part` in it, ignoring case."
  [part]
  (find |(string/find (string/ascii-lower part) (string/ascii-lower ($ :name))) (keyboards)))

(defn open
  "The device at `path` as a stream; with `grab`, for Dot alone."
  [path &opt grab]
  (def s (os/open path :r))
  (when grab (n/evdev-grab s true))
  s)

(defn release "Give a grabbed device back." [s] (protect (n/evdev-grab s false)))

(defn read-key
  "The next key event from `s`: {:key :press :repeat :code}; nil when the
  device has gone."
  [s]
  (var found nil)
  (while (nil? found)
    (def b (ev/read s event-size))
    (when (or (nil? b) (< (length b) event-size)) (break))
    (def off (- event-size 8))
    (when (= ev-key (u16 b off))
      (def code (u16 b (+ off 2)))
      (def value (s32 b (+ off 4)))
      (set found {:key (key-name code) :code code :press (not= value 0) :repeat (= value 2)})))
  found)
