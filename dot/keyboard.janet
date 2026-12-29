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
#   (read-keys stream held)  the next key events that came together, keys
#                            let go first
#   (release stream)         give a grabbed device back
#   (source ch part make-assembler)  a keyboard as a source of Dot
#                            events, given to channel ch

(import ./native)
(import ./hooks)
(import ./key)
(import ./formats)
(import ./command :prefix "" :only [call-command defcommand])

(hooks/later editor message)
(hooks/later buffer buffer/current)
(hooks/later prompts prompts/y-or-n?)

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
  "The first keyboard whose name has `part` in it, ignoring case, or
  whose device path does (event9: for two devices of the same name)."
  [part]
  (def p (string/ascii-lower part))
  (find |(or (string/find p (string/ascii-lower ($ :name))) (string/find p ($ :path))) (keyboards)))

(defn open
  "The device at `path` as a stream; with `grab`, for Dot alone."
  [path &opt grab]
  (def s (os/open path :r))
  (when grab (native/evdev-grab s true))
  s)

(defn release "Give a grabbed device back." [s] (protect (native/evdev-grab s false)))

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

(defn- catch-up
  "Key events that take `held` (codes down, as far as Dot knows) to
  `now`, the codes really down."
  [held now]
  (def ev (fn [code press] {:key (key-name code) :code code :press press :repeat false}))
  (array/concat @[]
                (seq [c :in (sort (keys held)) :unless (index-of c now)] (ev c false))
                (seq [c :in now :unless (held c)] (ev c true))))

(defn read-keys
  "The next key events from `s` that came at one moment, as an array of
  read-key's; nil when the device has gone. A keyboard reports its keys
  every few milliseconds (16, for some), and Linux gives what changed
  between two reports in the order of the keys, not of the fingers: so
  keys let go come first here, or a chord let go just as the next begins
  would run into it.

  `held` is a table, empty at first, that this keeps: the codes of the
  keys down. When Linux says it has lost events (Dot was too long
  reading them), the keys really down are asked for (`held-now`,
  a function of the stream; native/evdev-held), and what changed is given
  as events, so no key stays down for ever."
  [s held &opt held-now]
  (default held-now native/evdev-held)
  (def off (- event-size 8))
  (def ups @[])
  (def downs @[])
  (var lost false)
  (var out nil)
  (var gone false)
  (while (not (or out gone))
    (def b (ev/read s event-size))
    (if (or (nil? b) (< (length b) event-size))
      (set gone true)
      (let [type (u16 b off) code (u16 b (+ off 2)) value (s32 b (+ off 4))]
        (cond
          # SYN_DROPPED: what's here, up to the next report, is no use
          (and (= type 0) (= code 3)) (set lost true)
          # SYN_REPORT: the end of what came together
          (and (= type 0) (= code 0))
          (if lost
            (let [evs (catch-up held (held-now s))]
              (set lost false)
              (array/clear ups)
              (array/clear downs)
              (unless (empty? evs) (set out evs)))
            (unless (and (empty? ups) (empty? downs))
              (set out (array/concat @[] ups downs))))
          (and (= type ev-key) (not lost))
          (array/push (if (= value 0) ups downs)
                      {:key (key-name code) :code code :press (not= value 0) :repeat (= value 2)})))))
  (when out
    (each k out (put held (k :code) (when (k :press) true))))
  out)

# ------------------------------------------------------------------
# Consoles: the keyboard is Dot's only while Dot's console is showing

(defn own-console
  "The text console Dot is on (tty3), from its controlling terminal; nil
  if it isn't on one (over ssh, say)."
  []
  (def [ok link] (protect (os/readlink "/proc/self/fd/0")))
  (when ok
    (when-let [m (peg/match ~(* "/dev/" (<- (* "tty" (some (range "09")))) -1) link)]
      (unless (= (first m) "tty0") (first m)))))

(defn active-console
  "The text console showing now (tty1), or nil if Linux won't say."
  []
  (def [ok s] (protect (slurp "/sys/class/tty/tty0/active")))
  (when ok (string/trim s)))

