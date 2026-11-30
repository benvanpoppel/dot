# dot/claude.janet - talking with Claude Code, in a conversation buffer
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

# Talking with Claude: a conversation with a Claude Code agent, in a
# buffer.
#
# The agent is Claude Code (https://code.claude.com), installed and
# signed in on this machine. It works in a folder of yours: it can read
# and change the files there and run commands, within what you allow
# (the claude/permission-mode and claude/allowed-tools settings); for
# anything else, Dot asks you, y or n (claude/ask-permission). Dot runs
# it once for each thing you say, without its own screen, and reads
# what it does as a stream of events:
#
#   claude -p --output-format stream-json --verbose
#          --permission-mode <mode> [--resume <conversation>]
#          --mcp-config <claude-permit.janet> --permission-prompt-tool mcp__dot__permit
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
#   spc+m a                   attach a file to what you send next
#   spc+m s                   stop Claude answering
#   spc+m n                   a new conversation
#   spc+m c                   your conversations; return opens one,
#                             d marks for deletion, x deletes those marked
#   spc+b t o                 show it all with another table
#   spc+i spc+i               where it is working, and whether it's busy
#
# A file attached (spc+m a) is sent whole after your words, in a code
# block with its path, so Claude needn't be allowed to read it; the
# conversation notes its name. It must be text, within
# claude/attach-limit.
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
  "What Claude may do without asking: acceptEdits lets it change files in
  its folder; plan lets it look and propose but change nothing; dontAsk
  refuses whatever would need asking; auto has a classifier judge each
  action; bypassPermissions allows everything. What the mode doesn't
  allow, Dot asks you about (claude/ask-permission). See Claude Code's
  permission modes."
  :type :string :group :claude)

(defsetting claude/ask-permission true
  "Whether Dot asks you, y or n, when Claude wants to do something the
  permission mode doesn't allow. Off, it is refused at once."
  :type :boolean :group :claude)

(defsetting claude/permission-timeout 10
  "Minutes Claude waits for your y or n before taking it as no."
  :type :number :group :claude)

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

(defsetting claude/attach-limit 200000
  "The largest file spc+m a attaches, in bytes: what's attached is sent
  whole, in what you say."
  :type :number :group :claude)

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
  (unless (st :starts) (put st :starts @[]))
  (array/push (st :starts) start)
  # A turn's first words from Claude are where spc+35 and spc+26 stop.
  (when (and (= (entry :who) :claude) (st :turn-open))
    (put st :turn-open false)
    (array/push (st :replies) start)
    # Reading begins there, unless you are in the middle of something.
    (when (and (st :follow) (not (typing? buf)) (>= (buf :line) (input-line buf)))
      (b/goto buf [start 0])))
  start)

(defn- redraw
  "Show the whole conversation again, as the settings are now (after a
  change of table). What you're typing, and where you are, are kept."
  [buf]
  (def st (state buf))
  (def at (input-line buf))
  (def typed (array/slice (buf :lines) at))
  # Where the cursor is: in what you're typing, or a line of an entry.
  (def [line col] [(buf :line) (buf :col)])
  (def entries (st :entries))
  # A buffer from before entries' starts were kept has none to go by.
  (def old-starts (if (= (length (get st :starts [])) (length entries)) (st :starts) @[]))
  (def in-entry (when (< line at)
                  (find-index |(<= $ line) (reverse old-starts))))
  (def entry-index (when in-entry (- (length old-starts) 1 in-entry)))
  (def follow (st :follow))
  (put buf :lines @[@[]])
  (put buf :input-start [0 0])
  (put buf :line 0)
  (put buf :col 0)
  (put st :entries @[])
  (put st :starts @[])
  (put st :replies @[])
  (put st :follow false)
  # As a conversation opened again: a turn opens at each thing you said.
  (each entry entries
    (when (= (entry :who) :you) (put st :turn-open true))
    (show-entry buf entry))
  (put st :follow follow)
  (def new-at (input-line buf))
  (array/remove (buf :lines) new-at (- (b/line-count buf) new-at))
  (array/concat (buf :lines) typed)
  (def starts (st :starts))
  (b/goto buf
          (cond
            (>= line at) [(+ new-at (- line at)) col]
            (nil? entry-index) [new-at 0]
            # The same line of the same entry (its last, if it got
            # shorter), from the line's start: columns don't carry over
            # between tables.
            (let [start (starts entry-index)
                  # An entry ends before the blank line ahead of the next.
                  last-line (if-let [next (get starts (inc entry-index))] (- next 2) (dec new-at))]
              [(min (+ start (- line (old-starts entry-index))) (max start last-line)) 0]))))

