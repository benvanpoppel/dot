# test/e2e-brlapi.janet - an end-to-end check against a running BRLTTY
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

# End-to-end check against a running BRLTTY (any driver).
(import ../dot/display)
(import ../dot/buffer :as b)
(import ../dot/commands :as e)
(def d (display/brlapi :host (os/getenv "BRLAPI_HOST") :raw true))
(printf "connected: %q" (d :info))
(def ed (e/new-editor d))
(e/add-buffer ed (b/new :text "the knowledge of the world"))
(e/redraw ed)
(print "wrote line")
(ev/sleep 1)
(:close d)
(print "closed")
