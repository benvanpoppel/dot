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
# Unread messages start with "* ", flagged ones with "! ", ones you've
# marked with "+ ", and ones marked for deletion with "- ".
#
#   return   read the message          c   write a new one
#   space    mark or unmark            d   mark for deletion
#   x        delete what's so marked   f   forward
#   r        reply                     a   reply to everyone
#   m        move to another mailbox   b   show another mailbox
#   u        mark unread or read       t   flag or unflag
#   /        find messages             g   list again
#   s        sync now                  ⣁ / ⣥  mark / unmark everything shown
#
# / asks what to search by - from, to, cc, bcc, subject, body, all text,
# before, after, date, minimum size, maximum size, size (spc+45
# completes) - and then what to look for, again and again until you
# give an empty answer. The messages found meet every one.
#
# d, x, m, u and t act on the marked messages, else the region's, else
# the one under the cursor (see "Which messages a command acts on"). In
# a message the same letters act on it, and n / p read the next and
# previous one; v saves its attachments; q closes it, back to the list.
# spc+i spc+i says where things stand: the mailbox, how many are unread,
# when it last synced, how many messages are waiting to go.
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
(import ./native)
(import ./buffer)
(import ./cells)
(import ./json)
(import ./tables)
(import ./commands :prefix "")
(import ./files)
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

