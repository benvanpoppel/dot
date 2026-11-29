# dot/mail.janet - mail: mailboxes, reading, writing and syncing, with
# Himalaya and Neverest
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

# Mail.
#
# Your mail lives on this computer, in a store that Neverest keeps in
# step with your mail server whenever there's a connection. Dot reads
# and changes that store through Himalaya. So reading, searching,
# filing, deleting and writing all work with no connection; what you
# did is passed on at the next sync, and what you sent leaves then.
#
#   spc+f m m, or mail on the spc+m menu
#
# The list shows a mailbox, newest first: who, the subject, when.
# Unread messages start with "* ", flagged ones with "! ".
#
#   return   read the message          c   write a new one
#   r        reply                     a   reply to everyone
#   f        forward                   d   delete (to the trash)
#   m        move to another mailbox   b   show another mailbox
#   u        mark unread or read       t   flag or unflag
#   /        find messages             g   list again
#   s        sync now
#
# In a message the same letters act on it, and n / p read the next and
# previous one; v saves its attachments; q closes it, back to the list. spc+i spc+i says where things stand:
# the mailbox, how many are unread, when it last synced, how many
# messages are waiting to go.
#
# A message you're writing is an ordinary buffer: To, Cc, Subject and
# Attach lines, a blank line, then what you have to say.
#
#   spc+m s    send it (it asks first)
#   spc+m a    attach a file
#   spc+f s    save it as a draft, in ~/.dot.d/mail/drafts
#
# Setting up is in the manual: two files in ~/.dot.d/mail, one for
# each program.

(import spork/path)
(import spork/sh)
(import ./native :as n)
(import ./buffer :as b)
(import ./cells)
(import ./json)
(import ./tables)
(import ./commands :prefix "")
(import ./files :as fm)
(import ./places)
(import ./document)

# ------------------------------------------------------------------
# Settings

(defgroup mail "Mail." :parent :dot)

(defsetting mail/himalaya-program "himalaya"
  "The Himalaya program, which reads and changes the mail store: a name
  (looked for in Dot's build/bin, ~/.dot.d/bin, then your PATH) or a
  full path."
  :type :string :group :mail)

(defsetting mail/neverest-program "neverest"
  "The Neverest program, which syncs the mail store with your server."
  :type :string :group :mail)

(defsetting mail/account nil
  "The account to use, as named in ~/.dot.d/mail/himalaya.toml; none
  uses the first one there."
  :type :string :nullable true :group :mail)

(defsetting mail/sync-minutes 10
  "How often mail syncs by itself once you've opened it, in minutes; 0
  for only when you ask."
  :type :number :group :mail :check |(<= 0 $ 1440))

(defsetting mail/send-at-once true
  "Whether a message you send goes straight away (a sync starts at
  once) or waits for the next sync: the timed one, or s."
  :type :boolean :group :mail)

(defsetting mail/sync-timeout 300
  "The longest a sync may take, in seconds, before it's stopped (to be
  picked up by the next one)."
  :type :number :group :mail :check |(<= 10 $ 86400))

(defsetting mail/list-limit 50
  "How many messages the list shows at a time; \"more\" at the end
  fetches the next lot."
  :type :number :group :mail :check |(<= 5 $ 1000))

(defsetting mail/attachments-folder "~/Downloads"
  "Where v in a message saves its attachments."
  :type :string :group :mail)

# ------------------------------------------------------------------
# The two programs

(defn- mail-dir [] (path/join (dot-home) "mail"))
(defn- drafts-dir [] (path/join (mail-dir) "drafts"))

(defn- config-file [name]
  (def p (path/join (mail-dir) name))
  (unless (os/stat p)
    (error (string "mail isn't set up: there's no " p " (see Mail in the manual: dot-manual)")))
  p)

(defn account
  "The account Dot uses: the mail-account setting, else the first
  [accounts.NAME] in himalaya.toml."
  []
  (or (setting nil :mail/account)
      (first (peg/match ~(any (+ (* (? "\n") (any (set " \t")) "[accounts." (<- (some (if-not (set ".]\n") 1))) "]")
                                 (thru "\n")
                                 (some 1)))
                        (slurp (config-file "himalaya.toml"))))
      (error "himalaya.toml names no account")))

(defn- program [which]
  (def name (setting nil which))
  (or (find-program name)
      (error (string "can't find " name "; see Mail in the manual (dot-manual)"))))

(defn- run
  "Run a program with nothing to read from (Himalaya reads a message's
  words from its input when none are given): {:out :err :status}."
  [& args]
  (with [proc (spawn-program args)]
    (def [out err status]
      (ev/gather (ev/read (proc :out) :all) (ev/read (proc :err) :all) (os/proc-wait proc)))
    {:out (string/trimr (string (or out ""))) :err (string/trimr (string (or err ""))) :status status}))

