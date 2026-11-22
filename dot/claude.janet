# Talking with Claude: a conversation with a Claude Code agent, in a
# buffer.
#
# The agent is Claude Code (https://code.claude.com), installed and
# signed in on this machine. It works in a folder of yours: it can read
# and change the files there and run commands, within what you allow
# (the claude/permission-mode and claude/allowed-tools settings). Dot
# runs it once for each thing you say, without its own screen, and
# reads what it does as a stream of events:
#
#   claude -p --output-format stream-json --verbose
#          --permission-mode <mode> [--resume <conversation>]
#
# with your words on its input. Claude Code keeps each conversation
# itself, so the next turn carries on with --resume and its id.
#
# The buffer is like a story's: the conversation so far, which can only
# be read, and at the end what you are typing. It is a braille buffer.
# Claude answers in Markdown, and each answer is shown as a document is
# (headings, lists, code uncontracted), in the table for documents. What
# you type is braille, read with your input table when you send it.
#
#   return (dot 8 or spc+8)   send what you've typed
#   spc+e                     a new line in what you're typing
#   spc+35 / spc+26           the next / previous answer
#   spc+m s                   stop Claude answering
#   spc+m n                   a new conversation
#   spc+m c                   your conversations; return opens one
#   spc+i                     where it is working, and whether it's busy
#
# While Claude works, each thing it does is noted on a line of its own
# (the command it runs, the file it edits), and what it says arrives a
# message at a time. Something it wasn't allowed to do is noted too.
#
# Dot keeps what was said in ~/.dot.d/claude, a Markdown file for each
# conversation, so a conversation opened again shows what went before.

(import spork/path)
(import spork/sh)
(import ./native :as n)
(import ./buffer :as b)
(import ./cells)
(import ./json)
(import ./commands :prefix "")
(import ./document)

(defgroup claude "Talking with Claude." :parent :dot)

(defsetting claude/program "claude"
  "The Claude Code program: a name on your PATH, or a full path."
  :type :string :group :claude)

(defsetting claude/permission-mode "acceptEdits"
  "What Claude may do without asking, since from here it can't ask:
  acceptEdits lets it change files in its folder; plan lets it look and
  propose but change nothing; dontAsk refuses whatever would need
  asking; auto has a classifier judge each action; bypassPermissions
  allows everything. See Claude Code's permission modes."
  :type :string :group :claude)

(defsetting claude/allowed-tools ""
  "Tools Claude may use without asking, beyond what the permission mode
  allows, in Claude Code's rule syntax, separated by commas:
  Bash(git *),Bash(make *). Empty for none."
  :type :string :group :claude)

(defsetting claude/model nil
  "The model to ask for (sonnet, opus...); none uses Claude Code's own
  choice."
  :type :string :nullable true :group :claude)

(defsetting claude/folder nil
  "The folder a new conversation works in; none uses the folder of the
  buffer you start it from."
  :type :string :nullable true :group :claude)

(defsetting claude/your-prefix "⠶⠀"
  "Braille put before what you said, to tell it from what Claude said."
  :type :string :group :claude)

(defsetting claude/note-prefix "⠒⠀"
  "Braille put before a note of something Claude did or couldn't do."
  :type :string :group :claude)

# ------------------------------------------------------------------
# Conversations kept
#
# ~/.dot.d/claude/conversations.jdn lists them: id -> {:title :folder
# :time}. <id>.md holds what was said, each part after a line saying
# whose it is.

(defn- store-dir [] (string (dot-home) "/claude"))
(defn- index-file [] (string (store-dir) "/conversations.jdn"))
(defn- transcript-file [id] (string (store-dir) "/" id ".md"))

(defn conversations
  "The conversations Dot knows of: id -> {:title :folder :time}."
  []
  (def [ok v] (protect (parse (slurp (index-file)))))
  (if (and ok (dictionary? v)) (merge-into @{} v) @{}))

(defn- save-index [index]
  (sh/create-dirs (store-dir))
  (spit (index-file) (string/format "%j\n" index)))

(def- markers {:you "<!-- you -->" :claude "<!-- claude -->" :note "<!-- note -->"})

(defn- save-transcript [st]
  (when-let [id (st :id)]
    (sh/create-dirs (store-dir))
    (spit (transcript-file id)
          (string/join (map |(string (markers ($ :who)) "\n" ($ :text) "\n") (st :entries)) "\n"))
    (def index (conversations))
    (put index id {:title (get (find |(= ($ :who) :you) (st :entries)) :text "")
                   :folder (st :folder) :time (os/time)})
    (save-index index)))

