# dot/repl.janet - the Janet REPL
#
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

(import ./native)
(import ./buffer)
(import ./cells)
(import ./commands :prefix "")
# The REPL's mode is a kind of Janet mode.
(import ./janet)

# repl/show (the spc+13478 menu's janet repl) is a buffer where what
# you type at the end is evaluated when you press return, if it's a
# whole form (else return starts a new line of it), and what it printed
# and its value come after it. What's above can be read and copied from,
# but not changed. spc+m p and spc+m n bring back what you typed before.

(defn- repl-buffer [] (find |(= ($ :mode) :janet-repl) (editor/buffers)))

(defn- input-text [buf]
  (def [l c] (buf :input-start))
  (native/utf8-encode (buffer/slice-range buf [l c] [(dec (buffer/line-count buf)) (buffer/line-length buf (dec (buffer/line-count buf)))])))

(defn- set-input
  "Put `text` where you type, in place of what's there."
  [buf text]
  (def end [(dec (buffer/line-count buf)) (buffer/line-length buf (dec (buffer/line-count buf)))])
  (buffer/delete-range buf (buf :input-start) end)
  (buffer/insert-string buf text))

(defn- append-lines
  "Add lines of text after what's there, and start the input after them."
  [buf text]
  (each l (string/split "\n" text) (array/push (buf :lines) (array ;(native/utf8-decode l))))
  (array/push (buf :lines) @[])
  (put buf :input-start [(dec (buffer/line-count buf)) 0])
  (buffer/goto buf (buf :input-start))
  (buffer/forget-undo buf))

(defn- repl-evaluate
  "Evaluate `text` (from `file`, if given), and put what it printed and
  its value, or its error, after what's in the REPL. Returns how it went."
  [buf text &opt file]
  (def ed (editor))
  (def r (eval/evaluate text file))
  (def printed (string/trimr (r :out) "\n"))
  (append-lines buf (string (if (empty? printed) "" (string printed "\n"))
                            (if (r :error)
                              (do (put ed :janet-trace (r :trace))
                                  (string "error: " (r :error)))
                              (string "=> " (string/format "%q" (r :value))))))
  r)

(defn- open-repl
  "The REPL's buffer, started if need be, without showing it."
  []
  (or (repl-buffer)
      (let [buf (buffer/make :name "janet repl")]
        (modes/set-major buf :janet-repl)
        (put buf :lines @[@[]])
        (put buf :input-start [0 0])
        (put buf :history @[])
        (array/push (editor/buffers) buf)
        buf)))

(defn- send-to-repl
  "Evaluate `text` in the REPL: a line there says what it was, then what
  it printed and its value follow, and the value is said here too.
  What you were typing in the REPL is kept."
  [text what file]
  (def here (buffer/current))
  (when (= :janet-repl (here :mode)) (error "this is the REPL: type a form and press return"))
  (def repl (open-repl))
  (def typed (input-text repl))
  (set-input repl "")
  (def line-count (length (string/split "\n" (string/trimr text "\n"))))
  # The empty line where you type gives way to a note of what was sent.
  (array/pop (repl :lines))
  (array/push (repl :lines) (array ;(native/utf8-decode (string "# " what ", " line-count
                                                           (if (= 1 line-count) " line" " lines")))))
  (def r (repl-evaluate repl text file))
  (set-input repl typed)
  (eval/report r))

(defcommand eval-region
  "Evaluate the region's Janet in the REPL, where what it printed and
  its value are kept; its value is said here too." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (unless (buf :mark) (error "no region"))
  (def [a z] (buffer/ordered (buf :mark) (buffer/point buf)))
  (send-to-repl (native/utf8-encode (buffer/slice-range buf a z)) (string "region of " (buf :name))
                (when (buf :file) (paths/absolute (buf :file)))))

(defcommand eval-buffer
  "Evaluate this buffer's Janet in the REPL, where what it printed and
  its value are kept; its value is said here too." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (send-to-repl (buffer/text buf) (buf :name) (when (buf :file) (paths/absolute (buf :file)))))

(defcommand enter
  "Evaluate what you've typed if it's a whole form, showing what it
  printed and its value; otherwise start a new line of it." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def text (input-text buf))
  (cond
    (empty? (string/trim text)) (error "type a form first")
    # Not finished: a new line of it, indented.
    (not (eval/complete-source? text)) (call-command :editing/newline)
    (do
      (def history (buf :history))
      (unless (= text (last history)) (array/push history text))
      (put buf :history-at nil)
      (def r (repl-evaluate buf text))
      (when (r :error) (message "eval/backtrace says where")))))

(defn- step-history [dir]
  (def buf (buffer/current))
  (def history (get buf :history @[]))
  (when (empty? history) (error "nothing typed yet"))
  (def at (+ (or (buf :history-at) (length history)) dir))
  (cond
    (< at 0) (error "nothing typed before that")
    (>= at (length history)) (do (put buf :history-at nil) (set-input buf ""))
    (do (put buf :history-at at) (set-input buf (in history at)))))

(defcommand previous-input "Bring back what you typed before this." [] (step-history -1))
(defcommand next-input "Bring back what you typed after this." [] (step-history 1))

(defmode janet-repl "A Janet REPL: forms typed at the end are evaluated."
  :parent :janet :title "Janet REPL"
  :bindings {[:dots (cells/dots "8")] :repl/enter
             (key/chord "8") :repl/enter
             (key/chord "15") :repl/enter}
  :mode-keys {"1234" :repl/previous-input     # p
              "1345" :repl/next-input})       # n

(defcommand show "Show the Janet REPL, starting it if need be." []
  (editor/commit-composition)
  (def new (nil? (repl-buffer)))
  (buffer/show (open-repl))
  (when new (message "type a form, then return")))

(apps/register "janet repl" :repl/show)