(defn- error-text
  "What a failed program said, in a line."
  [res]
  (def said (string/trim (if (empty? (res :err)) (res :out) (string (res :err) "\n" (res :out)))))
  (def [ok data] (protect (json/decode (last (filter |(string/has-prefix? "{" $) (string/split "\n" said))))))
  (def text (if (and ok (dictionary? data) (data :error)) (data :error) said))
  (def line (or (first (filter |(not (empty? $)) (map string/trim (string/split "\n" text)))) "failed"))
  (if (string/has-prefix? "Error: " line) (string/slice line 7) line))

(defn- himalaya
  "Run Himalaya on the account with `args`, and return what it said, as
  data (it is always asked for JSON)."
  [& args]
  (def res (run (program :mail/himalaya-program) "-c" (config-file "himalaya.toml")
                              "-a" (account) "--json" ;args))
  (unless (= 0 (res :status)) (error (string "mail: " (error-text res))))
  (if (empty? (res :out)) nil
    (let [[ok data] (protect (json/decode (res :out)))] (if ok data (res :out)))))

(defn- neverest-args [& args]
  [(program :mail/neverest-program) "-c" (config-file "neverest.toml") "-a" (account) "--json" ;args])

(def status
  "Where mail stands: :last-sync (a time), :waiting (messages queued to
  send or changes to pass on), :syncing, :last-error."
  @{:waiting 0})

(defn- drain
  "Apply what was just done to the local store, so it shows at once.
  Needs no connection. Returns how much is waiting for the next sync."
  []
  (def res (run ;(neverest-args "drain")))
  (def [ok data] (protect (json/decode (last (string/split "\n" (res :out))))))
  (when (and ok (dictionary? data))
    (put status :waiting (sum (map |(get $ :waiting 0) (get data :accounts [])))))
  (status :waiting))

# ------------------------------------------------------------------
# Dates and names

(def- date-peg
  (peg/compile ~(* (number :d+) "-" (number :d+) "-" (number :d+) (set "T ")
                   (number :d+) ":" (number :d+) (? (* ":" (number :d+)))
                   (? (* "." :d+))
                   (+ (* (set "Zz") (constant 0))
                      (* (<- (set "+-")) (number :d+) (? ":") (number :d+))
                      (constant 0)))))

(defn parse-date
  "The time of an ISO date such as 2026-11-11T21:30:00Z or
  2026-11-12T08:30:00+11:00, or nil."
  [text]
  (when-let [m (and text (peg/match date-peg text))]
    (def [y mo d h mi] m)
    (def rest (slice m 5))
    (def has-sec (number? (get rest 0)))
    (def sec (if (and has-sec (> (length rest) 1)) (first rest) 0))
    (def zone (slice rest (if (and has-sec (> (length rest) 1)) 1 0)))
    (def offset (if (= 3 (length zone))
                  (* (if (= "-" (zone 0)) -1 1) (+ (* 3600 (zone 1)) (* 60 (zone 2))))
                  0))
    (- (os/mktime {:year y :month (dec mo) :month-day (dec d) :hours h :minutes mi :seconds sec})
       offset)))

(defn- person [a]
  (cond (nil? a) ""
        (and (a :name) (not (empty? (a :name)))) (a :name)
        (or (a :email) "")))

(defn- address [a]
  (if (and (a :name) (not (empty? (a :name)))) (string (a :name) " <" (a :email) ">") (a :email)))

(defn- has-flag? [env name] (truthy? (find |(= ($ :iana) name) (get env :flags []))))

(defn- envelope-line [buf env]
  (def people (if (buf :show-recipients) (env :to) (env :from)))
  (def t (parse-date (env :date)))
  (string (if (has-flag? env "seen") "" "* ")
          (if (has-flag? env "flagged") "! " "")
          (let [who (string/join (map person (or people [])) ", ")] (if (empty? who) "nobody" who))
          ", " (if (empty? (or (env :subject) "")) "no subject" (env :subject))
          (if t (string ", " (fm/date-text t)) "")
          (if (env :hasAttachment) ", attachment" "")))

# ------------------------------------------------------------------
# The list

(defn mailboxes "The account's mailboxes: [{:id :name :role}]." []
  (get (himalaya "mailbox" "list") :mailboxes []))

(defn- list-buffer-of [ed] (find |(= ($ :mode) :mail) (ed :buffers)))

(defn- fill
  "Show the mail buffer's mailbox (or search) from the store, keeping
  the cursor on message `on` if it's there."
  [buf &opt on]
  (def box (buf :mailbox))
  (def size (string (* (setting buf :mail/list-limit) (get buf :pages 1))))
  (def data (if-let [q (buf :search)]
              (himalaya "envelope" "search" "-m" (box :id) "-s" size ;(if (buf :show-recipients) ["-r"] []) q)
              (himalaya "envelope" "list" "-m" (box :id) "-s" size ;(if (buf :show-recipients) ["-r"] []))))
  (def envs (array ;(get data :envelopes [])))
  (def items (array/concat envs (if (data :nextPage) @[{:more true}] @[])))
  (when (empty? items) (array/push items {:empty true}))
  (put buf :items items)
  (put buf :lines (map |(n/utf8-decode (cond ($ :more) "more"
                                             ($ :empty) (if (buf :search) "nothing found" "no messages")
                                             (envelope-line buf $)))
                       items))
  (def keep (or on (get-in buf [:items (buf :line) :id])))
  (b/goto buf [(or (and on (find-index |(= ($ :id) on) items))
                   (min (buf :line) (dec (length items))))
               0])
  buf)

