# dot/keys.janet - turning display key events into Dot events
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

# Turning display key events into Dot events.
#
# Dot events are small tables:
#   {:kind :dots  :dots m}              typed cell (m = 0 is a plain space)
#   {:kind :chord :dots m}              space + dots
#   {:kind :route :cell i :space bool}  routing key, optionally with space
#   {:kind :key   :name kw :space bool :dots m}  any other control
#   {:kind :tick}                       timer (cursor blink)

(import ./cells)

# Which key is which
# ------------------
# A display's keys arrive as numbers that mean different things on
# different models. Dot finds out what they are in this order:
#
# 1. It asks BRLTTY, which knows the model that is connected and has a
#    name for every key on it. Dot1 to Dot8 and Space are the braille
#    keyboard; a group called RoutingKey is the routing keys; every other
#    key becomes a named key, BRLTTY's name in lower case with hyphens:
#    ThumbPrevious is :thumb-previous, LeftScrollUp is :left-scroll-up,
#    F1 is :f1. So every control on any display BRLTTY knows can be
#    bound from the start.
#
# 2. A key table of Dot's own for the display, if there is one in
#    key/tables, can then give keys the names Dot's default bindings
#    use (:thumb-previous and :thumb-next pan, :thumb-left and
#    :thumb-right move by line), so those bindings work on that model:
#
#      (put key/tables "HIMS/emotion"
#           {:names {"LeftScrollUp" :thumb-previous "LeftScrollDown" :thumb-next}})
#
#    A table is looked up by "Driver/model", then "Driver", as BRLTTY
#    reports them (keylog.janet says what they are).
#    Without one, the braille keyboard and so every chorded command
#    works, and the other keys keep BRLTTY's names.
#
# 3. If BRLTTY is too old to name the keys, a table's :numbers (key
#    numbers by group) is used instead, if it has them.
#
# 4. Failing all that, Dot lets BRLTTY's own key table run the display
#    and takes the commands it sends: typing, and what chords it passes.

(def tables
  "Dot's key tables, by \"Driver/model\" or \"Driver\" as BRLTTY names
  them. Each may have :names, BRLTTY key name -> Dot key name (a
  keyword), and :numbers, {:groups {group {number key}} :routing-group
  g}, for a BRLTTY that can't name the keys."
  @{# The eMotion over USB. Over Bluetooth it says it's a Braille Edge,
    # and BRLTTY names the same keys as the Edge's: the thumb keys F7, F8,
    # F1 and F2, left to right, and the two beside the space bar F3 and
    # F4. These give it those names by USB too, so its keys do the same
    # whichever way it's connected (F3 with a letter, say).
    "HIMS/emotion"
    {:names {"F1" :f7 "F2" :f8 "F3" :f1 "F4" :f2 "Control" :f3 "Alt" :f4}}
    "HumanWare"
    # Drivers/Braille/HumanWare/brldefs-hw.h. Group 0 is navigation
    # keys, group 1 routing keys (number = cell).
    {:numbers
     {:groups {0 {2 [:dot 1] 3 [:dot 2] 4 [:dot 3] 5 [:dot 4] 6 [:dot 5] 7 [:dot 6] 8 [:dot 7] 9 [:dot 8]
                  10 [:space]
                  11 [:key :display1] 12 [:key :display2] 13 [:key :display3]
                  14 [:key :display4] 15 [:key :display5] 16 [:key :display6]
                  17 [:key :thumb-previous] 18 [:key :thumb-left]
                  19 [:key :thumb-right] 20 [:key :thumb-next]
                  21 [:key :up] 22 [:key :down] 23 [:key :left] 24 [:key :right] 25 [:key :action]}}
      :routing-group 1}}})

(defn table-for
  "Dot's key table for a display, by BRLTTY's driver and model names:
  \"Driver/model\" if there is one, else \"Driver\", else nil."
  [driver model]
  (or (get tables (string driver "/" model)) (get tables driver)))

(defn name-for
  "Dot's name for a key BRLTTY calls `name`: ThumbPrevious ->
  :thumb-previous, LeftScrollUp -> :left-scroll-up, F1 -> :f1."
  [name]
  (def out @"")
  (eachp [i c] name
    (def upper (<= (chr "A") c (chr "Z")))
    (def prev (when (> i 0) (in name (dec i))))
    # A hyphen before a capital that starts a word: after a small
    # letter, but not between capitals or after a digit.
    (when (and upper prev (<= (chr "a") prev (chr "z"))) (buffer/push out "-"))
    (buffer/push-byte out (if upper (+ c 32) c)))
  (keyword out))

