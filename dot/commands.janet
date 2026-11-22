# Dot's commands and default key bindings.
#
# Code evaluated from a buffer (spc+2356) runs in this module's
# environment, so everything here and in editor.janet is in scope.

(import ./native :as n)
(import spork/path)
(import spork/sh)
(import ./paths :prefix "" :export true)
(import ./cells)
(import ./buffer :as b)
(import ./render :as r)
(import ./tables)
(import ./formats :as f)
(import ./editor :prefix "" :export true)
(import ./modes :prefix "" :export true)

# ------------------------------------------------------------------
# Motion

(defmacro- defmotion [name docstring f]
  ~(defcommand ,name ,docstring :repeat [ed]
     (commit-composition ed)
     (,f (current ed))))

(defmotion previous-character "Move back one character." b/char-backward)
(defmotion next-character "Move forward one character." b/char-forward)
(defmotion previous-paragraph "Move to the start of this or the previous paragraph." b/paragraph-backward)
(defmotion next-paragraph "Move to the start of the next paragraph." b/paragraph-forward)

(defcommand beginning-of-buffer "Move to the start of the buffer." [ed]
  (commit-composition ed)
  (b/goto (current ed) [0 0]))

(defcommand end-of-buffer "Move to the end of the buffer." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (def l (dec (b/line-count buf)))
  (b/goto buf [l (b/line-length buf l)]))

(defn- text-width
  "Cells the buffer's text gets on the line (the display less status cells)."
  [ed]
  (get-in ed [:frame :width] ((ed :display) :width)))

(defn route-pos
  "The position of the text under the routing key just pressed, or nil."
  [ed]
  (def frame (ed :frame))
  (when (and frame (frame :positions))
    # Routing keys over status cells (on the left) do nothing.
    (def cell (- (get-in ed [:event :cell]) (get ed :text-offset 0)))
    (when (>= cell 0) (r/route->pos frame cell))))

(defcommand route-cursor "Move the cursor to the routed cell." [ed]
  (commit-composition ed)
  (when-let [p (route-pos ed)]
    (b/goto (current ed) p)))

(defn- display-line-move
  "Move to the start of the next or previous display line. Returns false
  at either end of the buffer."
  [ed dir]
  (commit-composition ed)
  (def buf (current ed))
  (def f (if (= dir :forward) r/next-display-line r/previous-display-line))
  (if-let [p (f buf (b/point buf) (text-width ed))]
    (do (b/goto buf p) true)
    false))

(defcommand pan-forward "Show the next display line." :repeat [ed] (display-line-move ed :forward))
(defcommand pan-backward "Show the previous display line." :repeat [ed] (display-line-move ed :backward))

(defcommand next-line
  "Move to the next line: the next display line when paragraphs are
  reflowed, the next line of text when lines matter (the wrap setting)." :repeat [ed]
  (if (= :reflow (r/wrap-mode (current ed)))
    (display-line-move ed :forward)
    (do (commit-composition ed) (b/line-forward (current ed)))))

(defcommand previous-line
  "Move to the previous line: the previous display line when paragraphs
  are reflowed, the previous line of text when lines matter." :repeat [ed]
  (if (= :reflow (r/wrap-mode (current ed)))
    (display-line-move ed :backward)
    (do (commit-composition ed) (b/line-backward (current ed)))))

# ------------------------------------------------------------------
# Jumps

(defcommand jump-to-line "Go to a line: the numeric argument, or ask."
  [ed (l :number "line")]
  (b/goto (current ed) [(dec l) 0]))

(defcommand jump-to-position
  "Go to a character position in the buffer, counting from 1: the
  numeric argument, or ask." [ed (pos :number "position")]
  (def buf (current ed))
  (var left (dec pos))
  (var l 0)
  (while (and (< l (dec (b/line-count buf))) (> left (b/line-length buf l)))
    (-= left (inc (b/line-length buf l)))
    (++ l))
  (b/goto buf [l (max 0 left)]))

(defcommand jump-to-mark "Swap the cursor and the mark." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (def m (buf :mark))
  (unless m (error "no mark set"))
  (put buf :mark (b/point buf))
  (b/goto buf m))

# ------------------------------------------------------------------
# Editing

(defcommand backspace "Delete the cell being composed, or the character before the cursor." :repeat [ed]
  (def buf (current ed))
  (if (empty? (buf :composition))
    (b/delete-backward buf)
    (array/pop (buf :composition))))

(defcommand delete "Delete the character at the cursor." :repeat [ed]
  (commit-composition ed)
  (b/delete-forward (current ed)))

(defcommand newline "Start a new line." :repeat [ed]
  (commit-composition ed)
  (b/insert (current ed) [10]))

# ------------------------------------------------------------------
# Lines and brackets
#
# What a mode knows about its text's structure, for the commands
# below. Each entry is optional; a mode's parents are asked next.
#
#   :indent (fn [buf line])          the column a line should start in,
#                                    or nil to leave it
#   :close (fn [buf pos])            where the bracket closing the
#                                    innermost bracketed text around
#                                    `pos` is, or nil
#   :expression-end (fn [buf pos])   where the expression after `pos` ends
#   :comment-line? (fn [buf line])   whether a line ends in a comment
#   :move-heading (fn [ed dir])      go to the next (dir 1) or previous
#                                    (-1) heading

(def mode-syntax "Structure functions by major mode: mode -> table (see above)." @{})

(defn- syntax-fn [buf key]
  (some |(get-in mode-syntax [$ key]) (mode-chain (buf :mode))))

(defn- move-heading [ed dir]
  (def f (syntax-fn (current ed) :move-heading))
  (unless f (error (string (mode-title ((current ed) :mode)) " mode has no headings")))
  (f ed dir))

(defcommand next-heading "Move to the next heading." :repeat [ed] (move-heading ed 1))
(defcommand previous-heading "Move to this heading, or the one before." :repeat [ed] (move-heading ed -1))

(def open-brackets "Opening brackets and what closes each, as code points." {40 41 91 93 123 125})   # ( ) [ ] { }
(def close-brackets "Closing brackets, as code points." {41 true 93 true 125 true})
(def- quote-marks {39 true 126 true 44 true 59 true 64 true 124 true})   # ' ~ , ; @ |

(defn- first-text-col
  "The column of the first character of line `l` that isn't blank."
  [buf l]
  (def line (b/line-at buf l))
  (or (find-index |(not (cells/blank? $)) line) (length line)))

(defn- text-end-col
  "The column just after the last character of line `l` that isn't blank."
  [buf l]
  (def line (b/line-at buf l))
  (var c (length line))
  (while (and (> c 0) (cells/blank? (in line (dec c)))) (-- c))
  c)

(defn join-line
  "Join line `l` to the one before it, as delete-indentation does: the
  line break and the blanks around it become one space - or none at
  the start or end of a line, after an opening bracket or before a
  closing one. Leaves the cursor at the join."
  [buf l]
  (when (or (< l 1) (>= l (b/line-count buf))) (error "no line to join"))
  (def at [(dec l) (text-end-col buf (dec l))])
  (b/delete-range buf at [l (first-text-col buf l)])
  (def line (b/line-at buf (first at)))
  (def col (last at))
  (def before (when (> col 0) (in line (dec col))))
  (def after (get line col))
  (unless (or (nil? before) (nil? after) (close-brackets after) (open-brackets before)
              (and (quote-marks before) (index-of :program (mode-chain (buf :mode)))))
    (b/goto buf at)
    (b/insert-string buf (f/separator buf)))
  (b/goto buf at))

(defcommand delete-indentation
  "Join this line to the one before, leaving one space where they meet
  (none after an opening bracket or before a closing one). With a
  numeric argument, join the next line to this one." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (def l (if (ed :arg) (inc (buf :line)) (buf :line)))
  (when (< l 1) (error "this is the first line"))
  (when (>= l (b/line-count buf)) (error "this is the last line"))
  (join-line buf l))

(defn line-indentation
  "The column line `l` should start in: what its mode says, else the
  same as the nearest line above with text."
  [buf l]
  (if-let [f (syntax-fn buf :indent)]
    (f buf l)
    (do (var k (dec l))
        (while (and (>= k 0) (= (first-text-col buf k) (b/line-length buf k))) (-- k))
        (if (>= k 0) (first-text-col buf k) 0))))

(defn indent-line-to
  "Make line `l` start in column `col`, keeping the cursor on its text."
  [buf l col]
  (def have (first-text-col buf l))
  (def [cl cc] (b/point buf))
  (unless (= have col)
    (when (> have 0) (b/delete-range buf [l 0] [l have]))
    (b/goto buf [l 0])
    (b/insert-string buf (string/repeat (f/separator buf) col)))
  (b/goto buf (if (= cl l) [l (max col (+ cc (- col have)))] [cl cc])))

(defcommand indent-line "Indent this line as its mode says it should be." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (when-let [col (line-indentation buf (buf :line))]
    (indent-line-to buf (buf :line) col)))

(defn- print-only [buf what]
  (when (f/braille-canonical? buf) (error (string what " is for print buffers"))))

