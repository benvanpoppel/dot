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
(import ../dot/commands :as e)
(import ../dot/settings :as s)

(import-lazy "fourfall" "ff")

(print "-- fourfall")

(defn sorted [squares] (sort (map |(string/format "%j" $) squares)))
(defn same? [a b] (deep= (sorted a) (sorted b)))

(each [kind {:size size :squares sq}] (pairs ff/pieces)
  (check (string kind " turned four times is itself")
         (same? sq (reduce (fn [s _] (ff/turn s size 1)) sq (range 4))))
  (check (string kind " turned one way then the other is itself")
         (same? sq (ff/turn (ff/turn sq size 1) size -1))))

(defn game-with [kind &opt rows]
  (def g (ff/new-game (or rows 20) 1))
  (def {:size size :squares squares} (ff/pieces kind))
  (put g :piece @{:kind kind :size size :squares squares :x (div (- 4 size) 2) :y 5})
  g)

(let [g (ff/new-game 20 1)]
  (check "a new game has a piece coming in at the far end"
         (and (g :piece) (= 19 ((g :piece) :y)) (not (g :over)))))

(let [g (ff/new-game 60 1)
      seen @{}]
  (repeat 7 (put seen ((g :piece) :kind) true) (ff/drop-down g 10))
  (check "the first seven pieces are the seven kinds" (= 7 (length seen))))

(let [g (game-with :i)]
  (ff/try-turn g 1)
  (ff/drop-down g 10)
  (check "an I turned across the well fills a row, which goes"
         (and (= 1 (g :cleared)) (= 100 (g :score))
              (all |(not (some truthy? $)) (g :well)))))

(let [g (game-with :o)]
  (ff/drop-down g 10)
  (check "an O lands on the floor, two rows of the middle two"
         (and (deep= @[false true true false] (get-in g [:well 0]))
              (deep= @[false true true false] (get-in g [:well 1]))
              (= 0 (g :cleared))))
  (check "and shows in the first cell as dots 2 3 5 6"
         (= 0x36 (in (ff/well-cells g true) 0))))

(let [g (game-with :o)]
  (check "a piece can't go out of the well"
         (and (ff/try-move g -1 0) (not (ff/try-move g -1 0))
              (ff/try-move g 1 0) (ff/try-move g 1 0) (not (ff/try-move g 1 0)))))

(let [g (game-with :o 8)]
  (repeat 4 (put g :piece (merge ((game-with :o 8) :piece) {:y 7})) (ff/drop-down g 10))
  (check "pieces that land above the well end the game" (g :over)))

(check "it gets quicker by a tenth a level, no quicker than a tenth of a second"
       (and (= 1.5 (ff/interval 1.5 1)) (< 1.349 (ff/interval 1.5 2) 1.351)
            (= 0.1 (ff/interval 1.5 100))))

(let [ed (editor-with "notes")]
  (e/call-command ed :fourfall/play)
  (e/redraw ed)
  (def g ((ed :modal) :game))
  (check "fourfall/play takes over the line: the well, the next piece, the rows cleared"
         (and g (= 40 (length (frame-dots ed)))
              (deep= @[0 0] (array/slice (frame-dots ed) 0 2))
              (= 0 (in (frame-dots ed) 10) (in (frame-dots ed) 13))
              (deep= @[(d "3456") (d "245")] (array/slice (frame-dots ed) 14 16))))
  (def y ((g :piece) :y))
  (send ed (typed "4"))
  (check "dot 4 steps the piece towards the floor" (= (dec y) ((g :piece) :y)))
  (def x ((g :piece) :x))
  (send ed (typed "3"))
  (check "dot 3 moves it down the cell" (= (inc x) ((g :piece) :x)))
  (send ed (typed "8"))
  (check "dot 8 pauses" (g :paused))
  (send ed (typed "4"))
  (check "and while paused, nothing moves" (= (dec y) ((g :piece) :y)))
  (send ed (typed "8"))
  (send ed {:kind :dots :dots 0})
  (check "space drops the piece and brings the next" (and (not (g :paused)) (= 19 ((g :piece) :y))))
  (send ed (chord "123456"))
  (check "spc+123456 stops the game and gives the score"
         (and (nil? (ed :modal))
              (string/has-prefix? "fourfall stopped:" (get-in ed [:message :text]))))
  (check "and the buffer is untouched" (= "notes" (text-of ed))))

(let [ed (editor-with "notes")]
  (s/set-global :fourfall/timed? false)
  (e/call-command ed :fourfall/play)
  (def g ((ed :modal) :game))
  (send ed (typed "3") (typed "3") (typed "3"))
  (repeat 25 (send ed (typed "4")))
  (check "untimed, dot 4 lands a piece that can go no further"
         (some |(some truthy? $) (g :well)))
  (send ed (chord "123456"))
  (s/set-global :fourfall/timed? true))

(finish)