(defn- space-name? [name]
  (def n (string/ascii-lower name))
  (and (or (= n "space") (string/has-prefix? "space" n) (string/has-suffix? "space" n))
       (not (string/find "back" n))))

(defn keymap-from-names
  "A keymap for chord-assembler from BRLTTY's own account of the keys:
  `named` is [group number name] for each (number 255: every key in the
  group). `renames`, a key table's :names, gives keys Dot's names."
  [named &opt renames]
  (def groups @{})
  (var routing nil)
  (def other @{})
  (each [group number name] named
    (def name (string/trim name "\0 "))
    (def dot (and (= 4 (length name)) (string/has-prefix? "Dot" name) (scan-number (string/slice name 3))))
    (def key (cond
               (and dot (<= 1 dot 8)) [:dot dot]
               (space-name? name) [:space]
               [:key (or (get renames name) (name-for name))]))
    (cond
      (not= number 255) (do (unless (groups group) (put groups group @{}))
                            (put-in groups [group number] key))
      (string/find "routing" (string/ascii-lower name)) (unless routing (set routing group))
      # Any other whole group: its keys are named and numbered.
      (put other group (get key 1))))
  {:groups groups :routing-group routing :other-groups other
   :braille (truthy? (some |(= (first $) :dot) (mapcat values (values groups))))})

(defn keymap-for
  "The keymap for a display: from BRLTTY's names for its keys (`named`,
  or nil if it can't say) and Dot's key table for it; else from the
  table's key numbers; else nil, and BRLTTY's own table must do. Also
  says how it was made: [keymap how]."
  [driver model named]
  (def table (table-for driver model))
  (cond
    named [(keymap-from-names named (get table :names)) (if (get table :names) :table :names)]
    (get table :numbers) [(table :numbers) :numbers]
    [nil :commands]))

(defn- classify
  "Make one Dot event from the set of keys held down together."
  [held]
  (var m 0)
  (var space false)
  (var route nil)
  (def names @[])
  (each k held
    (match k
      [:dot d] (set m (bor m (blshift 1 (dec d))))
      [:space] (set space true)
      [:route c] (unless route (set route c))
      [:key n] (array/push names n)
      _ nil))
  (cond
    route {:kind :route :cell route :space space}
    (not (empty? names)) {:kind :key :name (first names) :space space :dots m}
    (and space (not= m 0)) {:kind :chord :dots m}
    {:kind :dots :dots m}))

(defn chord-assembler
  "Returns a function that takes raw key events
  {:press bool :group g :number n} and returns a Dot event when the
  last key of a chord is released, else nil. `keymap` is as keymap-for
  makes."
  [keymap]
  (def down @{})
  (def acc @[])
  (fn [ev]
    (def g (ev :group))
    (def n (ev :number))
    (def k (cond
             (= g (keymap :routing-group)) [:route n]
             (get-in keymap [:other-groups g]) [:key (keyword (get-in keymap [:other-groups g]) "-" n)]
             (get-in keymap [:groups g n])))
    (when k
      (if (ev :press)
        (do
          (put down [g n] true)
          (unless (find |(= $ k) acc) (array/push acc k))
          nil)
        (do
          (put down [g n] nil)
          (when (and (empty? down) (not (empty? acc)))
            (def e (classify acc))
            (array/clear acc)
            e))))))

# ------------------------------------------------------------------
# A computer keyboard: typing mode and Perkins mode
#
# Typing mode (the default): keys type their characters, Shift for
# capitals and symbols (the US or Australian layout), each as it goes
# down, held keys repeating: {:kind :char :text "a"}. With Ctrl, Alt or
# the Windows key held, a key is a key with modifiers, for the keymaps:
# {:kind :key :name :x :mods [:alt]}, whose key is [:alt :x]. The
# Windows and application keys, pressed and let go alone, are the named
# key :menu.
#
# Perkins mode: f d s j k l are dots 1 to 6, a and ; dots 7 and 8, the
# space bar space: keys held together are one chord, as on a braille
# keyboard, made into an event when the last is let go. A keyboard that
# can't report eight keys at once drops some (tools/keyboard-test.janet
# says).
#
# In both, the arrows, Home, End, Page Up and Down, Backspace, Enter,
# Escape, Delete and Tab are named keys, [:key :up] and so on, and
# Caps Lock is [:key :capslock] (keyboard/toggle-mode switches modes).

