# dot/chess.janet - chess against an engine on one line of braille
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

# chess on the spc+13478 menu, or chess/play.
#
# You play a chess engine that speaks UCI (Stockfish, unless the
# chess/engine setting says otherwise). The line shows the board a few
# ranks at a time, as many as fit: on 40 cells, four, so the panning
# keys flip between the far half of the board and the near. Each rank
# is its number as a lower digit (dot 2 for 1 up to dots 2 3 6 for 8),
# then its eight squares from your left. A piece is its letter, k q r b
# n p, with dot 7 if it's yours and dot 8 if it's the engine's; an
# empty square is blank (or, with chess/dark-squares?, dot 3 if dark).
#
#   routing key       on one of your pieces: pick it up; it blinks.
#                     Then on the square it goes to. A pawn reaching
#                     the far side becomes a queen; type the move for
#                     anything else.
#   letters, digits   type a move, as e4, nf3, exd5, o-o or e7e8n;
#                     a rank can be the letter of its number (e4 as
#                     ed). dot 8 makes it, dot 7 takes a letter out.
#   spc+routing       what's on that square, in words
#   spc+p             the pieces, in words
#   spc+m             the moves so far
#   spc+l             the engine's last move again
#   spc+h             a hint from the engine
#   spc+t             take back your last move and the engine's reply
#   panning keys      through the ranks
#   spc+123456        stop; chess/play carries on
#
# With a computer keyboard in typing mode, Alt with p m l h or t is the
# same as spc with it.

(import ./commands :prefix "")
(import ./paths)

(defgroup chess "Chess against an engine." :parent :dot)

(defsetting chess/engine "stockfish"
  "The chess engine to play, a program that speaks UCI: its name on the
  PATH, or its whole path, and anything it needs after it (gnuchess
  --uci)."
  :type :string :group :chess :safe true)

(defsetting chess/skill 3
  "How well the engine plays, from 0 (weakest) to 20 (as well as it
  can). Engines without a Skill Level option ignore it."
  :type :number :group :chess :safe true :check |(and (int? $) (<= 0 $ 20)))

(defsetting chess/think-time 1
  "Seconds the engine thinks over each move."
  :type :number :group :chess :safe true :check |(<= 0.1 $ 60))

(defsetting chess/colour :white
  "Which side you play: white, black, or random each game."
  :type :choice :choices [:white :black :random] :group :chess :safe true)

(defsetting chess/dark-squares? false
  "Whether an empty dark square shows dot 3, to help you count across a
  rank. Off, every empty square is blank."
  :type :boolean :group :chess :safe true)

# The rules
# ---------
# A square is a number, 0 for a1 up to 63 for h8: rank times eight plus
# file. A piece is a character, PNBRQK for white, pnbrqk for black. A
# position is a table: :board, 64 pieces or nil; :turn, :w or :b;
# :castle, the rights left as a string of KQkq; :ep, the square a pawn
# could take en passant, or nil; :half, moves since a capture or a pawn
# moved; :full, the move number.

(defn sq [file rank] (+ (* 8 rank) file))
(defn file-of [s] (% s 8))
(defn rank-of [s] (div s 8))
(defn square-name [s] (string/from-bytes (+ 97 (file-of s)) (+ 49 (rank-of s))))

(defn square-of [name]
  (when (= 2 (length name))
    (def f (- (in name 0) 97))
    (def r (- (in name 1) 49))
    (when (and (<= 0 f 7) (<= 0 r 7)) (sq f r))))

(defn colour-of [p] (when p (if (<= 65 p 90) :w :b)))
(defn kind-of [p] (when p (bor p 0x20)))  # lower case: p n b r q k
(defn- other [c] (if (= c :w) :b :w))

(defn start-position []
  (def b (array/new-filled 64 nil))
  (eachp [f p] "RNBQKBNR"
    (put b (sq f 0) p)
    (put b (sq f 7) (bor p 0x20))
    (put b (sq f 1) (chr "P"))
    (put b (sq f 6) (chr "p")))
  @{:board b :turn :w :castle "KQkq" :ep nil :half 0 :full 1})

