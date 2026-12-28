# test/24-chess.janet - tests: chess against an engine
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

# The game against the engine is tested if Stockfish is installed.

(use ./helpers)
(import ../dot/commands :prefix "")
(import ../dot/settings)

(import-lazy "chess" "chess")

(print "-- chess")

# The rules, by counting the move sequences from well-known positions
# against the published counts.
(each [name fen want]
  [["the start" "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1" [20 400 8902]]
   ["castling, pins and en passant (Kiwipete)"
    "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1" [48 2039]]
   ["an endgame with en passant checks" "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1" [14 191 2812]]
   ["promotions and checks" "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1" [6 264]]
   ["promoting by capture" "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8" [44 1486]]]
  (def p (chess/from-fen fen))
  (check (string "move counts: " name)
         (deep= (array ;want) (map |(chess/perft p $) (range 1 (inc (length want)))))))

(defn sans [fen] (sorted (map |(chess/san (chess/from-fen fen) $) (chess/legal-moves (chess/from-fen fen)))))
(defn has-san? [fen s] (index-of s (sans fen)))

(check "notation: pawn moves and knight moves"
       (and (has-san? "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1" "e4")
            (has-san? "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1" "Nf3")))
(check "notation: castling both ways"
       (and (has-san? "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1" "O-O")
            (has-san? "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1" "O-O-O")))
(check "notation: knights told apart by file, rooks by rank"
       (and (has-san? "4k3/8/8/8/8/8/8/1N2KN2 w - - 0 1" "Nbd2")
            (has-san? "4k3/8/8/8/8/8/8/1N2KN2 w - - 0 1" "Nfd2")
            (has-san? "4k3/R7/8/8/8/8/R7/4K3 w - - 0 1" "R2a5")
            (has-san? "4k3/R7/8/8/8/8/R7/4K3 w - - 0 1" "R7a5")))
(check "notation: captures, promotion, check and mate"
       (and (has-san? "4k3/8/8/3p4/4P3/8/8/4K3 w - - 0 1" "exd5")
            (has-san? "8/P6k/8/8/8/8/8/4K3 w - - 0 1" "a8=Q")
            (has-san? "8/P6k/8/8/8/8/8/4K3 w - - 0 1" "a8=N")
            (has-san? "4k3/8/8/8/8/8/8/R3K3 w - - 0 1" "Ra8+")
            (has-san? "6k1/5ppp/8/8/8/8/8/R3K3 w - - 0 1" "Ra8#")))
(check "notation: en passant"
       (has-san? "4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1" "exd6"))

(let [p (chess/start-position)]
  (defn one [text] (let [f (chess/find-moves p text)] (when (= 1 (length f)) (chess/uci-of (in f 0)))))
  (check "typed moves: e4, nf3, from and to squares, and ranks as letters"
         (and (= "e2e4" (one "e4")) (= "g1f3" (one "nf3")) (= "g1f3" (one "Nf3"))
              (= "e2e4" (one "e2e4")) (= "e2e4" (one "ed")) (= "g1f3" (one "nfc"))))
  (check "a typed move that isn't one" (empty? (chess/find-moves p "e5"))))

(let [p (chess/from-fen "4k3/8/8/8/8/8/1p6/2B1K3 b - - 0 1")]
  (check "b-pawn takes c1 or a bishop move: lower case can't tell, and both are found"
         (>= (length (chess/find-moves p "bxc1q")) 1))
  (check "a promotion typed without its piece is to a queen"
         (= "b2b1q" (chess/uci-of (in (chess/find-moves p "b1") 0)))))

(check "typed cells: letters, lower digits for ranks"
       (and (= "e" (chess/cell-char 0x11)) (= "4" (chess/cell-char 0x32)) (= "1" (chess/cell-char 0x02))
            (= "x" (chess/cell-char 0x2D)) (= "o" (chess/cell-char 0x15)) (= "-" (chess/cell-char 0x24))))

(defn game-of [colour & sans]
  (def g (chess/make-game colour))
  (each s sans (chess/play-move g (in (chess/find-moves (chess/position g) s) 0)))
  g)

(check "fool's mate is checkmate, and black wins"
       (deep= [:b "checkmate"] (chess/outcome (game-of :w "f3" "e5" "g4" "qh4"))))
(check "stalemate is a draw"
       (let [g (chess/make-game :w)]
         (put g :positions @[(chess/from-fen "7k/5Q2/6K1/8/8/8/8/8 b - - 0 1")])
         (deep= [nil "stalemate"] (chess/outcome g))))