(defn- next-close
  "Where the bracket closing the text around `pos` is: the mode's
  answer, else the first closing bracket after `pos` that nothing
  before it opened."
  [buf pos]
  (if-let [f (syntax-fn buf :close)]
    (f buf pos)
    (do
      (var depth 0)
      (var found nil)
      (var [l c] pos)
      (while (and (nil? found) (< l (b/line-count buf)))
        (def line (b/line-at buf l))
        (while (and (nil? found) (< c (length line)))
          (def ch (in line c))
          (cond (open-brackets ch) (++ depth)
                (close-brackets ch) (if (= depth 0) (set found [l c]) (-- depth)))
          (++ c))
        (++ l)
        (set c 0))
      found)))

(defn- word-end [buf [l c]]
  (def line (b/line-at buf l))
  (var k c)
  (while (and (< k (length line)) (cells/blank? (in line k))) (++ k))
  (while (and (< k (length line)) (not (cells/blank? (in line k)))) (++ k))
  [l k])

(defcommand insert-parentheses
  "Put ( and ) around the cursor, with the cursor between them. With a
  numeric argument, put them around that many expressions after the
  cursor (words, where the mode has no expressions). A space is added
  before or after if they would otherwise run into a word." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (print-only buf "insert-parentheses")
  (def n (ed :arg))
  (def start (b/point buf))
  (var end start)
  (when n
    (def step (or (syntax-fn buf :expression-end) word-end))
    (repeat n
      (def e (step buf end))
      (unless (and e (b/pos< end e)) (error "not that many expressions after the cursor"))
      (set end e)))
  (def space (f/separator buf))
  (def after (get (b/line-at buf (first end)) (last end)))
  (def before (when (> (last start) 0) (in (b/line-at buf (first start)) (dec (last start)))))
  (b/goto buf end)
  (b/insert-string buf (string ")" (if (and after (not (cells/blank? after)) (not (close-brackets after))) space "")))
  (b/goto buf start)
  (b/insert-string buf (string (if (and before (not (cells/blank? before)) (not (open-brackets before))
                                        (not (quote-marks before)))
                                 space "")
                               "(")))

(defcommand move-past-close-and-reindent
  "Move past the next closing bracket, bringing it up to the text
  before it if it was on a line of its own, then start a new, indented
  line." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (print-only buf "move-past-close-and-reindent")
  (var close (next-close buf (b/point buf)))
  (unless close (error "no closing bracket after the cursor"))
  (def comment? (or (syntax-fn buf :comment-line?) (fn [buf l] false)))
  # A bracket alone at the start of its line joins the line before,
  # unless that would put it in a comment.
  (while (and (> (first close) 0)
              (= (last close) (first-text-col buf (first close)))
              (not (comment? buf (dec (first close)))))
    (join-line buf (first close))
    (set close (b/point buf)))
  (b/goto buf [(first close) (inc (last close))])
  (b/insert buf [10])
  (def l (buf :line))
  (when-let [col (line-indentation buf l)]
    (indent-line-to buf l col))
  (b/goto buf [l (first-text-col buf l)]))

(defcommand undo "Undo the last change." :repeat [ed]
  (def buf (current ed))
  (if (empty? (buf :composition))
    (unless (b/undo buf) (error "nothing to undo"))
    (array/clear (buf :composition))))

(defcommand redo "Redo the last change undone." :repeat [ed]
  (commit-composition ed)
  (unless (b/redo (current ed)) (error "nothing to redo")))

(defcommand universal-argument
  "Give the next command a number: 4, or 16 if pressed twice, or type
  digits (with or without the number sign)." [ed]
  (var n nil)
  (var mult 4)
  (def digit-of {"1" 1 "12" 2 "14" 3 "145" 4 "15" 5 "124" 6 "1245" 7 "125" 8 "24" 9 "245" 0})
  (var done false)
  (while (not done)
    (def ev (read-key ed (fn [ed width blink] (show-text ed (string "times " (or n mult)) width))))
    (def m (ev :dots))
    (def d (get digit-of (cells/dots->string m)))
    (cond
      (and (= (ev :kind) :chord) (= m (cells/dots "136")) (nil? n)) (*= mult 4)
      (cancel? ev) (cancelled)
      (and (= (ev :kind) :dots) (= m (cells/dots "3456"))) nil   # number sign
      (and (= (ev :kind) :dots) (= m (cells/dots "7")) n)
      (set n (if (< n 10) nil (div n 10)))
      (and (= (ev :kind) :dots) d) (set n (+ (* 10 (or n 0)) d))
      (do (put ed :replay ev) (set done true))))
  (put ed :arg (or n mult))
  (put ed :keep-arg true))

# ------------------------------------------------------------------
# Mark, region and copy ring
#
# The ring has a pointer. spc+p pastes the entry at the pointer;
# spc+12347 and spc+12348 move it to older or newer entries and paste
# that instead, replacing what was just pasted if the previous command
# was a paste.

(defcommand set-mark-at-route "Set the mark at the routed cell." [ed]
  (commit-composition ed)
  (when-let [p (route-pos ed)]
    (put (current ed) :mark p)
    (message ed "mark set")))

(defcommand set-mark
  "Set the mark at the cursor. If there was a mark already, pressing
  again straight away swaps the cursor and that mark instead: the
  region is as it was, with the cursor at its other end. Each further
  press swaps them back and forth." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (def again (= (ed :last-command) :set-mark))
  (cond
    # The second press: the mark this command just replaced comes back
    # as the cursor, and the cursor's place becomes the mark.
    (and again (buf :mark-before))
    (let [old (buf :mark-before)]
      (put buf :mark-before nil)
      (put buf :mark (b/point buf))
      (b/goto buf old)
      (put buf :swapping true)
      (message ed "cursor and mark swapped"))
    (and again (buf :swapping) (buf :mark))
    (let [here (b/point buf)]
      (b/goto buf (buf :mark))
      (put buf :mark here)
      (message ed "cursor and mark swapped"))
    (do (put buf :mark-before (buf :mark))
        (put buf :swapping nil)
        (put buf :mark (b/point buf))
        (message ed "mark set"))))

(defcommand mark-whole-buffer
  "Make the whole buffer the region: the cursor at its start, the mark
  at its end." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (def end (dec (b/line-count buf)))
  (put buf :mark [end (b/line-length buf end)])
  (b/goto buf [0 0])
  (message ed "whole buffer marked"))

(defn- region [ed]
  (def buf (current ed))
  (unless (buf :mark) (error "no mark set"))
  [(buf :mark) (b/point buf)])

(defn- ring-push [ed cps]
  (array/insert (ed :copy-ring) 0 cps)
  (put ed :ring-index 0))

(defcommand copy "Copy the region to the copy ring." [ed]
  (commit-composition ed)
  (def [a z] (region ed))
  (ring-push ed (b/slice-range (current ed) a z))
  (put (current ed) :mark nil)
  (message ed "copied"))

(defcommand cut "Cut the region to the copy ring." [ed]
  (commit-composition ed)
  (def [a z] (region ed))
  (def buf (current ed))
  (ring-push ed (b/delete-range buf a z))
  (put buf :mark nil))

(defn- cut-line
  "Cut the cursor's line of text, its line break with it, to the copy
  ring, and go to the line before (`dir` -1) or the one that followed
  (1). Lines cut one after another with the same command are one entry
  in the ring, in the order they were in the buffer."
  [ed dir name]
  (commit-composition ed)
  (def buf (current ed))
  (def l (buf :line))
  (def end (dec (b/line-count buf)))
  (def gone
    (cond
      (< l end) (b/delete-range buf [l 0] [(inc l) 0])
      # The last line: its break is the one before it.
      (> l 0) (let [cps (b/delete-range buf [(dec l) (b/line-length buf (dec l))] [l (b/line-length buf l)])]
                (array/concat (array/slice cps 1) @[10]))
      (array/concat (b/delete-range buf [0 0] [0 (b/line-length buf 0)]) @[10])))
  (put buf :mark nil)
  (def ring (ed :copy-ring))
  (if (and (= (ed :last-command) name) (not (empty? ring)))
    (do (put ring 0 (if (> dir 0) (array/concat (array/slice (first ring)) gone)
                                  (array/concat gone (first ring))))
        (put ed :ring-index 0))
    (ring-push ed gone))
  (def last-line (dec (b/line-count buf)))
  (b/goto buf [(max 0 (min last-line (if (< dir 0) (dec l) l))) 0]))

(defcommand cut-line-up
  "Cut this line to the copy ring and go to the line before it. Again
  straight away adds that line to the same cut." [ed]
  (cut-line ed -1 :cut-line-up))

(defcommand cut-line-down
  "Cut this line to the copy ring and go to the line after it. Again
  straight away adds that line to the same cut." [ed]
  (cut-line ed 1 :cut-line-down))

(def- paste-commands [:paste :paste-older :paste-newer])

(defn- paste-at-pointer [ed]
  (commit-composition ed)
  (def ring (ed :copy-ring))
  (when (empty? ring) (error "copy ring is empty"))
  (def buf (current ed))
  # Straight after a paste, replace what was pasted.
  (when (and (index-of (ed :last-command) paste-commands) (ed :last-paste))
    (def [a z] (ed :last-paste))
    (b/delete-range buf a z))
  (def start (b/point buf))
  (b/insert buf (in ring (ed :ring-index)))
  (put ed :last-paste [start (b/point buf)]))

