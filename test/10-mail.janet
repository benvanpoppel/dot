# test/10-mail.janet - tests: mail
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

# Tests: mail.

(import spork/sh)
(import ../dot/cells)
(import ../dot/keys)
(import ../dot/display)
(import ../dot/buffer :as b)
(import ../dot/render :as r)
(import ../dot/commands :as e)
(import ../dot/tables)
(import ../dot/formats :as f)
(import ../dot/customise)
(import ../dot/janet :as jm)
(import ../dot/files :as fm)
(import ../dot/archives :as ar)
(import ../dot/document :as doc)
(import ../dot/places :as pl)
(import ../dot/writing :as w)
(import ../dot/shell)
(import ../dot/mail)
(import ../dot/json)
(import ../dot/settings :as s)
(import ../dot/config)
(import ../dot/native :as n)
(use ./helpers)

(print "-- mail")

(check "mail dates are read, whatever their zone"
       (and (= (mail/parse-date "2026-11-11T21:30:00Z") (mail/parse-date "2026-11-12T08:30:00+11:00"))
            (= 3600 (- (mail/parse-date "2026-11-11T21:30:00Z") (mail/parse-date "2026-11-11T21:30:00+01:00")))
            (nil? (mail/parse-date nil))))

(check "a draft is its headers, a blank line, and the words"
       (deep= @{:to @["a@x.org" "B <b@x.org>"] :cc @[] :bcc @["c@x.org"] :subject "Hello there"
                :attach @["/tmp/f.txt"] :source {:kind "reply" :id "5" :mailbox "acct/imap/My Box"}
                :body "First.\n\nSecond: with a colon."}
              (mail/parse-draft "To: a@x.org, B <b@x.org>\nCc: \nBcc: c@x.org\nSubject: Hello there\nAttach: /tmp/f.txt\nSource: reply 5 acct/imap/My Box\n\nFirst.\n\nSecond: with a colon.\n")))


# Mail written as a web page.
(defn html-body [html]
  (def text (mail/message-text {:headers {:subject "S"} :html html}))
  (string/slice text (+ 2 (string/find "\n\n" text))))

(check "a table laid out as columns reads its cells in turn, not as a grid"
       (= "Welcome\n\nOur news this week.\n\nMenu\n\nHome"
          (html-body (string "<table><tr><td><h1>Welcome</h1><p>Our news this week.</p></td>"
                             "<td><p>Menu</p><p>Home</p></td></tr></table>"))))
(check "and so do tables inside tables"
       (= "Hello there\n\nInside\n\nmore"
          (html-body (string "<table><tr><td><table><tr><td>Hello there</td></tr></table>"
                             "<table><tr><td><p>Inside</p><p>more</p></td></tr></table></td></tr></table>"))))
(check "a table of data is a row a line"
       (= "Item | Price\n\nTea | $4\n\nCake | $6"
          (html-body (string "<table><tr><th>Item</th><th>Price</th></tr>"
                             "<tr><td>Tea</td><td>$4</td></tr><tr><td>Cake</td><td>$6</td></tr></table>"))))

(let [ed (editor-with "notes")
      other (e/current ed)
      lst (b/new :name "mail" :mode :mail :read-only true :text "* Ada, Lunch")
      msg (b/new :name "message" :mode :mail-message :read-only true :text "From: Ada\n\nHi")]
  (e/add-buffer ed lst)
  (e/add-buffer ed msg)
  (e/show-buffer ed other)
  (e/show-buffer ed msg)
  (send ed (typed "12345"))
  (check "q closes a message and goes back to the mailbox, whatever was shown between"
         (and (= lst (e/current ed)) (not (index-of msg (ed :buffers)))))
  (e/add-buffer ed msg)
  (e/remove-buffer ed lst)
  (e/show-buffer ed msg)
  (send ed (typed "12345"))
  (check "with the mailbox closed, it goes back to the buffer before"
         (and (= other (e/current ed)) (not (index-of msg (ed :buffers)))))
  (e/add-buffer ed lst)
  (e/add-buffer ed msg)
  (send ed (typed "7"))
  (check "backspace goes back to the mailbox too" (and (= lst (e/current ed)) (not (index-of msg (ed :buffers))))))

