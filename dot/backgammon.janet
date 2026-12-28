# dot/backgammon.janet - backgammon against Dot on one line of braille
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

# backgammon on the spc+13478 menu, or backgammon/play.
#
# The board's 24 points lie along the line, your home board at the left:
#
#   off 1-6 | 7-12 bar 13-18 | 19-24 off, blank, the dice
#
# You move leftwards, from 24 towards 1, and bear off past the left
# end; Dot moves rightwards and bears off past the right. A point is a
# cell: your checkers fill its left-hand column (dots 1 2 3 7) from the
# top, Dot's its right-hand column (4 5 6 8); a fifth to eighth spills
# into the other column, so the column that's full says whose they are.
# The two cells marked | are dots 7 8; so is the bar while it's empty,
# and with checkers on it, yours are on the left, Dot's on the right.
# The dice still to play are lettered numbers, a for 1 to f for 6.
#
#   routing key       on one of your points (or the bar): pick it up; it
#                     blinks. Then on the point it goes to, or on your
#                     off cell at the left end to bear off. Two dice at
#                     once if the move takes both. The same point
#                     again puts it down.
#   spc+routing       what's on that point, in words
#   dot 7             take back a move this turn
#   dot 8             end your turn, once you've played what you can
#   p                 the pip counts
#   r                 Dot's last move again
#   h                 a hint: what Dot would play in your place
#   spc+123456        stop; backgammon/play carries on from the start
#                     of the turn
#
# There's no doubling cube. A gammon is two points, a backgammon three.
# backgammon/rules explains the game from scratch (doc/backgammon.md).

(import ./commands :prefix "")
(import ./paths)

(defgroup backgammon "Backgammon against Dot." :parent :dot)

# Positions
# ---------
# A position is an array of 29 numbers, from the point of view of the
# side to move, who moves from 24 towards 1: 1 to 24 are the points,
# that side's checkers positive, the other's negative; 25 and 26 are
# how many of that side's and the other's are on the bar, 27 and 28 how
# many each has borne off. The game keeps it from your point of view;
# for Dot's moves it's turned round.

(def bar 25)
(def- opp-bar 26)
(def- off 27)
(def- opp-off 28)

(defn start-position []
  (def p (array/new-filled 29 0))
  (put p 24 2) (put p 13 5) (put p 8 3) (put p 6 5)
  (put p 1 -2) (put p 12 -5) (put p 17 -3) (put p 19 -5)
  p)

(defn mirror
  "A position from the other side's point of view."
  [pos]
  (def m (array/new-filled 29 0))
  (for i 1 25 (put m i (- (in pos (- 25 i)))))
  (put m bar (in pos opp-bar)) (put m opp-bar (in pos bar))
  (put m off (in pos opp-off)) (put m opp-off (in pos off))
  m)

(defn- key-of [pos dice]
  (string (buffer/from-bytes ;(map |(+ $ 16) pos)) (string/join (map string (sorted dice)))))

(defn- all-home?
  "Whether all the side's checkers are in its home board, 1 to 6."
  [pos]
  (and (= 0 (in pos bar)) (all |(<= (in pos $) 0) (range 7 25))))

(defn step-ok?
  "Whether a checker can go from `from` (bar for the bar) by `die`."
  [pos from die]
  (cond
    (> (in pos bar) 0) (and (= from bar) (>= (in pos (- 25 die)) -1))
    (= from bar) false
    (<= (in pos from) 0) false
    (let [to (- from die)]
      (if (>= to 1)
        (>= (in pos to) -1)
        # Bearing off: exactly, or with a higher die from the highest
        # point the side has checkers on.
        (and (all-home? pos)
             (or (= to 0) (all |(<= (in pos $) 0) (range (inc from) 7))))))))

