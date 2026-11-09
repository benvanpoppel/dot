# JSON, for talking to programs that speak it (interactive fiction
# interpreters, through RemGlk).
#
#   (decode text)      objects become tables with keyword keys, arrays
#                      become arrays, null becomes nil
#   (encode value)     tables and structs become objects, arrays and
#                      tuples arrays, nil null
#   (splitter)         a function taking chunks of a stream and returning
#                      the complete top-level values seen so far, as text

(defn- utf8 [cp]
  (cond
    (< cp 0x80) (string/from-bytes cp)
    (< cp 0x800) (string/from-bytes (bor 0xC0 (brshift cp 6)) (bor 0x80 (band cp 0x3F)))
    (< cp 0x10000) (string/from-bytes (bor 0xE0 (brshift cp 12))
                                      (bor 0x80 (band (brshift cp 6) 0x3F))
                                      (bor 0x80 (band cp 0x3F)))
    (string/from-bytes (bor 0xF0 (brshift cp 18))
                       (bor 0x80 (band (brshift cp 12) 0x3F))
                       (bor 0x80 (band (brshift cp 6) 0x3F))
                       (bor 0x80 (band cp 0x3F)))))

(defn decode-in-janet
  "Read one JSON value from `text`, in Janet. null reads as `null`
  (default nil, which leaves the key out of an object)."
  [text &opt null]
  (def s (string text))
  (def n (length s))
  (var i 0)
  (defn fail [what] (error (string "JSON: " what " at " i)))
  (defn ws [] (while (and (< i n) (index-of (in s i) [32 9 10 13])) (++ i)))
  (defn expect [c] (ws) (unless (and (< i n) (= (in s i) c)) (fail (string "expected " (string/from-bytes c)))) (++ i))
  (defn hex4 []
    (when (> (+ i 4) n) (fail "short \\u"))
    (def v (scan-number (string/slice s i (+ i 4)) 16))
    (unless v (fail "bad \\u"))
    (+= i 4)
    v)
  (var value nil)
  (defn str []
    (++ i)
    (def out @"")
    (var done false)
    (while (not done)
      (when (>= i n) (fail "unterminated string"))
      (def c (in s i))
      (cond
        (= c 34) (do (++ i) (set done true))
        (= c 92)
        (do (++ i)
            (def e (in s i))
            (++ i)
            (case e
              34 (buffer/push out "\"")
              92 (buffer/push out "\\")
              47 (buffer/push out "/")
              98 (buffer/push out "\b")
              102 (buffer/push out "\f")
              110 (buffer/push out "\n")
              114 (buffer/push out "\r")
              116 (buffer/push out "\t")
              117 (let [u (hex4)]
                    (if (and (<= 0xD800 u 0xDBFF) (< (inc i) n) (= (in s i) 92) (= (in s (inc i)) 117))
                      (do (+= i 2)
                          (def lo (hex4))
                          (buffer/push out (utf8 (+ 0x10000 (blshift (- u 0xD800) 10) (- lo 0xDC00)))))
                      (buffer/push out (utf8 u))))
              (fail "bad escape")))
        (do (buffer/push-byte out c) (++ i))))
    (string out))
  (defn val []
    (ws)
    (when (>= i n) (fail "unexpected end"))
    (def c (in s i))
    (cond
      (= c 123)
      (do (++ i)
          (def t @{})
          (ws)
          (if (= (in s i) 125)
            (++ i)
            (do
              (var more true)
              (while more
                (ws)
                (unless (= (in s i) 34) (fail "expected a key"))
                (def k (str))
                (expect 58)
                (def v (val))
                (put t (keyword k) v)
                (ws)
                (case (in s i)
                  44 (++ i)
                  125 (do (++ i) (set more false))
                  (fail "expected , or }")))))
          t)
      (= c 91)
      (do (++ i)
          (def a @[])
          (ws)
          (if (= (in s i) 93)
            (++ i)
            (do
              (var more true)
              (while more
                (array/push a (val))
                (ws)
                (case (in s i)
                  44 (++ i)
                  93 (do (++ i) (set more false))
                  (fail "expected , or ]")))))
          a)
      (= c 34) (str)
      (string/has-prefix? "true" (string/slice s i (min n (+ i 4)))) (do (+= i 4) true)
      (string/has-prefix? "false" (string/slice s i (min n (+ i 5)))) (do (+= i 5) false)
      (string/has-prefix? "null" (string/slice s i (min n (+ i 4)))) (do (+= i 4) null)
      (let [start i]
        (while (and (< i n) (index-of (in s i) (string/bytes "+-0123456789.eE"))) (++ i))
        (or (scan-number (string/slice s start i)) (fail "bad value")))))
  (def v (val))
  (ws)
  (when (< i n) (fail "extra text"))
  v)