# Marking, and which messages a command acts on, against a stand-in for
# Himalaya that notes what it's asked.
(let [log (string (os/getenv "TMPDIR" "/tmp") "/dot-fake-himalaya.log")
      maildir (string (os/getenv "DOT_HOME") "/mail")]
  (when (os/stat log) (os/rm log))
  (os/setenv "FAKE_HIMALAYA_LOG" log)
  (sh/create-dirs maildir)
  (spit (string maildir "/himalaya.toml") "[accounts.test]\n")
  (spit (string maildir "/neverest.toml") "")
  (s/set-global :mail/himalaya-program (string (os/cwd) "/test/mail/fake_himalaya.py"))
  (s/set-global :mail/neverest-program "true")
  (defn asked [] (map |(json/decode $) (filter |(not (empty? $)) (string/split "\n" (string (slurp log))))))
  (defn asked-to [what] (filter |(= what (take 2 $)) (asked)))
  (def ed (editor-with ""))
  (e/call-command ed :mail/open)
  (def buf (e/current ed))
  (check "the mailbox opens on the stand-in" (and (= :mail (buf :mode)) (= 3 (length (filter |($ :id) (buf :items))))))
  (put ed :message nil)
  (send ed (typed ""))
  (check "space marks a message, staying on it, and says nothing"
         (and (string/has-prefix? "+ " (n/utf8-encode (in (buf :lines) 0)))
              (= 0 (buf :line)) (nil? (ed :message))))
  (send ed (typed ""))
  (check "space again unmarks it, staying put"
         (and (not (string/has-prefix? "+ " (n/utf8-encode (in (buf :lines) 0)))) (= 0 (buf :line))))
  (send ed (typed "") (chord "4") (typed ""))
  (send ed (typed "145"))
  (check "d marks the marked messages for deletion, the marks done with, and moves on, saying nothing"
         (and (string/has-prefix? "- " (n/utf8-encode (in (buf :lines) 0)))
              (string/has-prefix? "- " (n/utf8-encode (in (buf :lines) 1)))
              (not (string/find "+ " (n/utf8-encode (in (buf :lines) 0))))
              (= 2 (buf :line)) (nil? (ed :message))))
  (send ed (chord "1"))
  (send ed (typed "145"))
  (check "d on a message marked for deletion unmarks it, and stays"
         (and (not (string/has-prefix? "- " (n/utf8-encode (in (buf :lines) 1)))) (= 1 (buf :line))))
  (send ed (typed "145"))
  (check "and d again marks it, moving on" (and (string/has-prefix? "- " (n/utf8-encode (in (buf :lines) 1)))
                                                 (= 2 (buf :line))))
  (send ed (typed "1346"))
  (check "x sends what's marked for deletion to the trash, in one go"
         (deep= @[@["message" "delete" "-m" "INBOX" "3" "2"]] (asked-to ["message" "delete"])))
  (put buf :mark [0 0])
  (b/goto buf [2 0])
  (send ed (typed "2345"))
  (check "with no marks, t acts on the region: flags them all, as not all are"
         (deep= @["flag" "add" "-m" "INBOX" "-f" "flagged" "3" "2" "1"] (last (asked-to ["flag" "add"]))))
  (b/goto buf [0 0])
  (send ed (typed "136"))
  (check "with neither, u acts on the message under the cursor"
         (deep= @["flag" "add" "-m" "INBOX" "-f" "seen" "3"] (last (asked-to ["flag" "add"]))))
  (s/set-global :mail/himalaya-program "himalaya")
  (s/set-global :mail/neverest-program "neverest")
  (os/rm log))

