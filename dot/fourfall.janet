# dot/fourfall.janet - falling blocks on one line of braille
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

# fourfall on the spc+13478 menu, or fourfall/play.
#
# A falling-block game made for a braille line. A cell is four dots
# high, so the well is four dots wide, lying on its side along the
# display: the floor is the left end, and pieces come in from the right
# and slide leftwards towards it. Each cell is two rows of the well, its
# left column (dots 1 2 3 7) nearer the floor than its right (4 5 6 8).
# A row filled top to bottom, all four dots, goes, and everything to its
# right moves in to close the gap.
#
# The line: the well (fourfall/depth cells), a blank, the next piece in
# two cells, a blank, and the rows cleared so far.
#
#   dot 1, dot 3      move the piece up, down (towards dot 1, dot 7)
#   dot 2, dot 5      turn it one way, the other
#   dot 4             one step towards the floor
#   space             all the way to the floor, and stay there
#   dot 8             pause; dot 8 again carries on
#   spc+123456        stop the game
#
# The pieces are the seven of four squares. With fourfall/timed? off
# nothing falls by itself: the piece moves only when you move it, and
# stays where it lands when it can step no further.

(import ./commands :prefix "")
(import ./native)
(import ./paths)

(defgroup fourfall "Fourfall, falling blocks on one line of braille." :parent :dot)

(defsetting fourfall/timed? true
  "Whether pieces fall by themselves. Off, a piece moves only when you
  move it: dot 4 steps it towards the floor, and it lands when it can
  step no further."
  :type :boolean :group :fourfall :safe true)

(defsetting fourfall/speed 1.5
  "Seconds a piece takes to fall one row at the first level. Each level
  after is a tenth quicker, down to a tenth of a second."
  :type :number :group :fourfall :safe true :check |(<= 0.1 $ 10))

(defsetting fourfall/depth 10
  "How deep the well is, in cells: two rows a cell."
  :type :number :group :fourfall :safe true :check |(and (int? $) (<= 4 $ 30)))

(defsetting fourfall/rows-a-level 10
  "Rows to clear for each new level."
  :type :number :group :fourfall :safe true :check |(and (int? $) (<= 1 $ 100)))

(defsetting fourfall/blink-piece? false
  "Whether the falling piece blinks with the cursor, to tell it from
  what has landed."
  :type :boolean :group :fourfall :safe true)

# The pieces
# ----------
# A piece is four squares [x y] in a box of `size`: x across the well
# (0 at dot 1's row, 3 at dot 7's), y along it (0 nearest the floor).
# Turning it turns the box.

(def pieces
  "The seven pieces, each its squares and the size of its box."
  {:i {:size 4 :squares [[1 0] [1 1] [1 2] [1 3]]}
   :o {:size 2 :squares [[0 0] [0 1] [1 0] [1 1]]}
   :t {:size 3 :squares [[0 1] [1 0] [1 1] [1 2]]}
   :s {:size 3 :squares [[0 0] [0 1] [1 1] [1 2]]}
   :z {:size 3 :squares [[1 0] [1 1] [0 1] [0 2]]}
   :j {:size 3 :squares [[0 0] [1 0] [1 1] [1 2]]}
   :l {:size 3 :squares [[1 0] [1 1] [1 2] [0 2]]}})

(def- kinds [:i :o :t :s :z :j :l])

(defn turn
  "Squares turned a quarter in a box of `size`, one way (`dir` 1) or the
  other (-1)."
  [squares size dir]
  (def m (dec size))
  (map (fn [[x y]] (if (= dir 1) [y (- m x)] [(- m y) x])) squares))

# The game
# --------
# The well is an array of rows from the floor up, each row four
# booleans. The piece is its kind, its squares in its box, and where
# the box's corner is.

(def width "Squares across the well: the dots down a cell." 4)

(defn- empty-row [] @[false false false false])

(defn- next-kind
  "The next kind from the bag: all seven in a shuffled order, then all
  seven again, so none is long in coming."
  [g]
  (when (empty? (g :bag))
    (def bag (array ;kinds))
    (loop [i :down-to [(dec (length bag)) 1]]
      (def j (math/rng-int (g :rng) (inc i)))
      (def t (in bag i))
      (put bag i (in bag j))
      (put bag j t))
    (put g :bag bag))
  (array/pop (g :bag)))