(defn- refresh-list [ed &opt on]
  (when-let [buf (list-buffer-of ed)]
    (protect (fill buf on))))

(defn- sent-box? [box]
  (or (= (box :role) "sent") (string/has-suffix? "sent" (string/ascii-lower (box :name)))
      (string/has-suffix? "sent mail" (string/ascii-lower (box :name)))))

(defn- show-mailbox [ed box]
  (def buf (or (list-buffer-of ed)
               (let [nb (add-buffer ed (b/new :name "mail" :read-only true))]
                 (set-major-mode ed nb :mail)
                 (put nb :activate (fn [ed item] (call-command ed :mail/read)))
                 nb)))
  (put buf :mailbox box)
  (put buf :show-recipients (sent-box? box))
  (put buf :search nil)
  (put buf :pages 1)
  (put buf :line 0)
  (fill buf)
  (b/goto buf [0 0])
  (show-buffer ed buf)
  buf)

(var sync "(sync ed) starts a sync with the server in the background." nil)

(defn- start-timer
  "Sync every so often, once mail has been opened in a running Dot."
  [ed]
  (when (and (ed :channel) (not (status :timer)))
    (put status :timer true)
    (ev/spawn
      (forever
        (def minutes (setting nil :mail/sync-minutes))
        (ev/sleep (if (> minutes 0) (* 60 minutes) 60))
        (when (and (> minutes 0) (not (status :syncing)))
          (post ed (fn [ed] (protect (sync ed true)))))))))

(defcommand mail/open "Read and write mail." [ed]
  (commit-composition ed)
  (if-let [buf (list-buffer-of ed)]
    (do (show-buffer ed buf) (protect (fill buf)))
    (let [boxes (let [[ok v] (protect (mailboxes))] (if ok v []))
          inbox (or (find |(= ($ :role) "inbox") boxes)
                    (find |(= (string/ascii-lower ($ :name)) "inbox") boxes)
                    (first boxes))]
      (if inbox
        (do (show-mailbox ed inbox)
            (protect (drain))
            # Catch up straight away, quietly.
            (when (ed :channel) (protect (sync ed true))))
        # Nothing here yet: this is the first time. Set the store up
        # and fetch the mail, then show it.
        (do
          (when (status :syncing) (error "still fetching your mail for the first time"))
          (def res (run ;(neverest-args "init")))
          (unless (= 0 (res :status)) (error (string "mail: " (error-text res))))
          (put status :open-after true)
          (sync ed)
          (message ed "fetching your mail for the first time; it opens when it's here")))))
  (start-timer ed))

(defcommand mail/mailboxes "Show another mailbox." [ed]
  (def boxes (mailboxes))
  (def now (get-in (list-buffer-of ed) [:mailbox :id]))
  (def box (choose ed "mailbox" (map |{:text ($ :name) :value $} boxes)
                   :initial (find |(= ($ :id) now) boxes)))
  (when box (show-mailbox ed box)))

(defcommand mail/refresh "List the mailbox again, leaving any search." [ed]
  (def buf (or (list-buffer-of ed) (error "mail isn't open")))
  (put buf :search nil)
  (fill buf))

(defcommand mail/search "Find messages in this mailbox by words in them, their subject or their people."
  [ed (words :string "find mail")]
  (def buf (or (list-buffer-of ed) (error "mail isn't open")))
  (def q (string/replace-all "\"" "" (string/trim words)))
  (when (empty? q) (cancelled))
  (put buf :search (string/format "subject \"%s\" or body \"%s\" or address \"%s\"" q q q))
  (put buf :pages 1)
  (put buf :line 0)
  (fill buf)
  (show-buffer ed buf)
  (def k (count |($ :id) (buf :items)))
  (message ed (string k (if (= k 1) " message" " messages") " found; g lists the mailbox again")))

# ------------------------------------------------------------------
# One message

(defn- current-message
  "The message the cursor is on in the list, or the one being read:
  {:id :mailbox :envelope}."
  [ed]
  (def buf (current ed))
  (cond
    (buf :mail) (buf :mail)
    (= (buf :mode) :mail)
    (let [env (get-in buf [:items (buf :line)])]
      (unless (and env (env :id)) (error "no message here"))
      {:id (env :id) :mailbox (get-in buf [:mailbox :id]) :envelope env})
    (error "no message here")))

