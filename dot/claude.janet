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
# anything else, Dot asks you, y or n (claude/ask-permission?). Dot runs
# it once for each thing you say, without its own screen, and reads
# what it does as a stream of events:
#
#   claude -p --input-format stream-json --output-format stream-json --verbose
#          --permission-mode <mode> [--resume <conversation>]
#          --mcp-config <claude-permit.janet> --permission-prompt-tool mcp__dot__permit
#
# with your words on its input, as a message. Its input stays open until
# it answers, so that what you send while it works, starting /btw, goes
# to it then and is taken into what it's doing; one sent after it has
# answered, as it finishes, starts the next turn. Claude Code keeps each conversation
# itself, so the next turn carries on with --resume and its id.
#
# The buffer is like a story's: the conversation so far, which can only
# be read, and at the end what you are typing. It is a braille buffer.
# Claude answers in Markdown, and each answer is shown as a document is
# (headings, lists, code uncontracted), in the table for documents. What
# you type is braille, read with your input table when you send it.
#
#   return (dot 8 or spc+8)   send what you've typed; on a line naming a
#                             file, open it; while Claude is
#                             answering, start with /btw to add
#                             something as it works
#   spc+e                     a new line in what you're typing
#   spc+35 / spc+26           the next / previous answer
#   spc+m a                   attach a file to what you send next
#   spc+m s                   stop Claude answering
#   spc+m n                   a new conversation
#   spc+m i                   a new incognito conversation, kept by
#                             neither Dot nor Claude Code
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
# An incognito one (spc+m i) it doesn't keep; see Incognito
# conversations, below.

(import spork/path)
(import spork/sh)
(import ./native)
(import ./buffer)
(import ./cells)
(import ./json)
(import ./commands :prefix "")
(import ./document)

(defgroup claude "Talking with Claude." :parent :dot)

(defsetting program "claude"
  "The Claude Code program: a name on your PATH, or a full path."
  :type :string :group :claude)

(defsetting permission-mode "acceptEdits"
  "What Claude may do without asking: acceptEdits lets it change files in
  its folder; plan lets it look and propose but change nothing; dontAsk
  refuses whatever would need asking; auto has a classifier judge each
  action; bypassPermissions allows everything. What the mode doesn't
  allow, Dot asks you about (claude/ask-permission?). See Claude Code's
  permission modes."
  :type :string :group :claude)

(defsetting ask-permission? true
  "Whether Dot asks you, y or n, when Claude wants to do something the
  permission mode doesn't allow. Off, it is refused at once."
  :type :boolean :group :claude)

(defsetting permission-timeout 10
  "Minutes Claude waits for your y or n before taking it as no."
  :type :number :group :claude)

(defsetting allowed-tools ""
  "Tools Claude may use without asking, beyond what the permission mode
  allows, in Claude Code's rule syntax, separated by commas:
  Bash(git *),Bash(make *). Empty for none."
  :type :string :group :claude)

(defsetting model nil
  "The model to ask for (sonnet, opus...); none uses Claude Code's own
  choice."
  :type :string :nullable true :group :claude)

(defsetting folder nil
  "The folder a new conversation works in; none uses the folder of the
  buffer you start it from."
  :type :string :nullable true :group :claude)

(defsetting attach-limit 200000
  "The largest file spc+m a attaches, in bytes: what's attached is sent
  whole, in what you say."
  :type :number :group :claude)

(defsetting your-prefix "⠶⠀"
  "Braille put before what you said, to tell it from what Claude said."
  :type :string :group :claude)

(defsetting note-prefix "⠒⠀"
  "Braille put before a note of something Claude did or couldn't do."
  :type :string :group :claude)

# ------------------------------------------------------------------
# Conversations kept
#
# ~/.dot.d/claude/conversations.jdn lists them: id -> {:title :folder
# :time}. <id>.md holds what was said, each part after a line saying
# whose it is.

(defn- store-dir [] (string (paths/dot-home) "/claude"))
(defn- index-file [] (string (store-dir) "/conversations.jdn"))
(defn- transcript-file [id] (string (store-dir) "/" id ".md"))

