# test/23-backgammon.janet - tests: backgammon against Dot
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
(import ../dot/native)

(import-lazy "backgammon" "backgammon")

(print "-- backgammon")

(defn position
  "A position from pairs [point count], the rest empty; :bar and
  :opp-bar, :off and :opp-off by name."
  [& pairs]
  (def p (array/new-filled 29 0))
  (each [k v] pairs
    (put p (case k :bar 25 :opp-bar 26 :off 27 :opp-off 28 k) v))
  p)

(defn steps-set [steps] (sorted (map |(string/format "%j" $) steps)))

(let [p (backgammon/start-position)]
  (check "the start: 167 pips each, the same from both sides"
         (and (deep= [167 167] (backgammon/pips p)) (deep= p (backgammon/mirror p))))
  (check "6 5 at the start: 24, 13 and 8 with the 6; 13 and 8 with the 5"
         (deep= (steps-set [[24 6] [13 6] [8 6] [13 5] [8 5]])
                (steps-set (backgammon/legal-steps p @[6 5])))))

(let [p (position [:bar 1] [13 5] [19 -2] [20 -2] [22 -2] [23 -2] [24 -2])]
  (check "a checker on the bar must come in first, where a point is open"
         (deep= (steps-set [[25 4]]) (steps-set (backgammon/legal-steps p @[4 2]))))
  (check "with no point open there's no move"
         (empty? (backgammon/legal-steps p @[6 6 6 6]))))

(let [p (position [5 1] [3 1])]
  (check "bearing off: a higher die takes off the highest checker only"
         (deep= (steps-set [[5 6]]) (steps-set (backgammon/legal-steps p @[6]))))
  (check "an exact die takes off any"
         (deep= (steps-set [[3 3] [5 3]]) (steps-set (backgammon/legal-steps p @[3])))))

(let [p (position [8 1] [5 1])]
  (check "no bearing off while a checker is outside the home board"
         (not (some |(= 5 (in $ 0)) (backgammon/legal-steps p @[6])))))

(let [p (position [13 1] [7 -2] [2 -2])]
  # 13/7 is blocked, and after 13/8 so is 8/2: only the 5 plays.
  (check "if only one die can be played, it is"
         (deep= (steps-set [[13 5]]) (steps-set (backgammon/legal-steps p @[6 5])))))

(let [p (position [10 1] [4 -2] [8 -2])]
  (check "with both dice blocked there's no move" (empty? (backgammon/legal-steps p @[6 2]))))

(let [p (position [20 1] [14 -2])]
  # 20/14 is blocked, but 20/15 and then 15/9 plays both.
  (check "both dice must be played where they can be"
         (deep= (steps-set [[20 5]]) (steps-set (backgammon/legal-steps p @[6 5])))))

(let [p (position [7 1] [1 -2])]
  # 7/1 is blocked; 7/2, then off with the 6, plays both.
  (check "into the home board with one die, off with the other"
         (deep= (steps-set [[7 5]]) (steps-set (backgammon/legal-steps p @[6 5])))))

(let [p (position [3 1] [2 1])]
  (check "bearing off two, the highest goes first with a die higher than it"
         (deep= (steps-set [[3 6] [3 5]]) (steps-set (backgammon/legal-steps p @[6 5])))))

(let [p (position [12 1] [6 -2] [9 -1])]
  (check "a blot hit goes to the bar"
         (let [s (backgammon/apply-step p 12 3)]
           (and (s :hit) (= 1 (get-in s [:pos 26])) (= 1 (get-in s [:pos 9]))))))

(let [p (position [8 1] [4 -2] [2 -2] [7 -2])]
  # 6 2: 8/2 is blocked; 8/6, then off with the 6, plays both.
  (check "the only order that plays both dice is the one allowed"
         (deep= (steps-set [[8 2]]) (steps-set (backgammon/legal-steps p @[6 2])))))

(let [p (position [9 1] [3 -2] [1 -2] [4 -2] [6 -2] [5 -2])]
  # 6 2: 9/3 is blocked, and after 9/7 so is 7/1: just the 2.
  (check "the lower die alone when the higher can't play"
         (deep= (steps-set [[9 2]]) (steps-set (backgammon/legal-steps p @[6 2])))))

(let [p (position [9 1] [1 -2] [5 -2] [7 -2])]
  # 6 2: 9/7 is blocked, and after 9/3 so is 3/1: just the 6.
  (check "the higher die when only one plays"
         (deep= (steps-set [[9 6]]) (steps-set (backgammon/legal-steps p @[6 2])))))

(let [p (position [14 1] [8 -2] [5 -2] [11 -2])]
  # 6 4: 14/8 is blocked; 14/10 and then 10/4 plays both.
  (check "one order blocked, the other open"
         (deep= (steps-set [[14 4]]) (steps-set (backgammon/legal-steps p @[6 4])))))