(defsetting mail/send-at-once? true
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

(defn- mail-dir [] (path/join (paths/dot-home) "mail"))
(defn- drafts-dir [] (path/join (mail-dir) "drafts"))

(defn- config-file [name]
  (def p (path/join (mail-dir) name))
  (unless (os/stat p)
    (error (string "mail isn't set up: there's no " p " (see Mail in the manual: help/manual)")))
  p)

(defn account
  "The account Dot uses: the mail-account setting, else the first
  [accounts.NAME] in himalaya.toml."
  []
  (or (settings/setting nil :mail/account)
      (first (peg/match ~(any (+ (* (? "\n") (any (set " \t")) "[accounts." (<- (some (if-not (set ".]\n") 1))) "]")
                                 (thru "\n")
                                 (some 1)))
                        (slurp (config-file "himalaya.toml"))))
      (error "himalaya.toml names no account")))

(defn- program [which]
  (def name (settings/setting nil which))
  (or (program/which name)
      (error (string "can't find " name "; see Mail in the manual (help/manual)"))))

(defn- run
  "Run a program with nothing to read from (Himalaya reads a message's
  words from its input when none are given): {:out :err :status}."
  [& args]
  (with [proc (program/spawn args)]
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
  # - marked for deletion, + marked (Dot's own marks, not the server's),
  # * unread, ! flagged.
  (string (if (get-in buf [:doomed (env :id)]) "- " "")
          (if (get-in buf [:marked (env :id)]) "+ " "")
          (if (has-flag? env "seen") "" "* ")
          (if (has-flag? env "flagged") "! " "")
          (let [who (string/join (map person (or people [])) ", ")] (if (empty? who) "nobody" who))
          ", " (if (empty? (or (env :subject) "")) "no subject" (env :subject))
          (if t (string ", " (files/date-text t)) "")
          (if (env :hasAttachment) ", attachment" "")))

# ------------------------------------------------------------------
# The list

(defn mailbox-list "The account's mailboxes: [{:id :name :role}]." []
  (get (himalaya "mailbox" "list") :mailboxes []))

(defn- list-buffer-of [] (find |(= ($ :mode) :mail) (editor/buffers)))

(defn- searching? [buf] (or (buf :search) (not (empty? (get buf :size-filter {})))))

(defn- fill
  "Show the mail buffer's mailbox (or search) from the store, keeping
  the cursor on message `on` if it's there."
  [buf &opt on]
  (def box (buf :mailbox))
  (def size (string (* (settings/setting buf :mail/list-limit) (get buf :pages 1))))
  (def data (if-let [q (buf :search)]
              (himalaya "envelope" "search" "-m" (box :id) "-s" size ;(if (buf :show-recipients) ["-r"] []) q)
              (himalaya "envelope" "list" "-m" (box :id) "-s" size ;(if (buf :show-recipients) ["-r"] []))))
  # Sizes are Dot's to check: Himalaya's queries don't ask about them.
  (def {:min lo :max hi :exact eq} (get buf :size-filter {}))
  (def envs (filter (fn [e] (def n (get e :size 0))
                      (and (or (nil? lo) (>= n lo)) (or (nil? hi) (<= n hi)) (or (nil? eq) (= n eq))))
                    (get data :envelopes [])))
  (def items (array/concat envs (if (data :nextPage) @[{:more true}] @[])))
  (when (empty? items) (array/push items {:empty true}))
  (put buf :items items)
  (put buf :lines (map |(native/utf8-decode (cond ($ :more) "more"
                                             ($ :empty) (if (searching? buf) "nothing found" "no messages")
                                             (envelope-line buf $)))
                       items))
  (def keep (or on (get-in buf [:items (buf :line) :id])))
  (buffer/goto buf [(or (and on (find-index |(= ($ :id) on) items))
                   (min (buf :line) (dec (length items))))
               0])
  buf)

(defn- refresh-list [&opt on]
  (when-let [buf (list-buffer-of)]
    (protect (fill buf on))))

(defn- sent-box? [box]
  (or (= (box :role) "sent") (string/has-suffix? "sent" (string/ascii-lower (box :name)))
      (string/has-suffix? "sent mail" (string/ascii-lower (box :name)))))

(defn- show-mailbox [box]
  (def buf (or (list-buffer-of)
               (let [nb (buffer/add (buffer/make :name "mail" :read-only true))]
                 (modes/set-major nb :mail)
                 (put nb :activate (fn [item] (call-command :mail/read)))
                 nb)))
  (put buf :mailbox box)
  # Marks belong to the mailbox they were made in.
  (put buf :marked @{})
  (put buf :doomed @{})
  (put buf :show-recipients (sent-box? box))
  (put buf :search nil)
  (put buf :size-filter nil)
  (put buf :pages 1)
  (put buf :line 0)
  (fill buf)
  (buffer/goto buf [0 0])
  (buffer/show buf)
  buf)

(var start-sync "(sync) starts a sync with the server in the background." nil)

(defn- start-timer
  "Sync every so often, once mail has been opened in a running Dot."
  []
  (def ed (editor))
  (when (and (ed :channel) (not (status :timer)))
    (put status :timer true)
    (ev/spawn
      (forever
        (def minutes (settings/setting nil :mail/sync-minutes))
        (ev/sleep (if (> minutes 0) (* 60 minutes) 60))
        (when (and (> minutes 0) (not (status :syncing)))
          (editor/post (fn [] (protect (start-sync true)))))))))

(defcommand open "Read and write mail." []
  (def ed (editor))
  (editor/commit-composition)
  (if-let [buf (list-buffer-of)]
    (do (buffer/show buf) (protect (fill buf)))
    (let [boxes (let [[ok v] (protect (mailbox-list))] (if ok v []))
          inbox (or (find |(= ($ :role) "inbox") boxes)
                    (find |(= (string/ascii-lower ($ :name)) "inbox") boxes)
                    (first boxes))]
      (if inbox
        (do (show-mailbox inbox)
            (protect (drain))
            # Catch up straight away, quietly.
            (when (ed :channel) (protect (start-sync true))))
        # Nothing here yet: this is the first time. Set the store up
        # and fetch the mail, then show it.
        (do
          (when (status :syncing) (error "still fetching your mail for the first time"))
          (def res (run ;(neverest-args "init")))
          (unless (= 0 (res :status)) (error (string "mail: " (error-text res))))
          (put status :open-after true)
          (start-sync)
          (message "fetching your mail for the first time; it opens when it's here")))))
  (start-timer))

(defcommand mailboxes "Show another mailbox." []
  (def boxes (mailbox-list))
  (def now (get-in (list-buffer-of) [:mailbox :id]))
  (def box (prompts/choose "mailbox" (map |{:text ($ :name) :value $} boxes)
                :initial (find |(= ($ :id) now) boxes)))
  (when box (show-mailbox box)))

(defcommand refresh "List the mailbox again, leaving any search." []
  (def buf (or (list-buffer-of) (error "mail isn't open")))
  (put buf :search nil)
  (put buf :size-filter nil)
  (fill buf))

# Searching: ⠌ asks what to search by, again and again until the answer
# is empty, and for each what to look for. The messages must meet them
# all.

(def search-criteria
  "What a search can ask about: [name kind field]. Text goes to
  Himalaya's query; :all looks in the subject, the body and every
  address; dates are a day (2026-12-10, 10/12/2026); sizes, which Dot
  checks itself, take k, m or g (1k is 1024 bytes)."
  [["from" :text "from"] ["to" :text "to"] ["cc" :text "cc"] ["bcc" :text "bcc"]
   ["subject" :text "subject"] ["body" :text "body"] ["all text" :all nil]
   ["before" :date "before"] ["after" :date "after"] ["date" :date "date"]
   ["minimum size" :size :min] ["maximum size" :size :max] ["size" :size :exact]])

(defn- criterion-completer [text]
  (seq [[name] :in search-criteria :when (string/has-prefix? (string/ascii-lower text) name)] name))

(defn- criterion
  "The criterion `text` names: in full, or the only one it starts."
  [text]
  (def t (string/ascii-lower (string/trim text)))
  (or (find |(= t (first $)) search-criteria)
      (let [hits (filter |(string/has-prefix? t (first $)) search-criteria)]
        (when (= 1 (length hits)) (first hits)))))

(defn parse-size
  "Bytes in `text`: a number with k, m or g after it (1k = 1024 bytes),
  or nil."
  [text]
  (when-let [[n unit] (peg/match ~(* (any " ") (<- (* (some :d) (? (* "." (some :d)))))
                                     (any " ") (<- (any (range "az" "AZ"))) (any " ") -1)
                                 text)]
    (def mult (case (string/ascii-lower unit)
                "" 1 "b" 1 "k" 1024 "kb" 1024 "m" 1048576 "mb" 1048576
                "g" 1073741824 "gb" 1073741824 nil))
    (when mult (math/round (* (scan-number n) mult)))))

(defn- date-ok? [text]
  (truthy? (peg/match ~(* (+ (* (4 :d) (set "-/") (1 2 :d) (set "-/") (1 2 :d))
                            (* (1 2 :d) (set "-/") (1 2 :d) (set "-/") (4 :d))) -1)
                      (string/trim text))))

(defn- pattern [v]
  # A pattern for Himalaya's query: quoted, its own quotes taken out
  (string "\"" (string/replace-all "\"" "" v) "\""))

(defcommand search
  "Find messages in this mailbox: it asks what to search by (from, to,
  cc, bcc, subject, body, all text, before, after, date, minimum size,
  maximum size, size; spc+45 completes) until the answer is empty, and
  for each what to look for. The messages found meet them all."
  []
  (def buf (or (list-buffer-of) (error "mail isn't open")))
  (def clauses @[])
  (def sizes @{})
  (def said @[])
  (var ask "search by:")
  (forever
    (def answer (string/trim (prompts/read-string ask nil criterion-completer)))
    (when (empty? answer) (break))
    (if-let [[name kind field] (criterion answer)]
      (let [v (string/trim (prompts/read-string (string name ":")))]
        (set ask "and by:")
        (unless (empty? v)
          (case kind
            :text (array/push clauses (string field " " (pattern v)))
            :all (let [p (pattern v)]
                   (array/push clauses (string "(subject " p " or body " p " or address " p ")")))
            :date (if (date-ok? v)
                    (array/push clauses (string field " " v))
                    (error (string v " isn't a date: say 2026-12-10 or 10/12/2026")))
            :size (if-let [n (parse-size v)]
                    (put sizes field n)
                    (error (string v " isn't a size: say 500k or 2m"))))
          (array/push said (string name " " v))))
      (set ask (string answer "? search by:"))))
  (when (empty? said) (command/abandon))
  (put buf :search (unless (empty? clauses) (string/join clauses " and ")))
  (put buf :size-filter sizes)
  (put buf :pages 1)
  (put buf :line 0)
  (fill buf)
  (buffer/show buf)
  (def k (count |($ :id) (buf :items)))
  (message (string k (if (= k 1) " message" " messages") " found ("
                   (string/join said ", ") "); g lists the mailbox again")))