(defn apply-step
  "A checker moved from `from` by `die`: {:pos the new position :to
  where it went, 0 for off :hit whether it hit}."
  [pos from die]
  (def q (array/slice pos))
  (def to (max 0 (- (if (= from bar) 25 from) die)))
  (put q from (dec (in q from)))
  (var hit false)
  (if (= to 0)
    (put q off (inc (in q off)))
    (do (when (= (in q to) -1)
          (put q to 0)
          (put q opp-bar (inc (in q opp-bar)))
          (set hit true))
        (put q to (inc (in q to)))))
  {:pos q :to to :hit hit :from from :die die})

(defn- without [dice d]
  (def r (array/slice dice))
  (array/remove r (index-of d dice))
  r)

(defn- max-depth
  "The most of `dice` that can be played from `pos`."
  [memo pos dice]
  (if (empty? dice)
    0
    (let [k (key-of pos dice)]
      (or (memo k)
          (let [best (label done
                       (var best 0)
                       (each d (distinct dice)
                         (for from 1 26
                           (when (step-ok? pos from d)
                             (set best (max best (inc (max-depth memo ((apply-step pos from d) :pos)
                                                                 (without dice d)))))
                             (when (= best (length dice)) (return done best)))))
                       best)]
            (put memo k best)
            best)))))

(defn legal-steps
  "The steps [from die] that can be played now: each must leave as many
  of the dice playable as can be, and if only one of two dice can be
  played, the higher where it can."
  [pos dice &opt memo]
  (def memo (or memo @{}))
  (def m (max-depth memo pos dice))
  (def steps
    (if (= m 0)
      @[]
      (seq [d :in (distinct dice)
            from :range [1 26]
            :when (and (step-ok? pos from d)
                       (= m (inc (max-depth memo ((apply-step pos from d) :pos) (without dice d)))))]
        [from d])))
  (def high (max 0 ;dice))
  (if (and (= m 1) (= 2 (length dice)) (not= (in dice 0) (in dice 1))
           (some |(= high (in $ 1)) steps))
    (filter |(= high (in $ 1)) steps)
    steps))

(defn all-plays
  "Every way to play `dice` from `pos`, one for each position it can
  lead to: {:pos :steps}, steps as apply-step gives them."
  [pos dice]
  (def memo @{})
  (def seen @{})
  (def out @[])
  (defn walk [p dice steps]
    (def k (key-of p dice))
    (unless (seen k)
      (put seen k true)
      (def ls (legal-steps p dice memo))
      (if (empty? ls)
        (array/push out {:pos p :steps steps})
        (each [from d] ls
          (def s (apply-step p from d))
          (walk (s :pos) (without dice d) [;steps s])))))
  (walk pos dice [])
  out)

(defn pips
  "How far each side has to go: [the side to move, the other]."
  [pos]
  (var me (* 25 (in pos bar)))
  (var them (* 25 (in pos opp-bar)))
  (for p 1 25
    (def v (in pos p))
    (cond (> v 0) (+= me (* p v))
          (< v 0) (+= them (* (- 25 p) (- v)))))
  [me them])

# Dot's play
# ----------
# A position is judged from the point of view of the side that has just
# moved: the race, the points it has made, how far a prime runs, and its
# blots, by how many of the other side's rolls hit them and what being
# hit costs.

(def- shots
  "Rolls of 36 that hit a blot this far away directly."
  [0 11 12 14 15 15 17 6 6 5 3 2 3])