(defn from-fen
  "A position from FEN, the usual way of writing one down."
  [fen]
  (def [placing turn castle ep half full] (string/split " " fen))
  (def b (array/new-filled 64 nil))
  (eachp [i row] (string/split "/" placing)
    (var f 0)
    (each ch row
      (if (<= 49 ch 56)
        (+= f (- ch 48))
        (do (put b (sq f (- 7 i)) ch) (++ f)))))
  @{:board b :turn (if (= turn "w") :w :b) :castle (if (= castle "-") "" castle)
    :ep (square-of ep) :half (scan-number (or half "0")) :full (scan-number (or full "1"))})

(def- knight-steps[[1 2] [2 1] [2 -1] [1 -2] [-1 -2] [-2 -1] [-2 1] [-1 2]])
(def- king-steps [[1 0] [1 1] [0 1] [-1 1] [-1 0] [-1 -1] [0 -1] [1 -1]])
(def- rook-dirs [[1 0] [-1 0] [0 1] [0 -1]])
(def- bishop-dirs [[1 1] [1 -1] [-1 1] [-1 -1]])

(defn- step [s df dr]
  (def f (+ (file-of s) df))
  (def r (+ (rank-of s) dr))
  (when (and (<= 0 f 7) (<= 0 r 7)) (sq f r)))

(defn attacked?
  "Whether a piece of colour `by` attacks square `s`."
  [pos s by]
  (def b (pos :board))
  (defn is? [t kinds] (and t (= by (colour-of (in b t))) (index-of (kind-of (in b t)) kinds)))
  (label found
    (def back (if (= by :w) -1 1))
    (each df [-1 1]
      (when (is? (step s df back) [(chr "p")]) (return found true)))
    (each [df dr] knight-steps
      (when (is? (step s df dr) [(chr "n")]) (return found true)))
    (each [df dr] king-steps
      (when (is? (step s df dr) [(chr "k")]) (return found true)))
    (each [dirs kinds] [[rook-dirs [(chr "r") (chr "q")]] [bishop-dirs [(chr "b") (chr "q")]]]
      (each [df dr] dirs
        (var t (step s df dr))
        (while t
          (when (in b t)
            (when (is? t kinds) (return found true))
            (break))
          (set t (step t df dr)))))
    false))

(defn king-square [pos colour]
  (find-index |(= $ (if (= colour :w) (chr "K") (chr "k"))) (pos :board)))

(defn in-check? [pos &opt colour]
  (def c (or colour (pos :turn)))
  (attacked? pos (king-square pos c) (other c)))

(defn- pseudo-moves [pos]
  (def b (pos :board))
  (def me (pos :turn))
  (def out @[])
  (defn add [from to &opt extra]
    (array/push out (merge {:from from :to to} (or extra {}))))
  (defn enemy? [t] (and t (in b t) (not= me (colour-of (in b t)))))
  (defn empty? [t] (and t (nil? (in b t))))
  (for s 0 64
    (def p (in b s))
    (when (= me (colour-of p))
      (case (kind-of p)
        (chr "p")
        (let [dir (if (= me :w) 1 -1)
              start (if (= me :w) 1 6)
              last (if (= me :w) 7 0)]
          (defn pawn-to [t extra]
            (if (= last (rank-of t))
              (each pr "qrbn" (add s t (merge extra {:promo pr})))
              (add s t extra)))
          (def one (step s 0 dir))
          (when (empty? one)
            (pawn-to one {})
            (def two (step s 0 (* 2 dir)))
            (when (and (= start (rank-of s)) (empty? two)) (add s two {:double true})))
          (each df [-1 1]
            (def t (step s df dir))
            (cond
              (enemy? t) (pawn-to t {})
              (and t (= t (pos :ep))) (add s t {:ep true}))))
        (chr "n")
        (each [df dr] knight-steps
          (def t (step s df dr))
          (when (or (empty? t) (enemy? t)) (add s t)))
        (chr "k")
        (do
          (each [df dr] king-steps
            (def t (step s df dr))
            (when (or (empty? t) (enemy? t)) (add s t)))
          (def r (if (= me :w) 0 7))
          (def rights (pos :castle))
          (when (and (= s (sq 4 r)) (not (attacked? pos s (other me))))
            (when (and (string/find (if (= me :w) "K" "k") rights)
                       (empty? (sq 5 r)) (empty? (sq 6 r))
                       (not (attacked? pos (sq 5 r) (other me))))
              (add s (sq 6 r) {:castle :king}))
            (when (and (string/find (if (= me :w) "Q" "q") rights)
                       (empty? (sq 3 r)) (empty? (sq 2 r)) (empty? (sq 1 r))
                       (not (attacked? pos (sq 3 r) (other me))))
              (add s (sq 2 r) {:castle :queen}))))
        (each [df dr] (case (kind-of p)
                        (chr "r") rook-dirs
                        (chr "b") bishop-dirs
                        [;rook-dirs ;bishop-dirs])
          (var t (step s df dr))
          (while t
            (cond
              (empty? t) (add s t)
              (enemy? t) (do (add s t) (break))
              (break))
            (set t (step t df dr)))))))
  out)

