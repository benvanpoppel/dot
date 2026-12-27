# test/15-devices.janet - tests: WiFi and Bluetooth, against stand-ins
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


# Tests: WiFi and Bluetooth, against stand-ins for nmcli and
# bluetoothctl. Nothing here touches this machine's own.

(import ../dot/buffer)
(import ../dot/commands :as e)
(import ../dot/settings)
(import ../dot/native)
(import ../dot/json)
(use ./helpers)

(def tmpdir (os/getenv "TMPDIR" "/tmp"))
(def wifi-state (string tmpdir "/dot-fake-nmcli.json"))
(def bt-state (string tmpdir "/dot-fake-bluetooth.json"))
(each f [wifi-state bt-state] (when (os/stat f) (os/rm f)))
(os/setenv "FAKE_NMCLI_STATE" wifi-state)
(os/setenv "FAKE_BLUETOOTH_STATE" bt-state)
(e/load-module "wifi")
(e/load-module "bluetooth")
(defn module-of [name] (module/cache (first (filter |(and (string? $) (string/has-suffix? (string "dot/" name ".janet") $))
                                                    (keys module/cache)))))
(settings/set-global :wifi/program (string (os/cwd) "/test/devices/fake_nmcli.py"))
(settings/set-global :bluetooth/program (string (os/cwd) "/test/devices/fake_bluetoothctl.py"))

(defn lines [] (string/split "\n" (text-of)))
(defn until [ok?]
  (var t 0)
  (while (and (not (ok?)) (< t 1000)) (ev/sleep 0.01) (e/run-posted) (++ t))
  (e/redraw)
  (ok?))
(defn said [text] (until |(= text (get-in (e/editor) [:message :text]))))
(defn item [prefix]
  (buffer/goto (e/current) [(find-index |(string/has-prefix? prefix $) (lines)) 0]) (e/redraw))
(defn quiet [] (settle) (until |(and (not ((e/current) :joining)) (not ((e/current) :working)))) (settle))

