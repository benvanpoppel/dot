# dot/keymap.janet - keymaps: the global keymap and the modes', binding
# keys and looking them up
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

(import ./hooks)
(import ./cells)
(import ./key)
(import ./command)
(import ./settings)
(import ./command :prefix "" :only [call-command defcommand])

(hooks/later editor editor editor/commit-composition message)
(hooks/later modes modes/title-of)
(hooks/later buffer buffer/current)
(hooks/later prompts prompts/read-field prompts/read-key-sequence)
(hooks/later list list/open)

(defn prefix
  "A prefix keymap called `name`. Pairs are dot strings (typed letters)
  and bindings, which may be further prefix keymaps:
  (keymap/prefix \"file\" \"135\" :open-file \"134\" (keymap/prefix ...))"
  [name & pairs]
  (def km @{:name name})
  (each [k v] (partition 2 pairs) (put km (key/letter k) v))
  km)

(def global "Bindings for every buffer; filled in by commands.janet." @{})

(def modes
  "Major mode keymaps by mode. Each inherits from keymap/global."
  @{:text (table/setproto @{} global)
    :janet (table/setproto @{} global)
    :list (table/setproto @{} global)})

(def minor-modes
  "Minor mode keymaps by name. A buffer lists its minor modes in
  :minor-modes; their keymaps are searched before the major mode's."
  @{})

(defn bind
  "Bind `key` to `binding` in `keymap` (default: the global keymap)."
  [key binding &opt keymap]
  (put (or keymap global) key binding)
  binding)

(defn major "The keymap of `buf`'s major mode." [buf]
  (or (get modes (buf :mode)) global))

(defn lookup "What `ev`'s key is bound to in keymap `km`, or nil." [km ev]
  (def key (key/of-event ev))
  # Each control is its own key: after a prefix, spc+s is not s.
  (get km key))

(defn- lookup-in-mode
  "What `ev`'s key is bound to in a mode's keymap. A computer keyboard's
  Enter is return: where a mode gives dot 8 a meaning of its own (send,
  open, follow) and Enter none, Enter does that too."
  [km ev]
  (if (= [:key :enter] (key/of-event ev))
    (do
      (var found nil)
      (var t km)
      (while (and t (nil? found))
        (set found (or (table/rawget t [:key :enter]) (table/rawget t [:dots (cells/dots "8")])))
        (set t (table/getproto t)))
      found)
    (lookup km ev)))

(def transient
  "Keymaps in force only while something is going on: [active? keymap]
  pairs, where (active? ed) says whether it is. They come before a
  buffer's own keys, so their keys are free for anything else the rest
  of the time."
  @[])

(def completion
  "Keys while choosing among completions: at a prompt that completes,
  and in a buffer straight after completing a name. Bind others with
  (keymap/bind key :eval/next-completion keymap/completion)."
  @{[:chord (cells/dots "48")] :eval/next-completion
    [:chord (cells/dots "17")] :eval/previous-completion})

(defn- transient-binding [ev]
  (some (fn [[active? km]] (and (active?) (lookup km ev))) transient))

(defn binding
  "What `ev` is bound to in the current state, or nil."
  [ev]
  (def ed (editor))
  (def buf (buffer/current))
  # What the buffer's own handler, or a keymap in force for now, says:
  # asked once each.
  (var mine nil)
  (cond
    (ed :prefix) (lookup (ed :prefix) ev)
    # A buffer can take keys itself first (a game waiting for a key).
    (set mine (and (buf :key-handler) ((buf :key-handler) ev))) mine
    (set mine (transient-binding ev)) mine
    # Typed cells reach the keymaps only as dots 7 and 8 alone, and only
    # when the buffer uses them as editing keys - except in read-only
    # buffers, where nothing is typed and letters can be keys.
    (and (= (ev :kind) :dots)
         (not (buf :read-only))
         (not (and (not (settings/setting buf :require-chord-for-backspace?))
                   (index-of (ev :dots) [(cells/dots "7") (cells/dots "8")]))))
    nil
    (or (some |(when-let [km (get minor-modes $)] (lookup-in-mode km ev))
              (buf :minor-modes))
        (lookup-in-mode (major buf) ev))))

(def at-prompt
  "What keys do at a prompt: key -> :cancel, :delete, :accept,
  :complete, :previous-history or :next-history. Other keys type, step
  through completions (keymap/completion), pan, or run their usual
  command. (keymap/bind (key/chord \"13\") :cancel keymap/at-prompt) changes one."
  @{[:chord (cells/dots "123456")] :cancel          # spc+123456
    [:dots (cells/dots "7")] :delete
    [:chord (cells/dots "7")] :delete
    [:dots (cells/dots "8")] :accept
    [:chord (cells/dots "8")] :accept
    [:chord (cells/dots "45")] :complete
    [:chord (cells/dots "1")] :previous-history
    [:chord (cells/dots "4")] :next-history
    # A computer keyboard's own keys (the keyboard setting)
    [:key :escape] :cancel
    [:key :backspace] :delete
    [:key :enter] :accept
    [:key :tab] :complete
    [:key :up] :previous-history
    [:key :down] :next-history})

(def menu
  "What keys do in a menu: key -> :next, :previous, :accept, :finish
  (accept, or in a menu of ticks, done) or :cancel. Keys bound to moving
  by line or panning step through a menu too, whatever they are on this
  display."
  @{[:chord (cells/dots "4")] :next
    [:chord (cells/dots "1")] :previous
    [:dots (cells/dots "8")] :accept
    [:chord (cells/dots "8")] :finish
    [:chord (cells/dots "15")] :finish              # spc+e
    [:chord (cells/dots "123456")] :cancel
    # A computer keyboard's own keys (the keyboard setting)
    [:key :enter] :accept
    [:key :escape] :cancel})

# ------------------------------------------------------------------
# Key names (used by help and command/execute)

(defn binding-name [v]
  (cond
    (keyword? v) (string v)
    (table? v) (string (v :name) " prefix")
    (function? v) "function"
    (string v)))

(def- letter-dots
  {"1" "a" "12" "b" "14" "c" "145" "d" "15" "e" "124" "f" "1245" "g" "125" "h"
   "24" "i" "245" "j" "13" "k" "123" "l" "134" "m" "1345" "n" "135" "o"
   "1234" "p" "12345" "q" "1235" "r" "234" "s" "2345" "t" "136" "u"
   "1236" "v" "2456" "w" "1346" "x" "13456" "y" "1356" "z"})

(defn letter-of
  "The letter typed cell m is (a capital with dots 7 and 8), or nil."
  [m]
  (def base (band m 0x3F))
  (def l (letter-dots (cells/dots->string base)))
  (cond
    (nil? l) nil
    (= (band m 0xC0) 0) l
    (= (band m 0xC0) 0xC0) (string/ascii-upper l)))

(defn typing-copy
  "A binding for typing mode: a prefix keymap copied with typed letters
  for its cells (and Alt with them, for a lower-case letter); anything
  else as it is."
  [v]
  (if (table? v)
    (let [km @{:name (v :name)}]
      (eachp [k b] v
        (when (and (indexed? k) (= :dots (first k)))
          (when-let [l (letter-of (in k 1))]
            (def c (typing-copy b))
            (put km [:char l] c)
            (when (= l (string/ascii-lower l)) (put km [:alt (keyword l)] c))))
        # The arrows and such are on both keyboards.
        (when (and (indexed? k) (= :key (first k))) (put km k b)))
      km)
    v))

(defn every-binding
  "Pairs of [key-names binding] for a keymap and its prototypes."
  [km &opt prefix]
  (def out @[])
  (def seen @{})
  (var t km)
  (while t
    (eachp [k v] t
      # Under a prefix, Alt with a letter is the same key as the letter
      # typed (Alt still held, typing mode's Alt layers): not listed twice
      (unless (or (= k :name) (seen k)
                  (and prefix (indexed? k) (= :alt (first k)) (= 2 (length k))
                       (= v (get t [:char (string (in k 1))]))))
        (put seen k true)
        (def kname (string (if prefix (string prefix " ") "") (key/to-text k)))
        (array/push out [kname v])
        (when (table? v) (array/concat out (every-binding v kname)))))
    (set t (table/getproto t)))
  (sort-by first out))

(defn keys-for
  "Readable names of the keys that run `command` in the current buffer."
  [command]
  (def buf (buffer/current))
  (def pairs (array/concat
               (mapcat |(every-binding (get minor-modes $ @{})) (buf :minor-modes))
               (every-binding (major buf))))
  (def names (distinct (map first (filter |(= (last $) command) pairs))))
  # The braille keyboard's keys first, then a computer keyboard's
  (def modified? |(peg/match ~(+ "alt+" "ctrl+" "meta+" "shift+") $))
  (array/concat (filter |(not (modified? $)) names) (filter modified? names)))

(defn run-binding [v]
  (cond (keyword? v) (call-command v)
        (function? v) (v)))

(defn bind-sequence
  "Bind the key sequence `ks` to `binding` in `keymap` (nil unbinds).
  Prefix keymaps the keymap only inherits get a table of its own that
  still inherits the rest, so one new binding hides nothing else."
  [keymap ks binding]
  (var m keymap)
  (each k (slice ks 0 -2)
    (def own (table/rawget m k))
    (set m (if (table? own)
             own
             (let [inherited (get m k)
                   fresh @{:name (if (table? inherited) (inherited :name) (key/to-text k))}]
               (when (table? inherited) (table/setproto fresh inherited))
               (put m k fresh)
               fresh))))
  (put m (last ks) binding)
  binding)

(defn- rebind [keymap where]
  (def ed (editor))
  (editor/commit-composition)
  (put ed :prefix nil)
  (def [ks names] (prompts/read-key-sequence keymap "bind key"))
  (var at keymap)
  (each k (slice ks 0 -2) (set at (get at k)))
  (def now (get at (last ks)))
  (def answer (string/trim (string/ascii-lower
                             (prompts/read-field (string "bind " names (if now (string " (" (binding-name now) ")") "") " to:")
                                         :completer command/completer :history :command))))
  (if (empty? answer)
    (do (bind-sequence keymap ks nil)
        (def left (get at (last ks)))
        (message (if left
                      (string names " is back to " (binding-name left))
                      (string names " now does nothing" where))))
    (let [matches (command/complete answer)]
      (case (length matches)
        0 (error (string "no command " answer))
        1 (do (bind-sequence keymap ks (first matches))
              (message (string names " now runs " (first matches) where)))
        (error (string/join (map string (take 5 matches)) " "))))))

(defcommand bind-globally
  "Change what a key does everywhere: press the key, then name the
  command. An empty answer takes the binding away." []
  (rebind global ""))

(defcommand bind-locally
  "Change what a key does in this buffer's mode: press the key, then
  name the command. An empty answer gives the key back what it does
  everywhere." []
  (def mode ((buffer/current) :mode))
  (unless (modes mode)
    (put modes mode (table/setproto @{} global)))
  (rebind (modes mode) (string " in " (modes/title-of mode) " mode")))

(defcommand list-local "List the keys that work in this buffer." []
  (def buf (buffer/current))
  (def pairs (array/concat
               (mapcat |(every-binding (get minor-modes $ @{})) (buf :minor-modes))
               (every-binding (major buf))))
  (list/open "keys" pairs
               (fn [[k v]] (string k " " (binding-name v)))
               (fn [[k v]] (unless (table? v) (run-binding v)))))