# Mail written as a web page mostly lays itself out with tables: columns,
# boxes, a banner beside a menu. Drawn as a grid they are wide lines of
# dashes and padding, unreadable in braille. This pandoc filter takes a
# table whose cells hold more than a line of text (paragraphs, lists,
# another table: a table for layout) apart, its cells read in order, one
# after another; a table of data (every cell a line of text) is a row a
# line, its cells separated by " | ". Nested tables go first, so a layout
# table that holds them sees blocks.
(def- table-filter ``
local function rows_of(tbl)
  local rows = {}
  for _, r in ipairs(tbl.head.rows) do table.insert(rows, r) end
  for _, b in ipairs(tbl.bodies) do
    for _, r in ipairs(b.head) do table.insert(rows, r) end
    for _, r in ipairs(b.body) do table.insert(rows, r) end
  end
  for _, r in ipairs(tbl.foot.rows) do table.insert(rows, r) end
  return rows
end

local function for_layout(rows)
  local widest = 0
  for _, r in ipairs(rows) do
    if #r.cells > widest then widest = #r.cells end
    for _, c in ipairs(r.cells) do
      if #c.contents > 1 then return true end
      for _, b in ipairs(c.contents) do
        if b.t ~= "Plain" and b.t ~= "Para" then return true end
      end
    end
  end
  return widest < 2
end

function Table(tbl)
  local rows = rows_of(tbl)
  local out = {}
  if for_layout(rows) then
    for _, r in ipairs(rows) do
      for _, c in ipairs(r.cells) do
        for _, b in ipairs(c.contents) do table.insert(out, b) end
      end
    end
  else
    for _, r in ipairs(rows) do
      local texts = {}
      for _, c in ipairs(r.cells) do
        local s = pandoc.utils.stringify(c.contents)
        if s ~= "" then table.insert(texts, s) end
      end
      if #texts > 0 then
        table.insert(out, pandoc.Para({pandoc.Str(table.concat(texts, " | "))}))
      end
    end
  end
  return out
end
``)

(defn- html->text [html]
  (def stem (path/join (os/getenv "TMPDIR" "/tmp") (string "dot-mail-" (os/time) "-" (math/floor (* 1e6 (math/random))))))
  (def tmp (string stem ".html"))
  (def filter-file (string stem ".lua"))
  (spit tmp html)
  (spit filter-file table-filter)
  (defer (do (os/rm tmp) (os/rm filter-file))
    (run-program [(setting nil :pandoc-program) "-f" "html" "-t" "plain" "--wrap=none"
                  (string "--lua-filter=" filter-file) tmp]
                 "to read mail written as a web page")))

(defn message-text
  "A message (as Himalaya gives it) as text to read: its headers, a
  blank line, its words."
  [msg]
  (def h (msg :headers))
  (def lines @[])
  (defn people [title key]
    (def v (get h key []))
    (unless (empty? v) (array/push lines (string title ": " (string/join (map address v) ", ")))))
  (people "From" :from)
  (people "To" :to)
  (people "Cc" :cc)
  (when-let [t (parse-date (h :date))] (array/push lines (string "Date: " (fm/date-text t))))
  (array/push lines (string "Subject: " (or (h :subject) "")))
  (def files (filter |(= ($ :role) "attachment") (get msg :parts [])))
  (unless (empty? files)
    (array/push lines (string "Attachments: "
                              (string/join (map |(string (or ($ :filename) "unnamed") " (" (fm/size-text (get $ :size 0)) ")") files) ", "))))
  (def body (cond (and (msg :text) (not (empty? (string/trim (msg :text))))) (msg :text)
                  (msg :html) (html->text (msg :html))
                  ""))
  (string (string/join lines "\n") "\n\n"
          (string/trim (string/replace-all "\r" "" body))))

(defn- show-message [ed target]
  (def msg (himalaya "message" "read" "--seen" "-m" (target :mailbox) (target :id)))
  (def text (message-text msg))
  (def old (find |(= ($ :mode) :mail-message) (ed :buffers)))
  (when old (remove-buffer ed old))
  (def subject (string/trim (or (get-in msg [:headers :subject]) "")))
  (def buf (b/new :name (string "message: " (if (empty? subject) "(no subject)" subject))
                  :mode :mail-message :read-only true :text text))
  (add-buffer ed buf)
  (set-major-mode ed buf :mail-message)
  (put buf :mail (merge target {:headers (msg :headers) :parts (get msg :parts [])}))
  (set-local buf :places/remember false)
  # Start on what it says, the headers above.
  (b/goto buf [(inc (or (find-index empty? (buf :lines)) -1)) 0])
  # Reading it marks it read.
  (unless (has-flag? (get target :envelope {}) "seen")
    (protect (drain))
    (refresh-list ed (target :id)))
  buf)

(defcommand mail/read "Read the message under the cursor." [ed]
  (def buf (current ed))
  (def item (get-in buf [:items (buf :line)]))
  (cond
    (nil? item) nil
    (item :empty) nil
    (item :more) (do (put buf :pages (inc (get buf :pages 1)))
                     (def at (buf :line))
                     (fill buf)
                     (b/goto buf [at 0]))
    (show-message ed (current-message ed))))

