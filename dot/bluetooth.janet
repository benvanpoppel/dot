# dot/bluetooth.janet - Bluetooth devices, through BlueZ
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


# Bluetooth: bluetooth on the spc+13478 menu, or bluetooth/devices. A
# list of the devices paired with this machine, then those found near.
#
#   return   connect the device, pairing first if it's new (on one
#            connected, disconnect it)
#   d / x    mark a paired device to be forgotten / forget those marked
#   g        look for devices, for bluetooth/scan-seconds
#   o        Bluetooth off, or on again
#
# BlueZ's bluetoothctl does the work. The braille display may itself be
# on Bluetooth, and losing it would leave no way to get it back. So what
# BRLTTY is using, or was told to use, is never disconnected or forgotten from here,
# and nor is Bluetooth turned off while it's connected. Anything else
# that could be a display is left alone unless you type yes.

(import ./native :as n)
(import ./buffer :as b)
(import ./commands :prefix "")

(defgroup bluetooth "Bluetooth." :parent :dot)

(defsetting bluetooth/program "bluetoothctl"
  "BlueZ's program, which Dot sets Bluetooth up through."
  :type :string :group :bluetooth)

(defsetting bluetooth/scan-seconds 10
  "How long to look for devices, in seconds."
  :type :number :group :bluetooth :check |(<= 1 $ 120))

# ------------------------------------------------------------------
# bluetoothctl

(defn- program []
  (or (find-program (setting nil :bluetooth/program))
      (error "can't find bluetoothctl; Bluetooth needs BlueZ")))

(defn- bounded
  "Run bluetoothctl, not for ever: with no Bluetooth service it waits
  for one."
  [args &opt secs]
  (program-result ["timeout" (string (or secs 40)) (program) ;args]))

(defn plain
  "bluetoothctl's output without its colours and prompt redrawing."
  [text]
  (def out @"")
  (def esc ~(* "\e[" (any (if-not (range "az" "AZ") 1)) 1))
  (var i 0)
  (while (< i (length text))
    (if-let [[e] (peg/match ~(* ,esc ($)) text i)]
      (set i e)
      (do (unless (or (= (in text i) 13) (= (in text i) 1) (= (in text i) 2)) (buffer/push out (in text i)))
          (++ i))))
  (string out))

(defn- ctl
  "What bluetoothctl prints for a command; an error if it fails."
  [& args]
  (def r (bounded args (if (index-of (first args) ["connect" "disconnect"]) 40 8)))
  (def out (plain (r :out)))
  (def failed (find |(or (string/has-prefix? "Failed" $) (string/find "not available" $)
                         (string/find "No default controller" $))
                    (string/split "\n" out)))
  (when (or failed (not= 0 (r :status)))
    (error (string "Bluetooth: " (string/trim (or failed (if (= 124 (r :status)) "no answer; is its service running?" "couldn't do that"))))))
  out)