# ------------------------------------------------------------------
# One message

(defn- current-message
  "The message the cursor is on in the list, or the one being read:
  {:id :mailbox :envelope}."
  []
  (def buf (buffer/current))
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
    (program/run [(settings/setting nil :pandoc-program) "-f" "html" "-t" "plain" "--wrap=none"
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
  (when-let [t (parse-date (h :date))] (array/push lines (string "Date: " (files/date-text t))))
  (array/push lines (string "Subject: " (or (h :subject) "")))
  (def files (filter |(= ($ :role) "attachment") (get msg :parts [])))
  (unless (empty? files)
    (array/push lines (string "Attachments: "
                              (string/join (map |(string (or ($ :filename) "unnamed") " (" (files/size-text (get $ :size 0)) ")") files) ", "))))
  (def body (cond (and (msg :text) (not (empty? (string/trim (msg :text))))) (msg :text)
                  (msg :html) (html->text (msg :html))
                  ""))
  (string (string/join lines "\n") "\n\n"
          (string/trim (string/replace-all "\r" "" body))))

(defn- show-message [target]
  (def msg (himalaya "message" "read" "--seen" "-m" (target :mailbox) (target :id)))
  (def text (message-text msg))
  (def old (find |(= ($ :mode) :mail-message) (editor/buffers)))
  (when old (buffer/remove old))
  (def subject (string/trim (or (get-in msg [:headers :subject]) "")))
  (def buf (buffer/make :name (string "message: " (if (empty? subject) "(no subject)" subject))
                  :mode :mail-message :read-only true :text text))
  (buffer/add buf)
  (modes/set-major buf :mail-message)
  (put buf :mail (merge target {:headers (msg :headers) :parts (get msg :parts [])}))
  (settings/set-local buf :places/remember? false)
  # Start on what it says, the headers above.
  (buffer/goto buf [(inc (or (find-index empty? (buf :lines)) -1)) 0])
  # Reading it marks it read.
  (unless (has-flag? (get target :envelope {}) "seen")
    (protect (drain))
    (refresh-list (target :id)))
  buf)

(defcommand read "Read the message under the cursor." []
  (def buf (buffer/current))
  (def item (get-in buf [:items (buf :line)]))
  (cond
    (nil? item) nil
    (item :empty) nil
    (item :more) (do (put buf :pages (inc (get buf :pages 1)))
                     (def at (buf :line))
                     (fill buf)
                     (buffer/goto buf [at 0]))
    (show-message (current-message))))

(defn- step-message [step]
  (def target (current-message))
  (def lb (or (list-buffer-of) (error "mail isn't open")))
  (def envs (filter |($ :id) (lb :items)))
  (def i (find-index |(= ($ :id) (target :id)) envs))
  (def env (and i (get envs (+ i step))))
  (unless env (error (if (> step 0) "no more messages" "this is the first message")))
  (buffer/goto lb [(find-index |(= $ env) (lb :items)) 0])
  (show-message {:id (env :id) :mailbox (get-in lb [:mailbox :id]) :envelope env}))

(defcommand close
  "Close this message and go back to the mailbox (or, if that has been
  closed, to the buffer before)." []
  (def buf (buffer/current))
  (unless (= :mail-message (buf :mode)) (error "this isn't a message"))
  (def lb (list-buffer-of))
  (buffer/remove buf)
  (when lb (buffer/show lb)))

(defcommand next-message "Read the next message in the list." [] (step-message 1))
(defcommand previous-message "Read the previous message in the list." [] (step-message -1))

(defn- after-change
  "Messages were changed: show it in the store and the list, and leave
  a message that's gone."
  [target gone]
  (protect (drain))
  (when (and gone (get (buffer/current) :mail)) (buffer/remove (buffer/current)))
  (refresh-list (unless gone (get target :id))))

# ------------------------------------------------------------------
# Which messages a command acts on
#
# Space marks messages in the list (Dot's own marks, not the server's:
# + on the line). A command acts on the marked messages, if there are
# any; else on those in the region (spc+36 and the cursor); else on the
# one under the cursor, or the one being read. d marks for deletion (-
# on the line) and x sends what's so marked to the trash at once.

(defn- redraw-line
  "Show item `i` of the list again, with its marks."
  [buf i]
  (when-let [env (get-in buf [:items i])]
    (when (env :id) (put-in buf [:lines i] (native/utf8-decode (envelope-line buf env))))))

(defn- redraw-marks [buf] (for i 0 (length (buf :items)) (redraw-line buf i)))

(defn- targets
  "The messages a command acts on: [{:id :mailbox :envelope}], and
  whether they were the marked ones (marks are cleared once used)."
  []
  (def buf (buffer/current))
  (defn of [env] {:id (env :id) :mailbox (get-in buf [:mailbox :id]) :envelope env})
  (cond
    (buf :mail) [[(buf :mail)] false]
    (= (buf :mode) :mail)
    (let [items (filter |($ :id) (buf :items))
          marked (filter |(get-in buf [:marked ($ :id)]) items)]
      (cond
        (not (empty? marked)) [(map of marked) true]
        (buf :mark)
        (let [[a z] (sorted [(first (buf :mark)) (buf :line)])
              in-region (filter |($ :id) (array/slice (buf :items) a (inc z)))]
          (when (empty? in-region) (error "no message in the region"))
          [(map of in-region) false])
        [[(current-message)] false]))
    (error "no message here")))

(defn- how-many [ts one] (if (= 1 (length ts)) one (string (length ts) " messages")))

(defn- used-marks
  "After a command acted on marked messages or a region: the marks and
  the region are done with."
  [from-marks]
  (when-let [lb (list-buffer-of)]
    (when from-marks (put lb :marked @{}) (redraw-marks lb))
    (when (= lb (buffer/current)) (put lb :mark nil))))

(defcommand toggle-mark
  "Mark the message under the cursor, or unmark it: commands then act on
  the marked messages. The + at the start of its line shows it." []
  (def buf (buffer/current))
  (unless (= (buf :mode) :mail) (error "messages are marked in the mailbox"))
  (def env (get-in buf [:items (buf :line)]))
  (unless (and env (env :id)) (error "no message here"))
  (unless (buf :marked) (put buf :marked @{}))
  (put-in buf [:marked (env :id)] (if (get-in buf [:marked (env :id)]) nil true))
  (redraw-line buf (buf :line)))

(defn- set-all-marks [on]
  (def buf (buffer/current))
  (unless (= (buf :mode) :mail) (error "messages are marked in the mailbox"))
  (def shown (filter |($ :id) (buf :items)))
  (put buf :marked (if on (tabseq [e :in shown] (e :id) true) @{}))
  (redraw-marks buf)
  (def k (length shown))
  (message (if on (string k (if (= k 1) " message" " messages") " marked") "nothing marked")))

(defcommand mark-all "Mark every message shown, the whole list or what a search found." []
  (set-all-marks true))

(defcommand unmark-all "Unmark every message." []
  (set-all-marks false))

(defcommand delete
  "Mark messages for deletion (x then moves them to the trash) and move
  on to the next, or, if they all are, unmark them and stay: the marked
  messages, the region's, or this one. The - at the start of a line
  shows it." []
  (def [ts from-marks] (targets))
  (def lb (or (list-buffer-of) (error "the mailbox isn't open")))
  (unless (lb :doomed) (put lb :doomed @{}))
  (def all-doomed (all |(get-in lb [:doomed ($ :id)]) ts))
  (each t ts (put-in lb [:doomed (t :id)] (if all-doomed nil true)))
  (redraw-marks lb)
  (used-marks from-marks)
  # Marking moves on, in the list or in a message being read; at the
  # last message there's nowhere to go, which is no matter.
  (unless all-doomed
    (if (= lb (buffer/current))
      (when (< (lb :line) (dec (length (lb :items)))) (buffer/goto lb [(inc (lb :line)) 0]))
      (protect (step-message 1)))))

(defcommand expunge "Move the messages marked for deletion to the trash." []
  (def lb (or (list-buffer-of) (error "the mailbox isn't open")))
  (def ids (filter |(get-in lb [:doomed $]) (map |($ :id) (filter |($ :id) (lb :items)))))
  (when (empty? ids) (error "nothing is marked for deletion"))
  (himalaya "message" "delete" "-m" (get-in lb [:mailbox :id]) ;ids)
  (put lb :doomed @{})
  (each id ids (put-in lb [:marked id] nil))
  (after-change nil (truthy? (index-of (get-in (buffer/current) [:mail :id]) ids)))
  (message (string (how-many ids "a message") " moved to the trash")))

(defcommand move "Move messages to another mailbox: the marked ones, the region's, or this one." []
  (def [ts from-marks] (targets))
  (def box-id ((first ts) :mailbox))
  (def boxes (filter |(not= ($ :id) box-id) (mailbox-list)))
  (def box (prompts/choose (string "move " (how-many ts "it") " to") (map |{:text ($ :name) :value $} boxes)))
  (when box
    (himalaya "message" "move" "--from" box-id "--to" (box :id) ;(map |($ :id) ts))
    (used-marks from-marks)
    (after-change (first ts) true)
    (message (string (how-many ts "moved") (if (= 1 (length ts)) " to " " moved to ") (box :name)))))

(defn- toggle-message-flag
  "Give messages `flag`, or, if they all have it, take it off."
  [flag on-text off-text]
  (def [ts from-marks] (targets))
  (def lb (list-buffer-of))
  (defn env-of [t] (or (and lb (find |(= ($ :id) (t :id)) (lb :items))) (t :envelope) {}))
  (def has (all |(has-flag? (env-of $) flag) ts))
  (himalaya "flag" (if has "remove" "add") "-m" ((first ts) :mailbox) "-f" flag ;(map |($ :id) ts))
  (used-marks from-marks)
  (after-change (first ts) false)
  (message (string (if (= 1 (length ts)) "" (string (length ts) " messages ")) (if has off-text on-text))))

(defcommand toggle-unread "Mark messages unread, or read: the marked ones, the region's, or this one." []
  (toggle-message-flag "seen" "marked read" "marked unread"))

(defcommand toggle-flag "Flag messages, or take their flags off: the marked ones, the region's, or this one." []
  (toggle-message-flag "flagged" "flagged" "flag removed"))

(defcommand save-attachments "Save this message's attachments." []
  (def target (current-message))
  (def dir (paths/absolute (settings/setting nil :mail/attachments-folder)))
  (sh/create-dirs dir)
  (def res (himalaya "attachment" "download" "-m" (target :mailbox) "-d" dir (target :id)))
  (def saved (get res :attachments (get res :downloaded [])))
  (message (if (and (indexed? saved) (not (empty? saved)))
             (string "saved " (string/join (map |(or ($ :filename) (path/basename (or ($ :path) "a file"))) saved) ", ") " in " dir)
             (string "attachments saved in " dir))))

# ------------------------------------------------------------------
# Writing

(defn- compose-buffer
  "A buffer to write a message in, with a draft file behind it."
  [fields &opt source]
  (sh/create-dirs (drafts-dir))
  (def file (path/join (drafts-dir) (string (os/time) "-" (math/floor (* 1e4 (math/random))) ".draft")))
  (def head @[(string "To: " (string/join (get fields :to []) ", "))
              (string "Cc: " (string/join (get fields :cc []) ", "))
              (string "Subject: " (or (fields :subject) ""))])
  (when source (array/push head (string "Source: " (source :kind) " " (source :id) " " (source :mailbox))))
  (def body (string/replace-all "\r" "" (or (fields :body) "")))
  (def buf (buffer/make :name (string "draft: " (let [s (or (fields :subject) "")] (if (empty? s) "new message" s)))
                         :mode :mail-compose :file file
                         :text (string (string/join head "\n") "\n\n" (if (empty? body) "" (string "\n\n" body)))))
  (buffer/add buf)
  (modes/set-major buf :mail-compose)
  (settings/set-local buf :places/remember? false)
  # On the To line if it's empty, else where the words go.
  (buffer/goto buf (if (empty? (get fields :to [])) [0 4] [(inc (length head)) 0]))
  buf)

(defcommand compose "Write a new message." []
  (editor/commit-composition)
  (compose-buffer {}))

(defn- answer [kind & flags]
  (def target (current-message))
  (def fields (himalaya "message" kind "-m" (target :mailbox) ;flags (target :id)))
  (compose-buffer fields {:kind (if (index-of "-A" flags) "reply-all" kind) :id (target :id) :mailbox (target :mailbox)}))

(defcommand reply "Reply to the sender of this message." [] (answer "reply"))
(defcommand reply-all "Reply to everyone on this message." [] (answer "reply" "-A"))
(defcommand forward "Forward this message." [] (answer "forward"))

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

(defcommand attach "Attach a file to the message you're writing." [(file :file "attach")]
  (def buf (buffer/current))
  (def file (paths/absolute file))
  (unless (= :file (os/stat file :mode)) (error (string "no file " file)))
  # After the last header line.
  (def end (or (find-index |(empty? $) (buf :lines)) (buffer/line-count buf)))
  (def point (buffer/point buf))
  (buffer/goto buf [(max 0 (dec end)) (buffer/line-length buf (max 0 (dec end)))])
  (buffer/insert-string buf (string "\nAttach: " file))
  (buffer/goto buf (if (>= (first point) end) [(inc (first point)) (last point)] point))
  (message (string "attached " (path/basename file))))

(defcommand send "Send the message you're writing." []
  (def ed (editor))
  (editor/commit-composition)
  (def buf (buffer/current))
  (def draft (parse-draft (buffer/text buf)))
  (when (and (empty? (draft :to)) (empty? (draft :cc)) (empty? (draft :bcc)))
    (error "nobody to send it to; fill in the To line"))
  (each f (draft :attach)
    (unless (= :file (os/stat (paths/absolute f) :mode)) (error (string "no file " f " to attach"))))
  (def everyone (array/concat @[] (draft :to) (draft :cc) (draft :bcc)))
  (unless (prompts/y-or-n? (string "send to " (string/join everyone ", ")
                           (if (empty? (draft :subject)) ", with no subject" "") "?"))
    (command/abandon))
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
      (mapcat |["--attach" (paths/absolute $)] (draft :attach))
      @["--send"]
      (if (and source (index-of (source :kind) ["reply" "reply-all" "forward"])) @[(source :id)] @[])))
  (defer (protect (os/rm body-file))
    (himalaya ;args))
  # It's in the queue: the draft has done its job.
  (protect (os/rm (buf :file)))
  (put buf :modified false)
  (buffer/remove buf)
  (def waiting (protect (drain)))
  (refresh-list)
  (if (and (settings/setting nil :mail/send-at-once?) (ed :channel))
    (do
      # A sync already running may have started before this was queued:
      # another follows it.
      (if (status :syncing) (put status :sync-again true) (protect (start-sync true)))
      (message "sending"))
    (message "queued; it goes at the next sync")))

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