(defn- read-transcript
  "The entries of a kept conversation: [{:who :text}]."
  [id]
  (def [ok text] (protect (string (slurp (transcript-file id)))))
  (def entries @[])
  (when ok
    (var entry nil)
    (each line (string/split "\n" text)
      (if-let [who (find |(= (markers $) line) (keys markers))]
        (do (set entry @{:who who :lines @[]}) (array/push entries entry))
        (when entry (array/push (entry :lines) line)))))
  (map |{:who ($ :who) :text (string/trim (string/join ($ :lines) "\n"))} entries))

# ------------------------------------------------------------------
# The buffer

(defn- state [buf] (buf :claude))

(defn- chat-buffer [ed]
  (def buf (current ed))
  (unless (state buf) (error "this isn't a conversation with Claude"))
  buf)

(defn- cells-of
  "Braille code points for print `text`, in the documents' table."
  [buf text]
  (n/utf8-decode (get (n/louis-translate (document/table-for buf) text) :braille "")))

(defn- markdown-lines
  "Markdown shown as a document is: an array of lines of braille."
  [buf text]
  (def tmp (string (store-dir) "/showing.md"))
  (sh/create-dirs (store-dir))
  (spit tmp text)
  (def [ok lines] (protect ((document/render buf (document/read buf tmp)) :lines)))
  (if ok
    lines
    # Without pandoc, the words as they are.
    (map |(cells-of buf $) (string/split "\n" text))))

(defn- prefixed [buf prefix-setting lines]
  (def prefix (n/utf8-decode (setting buf prefix-setting)))
  (if (empty? lines)
    @[(array ;prefix)]
    (array/concat @[(array/concat (array ;prefix) (first lines))] (array/slice lines 1))))

(defn- entry-lines
  "The lines an entry of the conversation shows as."
  [buf entry]
  (case (entry :who)
    :you (prefixed buf :claude/your-prefix (markdown-lines buf (entry :text)))
    :note (prefixed buf :claude/note-prefix @[(cells-of buf (entry :text))])
    (markdown-lines buf (entry :text))))

(defn- input-line [buf] (first (buf :input-start)))

(defn- typing? [buf]
  (some |(not (empty? $)) (array/slice (buf :lines) (input-line buf))))

(defn- show-entry
  "Add an entry to the conversation, above what is being typed. Returns
  the line it starts on."
  [buf entry]
  (def st (state buf))
  (array/push (st :entries) entry)
  (def at (input-line buf))
  # A blank line between entries, but not before the first.
  (def lines (array/concat (if (> at 0) @[@[]] @[]) (entry-lines buf entry)))
  (array/insert (buf :lines) at ;lines)
  (put buf :input-start [(+ at (length lines)) 0])
  (when (>= (buf :line) at) (put buf :line (+ (buf :line) (length lines))))
  (b/forget-undo buf)
  (def start (+ at (if (> at 0) 1 0)))
  # A turn's first words from Claude are where spc+35 and spc+26 stop.
  (when (and (= (entry :who) :claude) (st :turn-open))
    (put st :turn-open false)
    (array/push (st :replies) start)
    # Reading begins there, unless you are in the middle of something.
    (when (and (st :follow) (not (typing? buf)) (>= (buf :line) (input-line buf)))
      (b/goto buf [start 0])))
  start)

(defn- new-buffer [ed folder &opt id]
  (when-let [old (find |($ :claude) (ed :buffers))] (remove-buffer ed old))
  (def buf (b/new :name "claude" :format :braille :mode :claude))
  (set-major-mode ed buf :claude)
  (put buf :lines @[@[]])
  (put buf :input-start [0 0])
  (put buf :directory folder)
  (put buf :claude @{:id id :folder folder :entries @[] :replies @[] :busy nil :follow true})
  (put buf :on-close (fn []
                       (put buf :closed true)
                       (when-let [p (get-in buf [:claude :busy])] (stop-program p))))
  (add-buffer ed buf)
  buf)

# ------------------------------------------------------------------
# A turn

(defn- brief
  "What a tool call is, in a line: the tool and what it was given."
  [name input]
  (def about (or (get input :command) (get input :file_path) (get input :pattern)
                 (get input :url) (get input :query) (get input :description) ""))
  (def one-line (string/join (filter |(not (empty? $)) (string/split "\n" (string about))) " "))
  (string name (if (empty? one-line) ""
                 (string ": " (if (> (length one-line) 120) (string (string/slice one-line 0 120) "...") one-line)))))