(def- console-keys
  "F1 to F12: with Alt, or Ctrl and Alt, the console of that number."
  {:f1 1 :f2 2 :f3 3 :f4 4 :f5 5 :f6 6 :f7 7 :f8 8 :f9 9 :f10 10 :f11 11 :f12 12})

# ------------------------------------------------------------------
# A keyboard as a source of Dot events

(def- recheck-interval "How often to look for the keyboard, while it isn't there." 2)

(def- console-interval "How often to see which console is showing." 0.3)

(defn source
  "Read every input device of the keyboards named like `part` (as
  find-keyboard matches: one keyboard can be several devices, and the
  keys may come through any of them). Their key events go through one
  assembler, (make-assembler), and each Dot event it makes is given to
  channel `ch`. A keyboard not there yet, or unplugged, is looked for
  again every few seconds. `tell` (fn [text]) hears what goes wrong,
  once each time.

  The keyboard is taken for Dot alone only while Dot's console is the
  one showing: on another, it's let go, so it types there as usual, and
  Dot ignores its keys. While Dot has it, Alt (or Ctrl and Alt) with F1
  to F12 switch consoles, as they would without Dot. Dot not on a text
  console keeps the keyboard throughout."
  [ch part make-assembler &opt tell]
  (var assemble (make-assembler))
  (def open-devs @{})
  (def told @{})
  (def p (string/ascii-lower part))
  (def mine (own-console))
  (defn showing? [] (or (nil? mine) (= mine (active-console))))
  (var here (showing?))                # Dot's console showing (or none)
  (def mods @{})                       # Alt and Ctrl held
  (defn matching []
    (filter |(or (string/find p (string/ascii-lower ($ :name))) (string/find p ($ :path))) (keyboards)))
  (defn say [why]
    (when (and tell (not (told why)))
      (put told why true)
      (tell why)))
  (defn grab-all [on]
    (eachp [_ s] open-devs (protect (native/evdev-grab s on))))
  (defn handle [k]
    (def name (k :key))
    (when (index-of name [:leftalt :rightalt :leftctrl :rightctrl])
      (put mods name (k :press)))
    (def alt (or (mods :leftalt) (mods :rightalt)))
    (if (and alt (k :press) (console-keys name))
      (let [[ok why] (protect (native/vt-activate (console-keys name)))]
        (unless ok (say (string why))))
      (when-let [e (assemble k)] (ev/give ch e))))
  (defn reader [path s]
    (ev/spawn
      (var going true)
      (def held @{})
      (while going
        (def [ok ks] (protect (read-keys s held)))
        (if (and ok ks)
          (when here (each k ks (handle k)))
          (set going false)))
      (protect (:close s))
      (put open-devs path nil)))
  # Which console is showing: let the keyboard go, or take it back
  (when mine
    (ev/spawn
      (forever
        (def now (showing?))
        (unless (= now here)
          (set here now)
          (table/clear mods)
          (set assemble (make-assembler))
          (grab-all now))
        (ev/sleep console-interval))))
  (ev/spawn
    (forever
      (def found (matching))
      (when (empty? found) (say (string "no keyboard named like " part)))
      (each {:path path} found
        (unless (open-devs path)
          (def [ok s] (protect (open path here)))
          (if ok
            (do (put open-devs path s)
                (table/clear told)
                (reader path s))
            (say (string "can't read " path ": " s)))))
      (ev/sleep recheck-interval))))

(defcommand toggle-mode
  "Switch a computer keyboard between typing mode, where keys type their
  characters, and Perkins mode, where f d s j k l a ; are dots 1 to 8
  (Caps Lock does this). Switching to typing mode in a braille buffer
  asks first, as typing there does." []
  (if (= (key/keyboard-mode) :typing)
    (do (key/set-keyboard-mode :perkins) (message "Perkins"))
    (let [buf (buffer/current)]
      (if (and (= ((formats/view-of buf) :input) :cells) (not (buf :type-print)) (not (buf :input-start)))
        (if (prompts/y-or-n? "type print into this braille buffer, in text mode?")
          (do (call-command :text-mode)
              (put buf :type-print true)
              (key/set-keyboard-mode :typing)
              (message "typing"))
          (message "Perkins"))
        (do (key/set-keyboard-mode :typing) (message "typing"))))))