(def- address-form '(* (5 (* (2 (range "09" "AF" "af")) ":")) (2 (range "09" "AF" "af")) -1))

(defn- field [info name]
  (def prefix (string name ": "))
  (when-let [l (find |(string/has-prefix? prefix (string/triml $)) (string/split "\n" info))]
    (string/slice (string/triml l) (length prefix))))

(defn- device [address]
  (def info (get (bounded ["info" address] 8) :out ""))
  (def info (plain info))
  (defn yes? [name] (= "yes" (string/trim (or (field info name) ""))))
  {:address address
   :name (string/trim (or (field info "Alias") (field info "Name") address))
   :paired (yes? "Paired") :connected (yes? "Connected") :trusted (yes? "Trusted")
   :battery (when-let [l (field info "Battery Percentage")]
              (when-let [m (peg/match '(* (thru "(") (<- (some (range "09")))) l)] (first m)))
   :icon (string/trim (or (field info "Icon") ""))})

(defn devices
  "The devices BlueZ knows of, connected ones first, then paired ones:
  [{:address :name :paired :connected :icon :battery}]. Those that don't
  say a name are left out unless they're paired."
  []
  (def addresses
    (distinct (seq [l :in (string/split "\n" (ctl "devices"))
                    :let [parts (string/split " " (string/trim l))]
                    :when (and (= "Device" (first parts)) (peg/match address-form (get parts 1 "")))]
                (in parts 1))))
  (def found (map device addresses))
  (sort-by |[(if ($ :connected) 0 1) (if ($ :paired) 0 1) (string/ascii-lower ($ :name))]
           (filter |(or ($ :paired) (not= (string/replace-all "-" ":" ($ :name)) ($ :address))) found)))

# ------------------------------------------------------------------
# The display

(var brltty-says
  "What BRLTTY says it's using now, what it was started with and its
  configuration, where a display's address may be. A function, so tests
  can stand in for it."
  (fn []
    (def out @"")
    # A connection of its own, so the display's isn't disturbed.
    (protect
      (do
        (def h (n/brlapi-open))
        (defer (n/brlapi-close h)
          (buffer/push out (or (n/brlapi-device h) "") "\n"))))
    (each pid (filter scan-number (os/dir "/proc"))
      (def [ok name] (protect (string/trim (slurp (string "/proc/" pid "/comm")))))
      (when (and ok (= name "brltty"))
        (def [ok args] (protect (slurp (string "/proc/" pid "/cmdline"))))
        (when ok (buffer/push out (string/replace-all "\0" " " args) "\n"))))
    (each f ["/etc/brltty.conf" "/usr/local/etc/brltty.conf"]
      (def [ok text] (protect (slurp f)))
      (when ok
        (each l (string/split "\n" text)
          (unless (string/has-prefix? "#" (string/triml l)) (buffer/push out l "\n")))))
    (string out)))

(defn- display?
  "Whether BRLTTY is using this device, or was told to."
  [dev]
  (def said (string/ascii-lower (brltty-says)))
  (def a (string/ascii-lower (dev :address)))
  (truthy? (or (string/find a said) (string/find (string/replace-all ":" "-" a) said))))

(defn- harmless?
  "Whether this is plainly something other than a braille display."
  [dev]
  (truthy? (some |(string/has-prefix? $ (dev :icon)) ["audio-" "phone" "input-mouse" "input-gaming" "camera"])))

(defn- guard
  "Stop `what` being done to a device that is the display, and ask about
  one that could be."
  [ed dev what]
  (when (display? dev)
    (error (string (dev :name) " is the braille display; Dot won't " what " it")))
  (unless (harmless? dev)
    (unless (yes-or-no? ed (string "if " (dev :name) " is your braille display, you'll lose it; " what " it?"))
      (cancelled))))

# ------------------------------------------------------------------
# Pairing

(defn- ask
  "Ask something of the reader once no other prompt is open."
  [ed f]
  (if (ed :waiting)
    (ev/spawn (ev/sleep 0.3) (post ed (fn [ed] (ask ed f))))
    (do
      # A message would hide the question.
      (put ed :message nil)
      (start-command ed f))))

(defn- pair
  "Pair with a device, asking and telling the reader what it wants asked
  and told. Waits; an error if it can't be paired."
  [ed dev]
  (def proc (spawn-program [(program) "--agent" "KeyboardDisplay"] :in :pipe :err :out))
  (defn put-in-line [text] (protect (:write (proc :in) (string text "\n"))))
  # What it has printed since it was last made sense of.
  (def got @"")
  (var ended false)
  (ev/spawn
    (while true
      (def [ok chunk] (protect (:read (proc :out) 4096)))
      (unless (and ok chunk) (break))
      (buffer/push got chunk))
    (set ended true))
  (defn question [f]
    (def ch (ev/chan 1))
    (post ed (fn [ed] (ask ed (fn []
                                (def [ok v] (protect (f)))
                                (ev/give ch (if ok v nil))))))
    # Not answering is answering no.
    (def [ok v] (protect (ev/with-deadline 60 (ev/take ch))))
    (when ok v))
  (def name (dev :name))
  (var result nil)
  (def until (+ (os/clock) 120))
  (var told nil)
  (defn finish [r] (set result r))
  # The agent's the first thing it sets up. A device found a while ago
  # may have been forgotten: look for it again.
  (ev/sleep 0.5)
  (unless (dev :paired)
    (put-in-line "scan on")
    (var t 0)
    (while (and (< t 40) (not (string/find (dev :address) (get (bounded ["info" (dev :address)] 8) :out ""))))
      (ev/sleep 0.5)
      (++ t))
    (put-in-line "scan off"))
  (buffer/clear got)
  (put-in-line (string "pair " (dev :address)))
  (while (nil? result)
    (ev/sleep 0.1)
    (def text (plain got))
    (defn has [s] (string/find s text))
    (defn number-after [s]
      (first (or (peg/match ~(* (thru ,s) (any (set " :")) (<- (some (range "09" "az" "AZ")))) text) [])))
    (cond
      (has "Pairing successful") (finish :ok)
      (has "AlreadyExists") (finish :ok)
      (has "Failed to pair") (finish (string "couldn't pair with " name
                                             (cond (has "AuthenticationRejected") ": it was refused"
                                                   (has "AuthenticationFailed") ": the code didn't match"
                                                   (has "AuthenticationTimeout") ": it took too long"
                                                   (has "AuthenticationCanceled") ": cancelled there"
                                                   "; is it ready to pair?")))
      (has "not available") (finish (string name " isn't in range"))
      (has "(yes/no)")
      (let [code (number-after "Confirm passkey")]
        (buffer/clear got)
        (def yes (question |(y-or-n? ed (if code
                                          (string "does " name " show " code "?")
                                          (string "let " name " pair?")))))
        (put-in-line (if yes "yes" "no")))
      (or (has "Enter PIN code:") (has "Enter passkey"))
      (do (buffer/clear got)
          (def code (question |(string/trim (read-field ed (string "code for " name ":")
                                                        :tables (ed-setting ed :code-table)))))
          (if (and code (not (empty? code)) (peg/match '(* (some (range "09" "az" "AZ")) -1) code))
            (put-in-line code)
            (finish "pairing cancelled")))
      (or (has "Passkey:") (has "PIN code:"))
      (let [code (or (number-after "Passkey") (number-after "PIN code"))]
        (when (and code (not= code told))
          (set told code)
          (post ed (fn [ed] (message ed (string "type " code " on " name ", then its return key")))))))
    (when (and (nil? result) ended) (finish "Bluetooth stopped answering"))
    (when (and (nil? result) (> (os/clock) until)) (finish (string "pairing with " name " took too long"))))
  (unless (= result :ok) (put-in-line (string "cancel-pairing " (dev :address))))
  (put-in-line "quit")
  (protect (:close (proc :in)))
  (ev/spawn (ev/sleep 2) (unless ended (protect (os/proc-kill proc))) (protect (os/proc-wait proc)))
  (unless (= result :ok) (error result)))

# ------------------------------------------------------------------
# The list

(defn- printable [text] (string/from-bytes ;(map |(if (< $ 32) 32 $) (string/bytes text))))

(defn- line-for [buf dev]
  (string (if (get-in buf [:doomed (dev :address)]) "- " "")
          (if (dev :connected) "* " "")
          (printable (dev :name))
          (cond (dev :connected) ", connected" (dev :paired) ", paired" ", new")
          (if (dev :battery) (string ", battery " (dev :battery) " percent") "")))

(defn- in-background [ed work done]
  (ev/spawn
    (def [ok res] (protect (work)))
    (post ed (fn [ed] (if ok (done ed res) (error-message ed (string res)))))))

(defn- refresh [ed buf &opt said]
  (in-background ed devices
    (fn [ed devs]
      (when (index-of buf (ed :buffers)) (set-list-items buf devs |(line-for buf $) |($ :address)))
      (when said (message ed said)))))

(defn- busy [buf] (when (buf :working) (error (string "still " (buf :working)))))

(defn- attempt
  "Do `work`, saying `doing` meanwhile and `did` after."
  [ed buf doing did work]
  (busy buf)
  (put buf :working doing)
  (message ed doing)
  (in-background ed
    (fn [] (protect (work)))
    (fn [ed [ok res]]
      (put buf :working nil)
      (if ok
        (refresh ed buf did)
        (do (refresh ed buf) (error-message ed (string res)))))))

(defn- look [ed buf]
  (def secs (setting buf :bluetooth/scan-seconds))
  (attempt ed buf "looking for devices" "looked"
           (fn [] (bounded ["--timeout" (string secs) "scan" "on"] (+ 10 secs)))))

(defn- use-device [ed buf dev]
  (busy buf)
  (def name (printable (dev :name)))
  (def address (dev :address))
  (if (dev :connected)
    (do
      (guard ed dev "disconnect")
      (attempt ed buf (string "disconnecting " name) (string name " disconnected")
               (fn [] (ctl "disconnect" address))))
    (attempt ed buf (string (if (dev :paired) "connecting " "pairing with ") name) (string name " connected")
             (fn []
               (unless (dev :paired)
                 (pair ed dev)
                 # So it can connect by itself from now on.
                 (ctl "trust" address))
               (ctl "connect" address)))))

(defn- doom [ed buf dev i]
  (unless (dev :paired) (error "that device isn't paired"))
  (when (display? dev) (error (string (dev :name) " is the braille display; Dot won't forget it")))
  (def was (get-in buf [:doomed (dev :address)]))
  (put-in buf [:doomed (dev :address)] (if was nil true))
  (put-in buf [:lines i] (n/utf8-decode (line-for buf dev)))
  (b/goto buf [(if was i (min (inc i) (dec (length (buf :items))))) 0]))

(defn- forget [ed buf]
  (busy buf)
  (def devs (filter |(get-in buf [:doomed ($ :address)]) (buf :items)))
  (when (empty? devs) (error "nothing is marked to be forgotten"))
  (each dev devs (guard ed dev "forget"))
  (put buf :working "forgetting devices")
  (in-background ed
    (fn [] (protect (each dev devs (ctl "remove" (dev :address)))))
    (fn [ed [ok res]]
      (put buf :working nil)
      (put buf :doomed @{})
      (refresh ed buf)
      (unless ok (error-message ed (string res))))))

(defn- powered? [] (string/find "Powered: yes" (ctl "show")))

(defn- toggle-power [ed buf]
  (busy buf)
  (def on (powered?))
  (when on
    # As things are now, not when the list was made.
    (def joined (filter |($ :connected) (devices)))
    (when-let [dev (find display? joined)]
      (error (string (dev :name) " is the braille display; Dot won't turn Bluetooth off")))
    (if-let [dev (find |(not (harmless? $)) joined)]
      (guard ed dev "disconnect")
      (unless (y-or-n? ed "turn Bluetooth off?") (cancelled))))
  (attempt ed buf (if on "turning Bluetooth off" "turning Bluetooth on") (if on "Bluetooth off" "Bluetooth on")
           (fn []
             (unless on
               (when-let [rf (find-program "rfkill")] (program-result [rf "unblock" "bluetooth"])))
             (ctl "power" (if on "off" "on")))))

(defcommand bluetooth/devices
  "List Bluetooth devices. Return connects one, pairing first if it's
  new, or disconnects one connected (a * marks it); d marks a paired one
  to be forgotten and x forgets those marked; g looks for devices; o
  turns Bluetooth off or on. Your braille display is never disconnected." [ed]
  (commit-composition ed)
  (def devs (devices))
  (def buf
    (list-buffer ed "bluetooth" devs |(line-for nil $)
                 (fn [ed dev] (use-device ed (current ed) dev))
                 :keys {(letter "145") (fn [ed dev i] (doom ed (current ed) dev i))      # d
                        (letter "1346") (fn [ed dev i] (forget ed (current ed)))}))      # x
  (put buf :doomed @{})
  # These work in an empty list too.
  (def for-items (buf :key-handler))
  (put buf :key-handler
       (fn [ed ev]
         (def k (event-key ev))
         (cond
           (= k (letter "1245")) (fn [ed] (look ed (current ed)))                # g
           (= k (letter "135")) (fn [ed] (toggle-power ed (current ed)))         # o
           (for-items ed ev))))
  (message ed (if (powered?)
                (if (empty? devs) "no devices; g looks for some" "g looks for more devices")
                "Bluetooth is off; o turns it on")))

(register-application "bluetooth" :bluetooth/devices)
