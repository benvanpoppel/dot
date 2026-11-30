# dot/wifi.janet - WiFi, through NetworkManager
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


# WiFi: wifi on the spc+13478 menu, or wifi/networks. A list of the
# networks in range, strongest first, then those saved but not here.
#
#   return   join the network (on the one joined, leave it)
#   d / x    mark a saved network to be forgotten / forget those marked
#   g        look again
#   h        join a network that doesn't say its name
#   o        WiFi off, or on again
#
# NetworkManager's nmcli does the work. A passphrase goes to it on its
# standard input, never as an argument, which anyone on the machine
# could read.

(import ./native :as n)
(import ./buffer :as b)
(import ./commands :prefix "")

(defgroup wifi "WiFi." :parent :dot)

(defsetting wifi/program "nmcli"
  "NetworkManager's program, which Dot sets WiFi up through."
  :type :string :group :wifi)

# ------------------------------------------------------------------
# nmcli

(defn- nmcli
  "What nmcli prints; an error, in its words, if it fails."
  [args &opt input]
  (def prog (or (find-program (setting nil :wifi/program))
                (error "can't find nmcli; WiFi needs NetworkManager")))
  (def r (program-result [prog ;args] input))
  (unless (= 0 (r :status))
    (def said (string/trim (r :err)))
    (def line (first (string/split "\n" said)))
    (error (if (empty? line) "NetworkManager couldn't do that"
             (if (string/has-prefix? "Error: " line) (string/slice line 7) line))))
  (r :out))

(defn split-fields
  "The fields of a line of nmcli's terse output: colons between, and a
  backslash before a colon or backslash within one."
  [line]
  (def out @[])
  (def field @"")
  (var escaped false)
  (each c line
    (cond
      escaped (do (buffer/push field c) (set escaped false))
      (= c (chr "\\")) (set escaped true)
      (= c (chr ":")) (do (array/push out (string field)) (buffer/clear field))
      (buffer/push field c)))
  (array/push out (string field))
  out)

(defn- lines-of [text] (filter |(not (empty? $)) (string/split "\n" text)))

(defn- saved-networks
  "Saved WiFi networks: name -> the profile's id."
  []
  (def out @{})
  (each l (lines-of (nmcli ["-t" "-f" "UUID,TYPE" "connection" "show"]))
    (def [uuid kind] (split-fields l))
    (when (= kind "802-11-wireless")
      (def ssid (string/trimr (nmcli ["-e" "no" "-g" "802-11-wireless.ssid" "connection" "show" "uuid" uuid]) "\n"))
      (unless (empty? ssid) (put out ssid uuid))))
  out)

(defn networks
  "The networks in range, the joined one first, then by strength, then
  those saved but not in range: [{:ssid :signal :security :joined :uuid}].
  With `fresh`, NetworkManager looks again first."
  [fresh]
  (def saved (saved-networks))
  (def seen @{})
  (each l (lines-of (nmcli ["-t" "-f" "IN-USE,SIGNAL,SECURITY,SSID" "device" "wifi" "list"
                            "--rescan" (if fresh "yes" "no")]))
    (def [in-use signal security ssid] (split-fields l))
    (unless (or (nil? ssid) (empty? ssid))
      # A network may have several stations: the one joined, or the strongest.
      (def old (seen ssid))
      (def net {:ssid ssid :signal (or (scan-number signal) 0) :security security
                :joined (or (= in-use "*") (truthy? (and old (old :joined)))) :uuid (saved ssid)})
      (put seen ssid (if (and old (> (old :signal) (net :signal)))
                       (merge old {:joined (net :joined)}) net))))
  (def out (sort-by |[(if ($ :joined) 0 1) (- ($ :signal)) ($ :ssid)] (values seen)))
  (def away (sort (filter |(nil? (seen $)) (keys saved))))
  (array/concat out (map |{:ssid $ :uuid (saved $)} away)))

# ------------------------------------------------------------------
# The list

(defn- printable [text] (string/from-bytes ;(map |(if (< $ 32) 32 $) (string/bytes text))))

(defn- line-for [buf net]
  (string (if (get-in buf [:doomed (net :ssid)]) "- " "")
          (if (net :joined) "* " "")
          (printable (net :ssid))
          (if (net :signal) (string ", " (net :signal) " percent") ", not in range")
          (cond (nil? (net :security)) ""
                (empty? (net :security)) ", open"
                (string/find "802.1X" (net :security)) ", needs a login"
                "")
          (if (net :uuid) ", saved" "")))

