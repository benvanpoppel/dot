# Turning display key events into Dot events.
#
# Dot events are small tables:
#   {:kind :dots  :dots m}              typed cell (m = 0 is a plain space)
#   {:kind :chord :dots m}              space + dots
#   {:kind :route :cell i :space bool}  routing key, optionally with space
#   {:kind :key   :name kw :space bool :dots m}  any other control
#   {:kind :tick}                       timer (cursor blink)

(import ./cells)

# HumanWare driver key numbers in BRLTTY (Drivers/Braille/HumanWare/brldefs-hw.h).
# Group 0 is navigation keys, group 1 routing keys (number = cell).
(def humanware-keys
  {2 [:dot 1] 3 [:dot 2] 4 [:dot 3] 5 [:dot 4] 6 [:dot 5] 7 [:dot 6] 8 [:dot 7] 9 [:dot 8]
   10 [:space]
   11 [:key :display1] 12 [:key :display2] 13 [:key :display3]
   14 [:key :display4] 15 [:key :display5] 16 [:key :display6]
   17 [:key :thumb-previous] 18 [:key :thumb-left]
   19 [:key :thumb-right] 20 [:key :thumb-next]
   21 [:key :up] 22 [:key :down] 23 [:key :left] 24 [:key :right] 25 [:key :action]})

(def driver-keymaps
  "Raw key tables by BRLTTY driver name. Add more drivers here."
  @{"HumanWare" {:groups {0 humanware-keys} :routing-group 1}})

(defn- classify
  "Make one Dot event from the set of keys held down together."
  [held]
  (var m 0)
  (var space false)
  (var route nil)
  (def names @[])
  (each k held
    (match k
      [:dot d] (set m (bor m (blshift 1 (dec d))))
      [:space] (set space true)
      [:route c] (unless route (set route c))
      [:key n] (array/push names n)
      _ nil))
  (cond
    route {:kind :route :cell route :space space}
    (not (empty? names)) {:kind :key :name (first names) :space space :dots m}
    (and space (not= m 0)) {:kind :chord :dots m}
    {:kind :dots :dots m}))

(defn chord-assembler
  "Returns a function that takes raw key events
  {:press bool :group g :number n} and returns a Dot event when the
  last key of a chord is released, else nil. `keymap` is an entry from
  driver-keymaps."
  [keymap]
  (def down @{})
  (def acc @[])
  (fn [ev]
    (def g (ev :group))
    (def n (ev :number))
    (def k (if (= g (keymap :routing-group))
             [:route n]
             (get-in keymap [:groups g n])))
    (when k
      (if (ev :press)
        (do
          (put down [g n] true)
          (unless (find |(= $ k) acc) (array/push acc k))
          nil)
        (do
          (put down [g n] nil)
          (when (and (empty? down) (not (empty? acc)))
            (def e (classify acc))
            (array/clear acc)
            e))))))

(defn from-command
  "Map a BRLTTY command key (BRLTTY's own key table in charge) to a Dot
  event. Partial: raw mode is the intended way to run Dot."
  [k]
  (def cmd (k :command))
  (def arg (k :argument))
  (def chord? (some |(= $ "CHORD") (get k :flags [])))
  (case cmd
    "PASSDOTS" (if (and chord? (not= arg 0))
                 {:kind :chord :dots arg}
                 {:kind :dots :dots arg})
    "ROUTE" {:kind :route :cell arg :space false}
    "LNUP" {:kind :chord :dots (cells/dots "1")}
    "LNDN" {:kind :chord :dots (cells/dots "4")}
    "FWINLT" {:kind :key :name :thumb-left :space false :dots 0}
    "FWINRT" {:kind :key :name :thumb-right :space false :dots 0}
    nil))