(set start-sync
  (fn start-sync [&opt quiet]
    (when (status :syncing) (error "mail is already syncing"))
    (def proc (program/spawn (neverest-args "sync")))
    (put status :syncing true)
    (def limit (settings/setting nil :mail/sync-timeout))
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
        (program/stop proc)))
    (ev/spawn
      (def [out err] (ev/gather (ev/read (proc :out) :all) (ev/read (proc :err) :all)))
      (os/proc-wait proc)
      (:close proc)
      (def last-line (last (filter |(not (empty? $)) (string/split "\n" (string (or out ""))))))
      (editor/post
            (fn []
              (def ed (editor))
              (put status :syncing false)
              (put status :proc nil)
              (def s (cond (status :timed-out) {:error "the sync took too long and was stopped; the next one carries on"}
                           last-line (sync-summary last-line)
                           {:error (or (first (filter |(not (empty? $)) (string/split "\n" (string (or err ""))))) "the sync failed")}))
              (unless (or (s :offline) (s :error)) (put status :last-sync (os/time)))
              (put status :last-error (cond (s :offline) "no connection" (s :error)))
              (protect (drain))
              (refresh-list)
              # The first fetch was asked for by opening mail: open it now.
              (when (status :open-after)
                (put status :open-after nil)
                (unless (or (s :offline) (s :error))
                  (protect (call-command :mail/open))))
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
              (each t (drop 1 troubles) (array/push (ed :message-log) (string "mail: " t)))
              # A quiet sync speaks only when there's news, or trouble.
              (cond
                (and quiet (or (> (get s :new 0) 0) (> (get s :sent 0) 0) (not (empty? troubles))))
                (message (string "mail: " (string/join (filter |(not= $ "no connection") parts) ", ")))
                quiet nil
                (message (string "mail: " (if (empty? parts) "nothing new" (string/join parts ", ")))))
              # Something was sent while this ran: its sync now.
              (when (status :sync-again)
                (put status :sync-again nil)
                (protect (start-sync true))))))
    proc))