(defn- show [buf nets]
  (set-list-items buf nets |(line-for buf $) |($ :ssid)))

(defn- in-background
  "Run `work` without holding anything up, then `done` with the editor
  and what it gave. A failure is said."
  [ed work done]
  (ev/spawn
    (def [ok res] (protect (work)))
    (post ed (fn [ed] (if ok (done ed res) (error-message ed (string res)))))))

(defn- open? [ed buf] (index-of buf (ed :buffers)))

(defn- refresh
  "Look again, and show what's there if the list is still open; then
  `said`, if anything."
  [ed buf fresh &opt said]
  (in-background ed
    # Asked too often, NetworkManager won't look again; what it has will do.
    (fn [] (def [ok res] (protect (networks fresh))) (if ok res (networks false)))
    (fn [ed nets]
      (when (open? ed buf) (show buf nets))
      (when said (message ed said)))))

(defn- busy [buf] (when (buf :joining) (error "still joining a network")))

(defn- attempt
  "Do `work` to a network, saying `doing` meanwhile and `did` after."
  [ed buf doing did work]
  (busy buf)
  (put buf :joining true)
  (message ed doing)
  (in-background ed
    (fn [] (protect (work)))
    (fn [ed [ok res]]
      (put buf :joining nil)
      (if ok
        (refresh ed buf false did)
        (do (refresh ed buf false) (error-message ed (string res)))))))