(defn- rotate [ed step]
  (def n (length (ed :copy-ring)))
  (when (= n 0) (error "copy ring is empty"))
  (put ed :ring-index (% (+ (ed :ring-index) step n) n)))

(defcommand paste "Paste the copy ring entry at the pointer." [ed]
  # A plain paste never replaces: it adds another copy.
  (put ed :last-command nil)
  (paste-at-pointer ed))

(defcommand paste-older "Move the ring pointer to an older entry and paste it." [ed]
  (rotate ed 1)
  (paste-at-pointer ed))

(defcommand paste-newer "Move the ring pointer to a newer entry and paste it." [ed]
  (rotate ed -1)
  (paste-at-pointer ed))

# ------------------------------------------------------------------
# Key names (used by help and execute-command)

(defn- binding-name [v]
  (cond
    (keyword? v) (string v)
    (table? v) (string (v :name) " prefix")
    (function? v) "function"
    (string v)))

(defn- all-bindings
  "Pairs of [key-names binding] for a keymap and its prototypes."
  [km &opt prefix]
  (def out @[])
  (def seen @{})
  (var t km)
  (while t
    (eachp [k v] t
      (unless (or (= k :name) (seen k))
        (put seen k true)
        (def kname (string (if prefix (string prefix " ") "") (describe-key-name k)))
        (array/push out [kname v])
        (when (table? v) (array/concat out (all-bindings v kname)))))
    (set t (table/getproto t)))
  (sort-by first out))

(defn keys-for
  "Readable names of the keys that run `command` in the current buffer."
  [ed command]
  (def buf (current ed))
  (def pairs (array/concat
               (mapcat |(all-bindings (get minor-mode-keymaps $ @{})) (buf :minor-modes))
               (all-bindings (major-keymap buf))))
  (distinct (map first (filter |(= (last $) command) pairs))))

# ------------------------------------------------------------------
# Completers (spc+45 at a prompt)

(defn command-completer "Completer: every command's name." [_] (map string (keys commands)))

(defn buffer-completer
  "A completer for `ed`'s buffers by name."
  [ed]
  (fn [_] (map |($ :name) (ed :buffers))))

