# test/22-codebreaker.janet - tests: breaking a code of letters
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

(import-lazy "codebreaker" "cb")

(print "-- codebreaker")

(check "a guess scores its letters in place and those elsewhere"
       (and (deep= [4 0] (cb/score [0 1 2 3] [0 1 2 3]))
            (deep= [0 4] (cb/score [0 1 2 3] [3 2 1 0]))
            (deep= [1 1] (cb/score [0 0 1 1] [0 2 2 0]))
            (deep= [0 0] (cb/score [0 0 0 0] [1 1 1 1]))
            (deep= [1 0] (cb/score [0 1 1 1] [0 0 0 0]))))

(check "places marks a repeated letter elsewhere only as often as the code has it"
       (and (deep= @[:place nil nil nil] (cb/marks [0 1 1 1] [0 0 0 0]))
            (deep= @[nil :place :place nil] (cb/marks [1 0 2 3] [0 0 2 4]))
            (deep= @[:elsewhere :elsewhere nil nil] (cb/marks [1 0 2 3] [0 1 1 5]))))

(check "a code without repeats has no letter twice"
       (all (fn [seed] (= 4 (length (distinct ((cb/new-game 4 6 10 false seed) :code)))))
            (range 20)))

(check "the counts clue: places down the right, elsewhere down the left"
       (and (deep= @"\x08" (cb/clue-cells 4 1 0))
            (deep= @"\x01" (cb/clue-cells 4 0 1))
            (deep= @"\x1B" (cb/clue-cells 4 2 2))     # dots 4 5, 1 2: 0x18 + 0x03
            (deep= @"\xB8\x08" (cb/clue-cells 6 5 0))))

(defn game-with [code]
  (def g (cb/new-game (length code) 6 10 true 1))
  (put g :code (array ;code))
  g)

(let [g (game-with [0 1 2 3])]
  (cb/put-letter g 0)
  (cb/put-letter g 1)
  (check "a guess isn't made until it's whole" (nil? (cb/guess g)))
  (cb/delete-letter g)
  (check "dot 7 takes out the letter before the cursor"
         (and (= 1 (g :at)) (deep= @[0 nil nil nil] (g :entry))))
  (each c [5 5 5] (cb/put-letter g c))
  (check "the cursor stays on the last letter" (= 3 (g :at)))
  (cb/delete-letter g)
  (check "and dot 7 there takes that one out" (deep= @[0 5 5 nil] (g :entry)))
  (cb/put-letter g 4)
  (check "a whole guess is made" (= :more (cb/guess g)))
  (check "and kept with its clue"
         (deep= {:letters @[0 5 5 4] :place 1 :elsewhere 0} (in (g :guesses) 0)))
  (cb/copy-guess g 0)
  (cb/move-cursor g 1)
  (cb/put-letter g 1)
  (check "an earlier guess can be copied and changed" (deep= @[0 1 5 4] (g :entry))))

(let [g (game-with [0 1 2 3])]
  (each c [0 1 2 3] (cb/put-letter g c))
  (check "the right guess wins" (and (= :won (cb/guess g)) (= :won (g :over)))))

(let [g (cb/new-game 4 6 2 true 1)]
  (put g :code @[0 1 2 3])
  (repeat 2 (each c [5 5 5 5] (cb/put-letter g c)) (cb/guess g))
  (check "running out of guesses loses" (= :lost (g :over))))

(let [ed (editor-with "notes")]
  (e/call-command ed :codebreaker/play)
  (def game (ed :modal))
  (put (game :game) :code @[0 1 2 3])
  (e/redraw ed)
  (check "codebreaker/play takes over the line: four letters to come, the cursor on the first"
         (deep= @[(bor 0x24 0xC0) 0x24 0x24 0x24 0] (array/slice (frame-dots ed) 0 5)))
  (send ed (typed "1") (typed "15") (typed "14"))
  (check "letters typed go into the guess"
         (deep= @[0x01 0x11 0x09] (array/slice (frame-dots ed) 0 3)))
  (send ed {:kind :char :text "f"})
  (check "a computer keyboard's letters too" (deep= @[0 4 2 5] ((game :game) :entry)))
  (send ed (typed "8"))
  (check "dot 8 makes the guess; it shows after the guesses left, with its clue"
         (let [f (frame-dots ed)]
           (and (= 1 (length ((game :game) :guesses)))
                # a and c in place: dots 4 5
                (deep= @[0x01 0x11 0x09 0x0B 0x18] (array/slice f 8 13)))))
  (send ed (route 9))
  (check "a routing key on an earlier guess copies it" (deep= @[0 4 2 5] ((game :game) :entry)))
  (send ed (route 1))
  (send ed (typed "12"))
  (check "one on a letter of the guess moves the cursor there" (deep= @[0 1 2 5] ((game :game) :entry)))
  (send ed (typed "7"))
  (check "dot 7 takes out the letter before the cursor" (deep= @[0 nil 2 5] ((game :game) :entry)))
  (send ed (chord "123456"))
  (check "spc+123456 stops the game and gives the code"
         (and (nil? (ed :modal))
              (= "codebreaker stopped; the code was abcd" (get-in ed [:message :text]))))
  (check "and the buffer is untouched" (= "notes" (text-of ed))))

(let [ed (editor-with "notes")]
  (s/set-global :codebreaker/clues :places)
  (e/call-command ed :codebreaker/play)
  (def game (ed :modal))
  (put (game :game) :code @[0 1 2 3])
  (send ed (typed "1") (typed "14") (typed "15") (typed "15") (typed "8"))
  (check "with places clues, dot 8 on a letter in place, dot 7 on one elsewhere"
         (deep= @[0x81 0x49 0x11 0x11] (array/slice (frame-dots ed) 8 12)))
  (send ed (typed "1") (typed "12") (typed "14") (typed "145") (typed "8"))
  (check "breaking the code says so"
         (and (= :won ((game :game) :over))
              (string/has-prefix? "codebreaker: broken in 2 guesses" (get-in ed [:message :text]))))
  (e/handle-event ed {:kind :tick})
  (put ed :message nil)
  (e/redraw ed)
  (check "and the code shows in place of the guess"
         (deep= @[0x01 0x03 0x09 0x19] (array/slice (frame-dots ed) 0 4)))
  (send ed (typed "8"))
  (check "dot 8 starts another" (and (= (ed :modal) game) (nil? ((game :game) :over))
                                    (empty? ((game :game) :guesses))))
  (send ed (chord "123456"))
  (s/set-global :codebreaker/clues :counts))

(finish)
