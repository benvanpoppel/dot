# Interactive fiction: Z-machine and Glulx stories.
#
# Dot runs a real interpreter - bocfel for the Z-machine, glulxe for
# Glulx - built with RemGlk, which talks JSON on its standard input and
# output instead of drawing windows. This file is the other end: it
# turns what the story says into a buffer you read like any other, and
# what you type into commands for the story.
#
# The story is a buffer in fiction mode. Each paragraph is a line,
# wrapped at words. You type after the > at the end, contracted if you
# like; return sends it. Typing anywhere goes to the end.
#
#   return           send the command (or the key, when the story wants one)
#   spc+1 / spc+4    on the command line: earlier / later commands;
#                    elsewhere: lines, as usual
#   spc+26 / spc+35  back / forward a reply (the story's answer to a command)
#   spc+t            the start of the last reply
#   spc+w            the story's other windows: quotations, menus, maps
#   spc+n            send a named key: up, down, escape...
#   spc+i            the status line, and what the story is waiting for
#   routing          on a link, follow it; elsewhere, move the cursor
#
# After each command the cursor goes to the start of the reply. When a
# story wants a single key ("press any key"), typing a letter, space,
# return (dot 8) or backspace (dot 7) sends it.
#
# Stories save to and restore from ~/.dot.d/games/saves/<story>/, and
# are saved every turn, so closing one and opening it again carries on
# where you were. restart-story starts afresh.

(import ./native :as n)
(import ./buffer :as b)
(import ./cells)
(import ./json)
(import ./tables)
(import ./commands :prefix "")
(import ./files :as fm)

# ------------------------------------------------------------------
# Settings

(defgroup fiction "Interactive fiction." :parent :dot)