(defn make-move
  "The position after move `m`."
  [pos m]
  (def b (array/slice (pos :board)))
  (def {:from from :to to} m)
  (def p (in b from))
  (def me (pos :turn))
  (def captured (in b to))
  (put b to (if (m :promo)
              (if (= me :w) (- (m :promo) 32) (m :promo))
              p))
  (put b from nil)
  (when (m :ep) (put b (sq (file-of to) (rank-of from)) nil))
  (when-let [c (m :castle)]
    (def r (rank-of from))
    (if (= c :king)
      (do (put b (sq 5 r) (in b (sq 7 r))) (put b (sq 7 r) nil))
      (do (put b (sq 3 r) (in b (sq 0 r))) (put b (sq 0 r) nil))))
  (var rights (pos :castle))
  (defn lose [chars] (set rights (string/join (filter |(not (string/find $ chars)) (map string/from-bytes rights)))))
  (when (= p (chr "K")) (lose "KQ"))
  (when (= p (chr "k")) (lose "kq"))
  (each s [from to]
    (case s 0 (lose "Q") 7 (lose "K") 56 (lose "q") 63 (lose "k")))
  @{:board b :turn (other me) :castle rights
    :ep (when (m :double) (div (+ from to) 2))
    :half (if (or captured (m :ep) (= (kind-of p) (chr "p"))) 0 (inc (pos :half)))
    :full (if (= me :b) (inc (pos :full)) (pos :full))})

(defn legal-moves [pos]
  (filter |(not (in-check? (make-move pos $) (pos :turn))) (pseudo-moves pos)))

(defn perft
  "How many move sequences `depth` long there are: for testing the rules."
  [pos depth]
  (if (= depth 0) 1
    (sum (map |(perft (make-move pos $) (dec depth)) (legal-moves pos)))))

(defn uci-of [m]
  (string (square-name (m :from)) (square-name (m :to))
          (if (m :promo) (string/from-bytes (m :promo)) "")))

(defn san
  "Move `m` in algebraic notation: Nf3, exd5, O-O, e8=Q, with + or #."
  [pos m]
  (def b (pos :board))
  (def p (in b (m :from)))
  (def k (kind-of p))
  (def capture (or (in b (m :to)) (m :ep)))
  (def body
    (cond
      (= (m :castle) :king) "O-O"
      (= (m :castle) :queen) "O-O-O"
      (= k (chr "p"))
      (string (if capture (string (string/from-bytes (+ 97 (file-of (m :from)))) "x") "")
              (square-name (m :to))
              (if (m :promo) (string "=" (string/ascii-upper (string/from-bytes (m :promo)))) ""))
      (let [rivals (filter |(and (= (m :to) ($ :to)) (not= (m :from) ($ :from))
                                 (= p (in b ($ :from))))
                           (legal-moves pos))
            from-name (square-name (m :from))
            by (cond (empty? rivals) ""
                     (not (some |(= (file-of (m :from)) (file-of ($ :from))) rivals)) (string/slice from-name 0 1)
                     (not (some |(= (rank-of (m :from)) (rank-of ($ :from))) rivals)) (string/slice from-name 1 2)
                     from-name)]
        (string (string/ascii-upper (string/from-bytes k)) by (if capture "x" "") (square-name (m :to))))))
  (def after (make-move pos m))
  (string body (cond (not (in-check? after)) ""
                     (empty? (legal-moves after)) "#"
                     "+")))