(let [p (position [13 1] [7 -2] [1 -2] [9 -2])]
  (check "no move when both are blocked from the only checker"
         (empty? (backgammon/legal-steps p @[6 4]))))

(let [p (position [13 1] [6 1] [3 -2] [2 -2])]
  # 4 3: 6/2 and 6/3 are blocked; 13/9/6 or 13/10/6 plays both.
  (check "both dice from one checker when the other is stuck"
         (deep= (steps-set [[13 4] [13 3]]) (steps-set (backgammon/legal-steps p @[4 3])))))

(let [p (position [6 1] [5 1])]
  # 6 1: 6 off and 5/4, 5/4 and 6 off, or 6/5 and 5 off.
  (check "every step that keeps both dice playable"
         (deep= (steps-set [[6 6] [6 1] [5 1]]) (steps-set (backgammon/legal-steps p @[6 1])))))

(let [p (position [11 1] [5 -2] [10 -2] [4 -2] [7 -2])]
  (check "a checker shut in has no move" (empty? (backgammon/legal-steps p @[6 1]))))

(let [p (position [11 1] [5 -2] [4 -2] [3 -2])]
  # 6 1: 11/5 is blocked, and after 11/10 so is 10/4: just the 1.
  (check "one die and it's the lower"
         (deep= (steps-set [[11 1]]) (steps-set (backgammon/legal-steps p @[6 1])))))

(let [p (position [11 1] [10 -2] [4 -2] [1 -2])]
  # 6 1: 11/10 is blocked, and after 11/5 so is 5/4: just the 6.
  (check "one die and it's the higher"
         (deep= (steps-set [[11 6]]) (steps-set (backgammon/legal-steps p @[6 1])))))

(let [p (position [12 1] [5 -2] [10 -2])]
  # 6 2: 12/10 is blocked; 12/6 and then 6/4 plays both.
  (check "the 6 then the 2"
         (deep= (steps-set [[12 6]]) (steps-set (backgammon/legal-steps p @[6 2])))))

(let [p (position [10 1] [4 -2] [2 -2])]
  # 6 2: 10/4 is blocked, and after 10/8 so is 8/2.
  (check "no 6 from 10 to a held 4" (not (some |(= 6 (in $ 1)) (backgammon/legal-steps p @[6 2])))))

(let [p (position [12 1] [8 1] [6 -2] [2 -2] [4 -2])]
  # 6 4: 12/6, 8/2 and 8/4 are blocked; 12/8 and then nothing.
  (check "only the die that can play, from where it can"
         (deep= (steps-set [[12 4]]) (steps-set (backgammon/legal-steps p @[6 4])))))

(let [p (position [9 1] [8 1] [3 -2] [7 -2] [1 -2] [2 -2])]
  # 6 1: 9/3, 8/2 and 8/7 are blocked; 9/8 and then nothing.
  (check "a single 1"
         (deep= (steps-set [[9 1]]) (steps-set (backgammon/legal-steps p @[6 1])))))

(let [p (position [9 1] [2 -2] [8 -2] [4 -2])]
  # 5 1: 9/4 and 9/8 are blocked.
  (check "nothing" (empty? (backgammon/legal-steps p @[5 1]))))

(let [p (position [9 1] [3 -2])]
  # 6 5: 9/3 is blocked; 9/4, then off with the 6, plays both.
  (check "into home with the 5, off with the 6"
         (deep= (steps-set [[9 5]]) (steps-set (backgammon/legal-steps p @[6 5])))))

(let [p (position [2 1])]
  # Either die takes it off, but only one can be played: the higher.
  (check "one checker, two dice: the higher takes it off"
         (deep= (steps-set [[2 6]]) (steps-set (backgammon/legal-steps p @[6 5])))))

(let [p (position [2 1] [1 1])]
  # 6 5: 2 off with either, then 1 off with the other.
  (check "two checkers off with two dice"
         (deep= (steps-set [[2 6] [2 5]]) (steps-set (backgammon/legal-steps p @[6 5])))))

(let [p (position [4 1] [10 -2] [15 -1])]
  (check "a lone checker home, the higher die bears it off"
         (deep= (steps-set [[4 6]]) (steps-set (backgammon/legal-steps p @[6 5])))))

(let [p (position [4 1])]
  (check "with doubles, one checker off is a play of one"
         (deep= (steps-set [[4 6]]) (steps-set (backgammon/legal-steps p @[6 6 6 6])))))

