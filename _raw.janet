(import ./dot/native :as n)
(def h (n/brlapi-open "127.0.0.1:0"))
(pp (n/brlapi-info h))
(pp (n/brlapi-driver-keys h))