(defn conversation-index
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
    (def index (conversation-index))
    (put index id {:title (get (find |(= ($ :who) :you) (st :entries)) :text "")
                   :name (or (get-in index [id :name]) (st :name))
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
# Incognito conversations
#
# Dot keeps no copy of one, and Claude Code's own record of it (the
# conversation, under ~/.claude, or $CLAUDE_CONFIG_DIR) is erased when
# its buffer closes or Dot quits. Until then Claude Code needs it, to
# carry on from one turn to the next. Its id goes in
# ~/.dot.d/claude/incognito.jdn, and nothing else of it, so that one Dot
# couldn't erase (Dot was killed, say) is erased the next time a
# conversation starts.

(defn- pending-file [] (string (store-dir) "/incognito.jdn"))

(defn- pending []
  (def [ok v] (protect (parse (slurp (pending-file)))))
  (if (and ok (indexed? v)) (array ;v) @[]))

(defn- save-pending [ids]
  (sh/create-dirs (store-dir))
  (if (empty? ids)
    (when (os/stat (pending-file)) (os/rm (pending-file)))
    (spit (pending-file) (string/format "%j\n" ids))))

(defn- claude-home []
  (def given (os/getenv "CLAUDE_CONFIG_DIR"))
  (if (and given (not (empty? given))) given (string (os/getenv "HOME") "/.claude")))

(defn- erase-record
  "Erase what Claude Code keeps of conversation `id`, and forget it was
  incognito."
  [id]
  # Only an id as Claude Code makes them, so a path can't be made of it.
  (when (peg/match ~(* (some (+ :w "-")) -1) id)
    (def home (claude-home))
    (defn gone [p] (protect (sh/rm p)))
    (defn listing [dir] (let [[ok names] (protect (os/dir dir))] (if ok names [])))
    (each project (listing (string home "/projects"))
      (def dir (string home "/projects/" project))
      (gone (string dir "/" id ".jsonl"))
      (gone (string dir "/" id)))
    (each place ["session-env" "file-history"] (gone (string home "/" place "/" id)))
    (each f (listing (string home "/todos"))
      (when (string/has-prefix? id f) (gone (string home "/todos/" f)))))
  (save-pending (filter |(not= id $) (pending))))

(defn- note-incognito [id]
  (def ids (pending))
  (unless (index-of id ids) (save-pending (array/push ids id))))

# ------------------------------------------------------------------
# The buffer

(defn- state [buf] (buf :claude))

(defn- chat-buffer []
  (def buf (buffer/current))
  (unless (state buf) (error "this isn't a conversation with Claude"))
  buf)

(defn- cells-of
  "Braille code points for print `text`, in the documents' table."
  [buf text]
  (native/utf8-decode (get (native/louis-translate (document/table-for buf) text) :braille "")))

# ------------------------------------------------------------------
# Files spoken of
#
# Where an answer names a file or folder that's there, the line it's on
# remembers it, and return on the line opens it. Files Claude has for
# you are put in a folder of their own, claude/files in your Dot folder,
# and offered to you when the turn ends.

(defn- outbox [] (string (store-dir) "/files"))

(defn- named-file
  "The file or folder `text` names, {:path :line}, if it's there: whole,
  from the home folder (~/), or within the conversation's folder; :line
  is the number after a colon at its end."
  [buf text]
  (def text (string/trim text))
  (defn there [t]
    (def p (cond (or (= t "~") (string/has-prefix? "~/" t)) (paths/expand-home t)
                 (string/has-prefix? "/" t) t
                 (string (get-in buf [:claude :folder] (os/cwd)) "/" t)))
    (def mode (os/stat p :mode))
    (when (or (= mode :file) (= mode :directory)) p))
  (unless (or (empty? text) (> (length text) 1000) (string/find "\n" text) (string/find "\0" text)
              # A word alone is a word, even if a folder has its name.
              (not (or (string/find "/" text) (string/find "." text)))
              (index-of text ["/" "." ".."]))
    (if-let [p (there text)]
      {:path p}
      (when-let [[t line] (peg/match ~(* (<- (some (if-not (* ":" (some (range "09")) -1) 1)))
                                         ":" (number (some (range "09"))) -1) text)
                 p (there t)]
        {:path p :line line}))))

(defn- link-files
  "A document with each file it names made a link to it, so that where
  it's shown is known. `found` collects them; a link's address is its
  place there."
  [buf tree found]
  (defn link [el file]
    (array/push found file)
    {:t "Link" :c [["" [] []] [el] [(string "dot-file:" (dec (length found))) ""]]})
  (defn walk [v]
    (cond
      (indexed? v) (map walk v)
      (dictionary? v)
      (case (v :t)
        "Code" (if-let [f (named-file buf (get-in v [:c 1]))] (link v f) v)
        "Str" (let [s (v :c)
                    bare (string/trimr s ".,;:!?)")]
                (if-let [f (and (or (string/has-prefix? "~/" s) (string/has-prefix? "/" s))
                                (or (named-file buf s) (named-file buf bare)))]
                  (link v f)
                  v))
        "Link" (if-let [f (named-file buf (get-in v [:c 2 0] ""))]
                 (do (array/push found f)
                     {:t "Link" :c [(get-in v [:c 0]) (get-in v [:c 1])
                                    [(string "dot-file:" (dec (length found))) ""]]})
                 v)
        "CodeBlock" v
        (if (v :c) (merge v {:c (walk (v :c))}) v))
      v))
  (merge tree {:blocks (walk (get tree :blocks []))}))

(defn- code-lines
  "The lines of a document's code blocks, in the order they're shown."
  [tree]
  (def out @[])
  (defn walk [v]
    (cond
      (indexed? v) (each e v (walk e))
      (dictionary? v) (case (v :t)
                        "CodeBlock" (array/concat out (string/split "\n" (get-in v [:c 1])))
                        # A table's cells are shown in lines of its own.
                        "Table" nil
                        (walk (v :c)))))
  (walk (get tree :blocks []))
  out)

(defn- files-shown
  "Where a document as rendered names files: [{:line :from :to :path}]."
  [buf tree shown found]
  (def out @[])
  (each s (shown :spans)
    (when-let [i (peg/match '(* "dot-file:" (number :d+) -1) (get-in s [:link :url] ""))]
      (array/push out (merge (in found (first i)) {:line nil :row (s :line) :from (s :from) :to (s :to)
                                                   :goto (get (in found (first i)) :line)}))))
  # Each line of a code block that is nothing but a file's name.
  (def texts (code-lines tree))
  (def rows (filter |(= :code (get-in shown [:meta $ :kind])) (range (length (shown :lines)))))
  (when (= (length texts) (length rows))
    (eachp [i row] rows
      (when-let [f (named-file buf (in texts i))]
        (array/push out {:path (f :path) :goto (f :line) :row row
                         :from 0 :to (length (in (shown :lines) row))}))))
  out)

(var- showing 0)

(defn- markdown-shown
  "Markdown shown as a document is: {:lines :files}, the lines of braille
  and where they name files."
  [buf text]
  # A file of its own: another entry may be being read in the background.
  (++ showing)
  (def tmp (string (store-dir) "/showing-" (os/getpid) "-" showing ".md"))
  (sh/create-dirs (store-dir))
  (spit tmp text)
  (def found @[])
  (def [ok res]
    (protect
      (let [tree (document/read buf tmp)
            shown (document/render buf (link-files buf tree found))]
        {:lines (shown :lines) :files (files-shown buf tree shown found)
         # What print each line's cells came from, for describe-char.
         :sources (seq [[row ss] :pairs (or (shown :sources) {}) s :in ss] (merge s {:row row}))})))
  (protect (os/rm tmp))
  (if ok
    res
    # Without pandoc, the words as they are.
    {:lines (map |(cells-of buf $) (string/split "\n" text)) :files []}))

(defn- prefixed [buf prefix-setting lines]
  (def prefix (native/utf8-decode (settings/setting buf prefix-setting)))
  (if (empty? lines)
    @[(array ;prefix)]
    (array/concat @[(array/concat (array ;prefix) (first lines))] (array/slice lines 1))))

(defn- entry-shown
  "What an entry of the conversation shows as: {:lines :files}."
  [buf entry]
  (defn with-prefix [setting-name {:lines lines :files files :sources sources}]
    (def by (length (native/utf8-decode (settings/setting buf setting-name))))
    (defn shift [xs] (map |(if (= 0 ($ :row)) (merge $ {:from (+ by ($ :from)) :to (+ by ($ :to))}) $) (or xs [])))
    {:lines (prefixed buf setting-name lines)
     :files (shift files)
     :sources (shift sources)})
  (case (entry :who)
    :you (with-prefix :claude/your-prefix (markdown-shown buf (entry :text)))
    # A note's file is what follows its first colon.
    :note (let [text (entry :text)
                cells (cells-of buf text)
                at (string/find ": " text)
                f (when at (named-file buf (string/slice text (+ 2 at))))]
            (with-prefix :claude/note-prefix
                         {:lines @[cells]
                          :files (if f [{:path (f :path) :goto (f :line) :row 0 :from 0 :to (length cells)}] [])}))
    (markdown-shown buf (entry :text))))

(defn- input-line [buf] (first (buf :input-start)))

(defn- typing? [buf]
  (some |(not (empty? $)) (array/slice (buf :lines) (input-line buf))))

(defn- show-entry
  "Add an entry to the conversation, above what is being typed. Returns
  the line it starts on. `ready` is how it shows, if that's known."
  [buf entry &opt ready]
  (def st (state buf))
  (array/push (st :entries) entry)
  (def at (input-line buf))
  # A blank line between entries, but not before the first.
  (def {:lines shown :files files :sources sources} (or ready (entry-shown buf entry)))
  (def lines (array/concat (if (> at 0) @[@[]] @[]) shown))
  (array/insert (buf :lines) at ;lines)
  (put buf :input-start [(+ at (length lines)) 0])
  (when (>= (buf :line) at) (put buf :line (+ (buf :line) (length lines))))
  (buffer/forget-undo buf)
  (def start (+ at (if (> at 0) 1 0)))
  (unless (st :starts) (put st :starts @[]))
  (array/push (st :starts) start)
  (unless (st :files) (put st :files @[]))
  (each f files (array/push (st :files) (merge f {:row (+ start (f :row))})))
  (unless (st :sources) (put st :sources @{}))
  (each s (or sources [])
    (def row (+ start (s :row)))
    (unless (get-in st [:sources row]) (put-in st [:sources row] @[]))
    (array/push (get-in st [:sources row]) s))
  # A turn's first words from Claude are where spc+35 and spc+26 stop.
  (when (and (= (entry :who) :claude) (st :turn-open))
    (put st :turn-open false)
    (array/push (st :replies) start)
    # Reading begins there, unless you are in the middle of something.
    (when (and (st :follow) (not (typing? buf)) (>= (buf :line) (input-line buf)))
      (buffer/goto buf [start 0])))
  start)

(defn- redraw
  "Show the whole conversation again, as the settings are now (after a
  change of table). What you're typing, and where you are, are kept.
  `ready` is how each entry shows, as far as that's known."
  [buf &opt ready]
  (def st (state buf))
  (def at (input-line buf))
  (def typed (array/slice (buf :lines) at))
  # Where the cursor is: in what you're typing, or a line of an entry.
  (def [line col] [(buf :line) (buf :col)])
  (def entries (st :entries))
  # Only the last of a long conversation may be showing so far.
  (def old-starts (get st :starts @[]))
  (def unshown (- (length entries) (length old-starts)))
  (def in-entry (when (< line at)
                  (find-index |(<= $ line) (reverse old-starts))))
  (def entry-index (when in-entry (- (length old-starts) 1 in-entry)))
  (def turn-open (st :turn-open))
  (def follow (st :follow))
  (put buf :lines @[@[]])
  (put buf :input-start [0 0])
  (put buf :line 0)
  (put buf :col 0)
  (put st :entries @[])
  (put st :starts @[])
  (put st :files @[])
  (put st :sources @{})
  (put st :replies @[])
  (put st :follow false)
  # As a conversation opened again: a turn opens at each thing you said.
  (eachp [i entry] entries
    (when (= (entry :who) :you) (put st :turn-open true))
    (show-entry buf entry (get ready i)))
  # An answer may be on its way.
  (put st :turn-open (and (st :busy) turn-open))
  (put st :follow follow)
  (def new-at (input-line buf))
  (array/remove (buf :lines) new-at (- (buffer/line-count buf) new-at))
  (array/concat (buf :lines) typed)
  (def starts (st :starts))
  (buffer/goto buf
          (cond
            (>= line at) [(+ new-at (- line at)) col]
            (nil? entry-index) [new-at 0]
            # The same line of the same entry (its last, if it got
            # shorter), from the line's start: columns don't carry over
            # between tables.
            (let [old-start (old-starts entry-index)
                  entry-index (+ entry-index unshown)
                  start (starts entry-index)
                  # An entry ends before the blank line ahead of the next.
                  last-line (if-let [next (get starts (inc entry-index))] (- next 2) (dec new-at))]
              [(min (+ start (- line old-start)) (max start last-line)) 0]))))

(def- at-once 40)

(defn- redraw-soon
  "Show the whole conversation again without holding anything up: how
  each entry shows is worked out between your keys, and the buffer
  changes when all are done. Then `done` is called. A later call puts an
  earlier one off. Without an event loop, or with little to do, at once."
  [buf done]
  (def ed (editor))
  (def st (state buf))
  (def job @{})
  (put st :redrawing job)
  (defn finish [ready]
    (when (and (not (buf :closed)) (= job (st :redrawing)))
      (put st :redrawing nil)
      (redraw buf ready)
      (done)))
  (if (or (nil? (ed :channel)) (<= (length (st :entries)) at-once))
    (finish nil)
    (do
      (put job :percent 0)
      (ev/spawn
        (def ready @[])
        (def [ok err]
          (protect
            # Entries that come meanwhile are done too.
            (while (and (< (length ready) (length (st :entries)))
                        (= job (st :redrawing)) (not (buf :closed)))
              (array/push ready (entry-shown buf (in (st :entries) (length ready))))
              (put job :percent (math/floor (* 100 (/ (length ready) (length (st :entries))))))
              # Keys come first.
              (ev/sleep 0.005))))
        (editor/post (fn []
                   (if ok
                     (finish ready)
                     (do (when (= job (st :redrawing)) (put st :redrawing nil))
                         (error-message (string "couldn't show the conversation again: " err))))))))))

(defn- new-buffer [folder &opt id incognito]
  (when-let [old (find |($ :claude) (editor/buffers))] (buffer/remove old))
  # No other conversation is open now, so any incognito one left is done
  # with, save one still stopping, which erases its own when it has.
  (each left (pending) (erase-record left))
  (def buf (buffer/make :name (if incognito "claude incognito" "claude") :format :braille :mode :claude))
  (modes/set-major buf :claude)
  (put buf :lines @[@[]])
  (put buf :input-start [0 0])
  (put buf :directory folder)
  (put buf :print-at (fn [buf l c] (document/source-at (get-in buf [:claude :sources l]) c)))
  (put buf :claude @{:id id :folder folder :entries @[] :starts @[] :replies @[] :busy nil :follow true
                     :incognito incognito})
  (put buf :on-close (fn []
                       (put buf :closed true)
                       (def st (buf :claude))
                       (if-let [p (st :busy)]
                         (program/stop p)
                         # One still answering is erased when it has stopped.
                         (when (and (st :incognito) (st :id)) (erase-record (st :id))))))
  (buffer/add buf)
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
  [a allow &opt why]
  (unless (a :done)
    (put a :done true)
    (when-let [timer (a :timer)] (protect (ev/cancel timer "answered")))
    (ev/give (a :reply) (if allow {:allow true} {:allow false :message (or why "The person using Dot said no.")}))
    (when-let [buf (get-in turns [(a :turn) :buf])]
      (def st (state buf))
      (unless allow (array/push (st :refused) (brief (a :tool) (a :input))))
      (show-entry buf {:who :note :text (string (if allow "allowed: " "refused: ") (brief (a :tool) (a :input)))})))
  (when (= asking a) (set asking nil))
  (editor/post (fn [] (ask-next))))

(set ask-next
  # Ask the next question waiting, if nothing else is being asked.
  (fn []
    (def ed (editor))
    (when (and (nil? asking) (not (empty? asks)))
      (if (editor/waiting)
        # Another prompt is open: ask once it's done.
        (ev/spawn (ev/sleep 0.5) (editor/post (fn [] (ask-next))))
        (let [a (first asks)]
          (array/remove asks 0)
          (if (a :done)
            (ask-next)
            (do
              (set asking a)
              # A message would hide the question.
              (put ed :message nil)
              (command/start
                (fn []
                  (put a :fiber (fiber/current))
                  # spc+123456 cancels the question: that's a no too.
                  (def allow (try (prompts/y-or-n? (string "claude: allow " (about (a :tool) (a :input)) "?"))
                               ([_] false)))
                  (answered a allow))))))))))

(defn- give-up
  "A question unanswered in time, or whose turn is over: a no."
  [a why]
  (def ed (editor))
  (unless (a :done)
    (when (and (= asking a) (= (get-in ed [:waiting :fiber]) (a :fiber)))
      (put ed :waiting nil))
    (answered a false why)
    (message (string "claude: " why))))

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
            mins (settings/setting (turn :buf) :claude/permission-timeout)]
        (array/push asks a)
        (editor/post (fn [] (ask-next)))
        # Cancelled once it's answered.
        (put a :timer
             (ev/spawn
               (try (do (ev/sleep (* 60 mins))
                        (editor/post (fn [] (give-up a "no answer in time; refused"))))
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
  [buf]
  (def ed (editor))
  (++ turn-count)
  (def token (string (os/getpid) "-" turn-count))
  (put turns token {:ed ed :buf buf})
  (put (state buf) :turn token)
  (put (state buf) :refused @[])
  (def [command & args] (paths/janet-command (string paths/dot-root "/dot/claude-permit.janet")))
  (def config {:mcpServers {:dot {:type "stdio"
                                  :command command
                                  :args args
                                  :env {:DOT_PERMIT_SOCKET (permit-socket)
                                        :DOT_PERMIT_TURN token}}}})
  ["--mcp-config" (json/encode config) "--permission-prompt-tool" "mcp__dot__permit"])

(defn- end-asking
  "A turn is over: its questions are no longer wanted."
  [buf]
  (when-let [token (get (state buf) :turn)]
    (each a (array/slice asks) (when (= (a :turn) token) (give-up a "the turn ended; refused")))
    (when (and asking (= (asking :turn) token)) (give-up asking "the turn ended; refused"))
    (put turns token nil)
    (put (state buf) :turn nil))
  (when (empty? turns) (stop-listening)))

(defn- say-to
  "Write `text` to Claude as a message, while its input is open."
  [buf text]
  (when-let [in (get (state buf) :input)]
    (def line (string (json/encode {:type "user" :message {:role "user" :content text}}) "\n"))
    (ev/spawn (protect (:write in line)))))

(defn- close-input
  "Claude has answered: nothing more goes to it this turn, so it ends."
  [buf]
  (def st (state buf))
  (when-let [in (st :input)]
    (put st :input nil)
    (ev/spawn (protect (:close in)))))

(defn- handle
  "Act on one event from Claude Code."
  [buf ev]
  (def st (state buf))
  (case (ev :type)
    "system"
    (case (ev :subtype)
      "init" (when-let [id (ev :session_id)]
               (put st :id id)
               (when (st :incognito) (note-incognito id)))
      "api_retry" (message (string "claude: waiting to try again (attempt " (get ev :attempt "?") ")"))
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
      (close-input buf)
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

# What Claude is told, so that a file you ask for reaches you. Claude
# Code keeps what a conversation was first told, so one begun before this
# isn't told it until it's next compacted.
(defn- told []
  (string "You are being used from Dot, a braille editor. To give the user a file (one they asked you to fetch, "
          "make or export, rather than one that belongs in the project), put it, under the name it should have, "
          "in the folder " (outbox) " and not in their home folder. When your turn ends Dot asks the user whether "
          "and where to save it. Whenever you mention a file, give its path in backticks, whole or starting with ~/ "
          "if it's outside the working folder: the user can press return on that line to open it."))

(def- told-incognito
  (string "This conversation is incognito: the user wants nothing of it kept. Dot keeps no copy, and Claude "
          "Code's record of it is erased when it ends. Don't save anything from it to memory, and don't write "
          "what is said in it to files, unless the user asks you to."))

(defn- outbox-files
  "The plain files in the folder for what Claude gives you, name -> when
  last changed and how big. Links aren't followed."
  []
  (def dir (outbox))
  (tabseq [f :in (if (= :directory (os/stat dir :mode)) (os/dir dir) [])
           :let [st (os/lstat (string dir "/" f))]
           :when (and st (= :file (st :mode)))]
    f [(st :modified) (st :size)]))

(defn- printable [text] (string/from-bytes ;(map |(if (or (< $ 32) (= $ 127)) 32 $) (string/bytes text))))

(defn- free-path
  "`path`, or, if something has that name, the same with a number."
  [p]
  (var out p)
  (def ext (path/ext p))
  (def base (if (and ext (not (empty? ext))) (string/slice p 0 (- (length p) (length ext))) p))
  (var k 2)
  (while (os/lstat out) (set out (string base " " k (or ext ""))) (++ k))
  out)

(defn- save-given
  "Ask where to save file `name` of those Claude has given you, and move
  it there."
  [buf name]
  (def from (string (outbox) "/" name))
  (unless (= :file (os/lstat from :mode)) (error (string (printable name) " isn't there any more")))
  (def start (paths/short-home (free-path (string (os/getenv "HOME") "/" name))))
  (def typed (paths/typed (prompts/read-field "save as:" :tables (settings/current :code-table) :initial start
                                     :completer paths/completer :history :file)))
  (def to (paths/absolute (if (or (empty? typed) (string/has-suffix? "/" typed) (= :directory (os/stat typed :mode)))
                      (string (if (empty? typed) (os/getenv "HOME") (string/trimr typed "/")) "/" name)
                      typed)))
  (when (= :directory (os/stat to :mode)) (error (string (paths/short-home to) " is a folder")))
  (unless (= :directory (os/stat (path/dirname to) :mode))
    (error (string "no folder " (paths/short-home (path/dirname to)))))
  (when (and (os/lstat to) (not (prompts/y-or-n? (string (paths/short-home to) " is there; replace it?")))) (command/abandon))
  # Not a plain rename: it may be going to another disk.
  (def r (program/result ["mv" "-f" "--" from to]))
  (unless (= 0 (r :status)) (error (string "couldn't save it: " (string/trim (r :err)))))
  (unless (buf :closed)
    (show-entry buf {:who :note :text (string "saved: " (paths/short-home to))})
    (save-transcript (state buf)))
  (message (string "saved " (paths/short-home to))))

(var- offer-files nil)
(set offer-files
  # Ask about each file given, once nothing else is being asked; not if
  # you're in the middle of typing, when a letter would be an answer.
  (fn [buf names]
    (def ed (editor))
    (cond
      (or (buf :closed) (empty? names)) nil
      (editor/waiting) (ev/spawn (ev/sleep 0.5) (editor/post (fn [] (offer-files buf names))))
      (or (not (empty? ((buffer/current) :composition))) (ed :prefix) (and (= buf (buffer/current)) (typing? buf)))
      (message "claude has a file for you; return on its line saves it")
      (do
        (put ed :message nil)
        (command/start
          (fn []
            (each name names
              (def [ok err]
                (protect (when (prompts/y-or-n? (string "save " (printable name) "?")) (save-given buf name))))
              (unless (or ok (= err :cancelled)) (error-message (string err))))))))))

(defn- files-given
  "A turn is over: note the files it left for you, and ask about them."
  [buf]
  (def st (state buf))
  (def before (get st :outbox @{}))
  (def now (outbox-files))
  (def names (sort (filter |(not (deep= (now $) (before $))) (keys now))))
  (put st :outbox now)
  (each name names
    (show-entry buf {:who :note :text (string "for you: " (paths/short-home (string (outbox) "/" name)))}))
  names)

# Set below: finish starts the next turn for what you said too late.
(var- next-turn nil)

(defn- finish
  "The program has ended: the turn is over."
  [buf status err]
  (def st (state buf))
  (put st :busy nil)
  (close-input buf)
  (end-asking buf)
  (cond
    (st :stopped) (show-entry buf {:who :note :text "stopped"})
    (not (st :answered))
    (show-entry buf {:who :note
                     :text (string "claude stopped without answering"
                                   (let [said (last (filter |(not (empty? $)) (string/split "\n" (string/trim err))))]
                                     (if said (string ": " said) ""))
                                   (if (= status 127) "; is Claude Code installed? See Claude in the manual" ""))}))
  (def given (files-given buf))
  (unless (st :incognito) (save-transcript st))
  (if (= buf (buffer/current))
    (message (if (st :stopped) "stopped" "claude has answered"))
    (message "claude has answered; it's in the claude buffer"))
  (offer-files buf given)
  # What you said by the way after it had answered goes now.
  (when-let [later (st :later)]
    (put st :later nil)
    (next-turn buf later)))

(defn- start-turn
  "Send `text` to Claude and follow what it does."
  [buf text]
  (def st (state buf))
  (def prog (or (program/which (settings/setting buf :claude/program))
                (error (string "can't find " (settings/setting buf :claude/program)
                               "; Claude Code needs installing (see Claude in the manual)"))))
  (def allowed (string/trim (settings/setting buf :claude/allowed-tools)))
  (def args @[prog "-p" "--input-format" "stream-json" "--output-format" "stream-json" "--verbose"
              "--permission-mode" (settings/setting buf :claude/permission-mode)])
  (when (st :id) (array/concat args ["--resume" (st :id)]))
  (unless (empty? allowed) (array/concat args ["--allowedTools" allowed]))
  (when-let [m (settings/setting buf :claude/model)] (array/concat args ["--model" m]))
  (sh/create-dirs (outbox))
  (put st :outbox (outbox-files))
  (array/concat args ["--add-dir" (outbox) "--append-system-prompt"
                      (if (st :incognito) (string (told) "\n\n" told-incognito) (told))])
  (when (st :incognito)
    (array/concat args ["--settings" (json/encode {:autoMemoryEnabled false})]))
  (when (settings/setting buf :claude/ask-permission?)
    (array/concat args (permit-args buf)))
  (def proc (program/spawn args :in :pipe :dir (st :folder)))
  (put st :busy proc)
  (put st :answered false)
  (put st :stopped false)
  (put st :turn-open true)
  (put st :follow true)
  # Its input stays open until it answers, for anything you add by the
  # way (/btw) while it works.
  (put st :input (proc :in))
  (say-to buf text)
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
          (editor/post (fn [] (unless (buf :closed) (handle buf ev)))))))
    (while true
      (def chunk (ev/read (proc :out) 65536))
      (unless chunk (break))
      (buffer/push pending chunk)
      (take-lines))
    (buffer/push pending "\n")
    (take-lines)
    (def status (os/proc-wait proc))
    (put st :ended proc)
    (editor/post (fn []
               (if (buf :closed)
                 (when (and (st :incognito) (st :id)) (erase-record (st :id)))
                 (finish buf status (string err)))))))

(set next-turn start-turn)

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

# Something said by the way: /btw, or /btward, as G3M reads it without
# a letter sign. What follows is the message.
(def- by-the-way (peg/compile ~(* "/btw" (? "ard") (+ (set " \t\n") -1) (any (set " \t\n")) (<- (any 1)))))

(defcommand send
  "Send Claude what you've typed, with any files attached. While it's
  answering, start with /btw to say something it takes in as it works."
  []
  (def buf (chat-buffer))
  (def st (state buf))
  (def start (buf :input-start))
  (def end [(dec (buffer/line-count buf)) (buffer/line-length buf (dec (buffer/line-count buf)))])
  # What was typed is braille; Claude gets the print it stands for.
  # Print pasted in (shell output, say) goes as it is.
  (def typed (array/slice (buf :lines) (first start)))
  (def text (string/trim
              (string/join (map |(native/utf8-encode (editing/read-braille buf $)) typed) "\n")))
  (def attached (get st :attachments @[]))
  (when (and (empty? text) (empty? attached)) (error "type something to send first"))
  (def aside (when-let [m (peg/match by-the-way text)] (first m)))
  (when (st :busy)
    (unless aside (error "claude is still answering; start with /btw to add something, or spc+m s stops it"))
    (when (and (empty? aside) (empty? attached)) (error "type something after /btw")))
  (buffer/delete-range buf start end)
  # The conversation shows what you typed, and a note for each file.
  (show-entry buf {:who :you :text (if (empty? text) "(files attached)" text)})
  (each a attached (show-entry buf {:who :note :text (string "attached: " (paths/short-home (a :path)))}))
  (buffer/goto buf (buf :input-start))
  (def message-text (with-attachments (or aside text) attached))
  (cond
    (not (st :busy)) (start-turn buf message-text)
    (st :input) (say-to buf message-text)
    # It has answered and is finishing: this starts the next turn.
    (put st :later (if (st :later) (string (st :later) "\n\n" message-text) message-text)))
  # Kept if Claude couldn't be started, to go with the next try.
  (put st :attachments @[]))

(defn- open-named [buf file]
  (def p (file :path))
  (unless (os/stat p) (error (string (paths/short-home p) " isn't there any more")))
  (def given (and (= (path/dirname p) (path/dirname (string (outbox) "/x")))
                  (= :file (os/lstat p :mode))))
  # One of those Claude has given you is still to be saved.
  (def what (if given (prompts/choose (printable (path/basename p)) [:save :open]) :open))
  (if (= what :save)
    (save-given buf (path/basename p))
    (do (buffer/visit p)
        (when-let [l (file :goto)]
          (buffer/goto (buffer/current) [(max 0 (min (dec l) (dec (buffer/line-count (buffer/current))))) 0])))))

(defcommand enter
  "On a line of the conversation that names a file or folder, open it (or
  save it, if it's one Claude has for you); anywhere else, send what
  you've typed." []
  (def buf (chat-buffer))
  (def [l col] (buffer/point buf))
  (def files (if (< l (input-line buf))
               (filter |(= l ($ :row)) (get (state buf) :files []))
               []))
  (def here (find |(and (<= ($ :from) col) (< col ($ :to))) files))
  (def paths (distinct (map |($ :path) files)))
  (cond
    (empty? files) (call-command :claude/send)
    (and here (> col 0)) (open-named buf here)
    (= 1 (length paths)) (open-named buf (first files))
    (open-named buf
                (let [p (prompts/choose "open" (map |{:text (paths/short-home $) :value $} paths))]
                  (find |(= p ($ :path)) files)))))

(defcommand attach
  "Attach a text file to what you send next: it goes to Claude whole,
  after your words. Attaching the same file again replaces it."
  [(file :file "attach")]
  (def buf (chat-buffer))
  (def st (state buf))
  (def path (paths/absolute file))
  (unless (= :file (os/stat path :mode)) (error (string "no file " (paths/short-home path))))
  (def size (os/stat path :size))
  (def limit (settings/setting buf :claude/attach-limit))
  (when (> size limit)
    (error (string (paths/short-home path) " is " size " bytes; claude/attach-limit is " limit)))
  (def text (string (slurp path)))
  (when (string/find "\0" text) (error (string (paths/short-home path) " isn't text")))
  (def attached (filter |(not= ($ :path) path) (get st :attachments @[])))
  (array/push attached {:path path :text text})
  (put st :attachments attached)
  (message (string "attached " (paths/short-home path) "; "
                   (length attached) (if (= 1 (length attached)) " file goes" " files go")
                   " with what you send next")))

(defcommand stop "Stop Claude answering." []
  (def buf (chat-buffer))
  (def st (state buf))
  (unless (st :busy) (error "claude isn't answering"))
  (put st :stopped true)
  (program/stop (st :busy)))

(defcommand set-table
  "Show this conversation with another translation table (spc+u first:
  use it for every document and conversation from now on); empty for
  the usual one: your output table, else text mode's own."
  [(table-name :table "document table")]
  (def ed (editor))
  (def buf (chat-buffer))
  (when (editor/argument) (settings/set-global :document/table table-name))
  (settings/set-local buf :document/table table-name)
  (def later (and (ed :channel) (> (length (get-in buf [:claude :entries])) at-once)))
  (when later
    (message "this will take a while; carry on, and it will change when it's ready"))
  (redraw-soon buf
    (fn []
      (def said (string "shown with " (document/table-for buf)))
      # You may be somewhere else by now, or in the middle of typing.
      (when (or (not later) (and (= buf (buffer/current)) (empty? (buf :composition)) (not (editor/waiting))))
        (message said)))))

# ------------------------------------------------------------------
# Conversations

(defn- start-folder []
  (def given (settings/setting (buffer/current) :claude/folder))
  (paths/absolute (if (and given (not (empty? given))) given (buffer/folder (buffer/current)))))

(defn- open-conversation
  "Show conversation `id` again, with what was said before."
  [id folder]
  (def ed (editor))
  (def buf (new-buffer folder id))
  (def st (state buf))
  (put st :follow false)
  # The last of it now; the rest of a long one while you read.
  (def entries (array ;(read-transcript id)))
  (def from (if (ed :channel) (max 0 (- (length entries) at-once)) 0))
  (each entry (array/slice entries from)
    (when (= (entry :who) :you) (put st :turn-open true))
    (show-entry buf entry))
  (put st :turn-open false)
  (put st :entries entries)
  (buffer/goto buf (buf :input-start))
  (when (> from 0) (redraw-soon buf (fn [])))
  buf)

(defcommand new
  "Start a new conversation with Claude, working in this buffer's folder
  (or the claude/folder setting's)." []
  (editor/commit-composition)
  (def folder (start-folder))
  (new-buffer folder)
  (message (string "a new conversation, working in " (paths/short-home folder))))

(defcommand incognito
  "Start an incognito conversation with Claude, working where claude/new
  would: Dot keeps no copy of it, and Claude Code's own record of it is
  erased when you close it, start another, or quit. Claude is told not
  to remember anything from it." []
  (editor/commit-composition)
  (def folder (start-folder))
  (new-buffer folder nil true)
  (message (string "incognito, working in " (paths/short-home folder))))

(defcommand open
  "Talk with Claude: the conversation that is open, else the last one
  you had, else a new one." []
  (editor/commit-composition)
  (if-let [buf (find |($ :claude) (editor/buffers))]
    (buffer/show buf)
    (let [index (conversation-index)
          latest (first (sort-by |(- (get-in index [$ :time] 0)) (keys index)))]
      (if latest
        (do (open-conversation latest (get-in index [latest :folder] (start-folder)))
            (message "your last conversation; spc+m n starts a new one"))
        (call-command :claude/new)))))

(defn- conversation-line
  "How conversation `id` shows in the list; a - marks it for deletion."
  [list-buf id c]
  (def title (or (get c :name)
                 (string/join (filter |(not (empty? $)) (string/split "\n" (get c :title ""))) " ")))
  (string (if (get-in list-buf [:doomed id]) "- " "")
          (if (> (length title) 60) (string (string/slice title 0 60) "...") title)
          ", " (editor/time-text (get c :time 0)) ", in " (paths/short-home (get c :folder ""))))

(defn- open-conversation? [id]
  (find |(= id (get-in $ [:claude :id])) (editor/buffers)))

(defn- doom-conversation
  "Mark the conversation at `i` for deletion and move on to the next, or
  unmark it and stay."
  [buf id i]
  (unless (buf :doomed) (put buf :doomed @{}))
  (def was (get-in buf [:doomed id]))
  # It would be kept again at the end of its next turn.
  (when (and (not was) (open-conversation? id))
    (error "that conversation is open; close it first"))
  (put-in buf [:doomed id] (if was nil true))
  (put-in buf [:lines i] (native/utf8-decode (conversation-line buf id (get (conversation-index) id {}))))
  (buffer/goto buf [(if was i (min (inc i) (dec (length (buf :items))))) 0]))

(defn- expunge-conversations
  "Delete Dot's copies of the conversations marked for deletion. Claude
  Code's own records of them aren't touched."
  [buf]
  (def ids (filter |(get-in buf [:doomed $]) (buf :items)))
  (when (empty? ids) (error "nothing is marked for deletion"))
  # One may have been opened since it was marked.
  (when (some |(open-conversation? $) ids)
    (error "a conversation marked for deletion is open; close it first"))
  (def index (conversation-index))
  (each id ids
    (def file (transcript-file id))
    (when (os/stat file) (os/rm file))
    (put index id nil))
  (save-index index)
  (put buf :doomed @{})
  # The cursor stays on its conversation, or goes to the next one kept.
  (def here (buf :line))
  (def before (count |(index-of $ ids) (array/slice (buf :items) 0 here)))
  (each id ids (list/remove-item buf (index-of id (buf :items))))
  (if (empty? (buf :items))
    (do (buffer/remove buf) (message "no conversations left"))
    (buffer/goto buf [(min (- here before) (dec (length (buf :items)))) 0])))

(defcommand rename-conversation
  "Name a conversation, for the list of them: this one, or in that list
  the one under the cursor. An empty name goes back to what you first
  said." [(name :string "name")]
  (def name (let [n (string/trim name)] (if (empty? n) nil n)))
  (def buf (buffer/current))
  (def [id st] (cond
                 (state buf) [((state buf) :id) (state buf)]
                 (= "conversations" (buf :name)) [(get-in buf [:items (buf :line)]) nil]
                 (error "not in a conversation or the list of them")))
  (when st (put st :name name))
  # One not yet begun gets its name when it is first kept.
  (when id
    (def index (conversation-index))
    (when (index id)
      (put index id (put (merge (index id)) :name name))
      (save-index index)))
  (when-let [list (find |(= "conversations" ($ :name)) (editor/buffers))
             i (and id (index-of id (list :items)))]
    (put-in list [:lines i] (native/utf8-decode (conversation-line list id (get (conversation-index) id {})))))
  (message (if name (string "named " name) "named by what you first said")))

(defcommand conversations
  "List your conversations with Claude, newest first; return opens one,
  r names one, d marks one for deletion (a - at the start of its line
  shows it), x deletes those marked." []
  (editor/commit-composition)
  (def index (conversation-index))
  (def ids (sort-by |(- (get-in index [$ :time] 0)) (keys index)))
  (when (empty? ids) (error "no conversations yet"))
  (list/open "conversations" ids
            (fn [id] (conversation-line nil id (index id)))
            (fn [id] (open-conversation id (get-in index [id :folder] (start-folder))))
            :keys {(key/letter "1235") (fn [id i] (call-command :claude/rename-conversation))  # r
                   (key/letter "145") (fn [id i] (doom-conversation (buffer/current) id i))      # d
                   (key/letter "1346") (fn [id i] (expunge-conversations (buffer/current)))}))   # x

(defcommand resume-conversation
  "Carry on a Claude Code conversation by its id: one begun outside Dot,
  or brought from the cloud with claude --teleport. What was said before
  isn't shown, but Claude has it."
  [(id :code "conversation id")]
  (def id (string/trim id))
  (when (empty? id) (error "no id given"))
  (new-buffer (start-folder) id)
  (message "carrying on; what was said before isn't shown here"))

# ------------------------------------------------------------------
# Getting about

(defn- move-reply [dir]
  (def buf (chat-buffer))
  (def here (buffer/point buf))
  (def replies (get-in buf [:claude :replies]))
  (if-let [l (if (> dir 0)
               (find |(> $ (buf :line)) replies)
               (last (filter |(buffer/pos< [$ 0] here) replies)))]
    (buffer/goto buf [l 0])
    (error (if (> dir 0) "no more answers" "no answer before this"))))

(defcommand next-reply "Move to the start of Claude's next answer." :repeat [] (move-reply 1))
(defcommand previous-reply "Move to the start of this answer, or the one before." :repeat [] (move-reply -1))

(defn- where [buf]
  (when-let [st (state buf)]
    (string (if (st :incognito) "incognito, " "") "working in " (paths/short-home (st :folder)) ", "
            (if (st :busy) "answering" "waiting for you") ", "
            (if-let [pc (get-in st [:redrawing :percent])] (string "showing it all, " pc " percent, ") "")
            (length (st :replies)) (if (= 1 (length (st :replies))) " answer" " answers")
            (let [n (length (get st :attachments []))]
              (case n 0 "" 1 ", 1 file attached" (string ", " n " files attached"))))))

(defmode claude "A conversation with Claude: what was said, and what you're typing at the end."
  :parent :text :title "Claude"
  :info where
  :settings {:wrap :lines}
  :bindings {[:dots (cells/dots "8")] :claude/enter
             (key/chord "8") :claude/enter
             (key/chord "26") :claude/previous-reply
             (key/chord "35") :claude/next-reply}
  :mode-keys {"1" :claude/attach                 # a
              "234" :claude/stop                 # s
              "1345" :claude/new                 # n
              "24" :claude/incognito             # i
              "1235" :claude/rename-conversation # r
              "14" :claude/conversations})       # c

# Quitting closes no buffers, so an incognito conversation is erased
# here: stopped if it's answering, and erased once it has stopped (or
# after a few seconds; then the next conversation started erases it).
(hooks/add-hook :quit
  (fn []
    (each buf (filter |(get-in $ [:claude :incognito]) (editor/buffers))
      (def st (state buf))
      (put buf :closed true)
      (when-let [p (st :busy)]
        (program/stop p)
        (var waited 0)
        (while (and (not= p (st :ended)) (< waited 30))
          (ev/sleep 0.1)
          (++ waited)))
      (when (st :id) (erase-record (st :id))))))

# spc+b t o sets the output table elsewhere; here the answers are
# already braille, so it shows the conversation again with the table.
(keymap/bind-sequence (keymap/modes :claude)
               [(key/chord "12") (key/letter "2345") (key/letter "135")]
               :claude/set-table)

(apps/register "claude" :claude/open)