(defn- handle
  "Act on one event from Claude Code."
  [ed buf ev]
  (def st (state buf))
  (case (ev :type)
    "system"
    (case (ev :subtype)
      "init" (when (ev :session_id) (put st :id (ev :session_id)))
      "api_retry" (message ed (string "claude: waiting to try again (attempt " (get ev :attempt "?") ")"))
      nil)
    "assistant"
    # What its helpers say among themselves isn't the conversation.
    (unless (get ev :parent_tool_use_id)
      (each part (get-in ev [:message :content] [])
        (case (part :type)
          "text" (unless (empty? (string/trim (get part :text "")))
                   (show-entry buf {:who :claude :text (string/trim (part :text))}))
          "tool_use" (show-entry buf {:who :note :text (brief (get part :name "tool") (get part :input {}))})
          nil)))
    "result"
    (do
      (when (ev :session_id) (put st :id (ev :session_id)))
      (put st :answered true)
      (each d (get ev :permission_denials [])
        (show-entry buf {:who :note
                         :text (string "not allowed: " (brief (get d :tool_name "tool") (get d :tool_input {})))}))
      (when (and (ev :is_error) (get ev :result))
        (show-entry buf {:who :note :text (string "claude: " (ev :result))})))
    nil))

(defn- finish
  "The program has ended: the turn is over."
  [ed buf status err]
  (def st (state buf))
  (put st :busy nil)
  (cond
    (st :stopped) (show-entry buf {:who :note :text "stopped"})
    (not (st :answered))
    (show-entry buf {:who :note
                     :text (string "claude stopped without answering"
                                   (let [said (last (filter |(not (empty? $)) (string/split "\n" (string/trim err))))]
                                     (if said (string ": " said) ""))
                                   (if (= status 127) "; is Claude Code installed? See Claude in the manual" ""))}))
  (save-transcript st)
  (if (= buf (current ed))
    (message ed (if (st :stopped) "stopped" "claude has answered"))
    (message ed "claude has answered; it's in the claude buffer")))

(defn- start-turn
  "Send `text` to Claude and follow what it does."
  [ed buf text]
  (def st (state buf))
  (def prog (or (find-program (setting buf :claude/program))
                (error (string "can't find " (setting buf :claude/program)
                               "; Claude Code needs installing (see Claude in the manual)"))))
  (def allowed (string/trim (setting buf :claude/allowed-tools)))
  (def args @[prog "-p" "--output-format" "stream-json" "--verbose"
              "--permission-mode" (setting buf :claude/permission-mode)])
  (when (st :id) (array/concat args ["--resume" (st :id)]))
  (unless (empty? allowed) (array/concat args ["--allowedTools" allowed]))
  (when-let [m (setting buf :claude/model)] (array/concat args ["--model" m]))
  (def proc (spawn-program args :in :pipe :dir (st :folder)))
  (put st :busy proc)
  (put st :answered false)
  (put st :stopped false)
  (put st :turn-open true)
  (put st :follow true)
  # Its input is what you said, and nothing more.
  (ev/spawn
    (protect (:write (proc :in) text))
    (protect (:close (proc :in))))
  (def err @"")
  (ev/spawn
    (while true
      (def chunk (ev/read (proc :err) 4096))
      (unless chunk (break))
      (buffer/push err chunk)))
  # Each line of its output is an event.
  (ev/spawn
    (def pending @"")
    (defn take-lines []
      (while (string/find "\n" pending)
        (def i (string/find "\n" pending))
        (def line (string/slice pending 0 i))
        (def rest (string/slice pending (inc i)))
        (buffer/clear pending)
        (buffer/push pending rest)
        (def [ok ev] (protect (json/decode line)))
        (when (and ok (dictionary? ev))
          (post ed (fn [ed] (unless (buf :closed) (handle ed buf ev)))))))
    (while true
      (def chunk (ev/read (proc :out) 65536))
      (unless chunk (break))
      (buffer/push pending chunk)
      (take-lines))
    (buffer/push pending "\n")
    (take-lines)
    (def status (os/proc-wait proc))
    (post ed (fn [ed] (unless (buf :closed) (finish ed buf status (string err)))))))

(defcommand claude/send "Send Claude what you've typed." [ed]
  (def buf (chat-buffer ed))
  (def st (state buf))
  (when (st :busy) (error "claude is still answering; spc+m s stops it"))
  (def start (buf :input-start))
  (def end [(dec (b/line-count buf)) (b/line-length buf (dec (b/line-count buf)))])
  # What was typed is braille; Claude gets the print it stands for.
  (def typed (array/slice (buf :lines) (first start)))
  (def text (string/trim
              (string/join (map |(get (n/louis-back-translate (b/table-for buf :in) (n/utf8-encode $)) :text "")
                                typed)
                           "\n")))
  (when (empty? text) (error "type something to send first"))
  (b/delete-range buf start end)
  (show-entry buf {:who :you :text text})
  (b/goto buf (buf :input-start))
  (start-turn ed buf text))