(def keyboard-dots
  "Perkins mode: the key that is each dot."
  {:f 1 :d 2 :s 3 :j 4 :k 5 :l 6 :a 7 :semicolon 8})

(def keyboard-keys
  "The keys Dot takes by name in either mode, by the name they get."
  {:up :up :down :down :left :left :right :right :home :home :end :end
   :pageup :page-up :pagedown :page-down :backspace :backspace :enter :enter
   :escape :escape :delete :delete :tab :tab :capslock :capslock})

(def keyboard-layout
  "Typing mode: each key's character, and with Shift (US and Australian)."
  (merge
    (tabseq [c :in "abcdefghijklmnopqrstuvwxyz"]
      (keyword (string/from-bytes c)) [(string/from-bytes c) (string/ascii-upper (string/from-bytes c))])
    {:1 ["1" "!"] :2 ["2" "@"] :3 ["3" "#"] :4 ["4" "$"] :5 ["5" "%"]
     :6 ["6" "^"] :7 ["7" "&"] :8 ["8" "*"] :9 ["9" "("] :0 ["0" ")"]
     :minus ["-" "_"] :equal ["=" "+"] :leftbrace ["[" "{"] :rightbrace ["]" "}"]
     :semicolon [";" ":"] :apostrophe ["'" "\""] :grave ["`" "~"]
     :backslash ["\\" "|"] :comma ["," "<"] :dot ["." ">"] :slash ["/" "?"]
     :space [" " " "]}))

(def- modifier-keys
  {:leftshift :shift :rightshift :shift :leftctrl :ctrl :rightctrl :ctrl
   :leftalt :alt :rightalt :alt :leftmeta :meta :rightmeta :meta})

(def keyboard-modifier-order
  "How modifiers are written in a key: [:ctrl :alt :x]."
  [:ctrl :alt :meta :shift])

(var- current-keyboard-mode :typing)
(defn keyboard-mode "The computer keyboard's mode: :typing or :perkins." [] current-keyboard-mode)
(defn set-keyboard-mode "Set the computer keyboard's mode." [m] (set current-keyboard-mode m))

(defn keyboard-assembler
  "Returns a function that takes a computer keyboard's key events
  (keyboard/read-key's {:key :press :repeat}) and returns a Dot event or
  nil, as the keyboard's mode is (keyboard-mode, or `mode-of`, a
  function giving it)."
  [&opt mode-of]
  (default mode-of keyboard-mode)
  # Perkins mode's chord
  (def down @{})
  (def acc @[])
  # Typing mode's modifiers held, and whether the Windows key was used
  (def mods @{})
  (var meta-alone false)
  (defn chord [ev name]
    (def k (cond
             (keyboard-dots name) [:dot (keyboard-dots name)]
             (= name :space) [:space]
             (keyboard-keys name) [:key (keyboard-keys name)]))
    (when (and k (not (ev :repeat)))
      (if (ev :press)
        (do
          (put down name true)
          (unless (find |(= $ k) acc) (array/push acc k))
          nil)
        (when (down name)
          (put down name nil)
          (when (and (empty? down) (not (empty? acc)))
            (def e (classify acc))
            (array/clear acc)
            e)))))
  (defn typing [ev name]
    (def press (ev :press))
    (cond
      (modifier-keys name)
      (let [m (modifier-keys name)]
        (put mods m (when press true))
        (when (= m :meta)
          (if press
            (do (set meta-alone (not (ev :repeat))) nil)
            (when meta-alone (set meta-alone false) {:kind :key :name :menu :space false :dots 0}))))
      # the application key
      (= name :compose) (when press {:kind :key :name :menu :space false :dots 0})
      (not press) nil
      (do
        (set meta-alone false)
        (def held (filter |(mods $) [:ctrl :alt :meta]))
        (cond
          (keyboard-keys name)
          (if (empty? held)
            {:kind :key :name (keyboard-keys name) :space false :dots 0}
            {:kind :key :name (keyboard-keys name) :mods (tuple ;held)})
          (keyboard-layout name)
          (if (empty? held)
            {:kind :char :text (get-in keyboard-layout [name (if (mods :shift) 1 0)])}
            {:kind :key :name name :mods (tuple ;held ;(if (mods :shift) [:shift] []))})))))
  (fn [ev]
    (def name (ev :key))
    (if (= (mode-of) :perkins)
      # Caps Lock goes at once, whatever chord is under way
      (if (and (= name :capslock) (ev :press) (not (ev :repeat)))
        (do (table/clear down) (array/clear acc)
            {:kind :key :name :capslock :space false :dots 0})
        (unless (= name :capslock) (chord ev name)))
      (do (table/clear down) (array/clear acc)
          (typing ev name)))))