(defn- canonical
  "A move as typed or written, reduced so the two can be compared: lower
  case, without x + # = - and the like, ranks as the letters of their
  numbers (4 as d), 0 as o."
  [text]
  (def out @"")
  (each c (string/ascii-lower text)
    (cond
      (<= 49 c 56) (buffer/push-byte out (+ 48 c))     # 1-8 -> a-h
      (= c 48) (buffer/push-byte out (chr "o"))
      (<= 97 c 122) (buffer/push-byte out c)))
  (string out))

(defn find-moves
  "The legal moves `text` could mean, in algebraic notation or from and
  to squares (e2e4)."
  [pos text]
  (def want (canonical text))
  (defn matching [want]
    (filter (fn [m] (or (= want (canonical (san pos m))) (= want (canonical (uci-of m)))))
            (legal-moves pos)))
  (def found (matching want))
  # A promotion typed without its piece is to a queen.
  (if (empty? found) (matching (string want "q")) found))

(defn- position-key [pos]
  (string (string/join (map |(if $ (string/from-bytes $) ".") (pos :board)))
          (pos :turn) (pos :castle) (or (pos :ep) "")))

(defn- insufficient? [pos]
  (def pieces (filter |(and $ (not= (kind-of $) (chr "k"))) (pos :board)))
  (or (empty? pieces)
      (and (= 1 (length pieces)) (index-of (kind-of (in pieces 0)) [(chr "b") (chr "n")]))))

# The game
# --------
# A game is the positions from the start, the moves made (each with its
# notation), and which side you are.

(defn make-game [colour]
  @{:positions @[(start-position)] :moves @[] :you colour :from nil :typed @""
    :over nil :view 0 :last nil})

(defn position [g] (last (g :positions)))

(defn play-move
  "Make move `m` in game `g`."
  [g m]
  (def pos (position g))
  (array/push (g :moves) {:move m :san (san pos m) :uci (uci-of m)})
  (array/push (g :positions) (make-move pos m))
  (put g :from nil))

(defn outcome
  "How the game stands: nil while it goes on, or [winner why], winner
  :w, :b or nil for a draw."
  [g]
  (def pos (position g))
  (def key (position-key pos))
  (cond
    (empty? (legal-moves pos))
    (if (in-check? pos) [(other (pos :turn)) "checkmate"] [nil "stalemate"])
    (>= (pos :half) 100) [nil "fifty moves without a capture or a pawn move"]
    (insufficient? pos) [nil "not enough pieces left to mate"]
    (>= (count |(= key (position-key $)) (g :positions)) 3) [nil "the same position three times"]))

(defn take-back
  "Undo moves back to before your last one. Whether there was one."
  [g]
  (def n (length (g :moves)))
  (def back (if (= (get (position g) :turn) (g :you)) 2 1))
  (when (>= (- n back) (if (= (g :you) :w) 0 1))
    (repeat back (array/pop (g :moves)) (array/pop (g :positions)))
    (put g :from nil)
    (put g :over nil)
    true))

(defn moves-text [g]
  (def parts @[])
  (def first-black (= :b (get-in g [:positions 0 :turn])))
  (eachp [i m] (g :moves)
    (when (even? i) (array/push parts (string (inc (div i 2)) ".")))
    (array/push parts (m :san)))
  (if (empty? parts) "no moves yet" (string/join parts " ")))