(let [ed (editor-with "")
      draft (b/new :name "draft" :text "To: a@x.org\nCc: \nSubject: Hi\n\nFirst line of words\nand the second.\n\nMore.")]
  (e/add-buffer ed draft)
  (e/set-major-mode ed draft :mail-compose)
  (check "in a message being written, each header keeps a line of its own"
         (and (= :reflow (r/wrap-mode draft))
              (deep= [0 0] (r/block-of draft 0)) (deep= [1 1] (r/block-of draft 1))
              (deep= [2 2] (r/block-of draft 2))))
  (check "while the words below reflow" (deep= [4 5] (r/block-of draft 5)))
  (e/redraw ed)
  (b/goto draft [1 0])
  (e/redraw ed)
  (check "so the display shows the Cc field alone"
         (let [ps (filter truthy? (get-in ed [:frame :positions]))]
           (and (not (empty? ps)) (all |(= 1 (first $)) ps))))
  (send ed (chord "12") (typed "2456"))
  (check "spc+b w keeps every line apart in this buffer"
         (and (= :lines (r/wrap-mode draft)) (deep= [5 5] (r/block-of draft 5)))))

(e/load-module "mail")
(check "mail goes at once unless mail/send-at-once? is turned off"
       (and (= true (s/setting nil :mail/send-at-once?))
            (= :boolean (get-in e/all-settings [:mail/send-at-once? :type]))))

# What a sync reports, in words.
(let [s (mail/sync-summary
          (json/encode {:accounts [{:report {:item {:patch []} :collection {:patch []}
                                             :submitted [{:id 1 :collection "INBOX" :subject "Hello"
                                                          :error "550 sender not allowed" :parked true :uncertain false}
                                                         {:id 2 :collection "INBOX" :subject "Fine"}]
                                             :parked [{:id 1 :collection "INBOX" :action "submit" :error "550 sender not allowed"}]
                                             :rejected [{:side "imap" :collection "[Gmail]/Sent Mail" :id "7"
                                                         :action "append" :reason "NO not allowed"}]}}]}))]
  (check "a failed send isn't counted as sent" (= 1 (s :sent)))
  (check "it says which send failed and why, once though it's also put aside"
         (deep= @["couldn't send \"Hello\": 550 sender not allowed"
                  "the server wouldn't append in [Gmail]/Sent Mail: NO not allowed"]
                (s :troubles))))

(defn- have-python-module? [name]
  (= 0 (os/execute ["python3" "-c" (string "import " name)] :p {:err (sh/devnull) :out (sh/devnull)})))