(defn- new-buffer [ed folder &opt id]
  (when-let [old (find |($ :claude) (ed :buffers))] (remove-buffer ed old))
  (def buf (b/new :name "claude" :format :braille :mode :claude))
  (set-major-mode ed buf :claude)
  (put buf :lines @[@[]])
  (put buf :input-start [0 0])
  (put buf :directory folder)
  (put buf :claude @{:id id :folder folder :entries @[] :starts @[] :replies @[] :busy nil :follow true})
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

# ------------------------------------------------------------------
# Asking you before Claude does something
#
# Claude Code asks claude-permit.janet, which it runs as an MCP server
# for the turn; that asks Dot over a socket of its own, a line of JSON
# each way (see claude-permit.janet). Dot asks you, y or n, one question
# at a time, and not while another prompt is open. A question you don't
# answer within claude/permission-timeout is a no.

# The socket, listened on only while a turn may ask: {:server :path}.
(var- permit nil)
(def- asks "Questions waiting to be asked: {:turn :tool :input :reply}." @[])
(var- asking nil)
(def- turns "Each turn that may ask, by its token: {:ed :buf}." @{})
(var- turn-count 0)
# Set below; answering one question moves on to the next.
(var- ask-next nil)

(defn- about
  "What a tool call is, in full, to ask about."
  [name input]
  (def what (or (get input :command) (get input :file_path) (get input :url)
                (get input :pattern) (get input :query) (get input :description)))
  (def one-line (string/join (filter |(not (empty? $)) (string/split "\n" (string (or what "")))) " "))
  (if (empty? one-line) name (string name ": " one-line)))

(defn- answered
  "Give a question its answer, once, and move on to the next."
  [ed a allow &opt why]
  (unless (a :done)
    (put a :done true)
    (when-let [timer (a :timer)] (protect (ev/cancel timer "answered")))
    (ev/give (a :reply) (if allow {:allow true} {:allow false :message (or why "The person using Dot said no.")}))
    (when-let [buf (get-in turns [(a :turn) :buf])]
      (def st (state buf))
      (unless allow (array/push (st :refused) (brief (a :tool) (a :input))))
      (show-entry buf {:who :note :text (string (if allow "allowed: " "refused: ") (brief (a :tool) (a :input)))})))
  (when (= asking a) (set asking nil))
  (post ed (fn [ed] (ask-next ed))))

(set ask-next
  # Ask the next question waiting, if nothing else is being asked.
  (fn [ed]
    (when (and (nil? asking) (not (empty? asks)))
      (if (ed :waiting)
        # Another prompt is open: ask once it's done.
        (ev/spawn (ev/sleep 0.5) (post ed (fn [ed] (ask-next ed))))
        (let [a (first asks)]
          (array/remove asks 0)
          (if (a :done)
            (ask-next ed)
            (do
              (set asking a)
              # A message would hide the question.
              (put ed :message nil)
              (start-command ed
                (fn []
                  (put a :fiber (fiber/current))
                  # spc+123456 cancels the question: that's a no too.
                  (def allow (try (y-or-n? ed (string "claude: allow " (about (a :tool) (a :input)) "?"))
                               ([_] false)))
                  (answered ed a allow))))))))))

(defn- give-up
  "A question unanswered in time, or whose turn is over: a no."
  [ed a why]
  (unless (a :done)
    (when (and (= asking a) (= (get-in ed [:waiting :fiber]) (a :fiber)))
      (put ed :waiting nil))
    (answered ed a false why)
    (message ed (string "claude: " why))))

(defn- answer-permit
  "One question from claude-permit.janet: ask, and send the answer back.
  The turn it names says which editor and conversation it's for; a
  question for no turn of this Dot's is refused."
  [conn]
  (defer (:close conn)
    (def got @"")
    (while (not (string/find "\n" got))
      (def chunk (:read conn 4096))
      (unless chunk (break))
      (buffer/push got chunk))
    (def [ok req] (protect (json/decode got)))
    (def reply (ev/chan 1))
    (def turn (and ok (dictionary? req) (turns (req :turn))))
    (if turn
      (let [ed (turn :ed)
            a @{:turn (req :turn) :tool (get req :tool_name "tool") :input (get req :input {}) :reply reply}
            mins (setting (turn :buf) :claude/permission-timeout)]
        (array/push asks a)
        (post ed (fn [ed] (ask-next ed)))
        # Cancelled once it's answered.
        (put a :timer
             (ev/spawn
               (try (do (ev/sleep (* 60 mins))
                        (post ed (fn [ed] (give-up ed a "no answer in time; refused"))))
                    ([_] nil)))))
      (ev/give reply {:allow false :message "Dot couldn't tell what the question was for."}))
    (def answer (ev/take reply))
    (protect (:write conn (string (json/encode answer) "\n")))))

(defn- permit-socket
  "The socket Dot answers permission questions on, listening if it
  isn't already."
  []
  (unless permit
    (def dir (or (os/getenv "XDG_RUNTIME_DIR") (os/getenv "TMPDIR") "/tmp"))
    (def path (string dir "/dot-claude-" (os/getpid) ".sock"))
    (protect (os/rm path))
    (def server (net/server :unix path answer-permit))
    # Yours alone: a question could come from anyone who can connect.
    (os/chmod path 8r600)
    (set permit {:server server :path path}))
  (permit :path))

(defn- stop-listening []
  (when permit
    (protect (:close (permit :server)))
    (protect (os/rm (permit :path)))
    (set permit nil)))

(defn- permit-args
  "The arguments that have Claude Code ask Dot, for a turn in `buf`."
  [ed buf]
  (++ turn-count)
  (def token (string (os/getpid) "-" turn-count))
  (put turns token {:ed ed :buf buf})
  (put (state buf) :turn token)
  (put (state buf) :refused @[])
  (def config {:mcpServers {:dot {:type "stdio"
                                  :command (or (dyn :executable) "janet")
                                  :args [(string dot-root "/dot/claude-permit.janet")]
                                  :env {:DOT_PERMIT_SOCKET (permit-socket)
                                        :DOT_PERMIT_TURN token}}}})
  ["--mcp-config" (json/encode config) "--permission-prompt-tool" "mcp__dot__permit"])

(defn- end-asking
  "A turn is over: its questions are no longer wanted."
  [ed buf]
  (when-let [token (get (state buf) :turn)]
    (each a (array/slice asks) (when (= (a :turn) token) (give-up ed a "the turn ended; refused")))
    (when (and asking (= (asking :turn) token)) (give-up ed asking "the turn ended; refused"))
    (put turns token nil)
    (put (state buf) :turn nil))
  (when (empty? turns) (stop-listening)))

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
      # What you refused is noted already.
      (def refused (get st :refused @[]))
      (each d (get ev :permission_denials [])
        (def what (brief (get d :tool_name "tool") (get d :tool_input {})))
        (if-let [i (index-of what refused)]
          (array/remove refused i)
          (show-entry buf {:who :note :text (string "not allowed: " what)})))
      (when (and (ev :is_error) (get ev :result))
        (show-entry buf {:who :note :text (string "claude: " (ev :result))})))
    nil))