(defn- squares-at [g &opt piece]
  (def p (or piece (g :piece)))
  (map (fn [[x y]] [(+ x (p :x)) (+ y (p :y))]) (p :squares)))

(defn- free?
  "Whether a piece could be where `piece` says: in the well, its squares
  empty. Above the top of the well is free, so a piece can come in."
  [g piece]
  (all (fn [[x y]]
         (and (<= 0 x (dec width)) (>= y 0)
              (or (>= y (g :rows)) (not (get-in g [:well y x])))))
       (squares-at g piece)))

(defn- spawn
  "Bring in the next piece at the far end, and choose the one after.
  False if there's no room for it: the game is over."
  [g]
  (def kind (g :next))
  (put g :next (next-kind g))
  (def {:size size :squares squares} (pieces kind))
  # The box's first row is the well's last: the piece's nearest square
  # shows at the far end, the rest still to come in.
  (def p @{:kind kind :size size :squares squares
           :x (div (- width size) 2) :y (dec (g :rows))})
  (put g :piece p)
  (free? g p))

(defn new-game
  "A game: `rows` deep, with `seed` for the order of the pieces."
  [rows &opt seed]
  (def g @{:rows rows :well (seq [_ :range [0 rows]] (empty-row))
           :rng (math/rng (or seed (os/cryptorand 8)))
           :bag @[] :cleared 0 :score 0 :level 1 :over false})
  (put g :next (next-kind g))
  (spawn g)
  g)

(defn try-move
  "Move the piece `dx` across and `dy` along, if it can go. Whether it
  did."
  [g dx dy]
  (def p (merge (g :piece) {:x (+ dx ((g :piece) :x)) :y (+ dy ((g :piece) :y))}))
  (when (free? g p) (put g :piece p) true))

(defn try-turn
  "Turn the piece, nudging it across or up the well if it would otherwise
  not fit. Whether it turned."
  [g dir]
  (def p (g :piece))
  (def turned (merge p {:squares (turn (p :squares) (p :size) dir)}))
  (label done
    (each [dx dy] [[0 0] [-1 0] [1 0] [-2 0] [2 0] [0 1]]
      (def q (merge turned {:x (+ dx (p :x)) :y (+ dy (p :y))}))
      (when (free? g q) (put g :piece q) (return done true)))
    false))

(def- points [0 100 300 500 800])

(defn- clear-rows
  "Take out the full rows, closing up the rest towards the floor. How many."
  [g]
  (def kept (filter (fn [row] (not (all truthy? row))) (g :well)))
  (def n (- (g :rows) (length kept)))
  (repeat n (array/push kept (empty-row)))
  (put g :well kept)
  n)

(defn land
  "Fix the piece where it is, clear what rows it fills, and bring in the
  next. Sets :over when the piece is above the well or there's no room
  for the next."
  [g rows-a-level]
  (var above false)
  (each [x y] (squares-at g)
    (if (< y (g :rows)) (put-in g [:well y x] true) (set above true)))
  (def n (clear-rows g))
  (put g :last-cleared n)
  (+= (g :score) (* (g :level) (in points n)))
  (+= (g :cleared) n)
  (put g :level (inc (div (g :cleared) rows-a-level)))
  (when (or above (not (spawn g))) (put g :over true))
  g)

(defn fall
  "One step towards the floor, or land if it can go no further."
  [g rows-a-level]
  (unless (try-move g 0 -1) (land g rows-a-level))
  g)

(defn drop-down
  "All the way towards the floor, and land."
  [g rows-a-level]
  (while (try-move g 0 -1))
  (land g rows-a-level))

(defn interval
  "Seconds between steps at `level`, from `speed` at the first."
  [speed level]
  (max 0.1 (* speed (math/pow 0.9 (dec level)))))

# The line
# --------
# A dot pattern has dot 1 in bit 0 and so on, dot 7 bit 6, dot 8 bit 7.

(def- left-dots [0x01 0x02 0x04 0x40])  # dots 1 2 3 7
(def- right-dots [0x08 0x10 0x20 0x80]) # dots 4 5 6 8

(defn- dot-for [x y] (in (if (even? y) left-dots right-dots) x))