(defn path-typed
  "The path meant by what was typed after a folder already there: a
  second start (// or /~/) begins again from the root or the home
  folder, so the folder needn't be deleted first."
  [text]
  (var s (string/trim text))
  (when-let [i (last (string/find-all "//" s))] (set s (string/slice s (inc i))))
  (when-let [i (last (string/find-all "/~/" s))] (set s (string/slice s (inc i))))
  (expand-home s))

(defn file-completer
  "Paths that extend `text`; folders end in /. A leading ~ is kept."
  [text]
  (def slash (last (string/find-all "/" text)))
  (def dir-part (if slash (string/slice text 0 (inc slash)) ""))
  # What was typed may start again part way (// or /~/): look where
  # that leads, but offer the text as it was typed, carried on.
  (def real (path-typed dir-part))
  (def dir (if (empty? real) "." real))
  (def entries (or (try (os/dir dir) ([_] nil)) @[]))
  (def full |(string (if (= dir ".") "" real) $))
  (map |(string dir-part $ (if (= :directory (os/stat (full $) :mode)) "/" ""))
       (filter |(or (string/has-prefix? "." (string/slice text (length dir-part)))
                    (not (string/has-prefix? "." $)))
               entries)))

(defn table-completer
  "liblouis table names, your merged tables, or paths."
  [text]
  (if (string/find "/" text)
    (file-completer text)
    (let [base |(path/basename $)
          user (try (filter |(string/has-suffix? ".ctb" $) (os/dir (tables/folder))) ([_] @[]))]
      (array/concat (map base (n/louis-list-tables))
                    (map |(string (tables/folder) "/" $) user)))))

# ------------------------------------------------------------------
# Running commands by name

(defn complete-command
  "The commands a typed `name` could mean: the command of that name; or,
  for the name of a module, its open command (mail is mail/open); or
  every command starting with it."
  [name]
  (cond
    (get commands (keyword name)) @[(keyword name)]
    (get commands (keyword name "/open")) @[(keyword name "/open")]
    (map keyword (sort (filter |(string/has-prefix? name $) (map string (keys commands)))))))

(defcommand execute-command "Run a command by name." [ed]
  (commit-composition ed)
  # The named command sees the command before this one, so that e.g.
  # paste-older works after a paste, and keeps any numeric argument.
  (def previous (ed :last-command))
  (def arg (ed :arg))
  (def name (string/trim (string/ascii-lower (read-string ed "command" nil command-completer))))
  (def matches (complete-command name))
  (put ed :last-command previous)
  (put ed :arg arg)
  (case (length matches)
    0 (message ed (string "no command " name))
    1 (let [cmd (first matches)
            before (ed :message)]
        (call-command ed cmd)
        # As Emacs does: if the command has a key, mention it, unless the
        # command said something itself.
        (def ks (keys-for ed cmd))
        (when (and (= before (ed :message)) (not (empty? ks)))
          (message ed (string cmd " is on " (string/join (take 3 ks) ", ")))))
    (message ed (string/join (map string (take 5 matches)) " "))))

# ------------------------------------------------------------------
# Incremental search

(defn- isearch-query [buf qcells]
  (def braille (n/cells->braille qcells))
  (if (= :braille ((f/view-of buf) :search))
    (n/utf8-decode braille)
    (n/utf8-decode (get (n/louis-back-translate (b/table-for buf :isearch) braille) :text))))

(defn- search-space
  "What isearch searches in `buf`'s view: the canonical text, or text
  derived from it (print back-translated from braille, say), with maps
  between its positions and canonical ones."
  [buf]
  (def derive ((f/view-of buf) :derive))
  (if (nil? derive)
    {:buf buf :to-canon identity :from-canon identity}
    (let [ds (seq [i :range [0 (b/line-count buf)]] (derive buf i))
          at (fn [arr c] (if (empty? arr) 0 (in arr (max 0 (min c (dec (length arr)))))))]
      {:buf @{:lines (map |($ :cps) ds)}
       :to-canon (fn [[l c]] [l (if (>= c (length (get-in ds [l :cps])))
                                  (b/line-length buf l)
                                  (at (get-in ds [l :to-col]) c))])
       :from-canon (fn [[l c]] [l (if (>= c (b/line-length buf l))
                                    (length (get-in ds [l :cps]))
                                    (at (get-in ds [l :from-col]) c))])})))

(defn- isearch-start
  "Start an incremental search, :forward or :backward."
  [ed dir]
  (commit-composition ed)
  (def buf (current ed))
  (def start (b/point buf))
  # Positions below are in the search space's coordinates.
  (def space (search-space buf))
  (def sbuf (space :buf))
  (def sstart ((space :from-canon) start))
  (def q @[])
  (var match-at nil)
  (var failing false)
  (var direction dir)
  (defn search [kind]
    # kind :extend  - query changed; the current match may still do
    #      :next    - find the next match in `direction`
    (def query (isearch-query buf q))
    (def from (or match-at sstart))
    (def hit
      (cond
        (empty? q) nil
        (= direction :forward)
        (b/search-forward sbuf query (if (and (= kind :next) match-at)
                                       [(first from) (inc (last from))]
                                       from))
        (b/search-backward sbuf query (if (and (= kind :extend) match-at)
                                        [(first from) (+ (last from) (length query))]
                                        from))))
    (cond
      (empty? q) (do (set failing false) (set match-at nil) (b/goto buf start))
      hit (do (set match-at hit) (set failing false) (b/goto buf ((space :to-canon) hit)))
      (set failing true)))
  (defn finish []
    (put ed :modal nil)
    (unless (= start (b/point buf)) (put buf :mark start)))
  (put ed :modal
       @{:render (fn [ed width blink]
                   # A status cell at the left: s or r while searching,
                   # all six dots when the search is failing.
                   (def f (r/render-buffer buf (dec width) blink))
                   (put ed :frame nil)
                   (def dots (buffer/new-filled width 0))
                   (put dots 0 (cond failing (cells/dots "123456")
                                     (= direction :forward) (cells/dots "234")
                                     (cells/dots "1235")))
                   (for k 0 (dec width) (put dots (inc k) (in (f :dots) k)))
                   dots)
         :handle (fn [ed ev]
                   (def m (ev :dots))
                   (def k (ev :kind))
                   (cond
                     (and (= k :dots) (= m (cells/dots "7")))
                     (do (array/pop q) (set match-at nil) (search :extend))
                     (and (= k :dots) (= m (cells/dots "8"))) (finish)
                     (= k :dots) (do (array/push q m) (search :extend))
                     (cancel? ev)
                     (do (put ed :modal nil) (b/goto buf start))
                     (and (= k :chord) (= m (cells/dots "234")))
                     (do (set direction :forward) (search :next))
                     (and (= k :chord) (= m (cells/dots "1235")))
                     (do (set direction :backward) (search :next))
                     (and (= k :chord) (= m (cells/dots "12345")))
                     (message ed (string "search: " (n/utf8-encode (isearch-query buf q))))
                     # Anything else ends the search and then does its own job.
                     (do (finish) (put ed :replay ev))))}))

(defcommand isearch "Search forward incrementally." [ed] (isearch-start ed :forward))
(defcommand reverse-isearch "Search backward incrementally." [ed] (isearch-start ed :backward))

# ------------------------------------------------------------------
# Janet evaluation

(def eval-env "Environment for code evaluated from buffers." (make-env (curenv)))

# A module of yours that loads when first used is run as init.janet is.
(put wiring :load-file (fn [file] (dofile file :env eval-env)))

(defn- public-bindings
  "A module's own public bindings (not what it passes on from others)."
  [env]
  (seq [[sym binding] :pairs env
        :when (and (symbol? sym) (table? binding) (not (binding :private))
                   (nil? (table/getproto binding)))]
    [sym binding]))

(defn- dot-modules
  "Dot's loaded modules: [name env] pairs, name as in dot/NAME.janet,
  with the native shim last, as native."
  []
  (def found @[])
  (def shim @[])
  (eachp [file env] module/cache
    (when (and (string? file) (table? env))
      (cond
        (string/find "dotnative" file) (array/push shim ["native" env])
        (and (string/has-suffix? ".janet" file)
             (= "dot" (get (string/split "/" file) (- (length (string/split "/" file)) 2))))
        (array/push found [(string/slice (path/basename file) 0 -7) env]))))
  (array/concat (sort-by first found) shim))

(defn expose-modules
  "Give evaluated code and init.janet every public name of every Dot
  module that is loaded, as module/name: buffer/goto, files/open-folder,
  mail/account. Run again whenever a module loads."
  []
  (each [name env] (dot-modules)
    (each [sym binding] (public-bindings env)
      (def full (symbol name "/" sym))
      (unless (and (= name "native") (get eval-env full))
        (put eval-env full binding)))))

(put wiring :module-loaded (fn [name] (expose-modules)))

(defn use-module
  "Bring every public name of a Dot module in without its prefix, for
  init.janet: after (use-module \"mail\"), mail/account is also account.
  A module that loads when first used is loaded now. `prefix`, if
  given, goes before each name instead: (use-module \"buffer\" \"b/\")."
  [name &opt prefix]
  (when (index-of name (keys autoloads)) (load-module name))
  (expose-modules)
  (def found (find |(= (first $) name) (dot-modules)))
  (unless found (error (string "no module " name " is loaded")))
  (each [sym binding] (public-bindings (last found))
    (put eval-env (symbol (or prefix "") sym) binding))
  name)

(defn symbol-completer
  "Names defined in the evaluation environment, Janet's core included."
  [_]
  (def out @[])
  (var t eval-env)
  (while t
    (eachk k t (when (symbol? k) (array/push out (string k))))
    (set t (table/getproto t)))
  out)

(defn last-form-start
  "Byte index where the last complete top-level form in `src` starts, or nil."
  [src]
  (def p (parser/new))
  (var cand nil)
  (var last-start nil)
  (defn ws? [c] (or (= c 32) (= c 9) (= c 10) (= c 13)))
  (defn top? [] (= "" ((parser/state p) :delimiters)))
  (for i 0 (length src)
    (def c (in src i))
    (when (and (nil? cand) (top?) (not (ws? c))) (set cand i))
    (parser/byte p c)
    (when (= (parser/status p) :error) (break))
    (while (parser/has-more p)
      (parser/produce p)
      (set last-start cand)
      (set cand (if (or (ws? c) (find |(= $ c) ")]}")) nil i))))
  (unless (= (parser/status p) :error)
    (parser/eof p)
    (when (parser/has-more p) (set last-start cand)))
  last-start)

(defn- eval-before-cursor [ed]
  (commit-composition ed)
  (def buf (current ed))
  (def text (n/utf8-encode (b/slice-range buf [0 0] (b/point buf))))
  (def start (last-form-start text))
  (unless start (error "no complete form before the cursor"))
  # Evaluated code can prompt too: it runs in the command's fiber.
  (eval (parse (string/slice text start)) eval-env))

(defn- symbol-char? [c]
  (not (or (<= c 32) (index-of c (map |(in $ 0) ["(" ")" "[" "]" "{" "}" "\"" "'" "`" "," ";" "@" "|"])))))

(defn- completing-here?
  "Whether the last thing done was completing the name the cursor is
  still at the end of."
  [ed]
  (def buf (current ed))
  (and (buf :completion)
       (index-of (ed :last-command) [:complete-symbol :next-completion :previous-completion])
       (deep= (buf :completion-point) (b/point buf))))

(defn- complete-here
  "Complete the Janet name before the cursor: with no `step`, as spc+45
  does; with 1 or -1, the next or previous candidate."
  [ed &opt step]
  (commit-composition ed)
  (def buf (current ed))
  (def line (b/line-at buf (buf :line)))
  (var start (buf :col))
  (while (and (> start 0) (symbol-char? (in line (dec start)))) (-- start))
  (def text (n/utf8-encode (array/slice line start (buf :col))))
  (unless (completing-here? ed)
    (put buf :completion (make-completion symbol-completer)))
  (def new (if step (((buf :completion) :step) text step) (((buf :completion) :next) text)))
  (unless new (error "no completions"))
  (b/delete-range buf [(buf :line) start] (b/point buf))
  (b/insert-string buf new)
  (put buf :completion-point (b/point buf)))

(defcommand complete-symbol
  "Complete the Janet name before the cursor; again to cycle. Straight
  after, spc+48 and spc+17 step forward and back through the candidates."
  [ed]
  (complete-here ed))

# Straight after completing a name, completion-keymap is in force:
# spc+48 and spc+17 choose among the candidates. At any other time
# those keys are whatever else they are bound to.
(array/push transient-keymaps [completing-here? completion-keymap])

(defcommand next-completion
  "Show the next completion of the name before the cursor." [ed]
  (complete-here ed 1))

(defcommand previous-completion
  "Show the previous completion of the name before the cursor." [ed]
  (complete-here ed -1))

(defcommand next-word "Move to the next word." :repeat [ed]
  (commit-composition ed)
  (b/word-forward (current ed)))

(defcommand previous-word "Move to the previous word." :repeat [ed]
  (commit-composition ed)
  (b/word-backward (current ed)))

(defcommand eval-last-form "Evaluate the Janet form before the cursor and show the result." [ed]
  (message ed (string/format "%q" (eval-before-cursor ed)) (ed-setting ed :code-table)))

(defcommand eval-print-last-form "Evaluate the form before the cursor and insert the result." [ed]
  (def v (eval-before-cursor ed))
  (b/insert-string (current ed) (string "\n" (string/format "%q" v) "\n")))

# ------------------------------------------------------------------
# List buffers
#
# A list buffer is read-only, one item per line. Return (dot 8, spc+8 or
# spc+e) acts on the item under the cursor.

(defn list-buffer
  "Show `items` in a read-only buffer called `name`, replacing any old
  one. `line-of` makes an item's line; `activate` is called with ed and
  the item when the reader presses return on it. Options:
  :braille  (fn [item]) making an item's line as braille cells (code
            points), to show as it is, in place of `line-of`
  :keys     more keys for this list: key -> (fn [ed item index]), as
            {(letter \"145\") (fn [ed item i] ...)}
  :at       the item to start on (its index)"
  [ed name items line-of activate &named braille keys at]
  (def old (find |(= ($ :name) name) (ed :buffers)))
  (when old (remove-buffer ed old))
  (def buf (b/new :name name :mode :list :read-only true
                  :text (if braille "" (string/join (map line-of items) "\n"))))
  (when braille
    (set-local buf :source-format :braille)
    (put buf :lines (if (empty? items) @[@[]] (map |(array ;(braille $)) items))))
  (put buf :items items)
  (put buf :activate activate)
  (when keys
    (put buf :key-handler
         (fn [ed ev]
           (when-let [f (get keys (event-key ev))]
             (fn [ed]
               (def i (buf :line))
               (when (< i (length (buf :items))) (f ed (in (buf :items) i) i)))))))
  (add-buffer ed buf)
  (when at (b/goto buf [(max 0 (min at (dec (b/line-count buf)))) 0]))
  buf)

(defn remove-list-item
  "Take the item at `index` out of list buffer `buf`, leaving the cursor
  on the one that follows."
  [buf index]
  (array/remove (buf :items) index)
  (array/remove (buf :lines) index)
  (when (empty? (buf :lines)) (array/push (buf :lines) @[]))
  (b/goto buf [(max 0 (min index (dec (length (buf :items))))) 0]))

(defcommand activate-item "Act on the list item under the cursor." [ed]
  (def buf (current ed))
  (def item (get-in buf [:items (buf :line)]))
  (when (and item (buf :activate))
    ((buf :activate) ed item)
    # A list that led somewhere else has done its job: it goes to the
    # back, so leaving where it led doesn't come back to it.
    (when (and (not= buf (current ed)) (index-of buf (ed :buffers)))
      (def now (current ed))
      (bury-buffer ed buf)
      (show-buffer ed now))))

(defn text-buffer
  "Show read-only text in a buffer called `name`, replacing any old one."
  [ed name text &opt mode]
  (def old (find |(= ($ :name) name) (ed :buffers)))
  (when old (remove-buffer ed old))
  (add-buffer ed (b/new :name name :mode (or mode :text) :read-only true :text text)))

# ------------------------------------------------------------------
# Buffers and files

# spc+23 and spc+56 walk the buffers in the order you last looked at
# them. Going back sends this buffer to the back of the queue, so
# pressing again goes further back; going forward brings the one at the
# back to the front, undoing it.
(defcommand previous-buffer
  "Show the buffer you were looking at before this one; again goes
  further back." :repeat [ed]
  (commit-composition ed)
  (unless (bury-buffer ed (current ed)) (error "there's no other buffer"))
  (message ed ((current ed) :name)))

(defcommand next-buffer
  "Show the buffer at the back of the queue: the one spc+23 last left,
  or the one not looked at for longest." :repeat [ed]
  (commit-composition ed)
  (def recent (note-viewed ed))
  (def buf (last (filter |(and (not= $ (current ed)) (index-of $ (ed :buffers))) recent)))
  (unless buf (error "there's no other buffer"))
  (show-buffer ed buf)
  (note-viewed ed)
  (message ed (buf :name)))

(defcommand switch-to-buffer "Show a buffer by name." [ed (buf :buffer "buffer")]
  (show-buffer ed buf))

(defcommand create-buffer "Make a new empty buffer." [ed (name :string "name")]
  (def name (string/trim name))
  (add-buffer ed (b/new :name (if (empty? name) "untitled" name))))

(defcommand kill-buffer "Close this buffer." [ed]
  (def buf (current ed))
  (when (and (buf :modified) (buf :file)
             (not (y-or-n? ed (string (buf :name) " is modified; close anyway?"))))
    (cancelled))
  (remove-buffer ed buf)
  (message ed (string "closed " (buf :name))))

(defcommand bury-buffer
  "Leave this buffer without closing it, and go back to the one you
  were looking at before." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (unless (bury-buffer ed buf) (error "there's no other buffer")))

(defn buffer-folder
  "The folder a buffer is about: the one it shows, or its file's, or
  the one Dot was started in."
  [buf]
  (def dir (or (buf :directory)
               (when-let [f (or (buf :file) (get-in buf [:document :source]))]
                 (folder-of (absolute f)))))
  (if (and dir (= :directory (os/stat dir :mode))) dir (os/cwd)))

(defn- short-home
  "A path with the home folder written ~."
  [p]
  (def home (os/getenv "HOME" ""))
  (cond (empty? home) p
        (= p home) "~"
        (string/has-prefix? (string home "/") p) (string "~" (string/slice p (length home)))
        p))

(defn- read-path
  "Read a file path, starting from the current buffer's folder and
  completing with spc+45; ~ means the home folder."
  [ed lbl &opt completer]
  (def here (short-home (buffer-folder (current ed))))
  (path-typed (read-field ed lbl :tables (ed-setting ed :code-table)
                          :completer (or completer file-completer)
                          :initial (if (string/has-suffix? "/" here) here (string here "/"))
                          :history :file)))

(defn visit-text
  "Show a file as text in a new buffer, reporting any folder or file
  settings that were ignored."
  [ed path]
  (def buf (add-buffer ed (b/load-file path)))
  (run-mode-hooks ed buf)
  (run-hooks :after-visit ed buf)
  (def problems (get buf :settings-problems []))
  (unless (empty? problems) (message ed (string/join problems "; ")))
  buf)

(defn run-program
  "Run a program (args: its name, then its arguments) and return what
  it printed; an error if it failed. `needed-for` finishes the message
  when the program isn't there: \"to view documents\"."
  [args needed-for]
  (def [ok res] (protect (sh/exec-slurp-all ;args)))
  (unless ok (error (string "can't run " (first args) "; Dot needs it " needed-for)))
  (unless (= 0 (res :status))
    (error (string (first args) ": "
                   (or (first (filter |(not (empty? $)) (string/split "\n" (res :err))))
                       (string "failed on " (last args))))))
  (res :out))

(defn spawn-program
  "Start a program (args: its name, then its arguments) without waiting
  for it, and return the process, as os/spawn does. It never shares
  Dot's own input: unless :in says otherwise it has nothing to read (a
  program that waits for input it will never get hangs). :out and :err
  are pipes unless given (:err :out sends errors down the same pipe).
  :dir is the folder to start it in; :env, extra environment (name ->
  value)."
  [args &named in out err dir env]
  (def null (when (nil? in) (file/open "/dev/null" :r)))
  (def was (os/cwd))
  (def redirect {:in (or in null) :out (or out :pipe) :err (or err :pipe)})
  (when dir (os/cd dir))
  (defer (do (when dir (os/cd was)) (when null (:close null)))
    (if env
      (os/spawn args :pe (merge (os/environ) env redirect))
      (os/spawn args :p redirect))))

(defn stop-program
  "Stop a process and everything it started: a shell command is often
  a shell with the real work running under it."
  [proc]
  (def pid (proc :pid))
  (def [ok listing] (protect (sh/exec-slurp "ps" "-A" "-o" "pid=,ppid=")))
  (def kids @{})
  (when ok
    (each line (string/split "\n" listing)
      (def [p pp] (map scan-number (filter |(not (empty? $)) (string/split " " line))))
      (when (and p pp) (put kids pp (array/push (get kids pp @[]) p)))))
  (def all @[])
  (defn gather [p] (each k (get kids p []) (gather k)) (array/push all p))
  (gather pid)
  (protect (os/execute ["kill" ;(map string all)] :p)))

(def dot-root
  "The folder Dot itself is in."
  (let [here (os/realpath (dyn :current-file))]
    (folder-of (folder-of here))))

(defn find-program
  "Where program `name` is: a path as given, else Dot's build/bin,
  ~/.dot.d/bin, then each folder on PATH. Nil if nowhere."
  [name]
  (def name (expand-home name))
  (if (string/find "/" name)
    (when (os/stat name) name)
    (some |(let [p (string $ "/" name)] (when (= :file (os/stat p :mode)) p))
          (array/concat @[(string dot-root "/build/bin") (string (dot-home) "/bin")]
                        (string/split ":" (or (os/getenv "PATH") ""))))))

(defn- opener-for
  "How a file called `name` is shown, if not as text: the :open of the
  mode auto-modes gives it (loading the mode's module if need be)."
  [name]
  (when-let [mode (b/auto-mode name)]
    (ensure-mode mode)
    (get-in modes [mode :open])))

(defn visit
  "Show a file: as text in a new buffer, or the way its mode's :open
  says."
  [ed path]
  (def name (path/basename path))
  (cond
    # A folder opens in the file manager.
    (and (= :directory (os/stat path :mode)) (get-in modes [:files :open]))
    ((get-in modes [:files :open]) ed path)
    (if-let [open (opener-for name)]
      (open ed path)
      (visit-text ed path))))

(defcommand dot-reference
  "Read Dot's reference: every command, setting, mode and function,
  from the descriptions in its source." [ed]
  (def file (string dot-root "/doc/reference.md"))
  (unless (os/stat file) (error "no reference here; make reference writes it"))
  (ensure-mode :document)
  ((get-in modes [:document :open]) ed file)
  (message ed "c folds it to sections, return opens one, o lists every entry"))

(defcommand open-file "Open a file." [ed (path :file "file")]
  (visit ed path))

(defcommand insert-file "Insert a file's contents at the cursor." [ed (path :file "insert file")]
  (unless (os/stat path) (error (string "no file " path)))
  (def other (b/load-file path))
  (def buf (current ed))
  (def text (b/text other))
  (if (= (b/source-format other) (b/source-format buf))
    (b/insert-string buf text)
    (error "can't mix braille and print files yet; translate first")))

(defcommand save-as "Save the buffer to a new file." [ed (path :file "save as")]
  (def buf (current ed))
  (run-hooks :before-save ed buf)
  (def p (b/save-file buf path))
  (message ed (string "saved " p))
  (run-hooks :after-save ed buf))

(defcommand save "Save the buffer to its file." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (if (buf :file)
    (do (run-hooks :before-save ed buf)
        (def p (b/save-file buf))
        (message ed (string "saved " p))
        (run-hooks :after-save ed buf))
    (call-command ed :save-as)))

(defcommand buffer-manager "List buffers; return shows one." [ed]
  (commit-composition ed)
  (def bufs (filter |(not= ($ :name) "buffers") (ed :buffers)))
  (list-buffer ed "buffers" bufs
               (fn [buf] (string/join (filter truthy? [(buf :name)
                                                       (when (buf :modified) "modified")
                                                       (buf :file)])
                                      ", "))
               (fn [ed buf] (show-buffer ed buf))))

(defcommand janet "Show the Janet interaction buffer." [ed]
  (commit-composition ed)
  (if-let [buf (find |(= ($ :name) "janet") (ed :buffers))]
    (show-buffer ed buf)
    (let [buf (add-buffer ed (b/new :name "janet"))]
      (set-major-mode ed buf :janet))))

# ------------------------------------------------------------------
# Applications

(def applications
  "Registered applications for the menu (spc+m): {:name :doc :command}."
  @[])

(defn register-application
  "Add an application to the menu, run by command `command`."
  [name command &opt docstring]
  (def old (find-index |(= ($ :name) name) applications))
  (def entry {:name name :command command
              :doc (or docstring (get-in commands [command :doc]) "")})
  (if old (put applications old entry) (array/push applications entry)))

(put wiring :add-application (fn [title command] (register-application title command)))

(defcommand application-menu "Choose an application to run." [ed]
  (commit-composition ed)
  (list-buffer ed "applications" applications
               |($ :name)
               (fn [ed app]
                 (remove-buffer ed (current ed))
                 (call-command ed (app :command)))))

(register-application "file manager" :files/open)
(register-application "buffer manager" :buffer-manager)
(register-application "janet" :janet)
(register-application "messages" :view-messages)

# ------------------------------------------------------------------
# Help

(defn- describe-binding [v]
  (cond
    (keyword? v)
    (let [names (get-in commands [v :arg-names] [])]
      (string v (if (empty? names) "" (string " (" (string/join names ", ") ")"))
              ": " (get-in commands [v :doc] "")))
    (binding-name v)))

(defn- run-binding [ed v]
  (cond (keyword? v) (call-command ed v)
        (function? v) (v ed)))

(defcommand describe-key "Say what the next key does." [ed]
  (put ed :prefix nil)
  (var km nil)
  (var v nil)
  (while (or (nil? v) (table? v))
    (def ev (read-key ed (fn [ed width blink]
                           (show-text ed (if km (string (km :name) " -") "describe key -") width))))
    (set v (or (if km (lookup-in km ev) (key-binding ed ev)) :unbound))
    (when (table? v) (set km v)))
  (message ed (if (= v :unbound) "not bound" (describe-binding v))))

# ------------------------------------------------------------------
# Rebinding keys
#
# bind-key-globally and bind-key-locally ask for a key, pressed on the
# display, then for the command it should run. A key may be several
# presses: after a prefix such as spc+f, Dot waits for the next, which
# can be any control: spc+f f, spc+f spc+f and spc+f thumb-left are
# three different keys, none standing in for another. Locally
# means in the current buffer's major mode (and the modes built on it).
# An empty answer takes the binding away; a local one then falls back
# to what the key does everywhere.
#
# They have no keys of their own, on purpose: run them by name
# (spc+123456). spc+z cancels, so it can't be rebound this way. What
# they change lasts until Dot quits; (bind ...) in init.janet is for
# keeps.

(defn read-key-sequence
  "Read a key from the display, following prefix keymaps from `top`
  until a press that isn't a prefix. Returns [keys names]: the keys as
  keymaps hold them, and their names (\"spc+f x\")."
  [ed top lbl]
  (def ks @[])
  (def names @[])
  (var km nil)
  (var done false)
  (while (not done)
    (def ev (read-key ed (fn [ed width blink]
                           (show-text ed (string lbl ": " (string/join names " ") (if (empty? names) "" " ") "-") width))))
    (when (cancel? ev) (cancelled))
    # Any control counts, after a prefix as much as on its own: a
    # letter, a chord, a thumb key, a routing key.
    (when-let [key (event-key ev)]
      (def v (lookup-in (or km top) ev))
      (array/push ks key)
      (array/push names (describe-key-name key))
      (if (table? v) (set km v) (set done true))))
  [ks (string/join names " ")])

(defn bind-sequence
  "Bind the key sequence `ks` to `binding` in `keymap` (nil unbinds).
  Prefix keymaps the keymap only inherits get a table of its own that
  still inherits the rest, so one new binding hides nothing else."
  [keymap ks binding]
  (var m keymap)
  (each k (slice ks 0 -2)
    (def own (table/rawget m k))
    (set m (if (table? own)
             own
             (let [inherited (get m k)
                   fresh @{:name (if (table? inherited) (inherited :name) (describe-key-name k))}]
               (when (table? inherited) (table/setproto fresh inherited))
               (put m k fresh)
               fresh))))
  (put m (last ks) binding)
  binding)

(defn- rebind [ed keymap where]
  (commit-composition ed)
  (put ed :prefix nil)
  (def [ks names] (read-key-sequence ed keymap "bind key"))
  (var at keymap)
  (each k (slice ks 0 -2) (set at (get at k)))
  (def now (get at (last ks)))
  (def answer (string/trim (string/ascii-lower
                             (read-field ed (string "bind " names (if now (string " (" (binding-name now) ")") "") " to:")
                                         :completer command-completer :history :command))))
  (if (empty? answer)
    (do (bind-sequence keymap ks nil)
        (def left (get at (last ks)))
        (message ed (if left
                      (string names " is back to " (binding-name left))
                      (string names " now does nothing" where))))
    (let [matches (complete-command answer)]
      (case (length matches)
        0 (error (string "no command " answer))
        1 (do (bind-sequence keymap ks (first matches))
              (message ed (string names " now runs " (first matches) where)))
        (error (string/join (map string (take 5 matches)) " "))))))

(defcommand bind-key-globally
  "Change what a key does everywhere: press the key, then name the
  command. An empty answer takes the binding away." [ed]
  (rebind ed global-keymap ""))

(defcommand bind-key-locally
  "Change what a key does in this buffer's mode: press the key, then
  name the command. An empty answer gives the key back what it does
  everywhere." [ed]
  (def mode ((current ed) :mode))
  (unless (mode-keymaps mode)
    (put mode-keymaps mode (table/setproto @{} global-keymap)))
  (rebind ed (mode-keymaps mode) (string " in " (mode-title mode) " mode")))

(defcommand describe-command "Say what a command does." [ed (cmd :command "command")]
  (message ed (describe-binding cmd)))

(defcommand describe-function "Show the documentation of a Janet function or variable."
  [ed (name :symbol "function")]
  (def entry (get eval-env (symbol name)))
  (unless entry (error (string "no function " name)))
  (text-buffer ed "help" (string name "\n" (or (entry :doc) "no documentation"))))

(defcommand apropos "List commands whose name or description contains a word."
  [ed (word :string "apropos")]
  (def word (string/ascii-lower (string/trim word)))
  (def names (sort (filter (fn [k] (or (string/find word (string k))
                                       (string/find word (string/ascii-lower (get-in commands [k :doc] "")))))
                           (keys commands))))
  (when (empty? names) (error (string "nothing about " word)))
  (list-buffer ed "apropos" names describe-binding run-binding))

(defcommand where-is "Say which keys run a command." [ed (cmd :command "where is")]
  (def ks (keys-for ed cmd))
  (message ed (if (empty? ks)
                (string cmd " is not on any key; run it with spc+123456")
                (string cmd " is on " (string/join ks ", ")))))

(defcommand list-local-key-bindings "List the keys that work in this buffer." [ed]
  (def buf (current ed))
  (def pairs (array/concat
               (mapcat |(all-bindings (get minor-mode-keymaps $ @{})) (buf :minor-modes))
               (all-bindings (major-keymap buf))))
  (list-buffer ed "keys" pairs
               (fn [[k v]] (string k " " (binding-name v)))
               (fn [ed [k v]] (unless (table? v) (run-binding ed v)))))

(defcommand describe-prefix-bindings
  "List the keys that follow the prefix just pressed. Pressing spc+h
  after any prefix runs this." [ed]
  (def {:keymap km :names names} (or (ed :help-prefix) (error "press a prefix, then spc+h")))
  (def pairs (all-bindings km (string/join names " ")))
  (when (empty? pairs) (error (string (string/join names " ") " has no keys yet")))
  (list-buffer ed "keys" pairs
               (fn [[k v]] (string k " " (binding-name v)))
               (fn [ed [k v]] (unless (table? v) (run-binding ed v)))))

(defcommand describe-mode "Describe this buffer's modes, its tables, and the keys its modes add." [ed]
  (def buf (current ed))
  (def chain (mode-chain (buf :mode)))
  (text-buffer ed "help"
    (string/join
      (array/concat
        @[(string (mode-title (buf :mode)) " mode: " (get-in modes [(buf :mode) :doc] ""))]
        (if (> (length chain) 1)
          @[(string "inherits from: " (string/join (map mode-title (slice chain 1)) ", "))] @[])
        (map |(string (get-in minor-modes [$ :title] (string $)) ": " (get-in minor-modes [$ :doc] ""))
             (buf :minor-modes))
        @[(string "source format: " (b/source-format buf) ", view: " (f/view-name buf))
          (string "input table: " (b/table-for buf :in))
          (string "output table: " (b/table-for buf :out))
          (string "search table: " (b/table-for buf :isearch))]
        # The keys this mode itself adds, not those it inherits.
        (let [km (mode-keymaps (buf :mode))
              own (seq [[k v] :pairs (or km @{}) :unless (= k :name)] [(describe-key-name k) v])]
          (if (empty? own) @[]
            (array/concat @["keys this mode adds:"]
                          (map (fn [[k v]] (string k " " (binding-name v))) (sort-by first own)))))
        @["spc+h b lists every key in this buffer"])
      "\n")
    :list))

(defn change-setting
  "Set a setting from a command: for this buffer, or for every buffer if
  a numeric argument (spc+u) was given. Returns the value."
  [ed name value]
  (if (ed :arg)
    (set-global name value)
    (set-local (current ed) name value)))

(defn- show-value [v] (string/format "%j" v))

(defcommand describe-setting "Show a setting: its value here, where that comes from, and what it does."
  [ed (name :setting "setting")]
  (def buf (current ed))
  (def s (all-settings name))
  (text-buffer ed "help"
    (string/join
      [(string name ": " (show-value (setting buf name)))
       (string "from: " (setting-source buf name))
       (string "default: " (show-value (s :default)))
       (s :doc)
       (if (s :safe) "folder and file settings may set it" "only set from Dot itself")]
      "\n")))

(defcommand set-setting
  "Set a setting for this buffer (spc+u first: for every buffer). The
  value is typed as Janet data, e.g. :expand, 5, [:modified :time]."
  [ed (name :setting "set") (value :data "value")]
  (change-setting ed name value)
  (message ed (string name " " (show-value value) (if (ed :arg) " everywhere" ""))))

(defcommand kill-local-setting "Drop this buffer's own value of a setting, so it inherits again."
  [ed (name :setting "unset")]
  (kill-local (current ed) name)
  (message ed (string name " " (show-value (ed-setting ed name)) " from " (setting-source (current ed) name))))

(defcommand list-settings "List every setting with its value here; return describes one." [ed]
  (def buf (current ed))
  (list-buffer ed "settings" (sort (keys all-settings))
               (fn [k] (string k " " (show-value (setting buf k)) ", " (setting-source buf k)))
               (fn [ed k]
                 (show-buffer ed buf)
                 (call-command ed :describe-setting k))))

(defcommand reload-file-settings "Read this buffer's folder and file settings again." [ed]
  (def buf (current ed))
  (unless (buf :file) (error "this buffer has no file"))
  (def problems (load-file-settings buf (buf :file) (string/join (map n/utf8-encode (take 3 (buf :lines))) "\n")))
  (message ed (if (empty? problems) "settings reloaded" (string/join problems "; "))))

(defcommand view-messages "Show recent messages in a buffer." [ed]
  (def log (array/slice (ed :message-log)))
  (def buf (text-buffer ed "messages" (string/join log "\n")))
  (b/goto buf [(dec (b/line-count buf)) 0]))

(defcommand buffer-info
  "Say where you are and what the buffer is: its name, position, state,
  modes, and whatever the modes add (like Emacs's mode line)." [ed]
  (message ed (mode-line ed (current ed))))

# ------------------------------------------------------------------
# Braille and translation

(defcommand toggle-dots78
  "Toggle dots 7 and 8 between editing keys and dots (spc+u first: for
  every buffer)." [ed]
  (def on (change-setting ed :dots78-keys (not (f/dots78-keys? (current ed)))))
  (message ed (if on "dots 7 8 edit" "dots 7 8 type")))

(defcommand toggle-route-style
  "Switch between parking on a contraction and expanding the word under
  the cursor (spc+u first: for every buffer)." [ed]
  (def v (change-setting ed :route-style
                         (if (= (ed-setting ed :route-style) :park) :expand :park)))
  (message ed (string "routing " v)))

(defcommand toggle-wrap
  "Reflow paragraphs to fill the display, or keep every line of text on
  lines of its own (spc+u first: for every buffer)." [ed]
  (def v (change-setting ed :wrap (if (= (r/wrap-mode (current ed)) :reflow) :lines :reflow)))
  (message ed (string "wrap " v)))

(defcommand toggle-region-style
  "Show the region as a block of dots 7-8, or only the mark's cell
  (spc+u first: for every buffer)." [ed]
  (def v (change-setting ed :region-style
                         (if (= (ed-setting ed :region-style) :block) :mark :block)))
  (message ed (string "region " v)))

(defcommand toggle-status-cells
  "Show or hide the status cells, everywhere. Which ones is the
  status-fields setting." [ed]
  (def on (empty? (ed-setting ed :status-cells)))
  (set-global :status-cells (if on (ed-setting ed :status-fields) []))
  (message ed (if on "status cells on" "status cells off")))

(defcommand toggle-view
  "Show this buffer the other way: its braille, or its print in computer
  braille. Print derived from braille can be read and searched but not
  typed into." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (when (index-of :braille (mode-chain (buf :mode)))
    (error "braille mode is braille only; text-mode gives this buffer a print view"))
  (def views (sort (keys ((f/format-of buf) :views))))
  (def now (f/view-name buf))
  (def next (in views (% (inc (index-of now views)) (length views))))
  (put buf :view next)
  (message ed (string next " view")))

(defcommand translate-buffer
  "Make a braille copy of a print buffer, or a print copy of a braille
  buffer, using this buffer's tables." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (if (not (f/braille-canonical? buf))
    (let [tl (b/table-for buf :out)
          lines (map |(get (n/louis-translate tl (n/utf8-encode $)) :braille) (buf :lines))]
      (add-buffer ed (b/new :name (string (buf :name) " braille") :format :braille :mode :braille
                                   :text (string/join lines "\n"))))
    (let [tl (tables/table-list :text :in)
          lines (map |(get (n/louis-back-translate tl (n/utf8-encode $)) :text) (buf :lines))]
      (add-buffer ed (b/new :name (string (buf :name) " print")
                                   :text (string/join lines "\n"))))))

(defn- read-table [ed lbl]
  (def name (expand-home (string/trim (read-field ed lbl :tables (ed-setting ed :code-table)
                                                  :completer table-completer :history :table))))
  (when (empty? name) (break nil))
  (unless (n/louis-check-table name)
    (error (string "bad table: " (first (string/split "\n" (n/louis-messages))))))
  name)

(defmacro- deftable-setter [name dir lbl]
  ~(defcommand ,name ,(string "Set this buffer's " lbl " table (spc+u first: every buffer's); empty for the mode's own.")
     [ed (table-name :table ,lbl)]
     (change-setting ed ,({:in :input-table :out :output-table :isearch :isearch-table} dir) table-name)
     (message ed (string ,lbl " table " (b/table-for (current ed) ,dir)))))

(deftable-setter set-input-table :in "input")
(deftable-setter set-output-table :out "output")
(deftable-setter set-isearch-table :isearch "search")

(defcommand set-message-table "Set the table used for messages." [ed (table-name :table "message")]
  (if table-name (set-global :message-table table-name) (put global :message-table nil))
  (message ed (string "message table " (ed-setting ed :message-table))))

(defn- rule-direction [ed]
  (if (y-or-n? ed "output table? (n for input)") :out :in))

(defcommand add-translation-rule
  "Add a liblouis rule to this mode's output or input table. It takes
  effect at once and is kept until saved or discarded."
  [ed (output :y-or-n "output table? (n for input)") (rule :code "rule")]
  (def buf (current ed))
  (def dir (if output :out :in))
  (when (n/janet-table? (b/table-for buf dir))
    (error (string "this buffer uses " (b/table-for buf dir)
                   "; janet-braille rules go in the table file itself")))
  (def [ok msg] (tables/add-rule (buf :mode) dir rule))
  (if ok
    (message ed "rule added")
    (error msg)))

(defn- each-direction [ed f verb]
  (def mode ((current ed) :mode))
  (def counts (map |(f mode $) [:out :in]))
  (message ed (string verb " " (+ ;counts) " rules for " mode " mode")))

(defcommand save-translation-rules "Keep this mode's added rules for later sessions." [ed]
  (each-direction ed tables/save-rules "saved"))

(defcommand discard-translation-rules "Drop this mode's rules added since the last save." [ed]
  (each-direction ed tables/discard-rules "discarded"))

(defcommand merge-translation-rules
  "Fold this mode's saved rules into a table of its own that includes
  the base table." [ed]
  (def mode ((current ed) :mode))
  (def dir (rule-direction ed))
  (when (yes-or-no? ed (string "merge " mode " " dir " rules into one table?"))
    (message ed (string "merged into " (tables/merge-rules mode dir)))))

# ------------------------------------------------------------------
# Control

(defcommand cancel
  "Back out one level: pending input, then the mark." [ed]
  (def buf (current ed))
  (cond
    (not (empty? (buf :composition))) (array/clear (buf :composition))
    (buf :mark) (do (put buf :mark nil) (message ed "mark cleared"))
    nil))

(defcommand quit "Leave Dot, asking first if files are unsaved." [ed]
  (def unsaved (filter |(and ($ :modified) ($ :file)) (ed :buffers)))
  (when (or (empty? unsaved)
            (yes-or-no? ed (string "unsaved: " (string/join (map |($ :name) unsaved) ", ")
                                   "; quit anyway?")))
    (put ed :quit true)))

# ------------------------------------------------------------------
# Key bindings

(defn- install-global-keymap []
  (table/clear global-keymap)
  (merge-into global-keymap
    @{# Motion
      (chord "1") :previous-line
      (chord "4") :next-line
      # On every display with a braille keyboard, whatever else it has.
      (chord "2") :pan-backward
      (chord "5") :pan-forward
      (chord "3") :previous-character
      (chord "6") :next-character
      (chord "13") :previous-paragraph         # k
      (chord "46") :next-paragraph
      (chord "123") :beginning-of-buffer       # l
      (chord "456") :end-of-buffer
      # Editing
      [:dots (cells/dots "7")] :backspace
      [:dots (cells/dots "8")] :newline
      # q leaves a read-only buffer (typed letters only reach keys there).
      [:dots (cells/dots "12345")] :bury-buffer
      (chord "7") :backspace
      (chord "8") :newline
      (chord "15") :newline                    # e
      (chord "145") :delete                    # d
      (chord "357") :delete-indentation
      (chord "12356") :insert-parentheses      # ( in computer braille
      (chord "23456") :move-past-close-and-reindent   # )
      (chord "2346") :undo                     # the
      (chord "23467") :redo                    # the, with dot 7
      # Mark, region and copy ring
      [:route-space] :set-mark-at-route
      (chord "36") :set-mark
      (chord "3678") :mark-whole-buffer
      (chord "1457") :cut-line-up
      (chord "1458") :cut-line-down
      (chord "14") :copy                       # c
      (chord "1346") :cut                      # x
      (chord "1234") :paste                    # p
      (chord "12347") :paste-older
      (chord "12348") :paste-newer
      # Search
      (chord "234") :isearch                   # s
      (chord "1235") :reverse-isearch          # r
      # Control
      (chord "1356") :cancel                   # z
      (chord "123456") :execute-command
      (chord "136") :universal-argument        # u
      (chord "12345") :quit                    # q
      (chord "2356") :eval-last-form
      (chord "23568") :eval-print-last-form
      (chord "24") :buffer-info                # i
      (chord "23") :previous-buffer
      (chord "56") :next-buffer
      (chord "25") :toggle-route-style
      (chord "134") :application-menu          # m
      # Prefixes
      (chord "12")                             # b
      (prefix-keymap "braille"
        "1235" :toggle-route-style             #   r
        "145" :toggle-dots78                   #   d
        "134" :toggle-region-style             #   m (mark)
        "1236" :toggle-view                    #   v
        "2456" :toggle-wrap                    #   w
        "234" :toggle-status-cells             #   s
        "2345" (prefix-keymap "translation"    #   t
                 "12" :translate-buffer        #     b
                 "134" :set-message-table      #     m
                 "24" :set-input-table         #     i
                 "135" :set-output-table       #     o
                 "234" :set-isearch-table      #     s
                 "1" :add-translation-rule     #     a
                 "1235" :save-translation-rules     # r (record)
                 "145" :discard-translation-rules   # d
                 "245" :merge-translation-rules))   # j (join)
      (chord "124")                            # f
      (prefix-keymap "file"
        "135" :open-file                       #   o
        "24" :insert-file                      #   i
        "14" :create-buffer                    #   c
        "234" :save                            #   s
        "1" :save-as                           #   a
        "12" :switch-to-buffer                 #   b
        "13" :kill-buffer                      #   k
        "12345" :bury-buffer                   #   q
        "134" (prefix-keymap "manager"         #   m
                "124" :files/open            #     f
                "134" :mail/open             #     m
                "12" :buffer-manager))         #     b
      (chord "245")                            # j
      (prefix-keymap "jump"
        "1234" :jump-to-position               #   p
        "123" :jump-to-line                    #   l
        "134" :jump-to-mark)                   #   m
      (chord "125")                            # h
      (prefix-keymap "help"
        "1" :apropos                           #   a
        "12" :list-local-key-bindings          #   b
        "14" :describe-command                 #   c
        "124" :describe-function               #   f
        "13" :describe-key                     #   k
        "134" :describe-mode                   #   m
        "1236" :describe-setting               #   v
        "2456" :where-is)                      #   w
      # Display controls: outer thumb keys pan, inner ones move by line.
      [:route] :route-cursor
      [:key :thumb-previous] :pan-backward
      [:key :thumb-next] :pan-forward
      [:key :thumb-left] :previous-line
      [:key :thumb-right] :next-line}))

(install-global-keymap)

# ------------------------------------------------------------------
# Dot's basic modes. Janet mode is in janet-mode.janet.

(defmode text "Print text: prose and notes. Paragraphs reflow."
  :title "Text")

(defmode braille
  "Braille and nothing else: the buffer holds braille cells, shows them
  as they are, and takes what you type as the cells you typed. No
  translation table has any part in it. Dots 7 and 8 are typed like any
  other dot; spc+7 and spc+8 delete and start a line."
  :parent :text :title "Braille"
  :files [".brf"]
  :settings {:source-format :braille})

# The command defmode made would leave a buffer's own format as it was,
# and a buffer of print can't simply be called braille.
(defcommand braille-mode
  "Switch this buffer to braille mode: braille cells in, braille cells
  out, no translation. For an empty buffer or one already in braille; a
  print buffer has spc+b t b to make a braille copy." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (def print-here (some (fn [line] (some |(not (or (cells/braille-cp? $) (cells/blank? $))) line))
                        (buf :lines)))
  (when print-here
    (error "this buffer holds print; spc+b t b makes a braille copy of it"))
  (set-major-mode ed buf :braille)
  (set-local buf :source-format :braille)
  (put buf :view nil)
  (message ed "braille mode"))

(defmode program
  "Program source. Lines are kept as they are, in computer braille, so
  every character shows exactly. The parent of the modes for particular
  languages."
  :parent :text :title "Program"
  # Files where every line and character matters: build files, scripts,
  # source in languages with no mode of their own, configuration, data.
  # (A file starting #! is a script whatever it's called; see
  # mode-for-file.)
  :files ["Makefile" "Makefile.*" "GNUmakefile" "*.mk" "*.mak" "CMakeLists.txt" "Dockerfile"
          ".gitignore" ".gitattributes" ".editorconfig"
          ".sh" ".bash" ".zsh" ".fish" ".py" ".rb" ".pl" ".lua" ".awk" ".sed"
          ".c" ".h" ".cc" ".cpp" ".hpp" ".rs" ".go" ".java" ".js" ".ts" ".css"
          ".el" ".lisp" ".scm" ".clj" ".sql" ".inf" ".tex"
          ".html" ".htm" ".xml" ".json" ".yaml" ".yml" ".toml" ".ini" ".cfg" ".conf"
          ".csv" ".tsv" ".diff" ".patch"]
  :settings {:wrap :lines
             :input-table "en-us-comp8-ext.utb"
             :output-table "en-us-comp8-ext.utb"
             :isearch-table "en-us-comp8-ext.utb"})

# Markdown: prose, so contracted like text, but a line break means
# something (a list item, a table row, a line of code), so lines are kept.

(defn- md-heading?
  "Is this line (an array of characters) a Markdown heading?"
  [line]
  (var n 0)
  (while (and (< n (length line)) (= (in line n) (chr "#"))) (++ n))
  (and (<= 1 n 6) (or (= n (length line)) (= (in line n) (chr " ")))))

(defn- md-headings
  "The lines of `buf` that are headings, leaving out fenced code."
  [buf]
  (var fenced false)
  (def out @[])
  (eachp [i line] (buf :lines)
    (def fence (and (>= (length line) 3)
                    (or (all |(= $ (chr "`")) (array/slice line 0 3))
                        (all |(= $ (chr "~")) (array/slice line 0 3)))))
    (cond fence (set fenced (not fenced))
          (and (not fenced) (md-heading? line)) (array/push out i)))
  out)

(put mode-syntax :markdown
     {:move-heading
      (fn [ed dir]
        (commit-composition ed)
        (def buf (current ed))
        (def here (b/point buf))
        (if-let [l (if (> dir 0)
                     (find |(> $ (buf :line)) (md-headings buf))
                     (last (filter |(b/pos< [$ 0] here) (md-headings buf))))]
          (b/goto buf [l 0])
          (error (if (> dir 0) "no more headings" "no heading before this"))))})

(defmode markdown
  "Markdown, to write. Contracted like text, but every line stays a line
  of its own, so lists, tables and code keep their shape. view-file
  shows the finished document."
  :parent :text :title "Markdown"
  :files [".md" ".markdown" ".mdown" ".mkd"]
  :settings {:wrap :lines}
  :bindings {(chord "35") :next-heading
             (chord "26") :previous-heading})

(defmode list
  "A read-only list, one item a line: menus, file and buffer lists, help.
  Return acts on the item."
  :parent :text :title "List"
  :settings {:wrap :lines}
  :bindings {[:dots (cells/dots "8")] :activate-item
             (chord "8") :activate-item
             (chord "15") :activate-item})

# Readers for the argument kinds that complete.
(merge-into arg-readers
  @{:setting (fn [ed p]
               (def name (string/trim (read-string ed p nil (fn [_] (map string (keys all-settings))))))
               (def k (keyword name))
               (unless (all-settings k) (error (string "no setting " name)))
               k)
    :data (fn [ed p]
            (def text (read-string ed p (ed-setting ed :code-table)))
            (def parsed (protect (parse text)))
            (unless (first parsed) (error (string "can't read " text)))
            (get parsed 1))
    :file (fn [ed p] (read-path ed p))
    :symbol (fn [ed p] (string/trim (read-string ed p (ed-setting ed :code-table) symbol-completer)))
    :table (fn [ed p] (read-table ed p))
    :command (fn [ed p]
               (def name (string/trim (string/ascii-lower (read-string ed p nil command-completer))))
               (def matches (complete-command name))
               (case (length matches)
                 0 (error (string "no command " name))
                 1 (first matches)
                 (error (string/join (map string (take 5 matches)) " "))))
    :buffer (fn [ed p]
              (def name (string/ascii-lower (string/trim (read-string ed p nil (buffer-completer ed)))))
              (or (find |(string/has-prefix? name (string/ascii-lower ($ :name))) (ed :buffers))
                  (error (string "no buffer " name))))})
