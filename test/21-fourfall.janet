# test/21-fourfall.janet - tests: falling blocks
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

(use ./helpers)
(import ../dot/commands :prefix "")
(import ../dot/settings)

(import-lazy "fourfall" "fourfall")

(print "-- fourfall")

(defn sorted [squares] (sort (map |(string/format "%j" $) squares)))
(defn same? [a b] (deep= (sorted a) (sorted b)))

(each [kind {:size size :squares sq}] (pairs fourfall/pieces)
  (check (string kind " turned four times is itself")
         (same? sq (reduce (fn [s _] (fourfall/turn s size 1)) sq (range 4))))
  (check (string kind " turned one way then the other is itself")
         (same? sq (fourfall/turn (fourfall/turn sq size 1) size -1))))

(defn game-with [kind &opt rows]
  (def g (fourfall/new-game (or rows 20) 1))
  (def {:size size :squares squares} (fourfall/pieces kind))
  (put g :piece @{:kind kind :size size :squares squares :x (div (- 4 size) 2) :y 5})
  g)

(let [g (fourfall/new-game 20 1)]
  (check "a new game has a piece coming in at the far end"
         (and (g :piece) (= 19 ((g :piece) :y)) (not (g :over)))))

(let [g (fourfall/new-game 60 1)
      seen @{}]
  (repeat 7 (put seen ((g :piece) :kind) true) (fourfall/drop-down g 10))
  (check "the first seven pieces are the seven kinds" (= 7 (length seen))))

(let [g (game-with :i)]
  (fourfall/try-turn g 1)
  (fourfall/drop-down g 10)
  (check "an I turned across the well fills a row, which goes"
         (and (= 1 (g :cleared)) (= 100 (g :score))
              (all |(not (some truthy? $)) (g :well)))))

(let [g (game-with :o)]
  (fourfall/drop-down g 10)
  (check "an O lands on the floor, two rows of the middle two"
         (and (deep= @[false true true false] (get-in g [:well 0]))
              (deep= @[false true true false] (get-in g [:well 1]))
              (= 0 (g :cleared))))
  (check "and shows in the first cell as dots 2 3 5 6"
         (= 0x36 (in (fourfall/well-cells g true) 0))))

(let [g (game-with :o)]
  (check "a piece can't go out of the well"
         (and (fourfall/try-move g -1 0) (not (fourfall/try-move g -1 0))
              (fourfall/try-move g 1 0) (fourfall/try-move g 1 0) (not (fourfall/try-move g 1 0)))))

(let [g (game-with :o 8)]
  (repeat 4 (put g :piece (merge ((game-with :o 8) :piece) {:y 7})) (fourfall/drop-down g 10))
  (check "pieces that land above the well end the game" (g :over)))

(check "it gets quicker by a tenth a level, no quicker than a tenth of a second"
       (and (= 1.5 (fourfall/interval 1.5 1)) (< 1.349 (fourfall/interval 1.5 2) 1.351)
            (= 0.1 (fourfall/interval 1.5 100))))

(let [ed (editor-with "notes")]
  (call-command :fourfall/play)
  (editor/redraw)
  (def g ((editor/modal) :game))
  (check "fourfall/play takes over the line: the well, the next piece, the rows cleared"
         (and g (= 40 (length (frame-dots)))
              (deep= @[0 0] (array/slice (frame-dots) 0 2))
              (= 0 (in (frame-dots) 10) (in (frame-dots) 13))
              (deep= @[(d "3456") (d "245")] (array/slice (frame-dots) 14 16))))
  (def y ((g :piece) :y))
  (send (typed "4"))
  (check "dot 4 steps the piece towards the floor" (= (dec y) ((g :piece) :y)))
  (def x ((g :piece) :x))
  (send (typed "3"))
  (check "dot 3 moves it down the cell" (= (inc x) ((g :piece) :x)))
  (send (typed "8"))
  (check "dot 8 pauses" (g :paused))
  (send (typed "4"))
  (check "and while paused, nothing moves" (= (dec y) ((g :piece) :y)))
  (send (typed "8"))
  (send {:kind :dots :dots 0})
  (check "space drops the piece and brings the next" (and (not (g :paused)) (= 19 ((g :piece) :y))))
  (send (chord "123456"))
  (check "spc+123456 stops the game and gives the score"
         (and (nil? (editor/modal))
              (string/has-prefix? "fourfall stopped:" (editor/message-text))))
  (check "and the buffer is untouched" (= "notes" (text-of))))

(let [ed (editor-with "notes")]
  (settings/set-global :fourfall/timed? false)
  (call-command :fourfall/play)
  (def g ((editor/modal) :game))
  (send (typed "3") (typed "3") (typed "3"))
  (repeat 25 (send (typed "4")))
  (check "untimed, dot 4 lands a piece that can go no further"
         (some |(some truthy? $) (g :well)))
  (send (chord "123456"))
  (settings/set-global :fourfall/timed? true))

(finish)