(defn- step-message [ed step]
  (def target (current-message ed))
  (def lb (or (list-buffer-of ed) (error "mail isn't open")))
  (def envs (filter |($ :id) (lb :items)))
  (def i (find-index |(= ($ :id) (target :id)) envs))
  (def env (and i (get envs (+ i step))))
  (unless env (error (if (> step 0) "no more messages" "this is the first message")))
  (b/goto lb [(find-index |(= $ env) (lb :items)) 0])
  (show-message ed {:id (env :id) :mailbox (get-in lb [:mailbox :id]) :envelope env}))

(defcommand mail/close
  "Close this message and go back to the mailbox (or, if that has been
  closed, to the buffer before)." [ed]
  (def buf (current ed))
  (unless (= :mail-message (buf :mode)) (error "this isn't a message"))
  (def lb (list-buffer-of ed))
  (remove-buffer ed buf)
  (when lb (show-buffer ed lb)))

(defcommand mail/next "Read the next message in the list." [ed] (step-message ed 1))
(defcommand mail/previous "Read the previous message in the list." [ed] (step-message ed -1))

(defn- after-change
  "A message was changed: show it in the store and the list, and leave
  a message that's gone."
  [ed target gone]
  (protect (drain))
  (when (and gone (get (current ed) :mail)) (remove-buffer ed (current ed)))
  (refresh-list ed (unless gone (target :id))))

(defcommand mail/delete "Move this message to the trash." [ed]
  (def target (current-message ed))
  (himalaya "message" "delete" "-m" (target :mailbox) (target :id))
  (after-change ed target true)
  (message ed "moved to the trash"))

(defcommand mail/move "Move this message to another mailbox." [ed]
  (def target (current-message ed))
  (def boxes (filter |(not= ($ :id) (target :mailbox)) (mailboxes)))
  (def box (choose ed "move to" (map |{:text ($ :name) :value $} boxes)))
  (when box
    (himalaya "message" "move" "--from" (target :mailbox) "--to" (box :id) (target :id))
    (after-change ed target true)
    (message ed (string "moved to " (box :name)))))

(defn- toggle-flag [ed flag on-text off-text]
  (def target (current-message ed))
  (def lb (list-buffer-of ed))
  (def env (or (and lb (find |(= ($ :id) (target :id)) (lb :items))) (target :envelope) {}))
  (def has (has-flag? env flag))
  (himalaya "flag" (if has "remove" "add") "-m" (target :mailbox) "-f" flag (target :id))
  (after-change ed target false)
  (message ed (if has off-text on-text)))

(defcommand mail/toggle-unread "Mark this message unread, or read." [ed]
  (toggle-flag ed "seen" "marked read" "marked unread"))

(defcommand mail/toggle-flag "Flag this message, or take its flag off." [ed]
  (toggle-flag ed "flagged" "flagged" "flag removed"))

(defcommand mail/save-attachments "Save this message's attachments." [ed]
  (def target (current-message ed))
  (def dir (absolute (setting nil :mail/attachments-folder)))
  (sh/create-dirs dir)
  (def res (himalaya "attachment" "download" "-m" (target :mailbox) "-d" dir (target :id)))
  (def saved (get res :attachments (get res :downloaded [])))
  (message ed (if (and (indexed? saved) (not (empty? saved)))
                (string "saved " (string/join (map |(or ($ :filename) (path/basename (or ($ :path) "a file"))) saved) ", ") " in " dir)
                (string "attachments saved in " dir))))

# ------------------------------------------------------------------
# Writing

(defn- compose-buffer
  "A buffer to write a message in, with a draft file behind it."
  [ed fields &opt source]
  (sh/create-dirs (drafts-dir))
  (def file (path/join (drafts-dir) (string (os/time) "-" (math/floor (* 1e4 (math/random))) ".draft")))
  (def head @[(string "To: " (string/join (get fields :to []) ", "))
              (string "Cc: " (string/join (get fields :cc []) ", "))
              (string "Subject: " (or (fields :subject) ""))])
  (when source (array/push head (string "Source: " (source :kind) " " (source :id) " " (source :mailbox))))
  (def body (string/replace-all "\r" "" (or (fields :body) "")))
  (def buf (b/new :name (string "draft: " (let [s (or (fields :subject) "")] (if (empty? s) "new message" s)))
                         :mode :mail-compose :file file
                         :text (string (string/join head "\n") "\n\n" (if (empty? body) "" (string "\n\n" body)))))
  (add-buffer ed buf)
  (set-major-mode ed buf :mail-compose)
  (set-local buf :places/remember false)
  # On the To line if it's empty, else where the words go.
  (b/goto buf (if (empty? (get fields :to [])) [0 4] [(inc (length head)) 0]))
  buf)