(defn evaluate [pos]
  (def [me them] (pips pos))
  (var score (- them me))
  (def my-back (if (> (in pos bar) 0) 25 (or (find |(> (in pos $) 0) (range 24 0 -1)) 0)))
  (def their-back (if (> (in pos opp-bar) 0) 0 (or (find |(< (in pos $) 0) (range 1 25)) 25)))
  (when (< their-back my-back)
    # Still in contact.
    (var run 0)
    (var longest 0)
    (for p 1 25
      (def v (in pos p))
      (if (>= v 2)
        (do (+= score (cond (<= p 6) 3 (= p 7) 2.5 (>= p 19) 1.5 1))
            (++ run)
            (set longest (max longest run)))
        (set run 0))
      (when (= v 1)
        (var n (if (and (<= p 6) (> (in pos opp-bar) 0)) (in shots p) 0))
        (for q (max 1 (- p 12)) p
          (when (< (in pos q) 0) (+= n (in shots (- p q)))))
        (-= score (* (/ (min n 36) 36) (+ 4 (- 25 p))))))
    (+= score (* 0.5 longest longest))
    (+= score (* 3 (in pos opp-bar)))
    (-= score (* 3 (in pos bar))))
  score)

(defn best-play
  "What the side to move should play with `dice`, by `evaluate`: one of
  all-plays."
  [pos dice]
  (var best nil)
  (var best-score nil)
  (each play (all-plays pos dice)
    (def s (evaluate (play :pos)))
    (when (or (nil? best-score) (> s best-score))
      (set best play)
      (set best-score s)))
  best)

# The game
# --------

(defn- roll [g]
  (def a (inc (math/rng-int (g :rng) 6)))
  (def b (inc (math/rng-int (g :rng) 6)))
  (if (= a b) @[a a a a] @[a b]))

(defn new-game
  "A game, with `seed` for the dice. :opening is who starts, :you or
  :dot, with :opening-dice, the dice they start with."
  [&opt seed]
  (def g @{:pos (start-position) :dice @[] :undo @[] :from nil :over nil
           :rng (math/rng (or seed (os/cryptorand 8))) :last nil :pan 0})
  (var a 0)
  (var b 0)
  (while (= a b)
    (set a (inc (math/rng-int (g :rng) 6)))
    (set b (inc (math/rng-int (g :rng) 6))))
  (put g :opening (if (> a b) :you :dot))
  (put g :opening-dice @[a b])
  g)

(defn start-turn
  "Your turn with `dice`."
  [g dice]
  (put g :dice dice)
  (put g :undo @[])
  (put g :from nil)
  (put g :turn-pos (array/slice (g :pos)))
  (put g :turn-dice (array/slice dice)))

(defn your-steps [g] (legal-steps (g :pos) (g :dice)))

(defn- game-value
  "1, 2 for a gammon, 3 for a backgammon, `pos` from the winner's side."
  [pos]
  (cond
    (> (in pos opp-off) 0) 1
    (or (> (in pos opp-bar) 0) (some |(< (in pos $) 0) (range 1 7))) 3
    2))

(defn- check-over [g]
  (cond
    (= 15 (get-in g [:pos off])) (put g :over [:you (game-value (g :pos))])
    (= 15 (get-in g [:pos opp-off])) (put g :over [:dot (game-value (mirror (g :pos)))]))
  (g :over))

(defn- find-path
  "Steps that take a checker from `from` to `to` (0 for off) with the
  dice left, fewest first: an array of [from die], or nil."
  [pos dice from to]
  (label found
    (for depth 1 (inc (length dice))
      (defn search [p dice at path]
        (when (< (length path) depth)
          (each [f d] (legal-steps p dice)
            (when (= f at)
              (def s (apply-step p f d))
              (def path [;path [f d]])
              (cond
                (and (= (s :to) to) (= (length path) depth)) (return found path)
                (> (s :to) to) (search (s :pos) (without dice d) (s :to) path))))))
      (search pos dice from []))
    nil))

(defn move
  "Move your checker from `from` to `to` (0 for off), with one die or
  more. Whether it could go."
  [g from to]
  (when-let [_ (not (g :over))
             path (find-path (g :pos) (g :dice) from to)]
    (array/push (g :undo) {:pos (g :pos) :dice (g :dice)})
    (each [f d] path
      (put g :pos ((apply-step (g :pos) f d) :pos))
      (put g :dice (without (g :dice) d)))
    (put g :from nil)
    (check-over g)
    true))