(def decode
  "(decode text &opt null): read one JSON value from `text`. null reads
  as `null` (default nil, which leaves the key out of an object). Uses
  the native shim's reader when it has one, which is much faster."
  (let [native (try (require "../build/dotnative") ([_] nil))]
    (or (get-in native ['json-decode :value]) decode-in-janet)))

(defn- encode-string [s out]
  (buffer/push out "\"")
  (each c (string s)
    (case c
      34 (buffer/push out "\\\"")
      92 (buffer/push out "\\\\")
      10 (buffer/push out "\\n")
      13 (buffer/push out "\\r")
      9 (buffer/push out "\\t")
      (if (< c 32)
        (buffer/push out (string/format "\\u%04x" c))
        (buffer/push-byte out c))))
  (buffer/push out "\""))

(defn encode
  "JSON text for `v`."
  [v &opt out]
  (default out @"")
  (cond
    (nil? v) (buffer/push out "null")
    (= v true) (buffer/push out "true")
    (= v false) (buffer/push out "false")
    (number? v) (buffer/push out (if (= v (math/floor v)) (string/format "%d" v) (string v)))
    (or (string? v) (buffer? v) (symbol? v)) (encode-string v out)
    (keyword? v) (encode-string v out)
    (dictionary? v)
    (do (buffer/push out "{")
        (var first true)
        (eachp [k x] v
          (unless first (buffer/push out ","))
          (set first false)
          (encode-string k out)
          (buffer/push out ":")
          (encode x out))
        (buffer/push out "}"))
    (indexed? v)
    (do (buffer/push out "[")
        (var first true)
        (each x v
          (unless first (buffer/push out ","))
          (set first false)
          (encode x out))
        (buffer/push out "]"))
    (error (string "JSON: can't encode " (type v))))
  (string out))

(defn splitter
  "A function that takes chunks of a stream of JSON values and returns
  an array of the complete values (as text) the chunks have finished."
  []
  (def pending @"")
  (var depth 0)
  (var in-string false)
  (var escaped false)
  (var start nil)
  (var scanned 0)
  (fn [chunk]
    (buffer/push pending chunk)
    (def out @[])
    (var i scanned)
    (def n (length pending))
    (while (< i n)
      (def c (in pending i))
      (cond
        in-string (cond escaped (set escaped false)
                        (= c 92) (set escaped true)
                        (= c 34) (set in-string false))
        (= c 34) (set in-string true)
        (or (= c 123) (= c 91)) (do (when (= depth 0) (set start i)) (++ depth))
        (or (= c 125) (= c 93))
        (do (-- depth)
            (when (= depth 0)
              (array/push out (string/slice pending start (inc i)))
              (set start nil))))
      (++ i))
    # Drop what's been handed out.
    (def keep (or start (if (= depth 0) n 0)))
    (def rest (buffer/slice pending keep))
    (buffer/clear pending)
    (buffer/push pending rest)
    (set start (when start 0))
    (set scanned (length pending))
    out))