(def- piece-names {(chr "k") "king" (chr "q") "queen" (chr "r") "rook"
                   (chr "b") "bishop" (chr "n") "knight" (chr "p") "pawn"})

(defn describe-square [g s]
  (def p (get-in (position g) [:board s]))
  (string (square-name s) ": "
          (if p
            (string (if (= (colour-of p) (g :you)) "your " "the engine's ") (piece-names (kind-of p)))
            "empty")))

(defn pieces-text
  "Each side's pieces, king first: K g1, Q d1, R a1 h1 and so on."
  [g]
  (def b ((position g) :board))
  (defn side [c]
    (string/join
      (seq [k :in "kqrbnp"
            :let [squares (seq [s :range [0 64] :when (and (= c (colour-of (in b s))) (= k (kind-of (in b s))))]
                            (square-name s))]
            :when (not (empty? squares))]
        (string (string/ascii-upper (string/from-bytes k)) " " (string/join squares " ")))
      ", "))
  (string "you: " (side (g :you)) "; engine: " (side (other (g :you)))))

# The line
# --------
# A dot pattern has dot 1 in bit 0 and so on, dot 7 bit 6, dot 8 bit 7.

(def- piece-dots {(chr "k") 0x05 (chr "q") 0x1F (chr "r") 0x17
                  (chr "b") 0x03 (chr "n") 0x1D (chr "p") 0x0F})
(def rank-dots "1 to 8 as lower digits." [0x02 0x06 0x12 0x32 0x22 0x16 0x36 0x26])

(defn ranks-per-view [width] (max 1 (min 8 (div width 9))))

(defn view-count [width] (div (+ 8 (dec (ranks-per-view width))) (ranks-per-view width)))

(defn line
  "The game as a display line `width` cells wide, and the square each
  cell's routing key is on (or nil)."
  [g width blink dark]
  (def out (buffer/new-filled width 0))
  (def routes (array/new-filled width nil))
  (def white (= (g :you) :w))
  (def per (ranks-per-view width))
  (def view (min (g :view) (dec (view-count width))))
  (def b ((position g) :board))
  (var k 0)
  (defn add [c &opt route]
    (when (< k width) (put out k c) (put routes k route) (++ k)))
  (if (not (empty? (g :typed)))
    (do (each c (g :typed) (add c))
        (add (if blink 0xC0 0)))
    (do
      (for i (* view per) (min 8 (* (inc view) per))
        (def r (if white (- 7 i) i))
        (add (in rank-dots r))
        (for j 0 8
          (def f (if white j (- 7 j)))
          (def s (sq f r))
          (def p (in b s))
          (add (cond
                 (and (= s (g :from)) (not blink)) 0
                 p (bor (piece-dots (kind-of p)) (if (= (colour-of p) (g :you)) 0x40 0x80))
                 (and dark (even? (+ f r))) 0x04
                 0)
               s)))
      (when (g :thinking)
        (add 0)
        (add (if blink 0xC0 0)))))
  [out routes])

# Typed moves: braille cells as characters
# ----------------------------------------

(def- letters "abcdefghijklmnopqrstuvwxyz")
(def- letter-cells
  [0x01 0x03 0x09 0x19 0x11 0x0B 0x1B 0x13 0x0A 0x1A 0x05 0x07 0x0D
   0x1D 0x15 0x0F 0x1F 0x17 0x0E 0x1E 0x25 0x27 0x3A 0x2D 0x3D 0x35])

(defn cell-char
  "The character a typed cell stands for in a move: a letter, a digit
  (dot 2 for 1 up to dots 2 3 6 for 8), - or =; nil for any other."
  [d]
  (def d (band d 0x3F))
  (if-let [i (index-of d letter-cells)]
    (string/from-bytes (in letters i))
    (if-let [i (index-of d rank-dots)]
      (string (inc i))
      (case d 0x24 "-" 0x36 "=" nil))))

# The engine
# ----------

(defn- engine-send [g & lines]
  (when-let [p (g :engine)]
    (protect (:write (p :in) (string (string/join lines "\n") "\n")))))