(defcommand mail/compose "Write a new message." [ed]
  (commit-composition ed)
  (compose-buffer ed {}))

(defn- answer [ed kind & flags]
  (def target (current-message ed))
  (def fields (himalaya "message" kind "-m" (target :mailbox) ;flags (target :id)))
  (compose-buffer ed fields {:kind (if (index-of "-A" flags) "reply-all" kind) :id (target :id) :mailbox (target :mailbox)}))

(defcommand mail/reply "Reply to the sender of this message." [ed] (answer ed "reply"))
(defcommand mail/reply-all "Reply to everyone on this message." [ed] (answer ed "reply" "-A"))
(defcommand mail/forward "Forward this message." [ed] (answer ed "forward"))

(defn parse-draft
  "A draft's text as {:to :cc :bcc :subject :attach :source :body}:
  header lines up to the first blank line, then the body."
  [text]
  (def lines (string/split "\n" text))
  (def out @{:to @[] :cc @[] :bcc @[] :attach @[] :subject ""})
  (var i 0)
  (while (and (< i (length lines)) (not (empty? (string/trim (in lines i)))))
    (def line (in lines i))
    (def colon (string/find ":" line))
    (unless colon (error (string "line " (inc i) " isn't a header (To:, Cc:, Subject:...); leave a blank line before your words")))
    (def key (string/ascii-lower (string/trim (string/slice line 0 colon))))
    (def value (string/trim (string/slice line (inc colon))))
    (case key
      "to" (array/concat (out :to) (filter |(not (empty? $)) (map string/trim (string/split "," value))))
      "cc" (array/concat (out :cc) (filter |(not (empty? $)) (map string/trim (string/split "," value))))
      "bcc" (array/concat (out :bcc) (filter |(not (empty? $)) (map string/trim (string/split "," value))))
      "subject" (put out :subject value)
      "attach" (unless (empty? value) (array/push (out :attach) value))
      "source" (let [[kind id & box] (string/split " " value)]
                 (put out :source {:kind kind :id id :mailbox (string/join box " ")}))
      (error (string "no header called " (string/slice line 0 colon) "; there's To, Cc, Bcc, Subject and Attach")))
    (++ i))
  (put out :body (string/trim (string/join (slice lines (min (length lines) (inc i))) "\n")))
  out)

(defcommand mail/attach "Attach a file to the message you're writing." [ed (file :file "attach")]
  (def buf (current ed))
  (def file (absolute file))
  (unless (= :file (os/stat file :mode)) (error (string "no file " file)))
  # After the last header line.
  (def end (or (find-index |(empty? $) (buf :lines)) (b/line-count buf)))
  (def point (b/point buf))
  (b/goto buf [(max 0 (dec end)) (b/line-length buf (max 0 (dec end)))])
  (b/insert-string buf (string "\nAttach: " file))
  (b/goto buf (if (>= (first point) end) [(inc (first point)) (last point)] point))
  (message ed (string "attached " (path/basename file))))

(defcommand mail/send "Send the message you're writing." [ed]
  (commit-composition ed)
  (def buf (current ed))
  (def draft (parse-draft (b/text buf)))
  (when (and (empty? (draft :to)) (empty? (draft :cc)) (empty? (draft :bcc)))
    (error "nobody to send it to; fill in the To line"))
  (each f (draft :attach)
    (unless (= :file (os/stat (absolute f) :mode)) (error (string "no file " f " to attach"))))
  (def everyone (array/concat @[] (draft :to) (draft :cc) (draft :bcc)))
  (unless (y-or-n? ed (string "send to " (string/join everyone ", ")
                              (if (empty? (draft :subject)) ", with no subject" "") "?"))
    (cancelled))
  (def body-file (string (buf :file) ".body"))
  (spit body-file (string (draft :body) "\n"))
  (def source (draft :source))
  (def args
    (array/concat
      (if (and source (index-of (source :kind) ["reply" "reply-all" "forward"]))
        @["message" (if (= (source :kind) "forward") "forward" "reply")
          "-m" (source :mailbox) "-P" "none"]
        @["message" "compose"])
      (if (empty? (draft :to)) @[] @["--to" (string/join (draft :to) ",")])
      (if (empty? (draft :cc)) @[] @["--cc" (string/join (draft :cc) ",")])
      (if (empty? (draft :bcc)) @[] @["--bcc" (string/join (draft :bcc) ",")])
      @["--subject" (draft :subject) "--body-file" body-file]
      (mapcat |["--attach" (absolute $)] (draft :attach))
      @["--send"]
      (if (and source (index-of (source :kind) ["reply" "reply-all" "forward"])) @[(source :id)] @[])))
  (defer (protect (os/rm body-file))
    (himalaya ;args))
  # It's in the queue: the draft has done its job.
  (protect (os/rm (buf :file)))
  (put buf :modified false)
  (remove-buffer ed buf)
  (def waiting (protect (drain)))
  (refresh-list ed)
  (if (and (setting nil :mail/send-at-once) (ed :channel))
    (do
      # A sync already running may have started before this was queued:
      # another follows it.
      (if (status :syncing) (put status :sync-again true) (protect (sync ed true)))
      (message ed "sending"))
    (message ed "queued; it goes at the next sync")))