(defn- join-new
  "Save network `ssid` and join it; if it can't be joined, it's not kept."
  [ssid security passphrase hidden]
  (def wpa3 (and (string/find "WPA3" security) (not (string/find "WPA2" security))))
  (def out (nmcli ["-t" "connection" "add" "type" "wifi" "con-name" ssid "ssid" ssid
                   "connection.autoconnect" "no"
                   ;(if hidden ["802-11-wireless.hidden" "yes"] [])
                   ;(if passphrase ["wifi-sec.key-mgmt" (if wpa3 "sae" "wpa-psk")] [])]))
  (def hex '(range "09" "af"))
  (def uuid (first (or (peg/match ~{:hex ,hex
                                    :id (<- (* (8 :hex) "-" (4 :hex) "-" (4 :hex) "-" (4 :hex) "-" (12 :hex)))
                                    :main (* (any (if-not :id 1)) :id)} out)
                       (error "NetworkManager didn't say what it saved"))))
  (def [ok err]
    (protect
      (do
        (when passphrase
          (nmcli ["connection" "edit" "uuid" uuid]
                 (string "set 802-11-wireless-security.psk " passphrase "\nsave persistent\nquit\n")))
        (nmcli ["--wait" "45" "connection" "up" "uuid" uuid])
        (nmcli ["connection" "modify" "uuid" uuid "connection.autoconnect" "yes"]))))
  (unless ok
    (protect (nmcli ["connection" "delete" "uuid" uuid]))
    (error (string "couldn't join " (printable ssid)
                   (if (and passphrase (or (string/find "ecrets" (string err)) (string/find "802-1x" (string err))))
                     "; is the passphrase right?" (string ": " err))))))

(defn- ask-passphrase [ed ssid security]
  (def text (read-field ed (string "passphrase for " (printable ssid) ":") :tables (ed-setting ed :code-table)))
  (cond
    (empty? text) (cancelled)
    (some |(or (< $ 32) (= $ 127)) text) (error "a passphrase can't have those characters in it")
    (and (not (string/find "WPA3" security)) (not (<= 8 (length text) 64)))
    (error "a WiFi passphrase is 8 to 63 characters"))
  text)

(defn- join [ed buf net]
  (busy buf)
  (def name (printable (net :ssid)))
  (def security (get net :security ""))
  (cond
    (net :joined)
    (when (if (y-or-n? ed (string "leave " name "?")) true (cancelled))
      (attempt ed buf (string "leaving " name) (string "left " name)
               (fn [] (nmcli ["connection" "down" "uuid" (or (net :uuid) (error "NetworkManager has no record of it"))]))))
    (nil? (net :signal)) (error (string name " isn't in range"))
    (net :uuid)
    (attempt ed buf (string "joining " name) (string "joined " name)
             (fn [] (nmcli ["--wait" "45" "connection" "up" "uuid" (net :uuid)])))
    (string/find "802.1X" security) (error "that network needs a login, which Dot can't give yet")
    (string/find "WEP" security) (error "that network uses WEP, which is too weak to be worth joining")
    (do
      (def passphrase
        (if (empty? security)
          (if (y-or-n? ed (string name " is open: anyone near can read what isn't encrypted; join?")) nil (cancelled))
          (ask-passphrase ed (net :ssid) security)))
      (attempt ed buf (string "joining " name) (string "joined " name)
               (fn [] (join-new (net :ssid) security passphrase false))))))

(defn- join-hidden [ed buf]
  (busy buf)
  (def ssid (read-field ed "network's name:" :tables (ed-setting ed :code-table)))
  (when (empty? ssid) (cancelled))
  (def passphrase
    (read-field ed "passphrase (empty for none):" :tables (ed-setting ed :code-table)))
  (unless (or (empty? passphrase) (and (<= 8 (length passphrase) 64) (all |(<= 32 $ 126) passphrase)))
    (error "a WiFi passphrase is 8 to 63 characters"))
  (attempt ed buf (string "joining " (printable ssid)) (string "joined " (printable ssid))
           (fn [] (join-new ssid "WPA2" (if (empty? passphrase) nil passphrase) true))))

(defn- doom [ed buf net i]
  (unless (net :uuid) (error "that network isn't saved"))
  (def was (get-in buf [:doomed (net :ssid)]))
  (put-in buf [:doomed (net :ssid)] (if was nil true))
  (put-in buf [:lines i] (n/utf8-decode (line-for buf net)))
  (b/goto buf [(if was i (min (inc i) (dec (length (buf :items))))) 0]))

(defn- forget [ed buf]
  (busy buf)
  (def nets (filter |(and ($ :uuid) (get-in buf [:doomed ($ :ssid)])) (buf :items)))
  (when (empty? nets) (error "nothing is marked to be forgotten"))
  (put buf :joining true)
  (in-background ed
    (fn [] (protect (each net nets (nmcli ["connection" "delete" "uuid" (net :uuid)]))))
    (fn [ed [ok res]]
      (put buf :joining nil)
      (put buf :doomed @{})
      (refresh ed buf false)
      (unless ok (error-message ed (string res))))))

(defn- toggle-radio [ed buf]
  (busy buf)
  (def on (= "enabled" (string/trim (nmcli ["radio" "wifi"]))))
  (when (and on (not (y-or-n? ed "turn WiFi off?"))) (cancelled))
  (put buf :joining true)
  (in-background ed
    (fn []
      (protect (do (nmcli ["radio" "wifi" (if on "off" "on")])
                   # It takes a moment to find anything.
                   (unless on (ev/sleep 4)))))
    (fn [ed [ok res]]
      (put buf :joining nil)
      (if ok
        (refresh ed buf (not on) (if on "WiFi off" "WiFi on"))
        (error-message ed (string res))))))

(defcommand wifi/networks
  "List WiFi networks. Return joins one, or leaves the one joined (a *
  marks it); d marks a saved one to be forgotten and x forgets those
  marked; g looks again; h joins one that hides its name; o turns WiFi
  off or on." [ed]
  (commit-composition ed)
  (def nets (networks false))
  (def buf
    (list-buffer ed "wifi" nets |(line-for nil $)
                 (fn [ed net] (join ed (current ed) net))
                 :keys {(letter "145") (fn [ed net i] (doom ed (current ed) net i))      # d
                        (letter "1346") (fn [ed net i] (forget ed (current ed)))}))      # x
  (put buf :doomed @{})
  # These work in an empty list too.
  (def for-items (buf :key-handler))
  (put buf :key-handler
       (fn [ed ev]
         (def k (event-key ev))
         (cond
           (= k (letter "125")) (fn [ed] (join-hidden ed (current ed)))          # h
           (= k (letter "135")) (fn [ed] (toggle-radio ed (current ed)))         # o
           (= k (letter "1245")) (fn [ed] (message ed "looking") (refresh ed (current ed) true "looked again"))
           (for-items ed ev))))
  (when (empty? nets) (message ed "no networks; o turns WiFi off or on"))
  (refresh ed buf true))

(register-application "wifi" :wifi/networks)