(defn well-cells
  "The well as dot patterns, a cell for each two rows, the floor first;
  the piece shown unless `hide-piece`."
  [g &opt hide-piece]
  (def out (buffer/new-filled (div (inc (g :rows)) 2) 0))
  (defn mark [x y]
    (when (< -1 y (g :rows))
      (def k (div y 2))
      (put out k (bor (in out k) (dot-for x y)))))
  (for y 0 (g :rows)
    (for x 0 width
      (when (get-in g [:well y x]) (mark x y))))
  (unless (or hide-piece (g :over)) (each [x y] (squares-at g) (mark x y)))
  out)

(defn piece-cells
  "A kind of piece as it comes in, in two cells."
  [kind]
  (def {:squares squares} (pieces kind))
  (def low (min ;(map last squares)))
  (def out (buffer/new-filled 2 0))
  (each [x y] squares
    (def k (div (- y low) 2))
    (put out k (bor (in out k) (dot-for x (- y low)))))
  out)

(defn line
  "The game as a display line `width` cells wide."
  [g width hide-piece table]
  (def out (buffer/new-filled width 0))
  (def parts @[(well-cells g hide-piece) @"\0" (piece-cells (g :next)) @"\0"
               (get (native/louis-translate table (string (g :cleared))) :dots)])
  (var k 0)
  (each part parts
    (each c part (when (< k width) (put out k c) (++ k))))
  out)

# High scores
# -----------

(defn- scores-file [] (string (paths/dot-home) "/fourfall.jdn"))

(defn- best-score []
  (def [ok v] (protect (parse (slurp (scores-file)))))
  (if (and ok (number? v)) v 0))

(defn- note-score
  "Keep `score` if it's the best yet. Whether it was."
  [score]
  (when (> score (best-score))
    (protect (spit (scores-file) (string/format "%j" score)))
    true))

# Playing
# -------

(def- input-kinds {:dots true :chord true :key true :route true})

(defn- finish-game [g why]
  (def ed (editor))
  (put ed :modal nil)
  (def best (note-score (g :score)))
  (message (string/format "fourfall %s: %d rows, level %d, score %d%s"
                             why (g :cleared) (g :level) (g :score)
                             (if best ", your best" ""))))

(defcommand fourfall/play
  "Play fourfall: pieces come in from the right and slide to the floor
  at the left of the line. Dots 1 and 3 move a piece up and down, dots 2
  and 5 turn it, dot 4 steps it towards the floor and space drops it.
  Dot 8 pauses, spc+123456 stops." []
  (def ed (editor))
  (editor/commit-composition)
  (put ed :message nil)
  (def rows-a-level (settings/current :fourfall/rows-a-level))
  (def g (new-game (* 2 (settings/current :fourfall/depth))))
  (put g :paused false)
  (def game @{:game g})
  (defn playing? [] (= (editor/modal) game))
  (defn after-landing []
    (when (g :over) (finish-game g "over")))
  (defn run-clock []
    (when (and (ed :channel) (settings/current :fourfall/timed?))
      (ev/spawn
        (while (playing?)
          (ev/sleep (interval (settings/current :fourfall/speed) (g :level)))
          (editor/post (fn []
                     (when (and (playing?) (not (g :paused)))
                       (fall g rows-a-level)
                       (after-landing))))))))
  (put game :render
       (fn [width blink]
         (if (g :paused)
           (prompts/show-text "fourfall paused: dot 8 carries on" width)
           (line g width
                 (and (settings/current :fourfall/blink-piece?) (not blink))
                 (settings/current :message-table)))))
  (put game :handle
       (fn [ev]
         (def kind (ev :kind))
         (def dots (get ev :dots 0))
         (cond
           (not (input-kinds kind)) nil
           (prompts/cancel? ev) (finish-game g "stopped")
           (g :paused) (when (and (= kind :dots) (= dots 0x80)) (put g :paused false))
           (= kind :dots)
           (case dots
             0x01 (try-move g -1 0)
             0x04 (try-move g 1 0)
             0x02 (try-turn g 1)
             0x10 (try-turn g -1)
             0x08 (do (if (settings/current :fourfall/timed?)
                        (try-move g 0 -1)
                        (fall g rows-a-level))
                      (after-landing))
             0 (do (drop-down g rows-a-level) (after-landing))
             0x80 (put g :paused true)))))
  (put ed :modal game)
  (run-clock))

(apps/register "fourfall" :fourfall/play)