(check "kings alone are a draw"
       (let [g (chess/make-game :w)]
         (put g :positions @[(chess/from-fen "7k/8/6K1/8/8/8/8/8 b - - 0 1")])
         (= nil (first (chess/outcome g)))))
(check "three times the same position is a draw"
       (= "the same position three times"
          (last (chess/outcome (game-of :w "nf3" "nf6" "ng1" "ng8" "nf3" "nf6" "ng1" "ng8")))))

(let [g (game-of :w "e4" "e5" "nf3")]
  (check "the moves so far" (= "1. e4 e5 2. Nf3" (chess/moves-text g)))
  (check "take back, on the engine's turn, takes back your move"
         (and (chess/take-back g) (= 2 (length (g :moves)))))
  (check "and on yours, your move and the engine's"
         (and (chess/take-back g) (= 0 (length (g :moves)))))
  (check "and not past the start" (not (chess/take-back g))))

(let [g (game-of :w)]
  (def [cells routes] (chess/line g 40 true false))
  (check "the line: rank 8, a lower digit, then the engine's pieces with dot 8"
         (and (= 0x26 (in cells 0)) (= (bor 0x17 0x80) (in cells 1)) (= (bor 0x05 0x80) (in cells 5))
              (= 56 (in routes 1))))
  (check "four ranks fit on 40 cells, rank 5 last" (= 0x22 (in cells 27)))
  (put g :view 1)
  (def [cells routes] (chess/line g 40 true false))
  (check "panned, ranks 4 to 1, your pieces with dot 7"
         (and (= 0x32 (in cells 0)) (= 0x02 (in cells 27)) (= (bor 0x05 0x40) (in cells 32))
              (= 4 (in routes 32)))))

(let [g (game-of :b)]
  (def [cells routes] (chess/line g 40 true false))
  (check "playing black, rank 1 comes first, from h to a"
         (and (= 0x02 (in cells 0)) (= 7 (in routes 1)) (= (bor 0x17 0x80) (in cells 1)))))

(check "the pieces in words"
       (string/has-prefix? "you: K e1, Q d1, R a1 h1, B c1 f1, N b1 g1, P a2"
                           (chess/pieces-text (game-of :w))))

(check "a game replayed from its moves" (deep= @"" ((chess/replay :w ["e2e4" "e7e5"]) :typed)))
(check "a move that isn't legal stops the replay" (nil? (chess/replay :w ["e2e5"])))

(if (not (zero? (os/execute ["sh" "-c" "command -v stockfish >/dev/null"] :p)))
  (print "skip the game against Stockfish: it isn't installed")
  (let [ed (editor-with "notes")]
    (settings/set-global :chess/think-time 0.1)
    (settings/set-global :chess/colour :white)
    (call-command :chess/new-game)
    (def game (editor/modal))
    (def g (game :game))
    (editor/redraw)
    (defn wait-engine []
      (var t 0)
      (while (and (g :thinking) (< t 500)) (ev/sleep 0.01) (editor/run-posted) (++ t))
      (editor/redraw))
    (send (route 1 true))
    (check "spc+routing says what's on a square" (= "chess: a8: the engine's rook" (editor/message-text)))
    (send (chord "5"))
    (check "panning shows ranks 4 to 1" (= 1 (g :view)))
    (send (route 23) (route 5))
    (check "routing keys move a pawn, e2 to e4, and the engine thinks"
           (and (= "e4" ((first (g :moves)) :san)) (g :thinking)))
    (wait-engine)
    (check "the engine replies" (and (= 2 (length (g :moves))) (not (g :thinking))
                                     (string/has-prefix? "chess: engine " (editor/message-text))))
    (send (typed "1345") (typed "124") (typed "25"))
    (check "typing a move shows it on the line" (= 0x1D (in (frame-dots) 0)))
    (send (typed "8"))
    (check "dot 8 makes it" (= "Nf3" ((in (g :moves) 2) :san)))
    (wait-engine)
    (send (chord "134"))
    (check "spc+m, the moves so far" (string/has-prefix? "chess: 1. e4 " (editor/message-text)))
    (send (chord "2345"))
    (check "spc+t takes back the last move and the reply" (= 2 (length (g :moves))))
    (send (chord "123456"))
    (check "spc+123456 stops, keeping the game"
           (and (nil? (editor/modal)) (nil? (g :engine))
                (string/find "carries on" (editor/message-text))))
    (call-command :chess/play)
    (check "chess/play carries on" (= 2 (length (((editor/modal) :game) :moves))))
    (send (chord "123456"))
    (check "and the buffer is untouched" (= "notes" (text-of)))))

(finish)