(defn from-command
  "Map a BRLTTY command key (BRLTTY's own key table in charge) to a Dot
  event. Partial: raw mode is the intended way to run Dot."
  [k]
  (def cmd (k :command))
  (def arg (k :argument))
  (def chord? (some |(= $ "CHORD") (get k :flags [])))
  (case cmd
    "PASSDOTS" (if (and chord? (not= arg 0))
                 {:kind :chord :dots arg}
                 {:kind :dots :dots arg})
    "ROUTE" {:kind :route :cell arg :space false}
    "LNUP" {:kind :chord :dots (cells/dots "1")}
    "LNDN" {:kind :chord :dots (cells/dots "4")}
    "FWINLT" {:kind :key :name :thumb-left :space false :dots 0}
    "FWINRT" {:kind :key :name :thumb-right :space false :dots 0}
    nil))

# ------------------------------------------------------------------
# Keymaps
#
# Keys are tuples: [:chord m] (space + dots), [:dots m] (typed cell),
# [:key name] or [:key name m] (a display key, alone or with dots),
# [:key-space name], [:route], [:route-space].
# Values are command names, functions of no arguments, or prefix keymaps
# (tables with a :name). Every control is its own key, inside a prefix
# as anywhere: after spc+f, the letter s and spc+s are different keys.
#
# Lookup order: prefix keymap, then the buffer's minor modes in order,
# then its major mode keymap, which inherits from keymap/global.

(defn chord "Key for space + dots: (key/chord \"14\")." [s] [:chord (cells/dots s)])

(defn letter "Key for a typed cell: (key/letter \"14\")." [s] [:dots (cells/dots s)])

(defn of-event "The key an event is, as keymaps name it: [:chord m], [:dots m], [:key name], [:char \"a\"], [:alt :x]..., or nil." [ev]
  (case (ev :kind)
    :chord [:chord (ev :dots)]
    :dots [:dots (ev :dots)]
    :route (if (ev :space) [:route-space] [:route])
    :key (cond (ev :mods) [;(ev :mods) (ev :name)]
               (ev :space) [:key-space (ev :name)]
               (not= 0 (get ev :dots 0)) [:key (ev :name) (ev :dots)]
               [:key (ev :name)])
    # A computer keyboard in typing mode: a character typed
    :char [:char (ev :text)]
    nil))

(def dot-names
  "Letters and contractions for chords, used when describing keys."
  {"1" "a" "12" "b" "14" "c" "145" "d" "15" "e" "124" "f" "1245" "g" "125" "h"
   "24" "i" "245" "j" "13" "k" "123" "l" "134" "m" "1345" "n" "135" "o" "1234" "p"
   "12345" "q" "1235" "r" "234" "s" "2345" "t" "136" "u" "1236" "v" "2456" "w"
   "1346" "x" "13456" "y" "1356" "z" "12346" "and" "2346" "the"})

(defn to-text
  "Readable name for a key: [:chord 13] -> \"spc+k\"."
  [key]
  (def [kind v m] [(first key) (get key 1) (get key 2)])
  (defn dn [m] (if (= m 0) "space" (let [s (cells/dots->string m)] (get dot-names s s))))
  (case kind
    :chord (string "spc+" (dn v))
    :dots (dn v)
    :route "routing"
    :route-space "spc+routing"
    :key (if m (string v "+" (dn m)) (string v))
    :key-space (string "spc+" v)
    :char v
    (if (index-of kind [:ctrl :alt :meta :shift])
      # a computer keyboard's key with modifiers: alt+x
      (string/join (map |(if (keyword? $) (string $) (string/format "%q" $)) key) "+")
      (string/format "%q" key))))

(def prefix-help
  "The key that, after a prefix, lists what the prefix offers - unless
  the prefix binds it to something of its own."
  [:chord (cells/dots "125")])
