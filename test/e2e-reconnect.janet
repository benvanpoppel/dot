# Reconnection check: run against a BRLTTY that is killed and restarted.
(import ../dot/display)
(def d (display/brlapi-display :host (os/getenv "BRLAPI_HOST")))
(print "connected") (flush)
(def got (ev/with-deadline 20 (:read d)))
(printf "event %q" got) (flush)
(:write d @"\x01\x02\x03")
(print "wrote after reconnect") (flush)
(:close d)