(defn take-back
  "Undo your last move this turn. Whether there was one."
  [g]
  (when-let [_ (not (g :over))
             u (array/pop (g :undo))]
    (put g :pos (u :pos))
    (put g :dice (u :dice))
    (put g :from nil)
    true))

(defn point-name [p] (cond (= p bar) "bar" (= p 0) "off" (string p)))

(defn steps-text
  "Steps as from/to, an asterisk for a hit. `numbering` gives each
  point's number as you count them."
  [steps numbering]
  (string/join
    (map (fn [s] (string (numbering (s :from)) "/" (numbering (s :to)) (if (s :hit) "*" "")))
         steps)
    " "))

(defn- dot-numbering [p] (if (or (= p bar) (= p 0)) (point-name p) (string (- 25 p))))

(defn dot-turn
  "Dot rolls and plays, from its own point of view. The roll and what it
  played, in words."
  [g &opt dice]
  (def dice (or dice (roll g)))
  (def play (best-play (mirror (g :pos)) dice))
  (put g :pos (mirror (play :pos)))
  (def text (string "Dot " (string/join (map string (slice dice 0 (min 2 (length dice)))) " ")
                    (if (empty? (play :steps)) ", no move"
                        (string ": " (steps-text (play :steps) dot-numbering)))))
  (put g :last text)
  (check-over g)
  text)

(defn hint
  "What Dot would play in your place, in words."
  [g]
  (def play (best-play (g :pos) (g :dice)))
  (if (empty? (play :steps)) "no move" (steps-text (play :steps) point-name)))

# The line
# --------
# A dot pattern has dot 1 in bit 0 and so on, dot 7 bit 6, dot 8 bit 7.

(def- left-col [0x01 0x02 0x04 0x40])  # dots 1 2 3 7
(def- right-col [0x08 0x10 0x20 0x80]) # dots 4 5 6 8
(def- dots-7-8 0xC0)
(def die-dots "1 to 6 as the letters a to f." [0 0x01 0x03 0x09 0x19 0x11 0x0B])

(defn- stack [n first second]
  (var d 0)
  (for k 0 (min n 8) (set d (bor d (in (if (< k 4) first second) (% k 4)))))
  d)

(defn point-dots
  "A point's cell: yours down the left from the top, Dot's down the
  right, a fifth and more spilling into the other column."
  [v]
  (cond (> v 0) (stack v left-col right-col)
        (< v 0) (stack (- v) right-col left-col)
        0))

(defn- bar-dots [pos]
  (def d (bor (stack (min 4 (in pos bar)) left-col right-col)
              (stack (min 4 (in pos opp-bar)) right-col left-col)))
  (if (= d 0) dots-7-8 d))

(def layout
  "What each cell of the board is, left to right."
  [[:point 0] ;(seq [p :range [1 7]] [:point p]) [:mark]
   ;(seq [p :range [7 13]] [:point p]) [:point bar]
   ;(seq [p :range [13 19]] [:point p]) [:mark]
   ;(seq [p :range [19 25]] [:point p]) [:dot-off]])

(defn- cell-of [pos [kind p]]
  (case kind
    :mark dots-7-8
    :dot-off (stack (in pos opp-off) right-col left-col)
    (cond (= p 0) (stack (in pos off) left-col right-col)
          (= p bar) (bar-dots pos)
          (point-dots (in pos p)))))

(defn line
  "The game as a display line `width` cells wide, and what each cell's
  routing key does: [:point p], p 0 for your off cell and 25 the bar,
  or nil. Panned by :pan cells where the line doesn't fit."
  [g width blink]
  (def cells @[])
  (def routes @[])
  (each item layout
    (array/push cells (if (and (not blink) (= item [:point (g :from)])) 0 (cell-of (g :pos) item)))
    (array/push routes (when (= :point (in item 0)) item)))
  (array/push cells 0)
  (array/push routes nil)
  (each d (g :dice) (array/push cells (in die-dots d)) (array/push routes nil))
  (def start (min (g :pan) (max 0 (- (length cells) width))))
  (def out (buffer/new-filled width 0))
  (def rout (array/new-filled width nil))
  (for k 0 width
    (when (< (+ start k) (length cells))
      (put out k (in cells (+ start k)))
      (put rout k (in routes (+ start k)))))
  [out rout (length cells)])

