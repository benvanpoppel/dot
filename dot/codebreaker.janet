# dot/codebreaker.janet - breaking a code of letters on one line of braille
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

# codebreaker on the spc+13478 menu, or codebreaker/play.
#
# Dot thinks of a code, four letters from a to f unless you change it,
# and you guess. After each guess it says how close you came, and you
# have ten guesses to break it.
#
# The line: your guess as you type it (dots 3 6 for a letter still to
# come, dots 7 8 blinking where the next goes), a blank, how many
# guesses you have left, then your guesses, the last first, each
# followed by its clue.
#
# The clue (codebreaker/clues) is either
#
#   counts   a cell after the guess: a dot in the right-hand column
#            (4 5 6 8, from the top) for each letter in its right
#            place, one in the left-hand column (1 2 3 7) for each
#            in the code but in the wrong place. Which letters they
#            are, you work out.
#   places   no clue cell: each letter of the guess has dot 8 if it's
#            in its right place, dot 7 if it's in the code elsewhere.
#            An easier game.
#
#   a to h            put a letter in the guess
#   dot 7             take out the letter before the cursor
#   dot 8             make the guess, once it's whole
#   routing key       on a letter of the guess: the cursor goes there,
#                     to change it; on an earlier guess: copy it into
#                     the guess
#   panning keys      through the earlier guesses, when they don't all
#                     fit
#   spc+123456        stop
#
# When the game is over the code shows in place of the guess, and dot 8
# starts another. A computer keyboard's letters, Backspace, Enter,
# Escape and the left and right arrows work too.

(import ./commands :prefix "")
(import ./native)
(import ./paths)

(defgroup codebreaker "Codebreaker, guessing a code of letters." :parent :dot)

(defsetting codebreaker/pegs 4
  "How many letters the code has."
  :type :number :group :codebreaker :safe true :check |(and (int? $) (<= 2 $ 8)))

(defsetting codebreaker/letters 6
  "How many letters it's made from, from a: 6 is a to f."
  :type :number :group :codebreaker :safe true :check |(and (int? $) (<= 2 $ 8)))

(defsetting codebreaker/guesses 10
  "How many guesses you have."
  :type :number :group :codebreaker :safe true :check |(and (int? $) (<= 1 $ 30)))

(defsetting codebreaker/repeats? true
  "Whether a letter can be in the code more than once. Off, the code
  needs at least as many letters to choose from as it is long."
  :type :boolean :group :codebreaker :safe true)

(defsetting codebreaker/clues :counts
  "How a guess is marked. counts: a cell after it, a dot on the right
  for each letter in its place, one on the left for each in the code
  elsewhere. places: dot 8 on each letter in its place, dot 7 on each in
  the code elsewhere."
  :type :choice :choices [:counts :places] :group :codebreaker :safe true)

# The game
# --------
# A letter is a number, 0 for a. The code and each guess are arrays of
# them; the guess being typed has nil where a letter is still to come.

(defn new-game
  "A game of a code `pegs` long from `letters` letters, `guesses` to
  break it, letters repeating if `repeats`, with `seed` for the code."
  [pegs letters guesses repeats &opt seed]
  (def rng (math/rng (or seed (os/cryptorand 8))))
  (def repeats (or repeats (< letters pegs)))
  (def pool (array ;(range letters)))
  (def code
    (seq [_ :range [0 pegs]]
      (if repeats
        (math/rng-int rng letters)
        (let [i (math/rng-int rng (length pool))
              c (in pool i)]
          (array/remove pool i)
          c))))
  @{:pegs pegs :letters letters :limit guesses :code code
    :guesses @[] :entry (array/new-filled pegs nil) :at 0 :scroll 0
    :over nil})

(defn score
  "How close `guess` is to `code`: [letters in place, letters in the code
  elsewhere]."
  [code guess]
  (def in-place (count identity (map = code guess)))
  (def common
    (sum (seq [c :in (distinct code)]
           (min (count |(= c $) code) (count |(= c $) guess)))))
  [in-place (- common in-place)])

(defn marks
  "Each letter of `guess` as the places clue has it: :place, :elsewhere
  or nil. A letter that's in the code fewer times than the guess has it
  is marked elsewhere only that many times, from the left, after the
  ones in place."
  [code guess]
  (def left @{})
  (eachp [i c] code
    (unless (= c (in guess i)) (put left c (inc (get left c 0)))))
  (seq [[i c] :pairs guess]
    (cond
      (= c (in code i)) :place
      (> (get left c 0) 0) (do (put left c (dec (left c))) :elsewhere)
      nil)))