# ------------------------------------------------------------------
# Syncing

(defn- quoted [s] (if (and s (not (empty? s))) (string "\"" s "\"") "a message"))

(defn- sync-troubles
  "What a sync's report says didn't go as it should, each in words: a
  send that failed, a change the server wouldn't take, an action put
  aside."
  [report]
  (def out @[])
  (def failed-sends (filter |($ :error) (get report :submitted [])))
  (each s failed-sends
    (array/push out (string "couldn't send " (quoted (s :subject)) ": " (s :error)
                            (if (s :uncertain) " (it may have gone; it won't be sent again by itself)" ""))))
  (each r (get report :rejected [])
    (array/push out (string "the server wouldn't " (get r :action "take a change") " in "
                            (get r :collection "a mailbox") ": " (get r :reason "no reason given"))))
  (each r (get report :refused [])
    (array/push out (string "the server already has that message in " (get r :collection "a mailbox"))))
  (each p (get report :parked [])
    # A failed send is parked too; it's been said above.
    (unless (and (= "submit" (p :action)) (not (empty? failed-sends)))
      (array/push out (string (get p :action "a change") " in " (get p :collection "a mailbox")
                              " is put aside: " (get p :error "no reason given")))))
  out)

(defn sync-summary
  "What a sync's last line of output says, in words."
  [report-line]
  (def [ok data] (protect (json/decode report-line)))
  (def acct (and ok (dictionary? data) (first (get data :accounts []))))
  (def report (and acct (acct :report)))
  (cond
    (not acct) {:error "the sync gave no report"}
    (and (acct :error) (not report)) {:error (string (acct :error))}
    (do
      (def problems (map |($ :error) (filter |($ :error) (array/concat @[] (get-in report [:collection :patch] [])
                                                                    (get-in report [:item :patch] [])))))
      (def offline (find |(or (string/find "connect" (string/ascii-lower $)) (string/find "resolve" (string/ascii-lower $))
                              (string/find "timed out" (string/ascii-lower $)))
                         problems))
      # New mail is what arrived, not copies of what you sent or binned.
      (defn arrival? [h]
        (def box (string/ascii-lower (or (get-in h [:hunk :collection]) "")))
        (and (= (get-in h [:hunk :kind]) "fetch") (not (h :error))
             (not (some |(string/find $ box) ["sent" "trash" "bin" "draft" "spam" "junk" "all mail"]))))
      (def troubles (sync-troubles report))
      {:new (count arrival? (get-in report [:item :patch] []))
       :sent (count |(nil? ($ :error)) (get report :submitted []))
       :refused (length troubles)
       :troubles troubles
       :offline (truthy? offline)
       :error (cond offline nil
                    (not (empty? problems)) (first problems)
                    (acct :error) (string (acct :error)))})))

(set sync
  (fn sync [ed &opt quiet]
    (when (status :syncing) (error "mail is already syncing"))
    (def proc (spawn-program (neverest-args "sync")))
    (put status :syncing true)
    (def limit (setting nil :mail/sync-timeout))
    # A sync that hangs on a dying connection is stopped; the next one
    # carries on from where it got to.
    (put status :proc proc)
    (put status :timed-out nil)
    (ev/spawn
      (var waited 0)
      (while (and (status :syncing) (= (status :proc) proc) (< waited limit))
        (ev/sleep 0.5)
        (+= waited 0.5))
      (when (and (status :syncing) (= (status :proc) proc))
        (put status :timed-out true)
        (stop-program proc)))
    (ev/spawn
      (def [out err] (ev/gather (ev/read (proc :out) :all) (ev/read (proc :err) :all)))
      (os/proc-wait proc)
      (:close proc)
      (def last-line (last (filter |(not (empty? $)) (string/split "\n" (string (or out ""))))))
      (post ed
            (fn [ed]
              (put status :syncing false)
              (put status :proc nil)
              (def s (cond (status :timed-out) {:error "the sync took too long and was stopped; the next one carries on"}
                           last-line (sync-summary last-line)
                           {:error (or (first (filter |(not (empty? $)) (string/split "\n" (string (or err ""))))) "the sync failed")}))
              (unless (or (s :offline) (s :error)) (put status :last-sync (os/time)))
              (put status :last-error (cond (s :offline) "no connection" (s :error)))
              (protect (drain))
              (refresh-list ed)
              # The first fetch was asked for by opening mail: open it now.
              (when (status :open-after)
                (put status :open-after nil)
                (unless (or (s :offline) (s :error))
                  (protect (call-command ed :mail/open))))
              (def waiting (status :waiting))
              (def troubles (get s :troubles []))
              (def parts (filter truthy?
                                 [(cond (s :offline) "no connection" (s :error) (s :error))
                                  (when (> (get s :new 0) 0) (string (s :new) " new"))
                                  (when (> (get s :sent 0) 0) (string (s :sent) " sent"))
                                  (when (> waiting 0) (string waiting " waiting to go"))
                                  # The first trouble in full; the rest go in the message log.
                                  (when-let [t (first troubles)]
                                    (if (= 1 (length troubles)) t
                                      (string t " (and " (dec (length troubles)) " more in the message log)")))]))
              (each t (slice troubles 1) (array/push (ed :message-log) (string "mail: " t)))
              # A quiet sync speaks only when there's news, or trouble.
              (cond
                (and quiet (or (> (get s :new 0) 0) (> (get s :sent 0) 0) (not (empty? troubles))))
                (message ed (string "mail: " (string/join (filter |(not= $ "no connection") parts) ", ")))
                quiet nil
                (message ed (string "mail: " (if (empty? parts) "nothing new" (string/join parts ", ")))))
              # Something was sent while this ran: its sync now.
              (when (status :sync-again)
                (put status :sync-again nil)
                (protect (sync ed true))))))
    proc))