(defn describe
  "What's on a point, in words, for spc+routing."
  [g p]
  (def pos (g :pos))
  (defn some-of [n whose] (string n " " whose))
  (cond
    (= p 0) (string "your off: " (in pos off))
    (= p bar) (string "bar: " (some-of (in pos bar) "yours") ", " (some-of (in pos opp-bar) "Dot's"))
    (let [v (in pos p)]
      (string "point " p ": "
              (cond (> v 0) (some-of v "yours") (< v 0) (some-of (- v) "Dot's") "empty")))))

# Wins and losses, and a game stopped
# -----------------------------------

(defn- record-file [] (string (paths/dot-home) "/backgammon.jdn"))
(defn- saved-file [] (string (paths/dot-home) "/backgammon-game.jdn"))

(defn- read-jdn [file]
  (def [ok v] (protect (parse (slurp file))))
  (when (and ok (dictionary? v)) v))

(defn- note-result
  "Count a game: `who` won `points`. The record so far."
  [who points]
  (def r (or (read-jdn (record-file)) {}))
  (def new {:you (+ (get r :you 0) (if (= who :you) points 0))
            :dot (+ (get r :dot 0) (if (= who :dot) points 0))})
  (protect (spit (record-file) (string/format "%j" new)))
  new)

(defn- save-game [g]
  (protect (spit (saved-file)
                 (string/format "%j" {:pos (tuple ;(g :turn-pos)) :dice (tuple ;(g :turn-dice))
                                      :last (g :last)}))))

(defn- forget-game [] (protect (os/rm (saved-file))))

(defn- saved-game []
  (when-let [s (read-jdn (saved-file))
             pos (s :pos)
             dice (s :dice)
             _ (and (= 29 (length pos)) (all int? pos) (<= 2 (length dice) 4))]
    (def g (new-game))
    (put g :pos (array ;pos))
    (put g :last (s :last))
    (start-turn g (array ;dice))
    g))

# Playing
# -------

(def- input-kinds {:dots true :chord true :key true :route true :char true})

(defn- letter-of [ev]
  (case (ev :kind)
    :dots (get {0x0F "p" 0x17 "r" 0x13 "h"} (ev :dots))
    :char (string/ascii-lower (ev :text))))

(defn- key-is [ev name] (and (= (ev :kind) :key) (= (ev :name) name)))