(defn put-letter
  "Put letter `c` at the cursor and move on."
  [g c]
  (when (and (not (g :over)) (< -1 c (g :letters)))
    (put (g :entry) (g :at) c)
    (put g :at (min (dec (g :pegs)) (inc (g :at))))
    true))

(defn delete-letter
  "Take out the letter before the cursor, or at it at the end of a full
  guess, and move the cursor back to where it was."
  [g]
  (def at (g :at))
  (def e (g :entry))
  (cond
    (g :over) nil
    (and (= at (dec (g :pegs))) (in e at)) (do (put e at nil) true)
    (> at 0) (do (put e (dec at) nil) (put g :at (dec at)) true)))

(defn move-cursor [g i]
  (when (and (not (g :over)) (< -1 i (g :pegs)))
    (put g :at i)
    true))

(defn copy-guess
  "Make guess `j` (0 the first) the one being typed."
  [g j]
  (when-let [_ (not (g :over))
             old (get (g :guesses) j)]
    (put g :entry (array ;(old :letters)))
    (put g :at (dec (g :pegs)))
    true))

(defn guess
  "Make the guess being typed, if it's whole: :won, :lost, :more, or nil
  if it isn't whole."
  [g]
  (def e (g :entry))
  (when (and (not (g :over)) (all number? e))
    (def [place elsewhere] (score (g :code) e))
    (array/push (g :guesses) {:letters (array ;e) :place place :elsewhere elsewhere})
    (put g :entry (array/new-filled (g :pegs) nil))
    (put g :at 0)
    (put g :scroll 0)
    (put g :over (cond (= place (g :pegs)) :won
                       (>= (length (g :guesses)) (g :limit)) :lost))
    (or (g :over) :more)))

(defn letter-text [letters]
  (string/from-bytes ;(map |(+ 97 $) letters)))

# The line
# --------
# A dot pattern has dot 1 in bit 0 and so on, dot 7 bit 6, dot 8 bit 7.

(def letter-dots
  "a to h in braille."
  [0x01 0x03 0x09 0x19 0x11 0x0B 0x1B 0x13])

(def- left-dots [0x01 0x02 0x04 0x40])  # dots 1 2 3 7
(def- right-dots [0x08 0x10 0x20 0x80]) # dots 4 5 6 8
(def- to-come 0x24)                     # dots 3 6
(def- dots-7-8 0xC0)

(defn clue-cells
  "The counts clue: a cell for each four letters of the code, the ones
  in place down the right-hand columns, those elsewhere down the left."
  [pegs place elsewhere]
  (def out (buffer/new-filled (div (+ pegs 3) 4) 0))
  (defn fill [n column]
    (for k 0 n
      (def i (div k 4))
      (put out i (bor (in out i) (in column (% k 4))))))
  (fill place right-dots)
  (fill elsewhere left-dots)
  out)

(defn guess-cells
  "An earlier guess with its clue, as `clues` has them."
  [g old clues]
  (def letters (old :letters))
  (if (= clues :places)
    (buffer/from-bytes ;(map (fn [c m] (bor (in letter-dots c)
                                 (case m :place 0x80 :elsewhere 0x40 0)))
                  letters (marks (g :code) letters)))
    (buffer (buffer/from-bytes ;(map |(in letter-dots $) letters))
            (clue-cells (g :pegs) (old :place) (old :elsewhere)))))

(defn line
  "The game as a display line `width` cells wide, and what each cell's
  routing key does there: [:slot i], [:guess j] or nil. Sets :visible
  to how many earlier guesses fit, for panning."
  [g width blink table clues]
  (def out (buffer/new-filled width 0))
  (def routes (array/new-filled width nil))
  (var k 0)
  (defn add [cells &opt route]
    (each c cells
      (when (< k width)
        (put out k c)
        (put routes k route)
        (++ k))))
  (if (g :over)
    (add (map |(in letter-dots $) (g :code)))
    (eachp [i c] (g :entry)
      (add [(bor (if c (in letter-dots c) to-come)
                 (if (and blink (= i (g :at))) dots-7-8 0))]
           [:slot i])))
  (add [0])
  (add (get (native/louis-translate table (string (- (g :limit) (length (g :guesses))))) :dots))
  (def olds (g :guesses))
  (var shown 0)
  (loop [j :down-to [(- (length olds) 1 (g :scroll)) 0]
         :let [cells (guess-cells g (in olds j) clues)]
         :while (<= (+ k 1 (length cells)) width)]
    (add [0])
    (add cells [:guess j])
    (++ shown))
  (put g :visible (max 1 shown))
  [out routes])