(defn- finish
  "The program has ended: the turn is over."
  [ed buf status err]
  (def st (state buf))
  (put st :busy nil)
  (end-asking ed buf)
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
  (when (setting buf :claude/ask-permission)
    (array/concat args (permit-args ed buf)))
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

(defn- fenced
  "A file's text in a Markdown code block, fenced with more backticks
  than any run in it."
  [text]
  (var longest 0)
  (var run 0)
  (each c text
    (if (= c (chr "`")) (do (++ run) (set longest (max longest run))) (set run 0)))
  (def fence (string/repeat "`" (max 3 (inc longest))))
  (string fence "\n" text (if (string/has-suffix? "\n" text) "" "\n") fence))

(defn- with-attachments
  "What you said, then each file attached, whole."
  [text attached]
  (string/join
    (array/concat (if (empty? text) @[] @[text])
                  (map |(string "Attached file: " ($ :path) "\n\n" (fenced ($ :text))) attached))
    "\n\n"))

(defcommand claude/send "Send Claude what you've typed, with any files attached." [ed]
  (def buf (chat-buffer ed))
  (def st (state buf))
  (when (st :busy) (error "claude is still answering; spc+m s stops it"))
  (def start (buf :input-start))
  (def end [(dec (b/line-count buf)) (b/line-length buf (dec (b/line-count buf)))])
  # What was typed is braille; Claude gets the print it stands for.
  # Print pasted in (shell output, say) goes as it is.
  (def typed (array/slice (buf :lines) (first start)))
  (def text (string/trim
              (string/join (map |(n/utf8-encode (read-braille buf $)) typed) "\n")))
  (def attached (get st :attachments @[]))
  (when (and (empty? text) (empty? attached)) (error "type something to send first"))
  (b/delete-range buf start end)
  # The conversation shows what you typed, and a note for each file.
  (show-entry buf {:who :you :text (if (empty? text) "(files attached)" text)})
  (each a attached (show-entry buf {:who :note :text (string "attached: " (short-home (a :path)))}))
  (b/goto buf (buf :input-start))
  (start-turn ed buf (with-attachments text attached))
  # Kept if Claude couldn't be started, to go with the next try.
  (put st :attachments @[]))

(defcommand claude/attach
  "Attach a text file to what you send next: it goes to Claude whole,
  after your words. Attaching the same file again replaces it."
  [ed (file :file "attach")]
  (def buf (chat-buffer ed))
  (def st (state buf))
  (def path (absolute file))
  (unless (= :file (os/stat path :mode)) (error (string "no file " (short-home path))))
  (def size (os/stat path :size))
  (def limit (setting buf :claude/attach-limit))
  (when (> size limit)
    (error (string (short-home path) " is " size " bytes; claude/attach-limit is " limit)))
  (def text (string (slurp path)))
  (when (string/find "\0" text) (error (string (short-home path) " isn't text")))
  (def attached (filter |(not= ($ :path) path) (get st :attachments @[])))
  (array/push attached {:path path :text text})
  (put st :attachments attached)
  (message ed (string "attached " (short-home path) "; "
                      (length attached) (if (= 1 (length attached)) " file goes" " files go")
                      " with what you send next")))

(defcommand claude/stop "Stop Claude answering." [ed]
  (def buf (chat-buffer ed))
  (def st (state buf))
  (unless (st :busy) (error "claude isn't answering"))
  (put st :stopped true)
  (stop-program (st :busy)))

(defcommand claude/set-table
  "Show this conversation with another translation table (spc+u first:
  use it for every document and conversation from now on); empty for
  the usual one: your output table, else text mode's own."
  [ed (table-name :table "document table")]
  (def buf (chat-buffer ed))
  (when (ed :arg) (set-global :document/table table-name))
  (set-local buf :document/table table-name)
  (redraw buf)
  (message ed (string "shown with " (document/table-for buf))))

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