(defn- start [g]
  (def ed (editor))
  (put ed :message nil)
  (def game @{:game g})
  (defn say [text] (message (string "backgammon: " text)))
  (defn dice-text [dice] (string/join (map string (slice dice 0 (min 2 (length dice)))) " "))
  (defn over-text []
    (def [who points] (g :over))
    (def r (note-result who points))
    (forget-game)
    (string (if (= who :you) "you win" "Dot wins")
            (case points 2 " a gammon" 3 " a backgammon" "")
            (string/format ", %d point%s; you %d, Dot %d; dot 8 again"
                           points (if (= points 1) "" "s") (r :you) (r :dot))))
  (defn your-roll [before]
    # Roll for you, after what Dot did, `before`.
    (def dice (roll g))
    (start-turn g dice)
    (say (string before "; you " (dice-text dice)
                 (if (empty? (your-steps g)) ", no move: dot 8" ""))))
  (defn dots-go []
    (def text (dot-turn g))
    (if (g :over) (say (string text "; " (over-text))) (your-roll text)))
  (defn begin []
    (if (= (g :opening) :you)
      (do (start-turn g (g :opening-dice))
          (say (string "you start, " (dice-text (g :opening-dice)))))
      (let [text (dot-turn g (g :opening-dice))]
        (your-roll (string "Dot starts, " text)))))
  (defn end-turn []
    (if (empty? (your-steps g))
      (do (put g :dice @[]) (dots-go))
      (say (string "you can still play " (dice-text (g :dice))))))
  (defn after-move []
    (when (g :over) (say (over-text))))
  (defn routed [p]
    (def from (g :from))
    (cond
      (= p from) (put g :from nil)
      (and from (move g from p)) (after-move)
      (some |(= p (in $ 0)) (your-steps g)) (put g :from p)
      from (say (string "can't go from " (point-name from) " to " (point-name p)))
      (and (> (get-in g [:pos bar]) 0) (not= p bar)) (say "you come in from the bar first")
      (> (get-in g [:pos p] 0) 0) (say (string "no move from " (point-name p)))))
  (put game :render
       (fn [width blink]
         (in (line g width blink) 0)))
  (put game :handle
       (fn [ev]
         (def ed (editor))
         (def kind (ev :kind))
         (def dots (get ev :dots 0))
         (def letter (letter-of ev))
         (def panning ({:view/pan-forward 1 :view/pan-backward -1} (keymap/lookup keymap/global ev)))
         (defn enter? [] (or (and (= kind :dots) (= dots 0x80)) (key-is ev :enter)))
         (cond
           (not (input-kinds kind)) nil
           (prompts/cancel? ev) (do (put ed :modal nil)
                            (if (g :over)
                              (message "backgammon stopped")
                              (do (save-game g)
                                  (message "backgammon stopped; backgammon/play carries on"))))
           panning (let [w ((editor/display) :width)
                         [_ _ n] (line g w true)
                         p (+ (g :pan) (* panning w))]
                     (when (and (>= p 0) (< p n)) (put g :pan p)))
           (= kind :route)
           (when-let [r (get (in (line g ((editor/display) :width) true) 1) (ev :cell))]
             (if (ev :space) (say (describe g (in r 1))) (unless (g :over) (routed (in r 1)))))
           (g :over) (when (enter?) (put ed :modal nil) (start (new-game)))
           (or (and (index-of kind [:dots :chord]) (= dots 0x40)) (key-is ev :backspace))
           (take-back g)
           (enter?) (end-turn)
           (= letter "p") (let [[me them] (pips (g :pos))]
                            (say (string/format "pips: you %d, Dot %d" me them)))
           (= letter "r") (say (or (g :last) "Dot hasn't moved yet"))
           (= letter "h") (say (string "hint: " (hint g))))))
  (put ed :modal game)
  (if (g :dice-ready) nil (begin)))

(defcommand backgammon/play
  "Play backgammon against Dot, the board along the line, your home at
  the left. Routing keys pick up a checker and put it down, dot 7 takes
  a move back, dot 8 ends your turn; p the pips, r Dot's last move, h a
  hint. spc+123456 stops; this carries on a game stopped." []
  (editor/commit-composition)
  (if-let [g (saved-game)]
    (do (put g :dice-ready true)
        (start g)
        (message (string "backgammon: carrying on; you " (string/join (map string (slice (g :dice) 0 (min 2 (length (g :dice))))) " "))))
    (start (new-game))))

(defcommand backgammon/rules
  "Read how backgammon is played, explained from scratch on Dot's
  board." []
  (def file (or (paths/doc-file "backgammon.md") (error "the rules of backgammon aren't here")))
  (modes/ensure :document)
  ((get-in modes/all [:document :open]) file))

(defcommand backgammon/new-game
  "Start a new game of backgammon, leaving any game stopped." []
  (editor/commit-composition)
  (forget-game)
  (start (new-game)))

(apps/register "backgammon" :backgammon/play)