(defn stop-engine [g]
  (when-let [p (g :engine)]
    (put g :engine nil)
    (engine-send @{:engine p} "quit")
    (protect (:close (p :in)))
    (protect (os/proc-kill p true))))

(defn start-engine
  "Start the engine for `g`; `on-best` is called with the editor and
  each move it gives, as its UCI text."
  [g on-best]
  (def p (program/track
           (os/spawn (string/split " " (string/trim (settings/current :chess/engine)))
                     :p {:in :pipe :out :pipe :err :pipe})))
  (put g :engine p)
  (engine-send g "uci"
               (string "setoption name Skill Level value " (settings/current :chess/skill))
               "isready" "ucinewgame")
  (ev/spawn
    (def pending @"")
    (forever
      (def chunk (protect (ev/read (p :out) 4096)))
      (unless (and (in chunk 0) (in chunk 1))
        (editor/post (fn [] (when (= p (g :engine)) (put g :engine nil) (put g :engine-died true))))
        (break))
      (buffer/push pending (in chunk 1))
      (var nl (string/find "\n" pending))
      (while nl
        (def text (string/trim (string (buffer/slice pending 0 nl))))
        (def rest (buffer/slice pending (inc nl)))
        (buffer/clear pending)
        (buffer/push pending rest)
        (set nl (string/find "\n" pending))
        (when (string/has-prefix? "bestmove " text)
          (def best (in (string/split " " text) 1))
          (editor/post (fn [] (when (= p (g :engine)) (on-best best)))))))
    (protect (:close (p :err)))))

(defn engine-think
  "Ask the engine for its move in the current position, thinking
  `seconds`."
  [g seconds]
  (put g :thinking true)
  (def moves (map |($ :uci) (g :moves)))
  (engine-send g (string "position startpos" (if (empty? moves) "" (string " moves " (string/join moves " "))))
               (string "go movetime " (math/round (* 1000 seconds)))))

# Wins, losses and a game stopped
# -------------------------------

(defn- record-file [] (string (paths/dot-home) "/chess.jdn"))
(defn- saved-file [] (string (paths/dot-home) "/chess-game.jdn"))

(defn- read-jdn [file]
  (def [ok v] (protect (parse (slurp file))))
  (when (and ok (dictionary? v)) v))

(defn- note-result [result]
  (def r (or (read-jdn (record-file)) {}))
  (def new (merge {:won 0 :lost 0 :drawn 0} r {result (inc (get r result 0))}))
  (protect (spit (record-file) (string/format "%j" new)))
  new)

(defn- save-game [g]
  (protect (spit (saved-file) (string/format "%j" {:you (g :you) :moves (map |($ :uci) (g :moves))}))))

(defn- forget-game [] (protect (os/rm (saved-file))))

(defn replay
  "A game of `colour` with the moves `ucis` made, or nil if one isn't legal."
  [colour ucis]
  (def g (make-game colour))
  (label done
    (each u ucis
      (def m (find |(= u (uci-of $)) (legal-moves (position g))))
      (unless m (return done nil))
      (play-move g m))
    g))

(defn- saved-game []
  (when-let [s (read-jdn (saved-file))
             _ (index-of (s :you) [:w :b])]
    (replay (s :you) (or (s :moves) []))))

(defn pgn
  "The game in PGN, the usual file format for chess games."
  [g result]
  (def date (os/date))
  (def tag (string/format "%d.%02d.%02d" (date :year) (inc (date :month)) (inc (date :month-day))))
  (def [white black] (if (= (g :you) :w) ["You" "Engine"] ["Engine" "You"]))
  (string "[Event \"Dot chess\"]\n[Date \"" tag "\"]\n[White \"" white "\"]\n[Black \""
          black "\"]\n[Result \"" result "\"]\n\n" (moves-text g) " " result "\n"))

# Playing
# -------

(def- input-kinds {:dots true :chord true :key true :route true :char true})

(def- chord-commands
  {0x0F :pieces 0x0D :moves 0x07 :last 0x13 :hint 0x1E :take-back})