(defcommand sync "Sync mail with the server now." []
  (start-sync)
  (message "syncing mail"))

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

(defn- list-info [buf]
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

(defn- message-info [buf]
  (def h (get-in buf [:mail :headers] {}))
  (string/join (filter truthy? [(string "from " (string/join (map person (get h :from [])) ", "))
                                (standing)])
               ", "))

(defmode mail "A mailbox: one message a line, newest first."
  :parent :list :title "Mail"
  :info list-info
  :bindings {(key/letter "14") :mail/compose          # c
             (key/letter "1235") :mail/reply          # r
             (key/letter "1") :mail/reply-all         # a
             (key/letter "124") :mail/forward         # f
             (key/letter "145") :mail/delete          # d: mark for deletion
             (key/letter "1346") :mail/expunge        # x: delete what's so marked
             (key/letter "") :mail/toggle-mark        # space
             (key/letter "134") :mail/move            # m
             (key/letter "12") :mail/mailboxes        # b
             (key/letter "136") :mail/toggle-unread   # u
             (key/letter "2345") :mail/toggle-flag    # t
             (key/letter "34") :mail/search           # /: search by criteria
             (key/letter "178") :mail/mark-all        # ⣁: mark everything shown
             (key/letter "13678") :mail/unmark-all    # ⣥: unmark everything
             (key/letter "1245") :mail/refresh        # g
             (key/letter "234") :mail/sync})          # s

(defmode mail-message "A message being read."
  :parent :text :title "Message"
  :info message-info
  :bindings {(key/letter "14") :mail/compose
             (key/letter "1235") :mail/reply
             (key/letter "1") :mail/reply-all
             (key/letter "124") :mail/forward
             (key/letter "145") :mail/delete
             (key/letter "1346") :mail/expunge        # x
             (key/letter "134") :mail/move
             (key/letter "136") :mail/toggle-unread
             (key/letter "2345") :mail/toggle-flag
             (key/letter "1345") :mail/next-message           # n
             (key/letter "1234") :mail/previous-message       # p
             (key/letter "1236") :mail/save-attachments   # v
             (key/letter "12345") :mail/close         # q
             (key/letter "7") :mail/close             # backspace: back to the mailbox
             (key/chord "7") :mail/close
             (key/letter "234") :mail/sync})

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
  (while (and (< i l) (not (buffer/blank-line? buf i))) (++ i))
  (and (= i l) (< l (buffer/line-count buf)) (not (buffer/blank-line? buf l))))

(each m [:mail-message-mode :mail-compose-mode]
  (hooks/add-hook m (fn [buf] (put buf :line-alone? header-line?))))

(apps/register "mail" :mail/open)