(let [g (backgammon/make-game 1)]
  (backgammon/start-turn g @[3 1])
  (check "a move with both dice at once: 8 to 4 is 3 then 1, or 1 then 3"
         (and (backgammon/move g 8 4) (empty? (g :dice))
              (= 2 (get-in g [:pos 8])) (= 1 (get-in g [:pos 4]))))
  (check "a move takes back" (and (backgammon/take-back g) (deep= @[3 1] (g :dice))
                                  (deep= (backgammon/start-position) (g :pos))))
  (check "a move no die makes isn't made" (not (backgammon/move g 13 11)))
  (backgammon/move g 8 5)
  (backgammon/move g 6 5)
  (check "8/5 6/5 makes the five point" (= 2 (get-in g [:pos 5])))
  (check "with the dice played, a hint is no move" (= "no move" (backgammon/hint g))))

(let [g (backgammon/make-game 1)]
  (backgammon/start-turn g @[4 4 4 4])
  (backgammon/move g 24 20)
  (check "double fours: four moves" (= 3 (length (g :dice))))
  (backgammon/move g 24 16)
  (check "two at once with doubles"
         (and (= 1 (length (g :dice))) (= 0 (get-in g [:pos 24])) (= 1 (get-in g [:pos 16]))))
  (check "but not three with one left" (not (backgammon/move g 13 1))))

(let [p (position [1 3] [2 2] [:off 10] [20 -5] [:opp-off 10])]
  (def g (backgammon/make-game 1))
  (put g :pos p)
  (backgammon/start-turn g @[2 1])
  (backgammon/move g 2 0)
  (backgammon/move g 1 0)
  (check "bearing off moves checkers to your off cell" (= 12 (get-in g [:pos 27]))))

(let [g (backgammon/make-game 1)]
  (def text (backgammon/dot-turn g @[3 1]))
  (check "Dot plays from its side: 3 1 makes its five point, 20 as you count"
         (and (= "Dot 3 1: 17/20 19/20" text) (= -2 (get-in g [:pos 20])))))

(check "a point's cell: yours down the left, Dot's down the right, spilling over"
       (and (= 0 (backgammon/point-dots 0))
            (= 0x03 (backgammon/point-dots 2))
            (= 0x47 (backgammon/point-dots 4))
            (= 0x4F (backgammon/point-dots 5))
            (= 0x38 (backgammon/point-dots -3))
            (= 0xB9 (backgammon/point-dots -5))))

(let [ed (editor-with "notes")]
  (call-command :backgammon/new-game)
  (def game (editor/modal))
  (def g (game :game))
  (put g :pos (backgammon/start-position))
  (backgammon/start-turn g @[3 1])
  (put ed :message nil)
  (editor/redraw)
  (def f (frame-dots))
  (check "the board along the line: your off cell; point 1, Dot's two; point 6, your five; marks and the bar, dots 7 8; 24, your two"
         (and (= 0 (in f 0)) (= 0x18 (in f 1)) (= 0x4F (in f 6)) (= 0xC0 (in f 7)) (= 0xC0 (in f 14))
              (= 0xC0 (in f 21)) (= 0x03 (in f 27))))
  (check "and the dice after a blank" (and (= 0 (in f 29)) (= 0x09 (in f 30)) (= 0x01 (in f 31))))
  (send (route 9))
  (check "a routing key picks up a checker" (= 8 (g :from)))
  (send (route 5))
  (check "and another puts it down" (and (nil? (g :from)) (= 1 (get-in g [:pos 5]))
                                         (deep= @[1] (g :dice))))
  (send (typed "7"))
  (check "dot 7 takes it back" (= 0 (get-in g [:pos 5])))
  (send (route 9) (route 5) (route 6) (route 5))
  (check "8/5 6/5 by routing keys" (= 2 (get-in g [:pos 5])))
  (send (route 5 true))
  (check "spc+routing says what's there" (= "backgammon: point 5: 2 yours" (editor/message-text)))
  (send (typed "1234"))
  (check "p, the pips" (= "backgammon: pips: you 163, Dot 167" (editor/message-text)))
  (send (typed "8"))
  (check "dot 8 ends the turn; Dot plays and you roll"
         (and (string/has-prefix? "backgammon: Dot " (editor/message-text))
              (string/find "; you " (editor/message-text))
              (not (empty? (g :dice)))))
  (send (chord "123456"))
  (check "spc+123456 stops, keeping the game"
         (and (nil? (editor/modal)) (string/find "carries on" (editor/message-text))))
  (def pos (array/slice (g :turn-pos)))
  (call-command :backgammon/play)
  (check "backgammon/play carries on where it stopped"
         (and (editor/modal) (deep= pos (((editor/modal) :game) :pos))))
  (send (chord "123456"))
  (check "and the buffer is untouched" (= "notes" (text-of))))

(let [ed (editor-with "notes")]
  (call-command :backgammon/rules)
  (settle)
  (def buf (buffer/current))
  (check "backgammon/rules opens the rules in the viewer"
         (and (= :document (buf :mode))
              (some |(string/find "⠁⠊⠍" (native/utf8-encode $)) (buf :lines)))))

(finish)