(defcommand claude/stop "Stop Claude answering." [ed]
  (def buf (chat-buffer ed))
  (def st (state buf))
  (unless (st :busy) (error "claude isn't answering"))
  (put st :stopped true)
  (stop-program (st :busy)))

# ------------------------------------------------------------------
# Conversations

(defn- start-folder [ed]
  (def given (setting (current ed) :claude/folder))
  (absolute (if (and given (not (empty? given))) given (buffer-folder (current ed)))))

(defn- open-conversation
  "Show conversation `id` again, with what was said before."
  [ed id folder]
  (def buf (new-buffer ed folder id))
  (def st (state buf))
  (put st :follow false)
  (each entry (read-transcript id)
    (when (= (entry :who) :you) (put st :turn-open true))
    (show-entry buf entry))
  (put st :turn-open false)
  (b/goto buf (buf :input-start))
  buf)

(defcommand claude/new
  "Start a new conversation with Claude, working in this buffer's folder
  (or the claude/folder setting's)." [ed]
  (commit-composition ed)
  (def folder (start-folder ed))
  (new-buffer ed folder)
  (message ed (string "a new conversation, working in " (short-home folder))))

(defcommand claude/open
  "Talk with Claude: the conversation that is open, else the last one
  you had, else a new one." [ed]
  (commit-composition ed)
  (if-let [buf (find |($ :claude) (ed :buffers))]
    (show-buffer ed buf)
    (let [index (conversations)
          latest (first (sort-by |(- (get-in index [$ :time] 0)) (keys index)))]
      (if latest
        (do (open-conversation ed latest (get-in index [latest :folder] (start-folder ed)))
            (message ed "your last conversation; spc+m n starts a new one"))
        (call-command ed :claude/new)))))

(defcommand claude/conversations "List your conversations with Claude, newest first; return opens one." [ed]
  (commit-composition ed)
  (def index (conversations))
  (def ids (sort-by |(- (get-in index [$ :time] 0)) (keys index)))
  (when (empty? ids) (error "no conversations yet"))
  (list-buffer ed "conversations" ids
               (fn [id]
                 (def c (index id))
                 (def title (string/join (filter |(not (empty? $)) (string/split "\n" (get c :title ""))) " "))
                 (string (if (> (length title) 60) (string (string/slice title 0 60) "...") title)
                         ", " (time-text (c :time)) ", in " (short-home (get c :folder ""))))
               (fn [ed id] (open-conversation ed id (get-in index [id :folder] (start-folder ed))))))

(defcommand claude/resume
  "Carry on a Claude Code conversation by its id: one begun outside Dot,
  or brought from the cloud with claude --teleport. What was said before
  isn't shown, but Claude has it."
  [ed (id :code "conversation id")]
  (def id (string/trim id))
  (when (empty? id) (error "no id given"))
  (new-buffer ed (start-folder ed) id)
  (message ed "carrying on; what was said before isn't shown here"))

# ------------------------------------------------------------------
# Getting about

(defn- move-reply [ed dir]
  (def buf (chat-buffer ed))
  (def here (b/point buf))
  (def replies (get-in buf [:claude :replies]))
  (if-let [l (if (> dir 0)
               (find |(> $ (buf :line)) replies)
               (last (filter |(b/pos< [$ 0] here) replies)))]
    (b/goto buf [l 0])
    (error (if (> dir 0) "no more answers" "no answer before this"))))

(defcommand claude/next-reply "Move to the start of Claude's next answer." :repeat [ed] (move-reply ed 1))
(defcommand claude/previous-reply "Move to the start of this answer, or the one before." :repeat [ed] (move-reply ed -1))

(defn- where [ed buf]
  (when-let [st (state buf)]
    (string "working in " (short-home (st :folder)) ", "
            (if (st :busy) "answering" "waiting for you") ", "
            (length (st :replies)) (if (= 1 (length (st :replies))) " answer" " answers"))))

(defmode claude "A conversation with Claude: what was said, and what you're typing at the end."
  :parent :text :title "Claude"
  :info where
  :settings {:wrap :lines :dots78-keys true}
  :bindings {[:dots (cells/dots "8")] :claude/send
             (chord "8") :claude/send
             (chord "26") :claude/previous-reply
             (chord "35") :claude/next-reply}
  :mode-keys {"234" :claude/stop                 # s
              "1345" :claude/new                 # n
              "14" :claude/conversations})       # c

(register-application "claude" :claude/open)