(defsetting fiction-interpreters {:zcode "bocfel" :glulx "glulxe"}
  "The interpreters for each kind of story, built with RemGlk: a program
  name (looked for in Dot's build/bin, ~/.dot.d/bin, then your PATH) or
  a full path."
  :type :table :group :fiction)

(defsetting fiction-folder "~/.dot.d/games"
  "Where the games menu looks for stories (and the folders inside it)."
  :type :string :group :fiction)

(defsetting fiction-width 80
  "How wide the story thinks its screen is, in characters. It matters
  for status lines and anything the story lays out itself."
  :type :number :group :fiction :check |(<= 20 $ 400))

(defsetting fiction-show-windows :changes
  "Whether text in the story's other windows (quotations, boxes) is shown
  as a message when it appears: changes, or never (spc+w shows it)."
  :type :choice :choices [:changes :never] :group :fiction :safe true)

# ------------------------------------------------------------------
# Stories and interpreters

(def story-types
  "File name patterns of stories."
  [".z1" ".z2" ".z3" ".z4" ".z5" ".z6" ".z7" ".z8" ".zblorb" ".zlb"
   ".ulx" ".gblorb" ".glb" ".blorb" ".blb"])

(defn story? [path] (truthy? (find |(glob-match? $ (last (string/split "/" path))) story-types)))

(defn story-format
  "What kind of story a file holds: :zcode, :glulx, or nil."
  [path]
  (def data (slurp path))
  (cond
    (< (length data) 64) nil
    (= "Glul" (string/slice data 0 4)) :glulx
    (and (= "FORM" (string/slice data 0 4)) (= "IFRS" (string/slice data 8 12)))
    (let [z (string/find "ZCOD" data 12) g (string/find "GLUL" data 12)]
      (cond (and z (or (nil? g) (< z g))) :zcode
            g :glulx))
    (<= 1 (in data 0) 8) :zcode))

(def- dot-root
  (let [here (os/realpath (dyn :current-file))]
    (string/join (slice (string/split "/" here) 0 -3) "/")))

(defn find-program
  "Where program `name` is: a path as given, else Dot's build/bin,
  ~/.dot.d/bin, then each folder on PATH. Nil if nowhere."
  [name]
  (def name (expand-home name))
  (if (string/find "/" name)
    (when (os/stat name) name)
    (some |(let [p (string $ "/" name)] (when (= :file (os/stat p :mode)) p))
          (array/concat @[(string dot-root "/build/bin") (string (tables/config-dir) "/bin")]
                        (string/split ":" (or (os/getenv "PATH") ""))))))

(defn games-dir [] (string (tables/config-dir) "/games"))

(defn story-id
  "A story's name for its saves: its file name without the extension."
  [path]
  (def base (last (string/split "/" path)))
  (def parts (string/split "." base))
  (def stem (if (> (length parts) 1) (string/join (slice parts 0 -2) ".") base))
  (string/replace-all "/" "-" stem))

(defn- mkdirs [path]
  (var at "")
  (each part (string/split "/" path)
    (unless (empty? part)
      (set at (string at "/" part))
      (unless (os/stat at) (os/mkdir at)))))

(defn- rm-tree [path]
  (when (os/stat path)
    (if (= :directory (os/stat path :mode))
      (do (each f (os/dir path) (rm-tree (string path "/" f))) (os/rmdir path))
      (os/rm path))))

(defn save-dir [path] (string (games-dir) "/saves/" (story-id path)))
(defn- auto-dir [path] (string (save-dir path) "/auto"))

(defn has-autosave?
  "Whether a story was left part way through."
  [path]
  (def dir (auto-dir path))
  (and (= :directory (os/stat dir :mode))
       (truthy? (find |(string/has-suffix? ".json" $) (os/dir dir)))))

# ------------------------------------------------------------------
# Talking to the interpreter

(defn- log
  "With DOT_FICTION_LOG set to a file name, everything said each way is
  added to that file."
  [dir text]
  (when-let [f (os/getenv "DOT_FICTION_LOG")]
    (spit f (string dir " " text "\n") :a)))

(defn- send [game msg]
  (when-let [p (game :proc)]
    (unless (game :ended)
      (def text (json/encode msg))
      (log ">>" text)
      (protect (:write (p :in) (string text "\n"))))))

(defn- runs-of
  "The runs of a RemGlk content list: [{:style :text :hyperlink}]."
  [content]
  (cond
    (nil? content) []
    # Old style: style, text, style, text...
    (string? (first content))
    (seq [[s t] :in (partition 2 content)] {:style s :text t})
    content))

(defn- grid-text [lines]
  (string/join (map |(string/join (map |($ :text) (runs-of ($ :content)))) lines) "\n"))

# ------------------------------------------------------------------
# Writing the story into its buffer

(defn- line-end [buf] [(dec (b/line-count buf)) (b/line-length buf (dec (b/line-count buf)))])

(defn- forget-undo
  "The story isn't undone with spc+and; only what you type is."
  [buf]
  (put buf :undo @[])
  (put buf :redo @[])
  (put buf :undo-open false)
  (put buf :modified false))

(defn- with-story-writable
  "Run f with the buffer open to writing, keeping what you were typing
  at the end."
  [buf f]
  (def game (buf :game))
  (def start (buf :input-start))
  (def typed (if start (b/slice-range buf start (line-end buf)) @[]))
  (def point (b/point buf))
  (put buf :read-only false)
  (put buf :input-start nil)
  (when (and start (not (empty? typed))) (b/delete-range buf start (line-end buf)))
  (b/goto buf (line-end buf))
  (f)
  (put buf :input-start (line-end buf))
  (b/goto buf (line-end buf))
  (b/insert buf typed)
  (b/goto buf (if (and start (b/pos< point start)) point (line-end buf)))
  (forget-undo buf))

(defn- write-paragraphs
  "Write a buffer window's text items to the story buffer."
  [buf items]
  (def game (buf :game))
  (each item items
    (def append (item :append))
    (when (and (not append) (game :written))
      (b/goto buf (line-end buf))
      (b/insert buf [10]))
    (put game :written true)
    (each run (runs-of (item :content))
      (def l (dec (b/line-count buf)))
      (def c (b/line-length buf l))
      (when (= (run :style) "input") (array/push (game :echo-lines) l))
      (when-let [link (run :hyperlink) _ (not= link :null)]
        (array/push (game :links) {:line l :from c :to (+ c (length (n/utf8-decode (run :text))))
                                   :value link}))
      (b/goto buf [l c])
      (b/insert buf (n/utf8-decode (run :text))))))

(defn reply-starts
  "Where each reply starts: the first line with text after each command."
  [buf]
  (def game (buf :game))
  (def out @[])
  (defn first-text-from [l]
    (var i l)
    (while (and (< i (b/line-count buf)) (all cells/blank? (b/line-at buf i))) (++ i))
    (when (< i (b/line-count buf)) i))
  (when-let [l (first-text-from 0)] (array/push out l))
  (each e (game :echo-lines)
    (when-let [l (first-text-from (inc e))]
      (unless (index-of l out) (array/push out l))))
  (each l (game :replies) (unless (index-of l out) (array/push out l)))
  (sort out))

(defn- first-text-from [buf l]
  (var i l)
  (while (and (< i (b/line-count buf)) (all cells/blank? (b/line-at buf i))) (++ i))
  (when (< i (b/line-count buf)) i))

(defn status-text
  "The status line, tidied: runs of spaces become commas."
  [game]
  (def lines (game :status-lines))
  (string/join (filter |(not (empty? $))
                       (map |(string/join (filter |(not (empty? $))
                                                  (map string/trim (string/split "  " $)))
                                          ", ")
                            lines))
               " / "))

(defn- other-text
  "Text in the story's windows besides the story and its status line."
  [game]
  (string/join (filter |(not (empty? (string/trim $)))
                       (array/concat @[] (game :extra-grid)
                                     ;(map |(get-in game [:other $] []) (keys (get game :other @{})))))
               "\n"))

(defn- tidy [text]
  (string/join (filter |(not (empty? $)) (map string/trim (string/split "\n" text))) " / "))

(defn- arrange-windows [game windows]
  # The story is the largest buffer window; the status line is the grid
  # window at the top.
  (def bufs (filter |(= ($ :type) "buffer") windows))
  (def grids (filter |(= ($ :type) "grid") windows))
  (def main (last (sort-by |(* (get $ :width 0) (get $ :height 0)) bufs)))
  (when main (put game :main (main :id)))
  (def status (first (sort-by |(get $ :top 0) grids)))
  (put game :status (when status (status :id)))
  # Forget windows that have closed.
  (def open (map |($ :id) windows))
  (eachk id (game :other) (unless (index-of id open) (put (game :other) id nil)))
  (unless status (put game :status-lines @[]) (put game :extra-grid @[])))

(defn- apply-update
  "Show an update from the interpreter."
  [ed buf u]
  (def game (buf :game))
  (case (u :type)
    "error" (do (put game :error (u :message)) (message ed (string "story: " (u :message))))
    "update"
    (do
      (put game :gen (u :gen))
      (when-let [ws (u :windows)] (arrange-windows game ws))
      # A story resumed from its autosave doesn't say which window is
      # which: the story is where it wants a command, the status line is
      # the grid.
      (unless (game :main)
        (when-let [r (find |(index-of ($ :type) ["line" "char"]) (get u :input []))]
          (put game :main (r :id)))
        (when-let [c (find |($ :text) (get u :content []))]
          (unless (game :main) (put game :main (c :id)))))
      (unless (game :status)
        (when-let [c (find |($ :lines) (get u :content []))] (put game :status (c :id))))
      (def before-other (other-text game))
      (def turn (game :awaiting))
      (def first-write (not (game :written)))
      (with-story-writable buf
        (fn []
          (each c (get u :content [])
            (def id (c :id))
            (cond
              (= id (game :main)) (write-paragraphs buf (get c :text []))
              (= id (game :status))
              (let [grid (game :grid)]
                (when (= true (c :clear)) (array/clear grid))
                (each l (get c :lines [])
                  (while (<= (length grid) (l :line)) (array/push grid ""))
                  (put grid (l :line) (grid-text [l])))
                # The status line runs to the first blank line; anything
                # under that (a quotation box) is extra.
                (def blank (or (find-index |(empty? (string/trim $)) grid) (length grid)))
                (put game :status-lines (array/slice grid 0 blank))
                (put game :extra-grid (array/slice grid blank)))
              (let [text (string/join (map |(string/join (map |($ :text) (runs-of ($ :content)))) (get c :text [])) "\n")
                    old (get-in game [:other id] @[])]
                (when (= true (c :clear)) (array/clear old))
                (array/push old text)
                (put (game :other) id old))))))
      # Input requests.
      (put game :line-input nil)
      (put game :char-input nil)
      (put game :link-input nil)
      (each r (get u :input [])
        (when (= true (r :hyperlink)) (put game :link-input (r :id)))
        (case (r :type)
          "line" (put game :line-input r)
          "char" (put game :char-input r)))
      (when-let [r (game :line-input)]
        (when-let [init (r :initial) _ (string? init)]
          (b/goto buf (line-end buf))
          (b/insert-string buf init)
          (forget-undo buf)))
      # After a command, the cursor goes to the reply.
      (when (or turn first-write)
        (put game :awaiting false)
        (if (or first-write (game :restored))
          (b/goto buf [(or (last (reply-starts buf)) 0) 0])
          (let [from (if (= turn :line) (inc (game :turn-line)) (game :turn-line))
                l (first-text-from buf from)]
            (if l
              (do (unless (index-of l (game :replies)) (array/push (game :replies) l))
                  (b/goto buf [l 0]))
              (b/goto buf (line-end buf))))))
      (put game :restored false)
      # Timers.
      (when (has-key? u :timer)
        (put game :timer-token (inc (get game :timer-token 0)))
        (when-let [ms (u :timer) _ (number? ms)]
          (def token (game :timer-token))
          (ev/spawn
            (forever
              (ev/sleep (/ ms 1000))
              (when (or (game :ended) (not= token (game :timer-token))) (break))
              (send game {:type "timer" :gen (game :gen)})))))
      # Quotations and boxes.
      (def now (other-text game))
      (when (and (not (empty? (string/trim now))) (not= now before-other)
                 (= :changes (setting buf :fiction-show-windows)))
        (message ed (tidy now)))
      # Saving and restoring ask for a file.
      (when-let [s (u :specialinput) _ (dictionary? s)]
        (put game :special s)
        (start-command ed
          (fn []
            (def verb (case [(s :filemode) (s :filetype)]
                        ["write" "save"] "save to"
                        ["read" "save"] "restore from"
                        ["write" "transcript"] "transcript to"
                        ["writeappend" "transcript"] "transcript to"
                        ["write" "command"] "record commands to"
                        ["read" "command"] "play commands from"
                        (string (s :filetype) " file")))
            (def dir (save-dir (game :path)))
            (mkdirs dir)
            (def answer
              (try (string/trim (read-field ed (string verb ":")
                                            :tables (ed-setting ed :code-table)
                                            :completer file-completer
                                            :initial (string dir "/")
                                            :history :fiction-file))
                ([err] "")))
            (def path (if (or (empty? answer) (string/has-suffix? "/" answer)) "" (expand-home answer)))
            (put game :special nil)
            (send game {:type "specialresponse" :gen (game :gen) :response "fileref_prompt" :value path})
            (when (empty? path) (message ed "cancelled")))))
      (when (= true (u :exit))
        (put game :ended true)
        (put buf :read-only true)
        (rm-tree (auto-dir (game :path)))
        (message ed "the story has ended; restart-story begins again")))))

(defn- finish [ed buf why]
  (def game (buf :game))
  (unless (game :ended)
    (put game :ended true)
    (put buf :read-only true)
    (def err (string/trim (string (game :stderr))))
    (def said (game :error))
    (message ed (string why (cond said (string ": " said)
                                  (empty? err) ""
                                  (string ": " (last (string/split "\n" err))))))))

(defn- start-interpreter
  "Run the story's interpreter and start reading what it says."
  [ed buf]
  (def game (buf :game))
  (def path (game :path))
  (def kind (game :format))
  (def prog-name (get (setting buf :fiction-interpreters) kind))
  (def prog (and prog-name (find-program prog-name)))
  (unless prog
    (error (string "no " (if (= kind :zcode) "Z-machine" "Glulx") " interpreter (" prog-name
                   "); see Interactive fiction in the README")))
  (def saves (save-dir path))
  (def auto (auto-dir path))
  (mkdirs auto)
  (def restoring (has-autosave? path))
  (def env (merge (os/environ) {:in :pipe :out :pipe :err :pipe}))
  (def args
    (case kind
      :glulx [prog "-filedir" saves "--autosave" "--autoskiparrange" "--autodir" auto
              ;(if restoring ["--autorestore"] []) path]
      :zcode (do
               # bocfel reads its autosave settings from its own
               # configuration file; give it one of Dot's.
               (def cfg (string saves "/bocfel-config"))
               (mkdirs (string cfg "/bocfel"))
               (spit (string cfg "/bocfel/bocfelrc")
                     (string "autosave = 1\nautosave_librarystate = 1\nautosave_directory = " auto "\n"))
               (put env "XDG_CONFIG_HOME" cfg)
               # -H: Dot keeps the story so far; bocfel needn't replay
               # it after a restore.
               [prog "-H" "-filedir" saves path])))
  (def proc (os/spawn args :pe env))
  (put game :proc proc)
  (put game :restored restoring)
  (put game :stderr @"")
  (def split (json/splitter))
  (ev/spawn
    (while true
      (def chunk (ev/read (proc :err) 4096))
      (unless chunk (break))
      (buffer/push (game :stderr) chunk)))
  (ev/spawn
    (while true
      (def chunk (ev/read (proc :out) 65536))
      (unless chunk
        (post ed (fn [ed] (finish ed buf "the interpreter stopped")))
        (break))
      (each text (split chunk)
        (log "<<" text)
        (def [ok u] (protect (json/decode text :null)))
        (when ok (post ed (fn [ed] (apply-update ed buf u)))))))
  (send game {:type "init" :gen 0
              :metrics {:width (setting buf :fiction-width) :height 24}
              :support ["timer" "hyperlinks"]})
  # A story restored from its autosave says nothing until asked to
  # show where it was.
  (when restoring (send game {:type "refresh" :gen 0})))

(defn- stop-interpreter [game]
  (when-let [p (game :proc)]
    (put game :proc nil)
    (put game :ended true)
    (protect (:close (p :in)))
    (protect (os/proc-kill p true))))

# ------------------------------------------------------------------
# Playing

(defn- key-handler
  "Typed keys while the story waits for a single key."
  [ed ev]
  (def buf (current ed))
  (def game (buf :game))
  (when (and game (= (ev :kind) :dots))
    (cond
      (game :char-input)
      (fn [ed]
        (def m (ev :dots))
        (def value
          (cond
            (= m 0) " "
            (= m (cells/dots "7")) "delete"
            (= m (cells/dots "8")) "return"
            (get (n/louis-back-translate (setting buf :code-table)
                                         (n/utf8-encode [(cells/cell->cp m)]))
                 :text)))
        (put game :awaiting :char)
        (put game :turn-line (dec (b/line-count buf)))
        (send game {:type "char" :gen (game :gen) :window ((game :char-input) :id) :value value}))
      (game :ended)
      (fn [ed] (message ed "the story has ended; restart-story begins again")))))

(defn new-story-buffer [path]
  (def buf (b/new-buffer :name (story-id path) :mode :fiction :read-only true))
  (put buf :game @{:path path :format (story-format path)
                   :gen 0 :grid @[] :status-lines @[] :extra-grid @[] :other @{}
                   :echo-lines @[] :replies @[] :links @[] :history @[] :written false})
  (put buf :key-handler key-handler)
  (put buf :on-close (fn [] (stop-interpreter (buf :game))))
  buf)

(defn play
  "Play the story in file `path`, carrying on where you left it."
  [ed path]
  (def path (os/realpath (expand-home path)))
  (if-let [old (find |(and ($ :game) (= (get-in $ [:game :path]) path) (not (get-in $ [:game :ended])))
                     (ed :buffers))]
    (do (put ed :buffer old) old)
    (do
      (unless (story-format path) (error (string (last (string/split "/" path)) " isn't a story Dot can play")))
      (def buf (new-story-buffer path))
      (set-major-mode ed buf :fiction)
      (start-interpreter ed buf)
      (add-buffer ed buf)
      buf)))

(defcommand play-story "Play an interactive fiction story." [ed (path :file "story")]
  (play ed path))

(defn- story-buffer [ed]
  (def buf (current ed))
  (unless (buf :game) (error "this isn't a story"))
  buf)

(defcommand restart-story "Start this story again from the beginning." [ed]
  (def buf (story-buffer ed))
  (def path (get-in buf [:game :path]))
  (when (y-or-n? ed "start again from the beginning?")
    (stop-interpreter (buf :game))
    (rm-tree (auto-dir path))
    (put buf :on-close nil)
    (remove-buffer ed buf)
    (play ed path)))

(defcommand story-return "Send the command you've typed, or return when the story wants a key." [ed]
  (def buf (story-buffer ed))
  (def game (buf :game))
  (cond
    (game :char-input)
    (do (put game :awaiting :char)
        (put game :turn-line (dec (b/line-count buf)))
        (send game {:type "char" :gen (game :gen) :window ((game :char-input) :id) :value "return"}))
    (game :line-input)
    (do
      (commit-composition ed)
      (def start (buf :input-start))
      (def text (n/utf8-encode (b/slice-range buf start (line-end buf))))
      (b/delete-range buf start (line-end buf))
      (unless (empty? (string/trim text))
        (def h (game :history))
        (unless (= text (last h)) (array/push h text)))
      (put game :history-at nil)
      (put game :awaiting :line)
      (put game :turn-line (dec (b/line-count buf)))
      (put game :line-input nil)
      (send game {:type "line" :gen (game :gen) :window (game :main) :value text}))
    (game :ended) (error "the story has ended; restart-story begins again")
    (message ed "the story is busy")))

(defn- on-command-line? [buf]
  (def s (buf :input-start))
  (and s (get-in buf [:game :line-input]) (not (b/pos< (b/point buf) s))))

(defn- recall [ed step]
  (def buf (current ed))
  (def game (buf :game))
  (def h (game :history))
  (when (empty? h) (error "no commands yet"))
  (def at (+ (or (game :history-at) (length h)) step))
  (cond
    (< at 0) (error "no earlier commands")
    (>= at (length h)) (do (put game :history-at nil)
                           (b/delete-range buf (buf :input-start) (line-end buf)))
    (do (put game :history-at at)
        (b/delete-range buf (buf :input-start) (line-end buf))
        (b/insert-string buf (in h at))))
  (forget-undo buf))

(defcommand story-previous-line
  "On the command line, the command before; elsewhere, the line before." :repeat [ed]
  (if (on-command-line? (current ed)) (recall ed -1) (call-command ed :previous-line)))

(defcommand story-next-line
  "On the command line, the command after; elsewhere, the next line." :repeat [ed]
  (if (on-command-line? (current ed)) (recall ed 1) (call-command ed :next-line)))

(defn- goto-reply [ed pick none]
  (commit-composition ed)
  (def buf (story-buffer ed))
  (if-let [l (pick (reply-starts buf) (buf :line))]
    (b/goto buf [l 0])
    (error none)))

(defcommand previous-reply "Move to the start of this reply, or the one before." :repeat [ed]
  (def buf (story-buffer ed))
  (def here (b/point buf))
  (goto-reply ed (fn [rs l] (last (filter |(b/pos< [$ 0] here) rs))) "this is the first reply"))

(defcommand next-reply "Move to the start of the next reply." :repeat [ed]
  (goto-reply ed (fn [rs l] (find |(> $ l) rs)) "no more replies; this is the last"))

(defcommand last-reply "Move to the start of the story's last reply." [ed]
  (goto-reply ed (fn [rs l] (last rs)) "no replies yet"))

(defcommand story-windows "Show what's in the story's other windows: quotations, boxes, menus." [ed]
  (def game ((story-buffer ed) :game))
  (def text (other-text game))
  (if (empty? (string/trim text))
    (message ed "no other windows")
    (text-buffer ed (string (story-id (game :path)) " windows") text)))

(def- named-keys ["up" "down" "left" "right" "escape" "tab" "pageup" "pagedown"
                  "home" "end" "delete" "return"
                  "func1" "func2" "func3" "func4" "func5" "func6"
                  "func7" "func8" "func9" "func10" "func11" "func12"])

(defcommand send-key "Send the story a key you can't type: up, down, escape..." [ed]
  (def buf (story-buffer ed))
  (def game (buf :game))
  (unless (game :char-input) (error "the story isn't waiting for a key"))
  (def k (choose ed "key" (map keyword named-keys)))
  (when k
    (put game :awaiting :char)
    (put game :turn-line (dec (b/line-count buf)))
    (send game {:type "char" :gen (game :gen) :window ((game :char-input) :id) :value (string k)})))

(defcommand story-route "Follow the link under the routing key, or move the cursor there." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (def game (buf :game))
  (when-let [[l c] (route-pos ed)]
    (if-let [link (and game (game :link-input)
                       (find |(and (= ($ :line) l) (<= ($ :from) c) (< c ($ :to))) (game :links)))]
      (do (put game :awaiting :char)
          (put game :turn-line (dec (b/line-count buf)))
          (send game {:type "hyperlink" :gen (game :gen) :window (game :link-input) :value (link :value)}))
      (b/goto buf [l c]))))

# ------------------------------------------------------------------
# The mode

(defn- where [ed buf]
  (def game (buf :game))
  (when game
    (string/join
      (filter |(and $ (not (empty? $)))
              [(status-text game)
               (cond (game :ended) "ended"
                     (game :special) "waiting for a file name"
                     (game :line-input) "waiting for a command"
                     (game :char-input) "waiting for a key"
                     "busy")])
      ", ")))

(defmode fiction "Interactive fiction: a story, and your commands at the end."
  :parent :text :title "Story"
  :info where
  :settings {:wrap :lines}
  :bindings {[:dots (cells/dots "8")] :story-return
             (chord "8") :story-return
             (chord "1") :story-previous-line
             (chord "4") :story-next-line
             (chord "26") :previous-reply
             (chord "35") :next-reply
             (chord "2345") :last-reply           # t
             (chord "2456") :story-windows        # w
             (chord "1345") :send-key             # n
             [:route] :story-route})

(each t story-types (add-file-handler t play))

# ------------------------------------------------------------------
# The games menu

(defn- find-stories [dir out depth]
  (when (and (< depth 4) (= :directory (os/stat dir :mode)))
    (each f (sort (os/dir dir))
      (def p (string dir "/" f))
      (cond
        (or (string/has-prefix? "." f) (= p (string (games-dir) "/saves"))) nil
        (= :directory (os/stat p :mode)) (find-stories p out (inc depth))
        (story? p) (array/push out p))))
  out)

(defn- last-played [path]
  (def dir (auto-dir path))
  (when (has-autosave? path)
    (max ;(map |(os/stat (string dir "/" $) :modified) (os/dir dir)))))

(defcommand games "List your stories; return plays one." [ed]
  (def folder (expand-home (ed-setting ed :fiction-folder)))
  (def found (find-stories folder @[] 0))
  (when (empty? found)
    (error (string "no stories in " folder "; put .z5, .z8, .ulx or .gblorb files there, "
                   "or open one from the file manager")))
  (def played (sort-by |(- (or (last-played $) 0)) found))
  (list-buffer ed "games" played
               (fn [p]
                 (def t (last-played p))
                 (string (story-id p) ", "
                         (case (story-format p) :zcode "Z-machine" :glulx "Glulx" "unknown")
                         (if t (string ", playing, last " (fm/date-text t)) "")))
               (fn [ed p] (play ed p))))

(register-application "games" :games)
