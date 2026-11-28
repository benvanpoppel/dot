# test/e2e-reconnect.janet - a check that Dot reconnects to a BRLTTY
# killed and restarted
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

# Reconnection check: run against a BRLTTY that is killed and restarted.
(import ../dot/display)
(def d (display/brlapi :host (os/getenv "BRLAPI_HOST")))
(print "connected") (flush)
(def got (ev/with-deadline 20 (:read d)))
(printf "event %q" got) (flush)
(:write d @"\x01\x02\x03")
(print "wrote after reconnect") (flush)
(:close d)