(if (not (and (e/find-program "himalaya") (e/find-program "neverest") (e/find-program "pymap")
              (have-python-module? "aiosmtpd")))
  (print "skipped: needs himalaya and neverest (make mail), and pymap and aiosmtpd from pip, for a test mail server")
  (let [home (string (os/getenv "TMPDIR" "/tmp") "/dot-mail-test")
        imap-port "11143"
        smtp-port "11025"
        here (string (os/cwd) "/test/mail")
        sent (string home "/sent")
        saved (string home "/saved")]
    (sh/rm home)
    (sh/create-dirs (string home "/mail"))
    (os/setenv "DOT_HOME" home)
    (def null (sh/devnull))
    (def imap (os/spawn ["pymap" "--port" imap-port "dict" "--demo-data"] :p {:out null :err null}))
    (def smtp (os/spawn ["python3" (string here "/smtp_sink.py") smtp-port sent] :p {:out null :err null}))
    (defn seed [& args] (sh/exec-slurp "python3" (string here "/seed.py") imap-port ;args))
    (defn on-server [box] (json/decode (seed "dump" box)))
    (defn sent-mail [] (if (os/stat sent) (map |(string (slurp (string sent "/" $))) (sort (os/dir sent))) @[]))
    (defer (do (os/proc-kill imap) (os/proc-kill smtp) (os/setenv "DOT_HOME" test-home))
      # Wait for the servers, then fill the mailbox.
      (var up false)
      (for _ 0 100
        (unless up
          (ev/sleep 0.1)
          (set up (and (first (protect (:close (net/connect "127.0.0.1" imap-port))))
                       (first (protect (:close (net/connect "127.0.0.1" smtp-port))))))))
      (seed "init")
      (spit (string home "/mail/neverest.toml")
            (string "[accounts.test]\nconnections = 1\nimap.server = \"imap://127.0.0.1:" imap-port "\"\n"
                    "imap.sasl.plain.username = \"demouser\"\nimap.sasl.plain.password.raw = \"demopass\"\n"
                    "imap.collection.create = true\nimap.collection.delete = false\n"
                    "imap.item.create = true\nimap.item.delete = true\n"
                    "store.root = \"" home "/store\"\nsmtp.server = \"smtp://127.0.0.1:" smtp-port "\"\n"))
      (spit (string home "/mail/himalaya.toml")
            (string "[accounts.test]\nemail = \"demouser@example.com\"\ndisplay-name = \"Demo User\"\n"
                    "pimdir.root = \"" home "/store\"\npimdir.account = \"test\"\n"
                    "mailbox.alias.trash = \"test/imap/Trash\"\nmailbox.alias.sent = \"test/imap/Sent\"\n"))
      (s/set-global :mail/attachments-folder saved)
      (sh/exec-slurp (e/find-program "neverest") "-c" (string home "/mail/neverest.toml") "init")
      (def ed (editor-with ""))
      (check "the account is the first in himalaya.toml" (= "test" (mail/account)))
      (e/call-command ed :mail/sync)
      (synced ed)
      (check "the first sync fetches what's on the server"
             (string/has-prefix? "mail: 6 new" (get-in ed [:message :text])))
      (send ed (chord "124") (typed "134") (typed "134"))
      (def lst (e/current ed))
      (def lines (string/split "\n" (text-of ed)))
      # The test messages carry fixed dates; how they read depends on today.
      (def lunch-date (fm/date-text (mail/parse-date "2026-11-12T08:30:00+11:00")))
      (check "spc+f m m lists the inbox, newest first, unread starred"
             (and (= :mail (lst :mode))
                  (= (string "* Ada Lovelace, Lunch on Friday?, " lunch-date ", attachment") (in lines 0))
                  (string/has-prefix? "* News, Newsletter, " (in lines 1))))
      (check "spc+i says how things stand"
             (and (string/find "INBOX, 6 messages, 4 unread, synced a minute ago" (e/mode-line ed lst))))
      (send ed (typed "8"))
      (def msg (e/current ed))
      (check "return opens the message on its words, headers above"
             (and (= :mail-message (msg :mode)) (= "Hi," (line-at-cursor ed))
                  (= "message: Lunch on Friday?" (msg :name))
                  (string/has-prefix? (string "From: Ada Lovelace <ada@example.com>\nTo: Demo User <demouser@example.com>, bob@example.com\nCc: carol@example.com\nDate: " lunch-date "\nSubject: Lunch on Friday?\nAttachments: menu.txt (10 bytes)\n\nHi,\n\nAre you free") (text-of ed))))
      (check "reading it marks it read" (string/has-prefix? "Ada Lovelace, Lunch" (b/line-string lst 0)))
      (send ed (typed "1236"))
      (check "v saves its attachments" (= "menu text\n" (string (slurp (string saved "/menu.txt")))))
      (send ed (typed "1345"))
      (check "n reads the next; a web-page message becomes text"
             (string/has-suffix? "Subject: Newsletter\n\nBig news\n\nOnly HTML here." (text-of ed)))
      (send ed (typed "1234") (typed "136"))
      (check "p goes back; u marks it unread again"
             (and (= "marked unread" (get-in ed [:message :text])) (string/has-prefix? "* Ada" (b/line-string lst 0))))
      (send ed (typed "2345"))
      (check "t flags it" (string/has-prefix? "* ! Ada" (b/line-string lst 0)))
      # Replying.
      (send ed (typed "1"))
      (def draft (e/current ed))
      (check "a replies to everyone, quoting the message"
             (and (= :mail-compose (draft :mode))
                  (string/has-prefix? "To: Ada Lovelace <ada@example.com>\nCc: bob@example.com, carol@example.com\nSubject: Re: Lunch on Friday?\nSource: reply-all " (text-of ed))
                  (string/has-suffix? "\n\n\n\n> Hi,\n> \n> Are you free for lunch on Friday? The usual place.\n> Bring the notes.\n> \n> Ada" (text-of ed))
                  (= "" (line-at-cursor ed))))
      (b/insert-string draft "Yes, see you there.")
      (def attachment (string home "/notes.txt"))
      (spit attachment "the notes\n")
      (send ed (chord "134") (typed "1") ;(comp attachment) (typed "8"))
      (check "spc+m a attaches a file, as a header line"
             (and (string/find (string "\nAttach: " attachment "\n\nYes, see you there.") (text-of ed))
                  (= "Yes, see you there." (line-at-cursor ed))))
      (send ed (chord "134") (typed "234"))
      (check "spc+m s asks before sending" (ed :waiting))
      (send ed (typed "13456"))
      (check "then queues it, with no connection needed"
             (and (= "queued; it goes at the next sync" (get-in ed [:message :text]))
                  (not (index-of draft (ed :buffers))) (empty? (sent-mail))
                  (string/find "waiting to go" (e/mode-line ed lst))))
      (put ed :buffer lst) (e/redraw ed)
      (send ed (typed "234"))
      (synced ed)
      (check "s syncs, and the message goes" (string/find "1 sent" (get-in ed [:message :text])))
      (def out (first (sent-mail)))
      (check "as a reply, to everyone, with the attachment, the quote once"
             (and out (string/find "In-Reply-To: <lunch1@example.com>" out)
                  (string/find "X-Envelope-To: ada@example.com,bob@example.com,carol@example.com" out)
                  (string/find "Subject: Re: Lunch on Friday?" out)
                  (string/find "filename=notes.txt" out)
                  (string/find "Yes, see you there." out)
                  (= 1 (length (string/find-all "> Are you free" out)))))
      (check "the server has the flags you set" (find |(deep= $ @["Lunch on Friday?" @["\\Answered" "\\Flagged"]])
                                                       (map |(array (first $) (sort (last $))) (on-server "INBOX"))))
      # New mail.
      (seed "new")
      (send ed (typed "234"))
      (synced ed)
      (check "new mail comes at the next sync" (and (string/find "1 new" (get-in ed [:message :text]))
                                                    (string/has-prefix? "* Grace, Fresh arrival, " (b/line-string lst 0))))
      # Moving, searching, other mailboxes.
      (send ed (typed "134"))
      (check "m asks where to move it" (ed :waiting))
      (send ed ;(type-braille "⠁") (typed "8"))
      (check "and moves it" (and (= "moved to Archive" (get-in ed [:message :text]))
                                 (not (string/find "Fresh arrival" (text-of ed)))))
      (send ed (typed "234"))
      (synced ed)
      (check "the server follows at the next sync"
             (and (deep= @[@["Fresh arrival" @[]]] (on-server "Archive"))
                  (not (find |(= "Fresh arrival" (first $)) (on-server "INBOX")))))
      (send ed (typed "34"))
      (check "/ asks what to search by" (and (ed :waiting) (string/has-prefix? (label-braille "search by:") (prompt-text ed))))
      (send ed ;(type-braille "⠁⠇⠇⠀⠞⠑⠭⠞") (typed "8") ;(type-braille "⠇⠥⠝⠉⠓") (typed "8"))
      (check "then asks for more, until the answer is empty" (and (ed :waiting) (string/has-prefix? (label-braille "and by:") (prompt-text ed))))
      (send ed (typed "8"))
      (check "/ finds messages" (and (= "Ada Lovelace, Lunch on Friday?" (string/slice (b/line-string lst 0) 4 34))
                                     (= 1 (b/line-count lst)) (string/find "1 message found" (get-in ed [:message :text]))))
      (send ed (typed "1245"))
      (check "g lists the mailbox again" (> (b/line-count lst) 3))
      # Criteria together: a name, completed from its start, and a size
      (send ed (typed "34") ;(type-braille "⠋⠗") (typed "8") ;(type-braille "⠁⠙⠁") (typed "8")
            ;(type-braille "⠎⠥⠃") (typed "8") ;(type-braille "⠋⠗⠊⠙⠁⠽") (typed "8") (typed "8"))
      (check "criteria together find what meets them all"
             (and (= 1 (b/line-count lst)) (string/find "Lunch on Friday?" (b/line-string lst 0))
                  (string/find "from ada, subject friday" (get-in ed [:message :text]))))
      (send ed (typed "1245") (typed "34") ;(type-braille "⠍⠁⠭⠊⠍⠥⠍⠀⠎⠊⠵⠑") (typed "8") ;(type-braille "⠼⠁") (typed "8") (typed "8"))
      (check "sizes are Dot's own check" (= "nothing found" (text-of ed)))
      (send ed (typed "1245") (typed "34") ;(type-braille "⠟⠥⠊⠝⠉⠑") (typed "8"))
      (check "a name that isn't a criterion is asked again" (and (ed :waiting) (string/find (label-braille "quince?") (prompt-text ed))))
      (send ed (chord "123456"))
      (send ed (typed "1245"))
      (send ed (typed "178"))
      (check "⣁ marks every message shown"
             (all |(string/has-prefix? "+ " (string/slice (b/line-string lst $) (if (string/has-prefix? "* " (b/line-string lst $)) 2 0)))
                  (range (b/line-count lst))))
      (send ed (typed "13678"))
      (check "and ⣥ unmarks them" (empty? (lst :marked)))
      (send ed (typed "12"))
      (check "b asks which mailbox, starting on this one" (and (ed :waiting) (= "⠠⠠⠔⠃⠕⠭" (prompt-text ed))))
      (send ed ;(type-braille "⠁") (typed "8"))
      (check "and shows it" (and (= "Archive" (get-in lst [:mailbox :name]))
                                        (string/has-prefix? "* Grace, Fresh arrival" (text-of ed))))
      (send ed (typed "145") (typed "1346"))
      (check "d marks a message for deletion, and x moves it to the trash"
             (and (= "a message moved to the trash" (get-in ed [:message :text]))
                  (= "no messages" (text-of ed))))
      # A new message.
      (send ed (typed "14"))
      (def fresh (e/current ed))
      (check "c starts a new message on its To line" (and (= "To: \nCc: \nSubject: \n\n" (text-of ed)) (deep= [0 4] (b/point fresh))))
      (send ed (chord "134") (typed "234"))
      (check "it won't send to nobody" (string/has-prefix? "nobody to send it to" (get-in ed [:message :text])))
      (b/insert-string fresh "grace@example.com")
      (b/goto fresh [2 9]) (b/insert-string fresh "Thanks")
      (b/goto fresh [4 0]) (b/insert-string fresh "Got it.")
      (send ed (chord "124") (typed "234"))
      (check "spc+f s saves it as a draft" (and (os/stat (fresh :file)) (string/has-suffix? ".draft" (fresh :file))))
      (e/remove-buffer ed fresh)
      (e/visit ed (fresh :file))
      (check "a draft opens ready to carry on" (= :mail-compose ((e/current ed) :mode)))
      (send ed (chord "134") (typed "234") (typed "13456"))
      (check "sending removes the draft" (not (os/stat (fresh :file))))
      # No connection.
      (def cfg (string home "/mail/neverest.toml"))
      (def good (slurp cfg))
      (spit cfg (string/replace imap-port "11199" good))
      (put ed :buffer lst) (e/redraw ed)
      (send ed (typed "234"))
      (synced ed)
      (check "with no connection it says so, and what's waiting"
             (and (string/has-prefix? "mail: no connection" (get-in ed [:message :text]))
                  (string/find "waiting to go" (get-in ed [:message :text]))
                  (= 1 (length (sent-mail)))))
      (check "and mail can still be read" (do (send ed (typed "12")) (send ed ;(type-braille "⠊") (typed "8") (typed "8"))
                                            (= :mail-message ((e/current ed) :mode))))
      (spit cfg good)
      (send ed (typed "234"))
      (synced ed)
      (check "back on line, it goes" (and (= 2 (length (sent-mail))) (string/find "Got it." (last (sent-mail))))))
    (s/set-global :mail/attachments-folder "~/Downloads")
    (sh/rm home)))

(finish)