(defn- command-of [ev]
  (case (ev :kind)
    :chord (chord-commands (ev :dots))
    :key (when (= [:alt] (tuple ;(get ev :mods [])))
           ({:p :pieces :m :moves :l :last :h :hint :t :take-back} (ev :name)))))

(defn- key-is [ev name] (and (= (ev :kind) :key) (= (ev :name) name) (empty? (get ev :mods []))))

(defn- choose-colour []
  (case (settings/current :chess/colour)
    :white :w
    :black :b
    (if (= 0 (math/rng-int (math/rng (os/cryptorand 8)) 2)) :w :b)))

(var- start nil)

(defn- result-text [g]
  (def [winner why] (g :over))
  (string why ": " (cond (nil? winner) "a draw" (= winner (g :you)) "you win" "the engine wins")))

(set start
  (fn [g]
    (def ed (editor))
    (put ed :message nil)
    (def game @{:game g})
    (defn say [text] (message (string "chess: " text)))
    (defn finish-if-over []
      (when-let [o (outcome g)]
        (put g :over o)
        (forget-game)
        (def [winner] o)
        (def r (note-result (cond (nil? winner) :drawn (= winner (g :you)) :won :lost)))
        (string (result-text g)
                (string/format "; won %d, lost %d, drawn %d; dot 8 again" (r :won) (r :lost) (r :drawn)))))
    (defn engine-moves []
      (if (g :engine)
        (engine-think g (settings/current :chess/think-time))
        (say (string "no engine: is " (settings/current :chess/engine) " installed?"))))
    (defn on-best [best]
      (def hinting (g :hinting))
      (put g :thinking false)
      (put g :hinting false)
      (def pos (position g))
      (def m (find |(= best (uci-of $)) (legal-moves pos)))
      (cond
        (nil? m) (say (string "the engine gave " best ", which isn't a move here"))
        hinting (say (string "hint: " (san pos m)))
        (do (play-move g m)
            (def text (string "engine " ((last (g :moves)) :san)))
            (put g :last text)
            (if-let [over (finish-if-over)]
              (say (string text "; " over))
              (say text)))))
    (defn you-move [m]
      (play-move g m)
      (put g :typed @"")
      (if-let [over (finish-if-over)]
        (say over)
        (engine-moves)))
    (defn try-typed []
      (def text (string/join (map |(or (cell-char $) "") (g :typed))))
      (def found (find-moves (position g) text))
      (case (length found)
        0 (say (string text " isn't a move here"))
        1 (you-move (in found 0))
        (say (string text " could be " (string/join (map |(san (position g) $) found) " or ")
                     "; type it from square to square"))))
    (defn routed [s]
      (def pos (position g))
      (def from (g :from))
      (def mine (= (g :you) (colour-of (get-in pos [:board s]))))
      (def moves (legal-moves pos))
      (cond
        (= s from) (put g :from nil)
        (and from (not mine))
        (if-let [m (or (find |(and (= from ($ :from)) (= s ($ :to)) (or (nil? ($ :promo)) (= ($ :promo) (chr "q")))) moves))]
          (you-move m)
          (say (string "can't go from " (square-name from) " to " (square-name s))))
        (and mine (some |(= s ($ :from)) moves)) (put g :from s)
        mine (say (string "no move for the " (piece-names (kind-of (get-in pos [:board s]))) " on " (square-name s)))))
    (defn command [c]
      (case c
        :pieces (say (pieces-text g))
        :moves (say (moves-text g))
        :last (say (or (g :last) "the engine hasn't moved yet"))
        :hint (unless (or (g :over) (g :thinking))
                (if (g :engine)
                  (do (put g :hinting true) (engine-think g 1))
                  (say "no engine")))
        :take-back (unless (g :thinking)
                     (if (take-back g) (put g :typed @"") (say "nothing to take back")))))
    (defn your-turn? [] (and (not (g :over)) (not (g :thinking))
                             (= (g :you) ((position g) :turn))))
    (put game :render
         (fn [width blink]
           (def [cells] (line g width blink (settings/current :chess/dark-squares?)))
           cells))
    (put game :handle
         (fn [ev]
           (def ed (editor))
           (def kind (ev :kind))
           (def dots (get ev :dots 0))
           (def panning ({:view/pan-forward 1 :view/pan-backward -1} (keymap/lookup keymap/global ev)))
           (def cmd (command-of ev))
           (defn enter? [] (or (and (= kind :dots) (= dots 0x80)) (key-is ev :enter)))
           (defn delete? [] (or (and (= kind :dots) (= dots 0x40)) (key-is ev :backspace)))
           (cond
             (not (input-kinds kind)) nil
             (prompts/cancel? ev)
             (do (put ed :modal nil)
                 (stop-engine g)
                 (if (g :over)
                   (message "chess stopped")
                   (do (save-game g) (message "chess stopped; chess/play carries on"))))
             panning
             (let [v (+ (g :view) panning)]
               (when (< -1 v (view-count ((editor/display) :width))) (put g :view v)))
             (= kind :route)
             (when-let [s (get (in (line g ((editor/display) :width) true false) 1) (ev :cell))]
               (cond (ev :space) (say (describe-square g s))
                     (your-turn?) (routed s)
                     (g :thinking) (say "the engine is thinking")))
             cmd (command cmd)
             (g :over) (when (enter?) (stop-engine g) (put ed :modal nil) (start (make-game (choose-colour))))
             (delete?) (when (> (length (g :typed)) 0) (buffer/popn (g :typed) 1))
             (enter?) (cond (empty? (g :typed)) nil
                            (your-turn?) (try-typed)
                            (say "the engine is thinking"))
             (= kind :dots) (when (cell-char dots) (buffer/push-byte (g :typed) dots))
             (= kind :char)
             (let [t (string/ascii-lower (ev :text))]
               (when (= 1 (length t))
                 (def c (in t 0))
                 (def i (index-of c (string/bytes letters)))
                 (cond i (buffer/push-byte (g :typed) (in letter-cells i))
                       (<= 49 c 56) (buffer/push-byte (g :typed) (in rank-dots (- c 49)))
                       (= c 45) (buffer/push-byte (g :typed) 0x24)
                       (= c 61) (buffer/push-byte (g :typed) 0x36)))))))
    (put ed :modal game)
    (def [ok err] (protect (start-engine g on-best)))
    (unless ok (say (string "can't start " (settings/current :chess/engine))))
    (cond
      (g :over) nil
      (not= (g :you) ((position g) :turn)) (engine-moves)
      (empty? (g :moves)) (say (if (= (g :you) :w) "you are white; your move" "you are black"))
      (say (string "carrying on; " (moves-text g))))))