(defn pan
  "Show earlier guesses (`dir` 1) or later ones (-1), a displayful at a
  time. Whether there were any."
  [g dir]
  (def s (+ (g :scroll) (* dir (get g :visible 1))))
  (when (and (not= s (g :scroll)) (<= 0 s) (< s (length (g :guesses))))
    (put g :scroll s)
    true))

# Wins and losses
# ---------------

(defn- record-file [] (string (paths/dot-home) "/codebreaker.jdn"))

(defn- read-record []
  (def [ok v] (protect (parse (slurp (record-file)))))
  (if (and ok (dictionary? v)) v {:played 0 :won 0}))

(defn- note-game
  "Count a game, won or not. The record so far."
  [won]
  (def r (read-record))
  (def new {:played (inc (get r :played 0)) :won (+ (get r :won 0) (if won 1 0))})
  (protect (spit (record-file) (string/format "%j" new)))
  new)

# Playing
# -------

(def- input-kinds {:dots true :chord true :key true :route true :char true})

(defn- letter-of
  "The letter an event types, as a number, or nil."
  [ev]
  (case (ev :kind)
    :dots (index-of (ev :dots) letter-dots)
    :char (let [t (string/ascii-lower (ev :text))]
            (when (= 1 (length t))
              (def c (- (in t 0) 97))
              (when (<= 0 c 7) c)))))

(defn- key-is [ev name] (and (= (ev :kind) :key) (= (ev :name) name)))

(defcommand codebreaker/play
  "Play codebreaker: guess a code of letters, a to f unless you change
  it. Type a guess and press dot 8; each is marked with how close it
  came. Dot 7 takes a letter out, routing keys move the cursor or copy
  an earlier guess, spc+123456 stops." []
  (def ed (editor))
  (editor/commit-composition)
  (put ed :message nil)
  (defn fresh []
    (new-game (settings/current :codebreaker/pegs) (settings/current :codebreaker/letters)
              (settings/current :codebreaker/guesses) (settings/current :codebreaker/repeats?)))
  (def game @{:game (fresh)})
  (defn g [] (game :game))
  (defn finished [result]
    (def r (note-game (= result :won)))
    (def tally (string/format "won %d of %d" (r :won) (r :played)))
    (message
      (if (= result :won)
        (let [n (length ((g) :guesses))]
          (string/format "codebreaker: broken in %d guess%s; %s; dot 8 again"
                         n (if (= n 1) "" "es") tally))
        (string/format "codebreaker: the code was %s; %s; dot 8 again"
                       (letter-text ((g) :code)) tally))))
  (defn try-guess []
    (case (guess (g))
      nil (message (string/format "codebreaker: %d letters a guess"
                                     ((g) :pegs)))
      :more nil
      (finished ((g) :over))))
  (put game :render
       (fn [width blink]
         (in (line (g) width blink (settings/current :message-table)
                   (settings/current :codebreaker/clues)) 0)))
  (put game :handle
       (fn [ev]
         (def ed (editor))
         (def kind (ev :kind))
         (def dots (get ev :dots 0))
         (def letter (letter-of ev))
         (def panning ({:view/pan-forward 1 :view/pan-backward -1} (keymap/lookup keymap/global ev)))
         (cond
           (not (input-kinds kind)) nil
           (prompts/cancel? ev) (do (put ed :modal nil)
                            (message (string "codebreaker stopped; the code was "
                                                (letter-text ((g) :code)))))
           panning (pan (g) panning)
           (= kind :route)
           (match (get (in (line (g) ((editor/display) :width) true (settings/current :message-table)
                                   (settings/current :codebreaker/clues)) 1)
                       (ev :cell))
             [:slot i] (move-cursor (g) i)
             [:guess j] (copy-guess (g) j))
           ((g) :over)
           (when (or (and (= kind :dots) (= dots 0x80)) (key-is ev :enter))
             (put game :game (fresh)))
           letter (put-letter (g) letter)
           (or (and (index-of kind [:dots :chord]) (= dots 0x40)) (key-is ev :backspace))
           (delete-letter (g))
           (or (and (= kind :dots) (= dots 0x80)) (key-is ev :enter)) (try-guess)
           (key-is ev :left) (move-cursor (g) (dec ((g) :at)))
           (key-is ev :right) (move-cursor (g) (inc ((g) :at))))))
  (put ed :modal game))

(apps/register "codebreaker" :codebreaker/play)