(print "-- wifi")
(check "nmcli's escaped colons" (deep= @["a" "b:c" "d\\e"] ((get-in (module-of "wifi") ['split-fields :value]) `a:b\:c:d\\e`)))
(let [ed (editor-with "notes")]
  (defn state [] (json/decode (slurp wifi-state)))
  (e/call-command :wifi/networks)
  (quiet)
  (check "networks, the joined one first, each once, the nameless left out"
         (deep= @["* Home, 90 percent, saved" "Caf:e, 70 percent" "Free, 40 percent, open"
                  "Work, 30 percent, needs a login"] (lines)))
  (item "Work")
  (send (typed "8"))
  (check "one needing a login is refused" (string/find "needs a login" (get-in ed [:message :text])))
  (item "Caf")
  (send (typed "8"))
  (check "a new one asks for its passphrase" (ed :waiting))
  (send ;(comp "short") (typed "8"))
  (check "one too short is refused" (string/find "8 to 63" (get-in ed [:message :text])))
  (send (typed "8") ;(comp "wrongpass") (typed "8"))
  (check "a wrong one says so" (said "couldn't join Caf:e; is the passphrase right?"))
  (quiet)
  (check "and isn't kept" (= 1 (length ((state) :saved))))
  (item "Caf")
  (send (typed "8") ;(comp "correct horse") (typed "8"))
  (check "the right one joins" (said "joined Caf:e"))
  (check "and the list shows it" (= "* Caf:e, 70 percent, saved" (first (do (quiet) (lines)))))
  (def log ((state) :log))
  (check "a passphrase is only ever on nmcli's input"
         (and (some |(string/find "psk correct horse\n" ($ :input)) log)
              (not (some (fn [l] (some |(or (string/find "horse" $) (string/find "wrongpass" $)) (l :args))) log))))
  (item "Free")
  (send (typed "8") (typed "1345"))
  (check "an open one asks first" (not (some |(index-of "Free" ($ :args)) ((state) :log))))
  (item "Free")
  (send (typed "145"))
  (check "one that isn't saved can't be forgotten" (= "that network isn't saved" (get-in ed [:message :text])))
  (put ed :message nil)
  (item "Home")
  (send (typed "145"))
  (check "d marks and moves on, saying nothing" (and (find |(string/has-prefix? "- Home" $) (lines)) (nil? (ed :message))))
  (send (typed "1346"))
  (check "x forgets it" (until |(index-of "Home, 90 percent" (lines))))
  (quiet)
  (item "* Caf")
  (send (typed "8") (typed "13456"))
  (check "return on the one joined leaves it, when told y" (said "left Caf:e"))
  (quiet)
  (send (typed "135") (typed "13456"))
  (check "o turns WiFi off, when told y" (said "WiFi off"))
  (check "what's saved is still listed" (deep= @["Caf:e, not in range, saved"] (lines))))

(print "-- bluetooth")
# BRLTTY, as far as the tests know, has the first device.
(put-in (module-of "bluetooth") ['brltty-says :ref 0] (fn [] "brltty -d bluetooth:AA:AA:AA:AA:AA:01"))
(let [ed (editor-with "notes")]
  (defn state [] (json/decode (slurp bt-state)))
  (defn asked [& words] (some |(deep= (tuple ;words) (tuple ;$)) ((state) :log)))
  (e/call-command :bluetooth/devices)
  (check "devices, connected ones first, the nameless left out"
         (deep= @["* Display, connected" "* Keys, connected" "Speaker, paired" "Phone, new"] (lines)))
  (item "* Display")
  (send (typed "8"))
  (check "the display won't be disconnected" (= "Display is the braille display; Dot won't disconnect it" (get-in ed [:message :text])))
  (send (typed "145"))
  (check "nor forgotten" (= "Display is the braille display; Dot won't forget it" (get-in ed [:message :text])))
  (send (typed "135"))
  (check "nor Bluetooth turned off under it" (string/find "won't turn Bluetooth off" (get-in ed [:message :text])))
  # BRLTTY may have found another by itself, and be using that.
  (def says (get-in (module-of "bluetooth") ['brltty-says :ref 0]))
  (put-in (module-of "bluetooth") ['brltty-says :ref 0] (fn [] "bluetooth:address=aa-aa-aa-aa-aa-03+channel=1"))
  (item "* Keys")
  (send (typed "8"))
  (check "one BRLTTY is using won't be disconnected"
         (= "Keys is the braille display; Dot won't disconnect it" (get-in ed [:message :text])))
  (put-in (module-of "bluetooth") ['brltty-says :ref 0] says)
  (item "* Keys")
  (send (typed "8") ;(comp "no") (typed "8"))
  (settle)
  (check "what could be a display needs a typed yes" (not (asked "disconnect" "AA:AA:AA:AA:AA:03")))
  (item "Speaker")
  (send (typed "8"))
  (check "a paired device connects" (said "Speaker connected"))
  (quiet)
  (item "* Speaker")
  (send (typed "8"))
  (check "a speaker disconnects without fuss" (said "Speaker disconnected"))
  (quiet)
  (item "Phone")
  (send (typed "8"))
  (check "a new one is paired, and its code asked about" (until |(ed :waiting)))
  (check "with the code shown" (string/find "⠼⠁⠃⠉⠙⠑⠋" (prompt-text)))
  (send (typed "1345"))
  (check "n refuses it" (said "couldn't pair with Phone: it was refused"))
  (quiet)
  (item "Phone")
  (send (typed "8"))
  (until |(ed :waiting))
  (send (typed "13456"))
  (check "y pairs, trusts and connects it"
         (and (said "Phone connected") (asked "trust" "AA:AA:AA:AA:AA:05") (asked "connect" "AA:AA:AA:AA:AA:05")))
  (quiet)
  (send (typed "1245"))
  (check "g looks for more" (until |(index-of "Found, new" (lines))))
  (quiet)
  (item "Speaker")
  (send (typed "145") (typed "1346"))
  (check "d then x forgets one" (until |(not (find |(string/find "Speaker" $) (lines)))))
  (check "the display was never touched"
         (not (some |(and (index-of (first $) ["disconnect" "remove" "power"])
                          (or (= "power" (first $)) (= "AA:AA:AA:AA:AA:01" (get $ 1)))) ((state) :log)))))

(each f [wifi-state bt-state] (when (os/stat f) (os/rm f)))

(finish)