(defcommand mail/sync "Sync mail with the server now." [ed]
  (sync ed)
  (message ed "syncing mail"))

# ------------------------------------------------------------------
# The modes

(defn- ago [t]
  (def s (- (os/time) t))
  (cond (< s 90) "a minute ago"
        (< s 5400) (string (math/round (/ s 60)) " minutes ago")
        (< s 129600) (string (math/round (/ s 3600)) " hours ago")
        (string (math/round (/ s 86400)) " days ago")))

(defn- standing []
  (string/join
    (filter truthy?
            [(cond (status :syncing) "syncing"
                   (status :last-sync) (string "synced " (ago (status :last-sync)))
                   "not synced yet")
             (when (and (status :last-error) (not (status :syncing))) (status :last-error))
             (when (> (status :waiting) 0) (string (status :waiting) " waiting to go"))])
    ", "))

(defn- list-info [ed buf]
  (def envs (filter |($ :id) (get buf :items [])))
  (string/join
    (filter truthy?
            [(get-in buf [:mailbox :name])
             (when (buf :search) "search")
             (string (length envs) (if (= 1 (length envs)) " message" " messages")
                     (if (find |($ :more) (get buf :items [])) " shown" ""))
             (let [u (count |(not (has-flag? $ "seen")) envs)] (when (> u 0) (string u " unread")))
             (standing)])
    ", "))

(defn- message-info [ed buf]
  (def h (get-in buf [:mail :headers] {}))
  (string/join (filter truthy? [(string "from " (string/join (map person (get h :from [])) ", "))
                                (standing)])
               ", "))

(defmode mail "A mailbox: one message a line, newest first."
  :parent :list :title "Mail"
  :info list-info
  :bindings {(letter "14") :mail/compose          # c
             (letter "1235") :mail/reply          # r
             (letter "1") :mail/reply-all         # a
             (letter "124") :mail/forward         # f
             (letter "145") :mail/delete          # d
             (letter "134") :mail/move            # m
             (letter "12") :mail/mailboxes        # b
             (letter "136") :mail/toggle-unread   # u
             (letter "2345") :mail/toggle-flag    # t
             (letter "34") :mail/search           # /
             (letter "1245") :mail/refresh        # g
             (letter "234") :mail/sync})          # s

(defmode mail-message "A message being read."
  :parent :text :title "Message"
  :info message-info
  :bindings {(letter "14") :mail/compose
             (letter "1235") :mail/reply
             (letter "1") :mail/reply-all
             (letter "124") :mail/forward
             (letter "145") :mail/delete
             (letter "134") :mail/move
             (letter "136") :mail/toggle-unread
             (letter "2345") :mail/toggle-flag
             (letter "1345") :mail/next           # n
             (letter "1234") :mail/previous       # p
             (letter "1236") :mail/save-attachments   # v
             (letter "12345") :mail/close         # q
             (letter "7") :mail/close             # backspace: back to the mailbox
             (chord "7") :mail/close
             (letter "234") :mail/sync})

(defmode mail-compose "A message being written: To, Cc, Subject, a blank line, your words."
  :parent :text :title "Writing mail"
  :files [".draft"]
  :mode-keys {"234" :mail/send                    # spc+m s
              "1" :mail/attach})                  # spc+m a

(defn header-line?
  "Whether line `l` of a message is one of its headers: a line before
  the first blank one. Headers each keep a line of their own, so that
  it's plain which field you're in, while the words below reflow."
  [buf l]
  (var i 0)
  (while (and (< i l) (not (b/blank-line? buf i))) (++ i))
  (and (= i l) (< l (b/line-count buf)) (not (b/blank-line? buf l))))

(each m [:mail-message-mode :mail-compose-mode]
  (add-hook m (fn [ed buf] (put buf :line-alone? header-line?))))

(register-application "mail" :mail/open)