(defcommand play
  "Play chess against an engine, the board along the line a few ranks at
  a time. Routing keys pick up a piece and put it down, or type a move
  and press dot 8. spc+p the pieces, spc+m the moves, spc+h a hint,
  spc+t take back; spc+123456 stops, and this carries on a game
  stopped." []
  (editor/commit-composition)
  (start (or (saved-game) (make-game (choose-colour)))))

(defcommand new-game
  "Start a new game of chess, leaving any game stopped." []
  (editor/commit-composition)
  (forget-game)
  (start (make-game (choose-colour))))

(defcommand save-pgn
  "Save the game going on, or the one stopped, as a PGN file in the
  chess folder in Dot's home." []
  (def g (if-let [m (editor/modal)] (get m :game) (saved-game)))
  (if (and g (get g :positions))
    (let [dir (string (paths/dot-home) "/chess")
          d (os/date)
          file (string/format "%s/%d-%02d-%02d-%02d%02d.pgn" dir (d :year) (inc (d :month))
                              (inc (d :month-day)) (d :hours) (d :minutes))
          result (if-let [[w] (g :over)] (case w :w "1-0" :b "0-1" "1/2-1/2") "*")]
      (os/mkdir dir)
      (spit file (pgn g result))
      (message (string "saved " file)))
    (message "no chess game to save")))

(apps/register "chess" :chess/play)