(defn- conversation-line
  "How conversation `id` shows in the list; a - marks it for deletion."
  [list-buf id c]
  (def title (string/join (filter |(not (empty? $)) (string/split "\n" (get c :title ""))) " "))
  (string (if (get-in list-buf [:doomed id]) "- " "")
          (if (> (length title) 60) (string (string/slice title 0 60) "...") title)
          ", " (time-text (get c :time 0)) ", in " (short-home (get c :folder ""))))

(defn- open-conversation? [ed id]
  (find |(= id (get-in $ [:claude :id])) (ed :buffers)))

(defn- doom-conversation
  "Mark the conversation at `i` for deletion and move on to the next, or
  unmark it and stay."
  [ed buf id i]
  (unless (buf :doomed) (put buf :doomed @{}))
  (def was (get-in buf [:doomed id]))
  # It would be kept again at the end of its next turn.
  (when (and (not was) (open-conversation? ed id))
    (error "that conversation is open; close it first"))
  (put-in buf [:doomed id] (if was nil true))
  (put-in buf [:lines i] (n/utf8-decode (conversation-line buf id (get (conversations) id {}))))
  (b/goto buf [(if was i (min (inc i) (dec (length (buf :items))))) 0]))

(defn- expunge-conversations
  "Delete Dot's copies of the conversations marked for deletion. Claude
  Code's own records of them aren't touched."
  [ed buf]
  (def ids (filter |(get-in buf [:doomed $]) (buf :items)))
  (when (empty? ids) (error "nothing is marked for deletion"))
  # One may have been opened since it was marked.
  (when (some |(open-conversation? ed $) ids)
    (error "a conversation marked for deletion is open; close it first"))
  (def index (conversations))
  (each id ids
    (def file (transcript-file id))
    (when (os/stat file) (os/rm file))
    (put index id nil))
  (save-index index)
  (put buf :doomed @{})
  # The cursor stays on its conversation, or goes to the next one kept.
  (def here (buf :line))
  (def before (count |(index-of $ ids) (array/slice (buf :items) 0 here)))
  (each id ids (remove-list-item buf (index-of id (buf :items))))
  (if (empty? (buf :items))
    (do (remove-buffer ed buf) (message ed "no conversations left"))
    (b/goto buf [(min (- here before) (dec (length (buf :items)))) 0])))

(defcommand claude/conversations
  "List your conversations with Claude, newest first; return opens one,
  d marks one for deletion (a - at the start of its line shows it), x
  deletes those marked." [ed]
  (commit-composition ed)
  (def index (conversations))
  (def ids (sort-by |(- (get-in index [$ :time] 0)) (keys index)))
  (when (empty? ids) (error "no conversations yet"))
  (list-buffer ed "conversations" ids
               (fn [id] (conversation-line nil id (index id)))
               (fn [ed id] (open-conversation ed id (get-in index [id :folder] (start-folder ed))))
               :keys {(letter "145") (fn [ed id i] (doom-conversation ed (current ed) id i))      # d
                      (letter "1346") (fn [ed id i] (expunge-conversations ed (current ed)))}))   # x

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
            (length (st :replies)) (if (= 1 (length (st :replies))) " answer" " answers")
            (let [n (length (get st :attachments []))]
              (case n 0 "" 1 ", 1 file attached" (string ", " n " files attached"))))))

(defmode claude "A conversation with Claude: what was said, and what you're typing at the end."
  :parent :text :title "Claude"
  :info where
  :settings {:wrap :lines}
  :bindings {[:dots (cells/dots "8")] :claude/send
             (chord "8") :claude/send
             (chord "26") :claude/previous-reply
             (chord "35") :claude/next-reply}
  :mode-keys {"1" :claude/attach                 # a
              "234" :claude/stop                 # s
              "1345" :claude/new                 # n
              "14" :claude/conversations})       # c

# spc+b t o sets the output table elsewhere; here the answers are
# already braille, so it shows the conversation again with the table.
(bind-sequence (mode-keymaps :claude)
               [(chord "12") (letter "2345") (letter "135")]
               :claude/set-table)

(register-application "claude" :claude/open)
