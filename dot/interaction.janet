# dot/interaction.janet - buffers you talk with: output above, and an
# input area at the end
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

# A conversation, a REPL, a story: what was said is above, and can be
# read and copied but not changed; what you type is at the end, and is
# sent with return (dot 8, spc+8, a computer keyboard's Enter). A mode
# for one has :parent :interaction, or lists it with another parent
# (:parent [:janet :interaction]), and its buffer is set up with
#
#   (interaction/setup buf :send (fn [buf text] ...))
#
# after its major mode is set. `text` is what was typed, as print,
# however it was typed. It's still in the input area when :send is
# called, so an error there loses nothing; :send says when it's done with
#
#   (interaction/accept buf text)        note it in the history, and
#                                        clear the input area
#   (interaction/accept buf text :keep)  the same, but what was typed
#                                        stays, as the end of the output
#
# Output goes in with insert-output (whole lines, above the input area)
# or write-output (written on from where the output ends, a prompt
# before the input area included). Either keeps what you're typing, and
# your place in it.
#
# setup's other options:
#   :enter (fn [buf])   asked first what return does: true if it did it
#   :empty text         what return says when nothing is typed; false
#                       lets :send have it
#   :closed true        there's no input area until write-output makes one
#   :private true       the history is never saved, whatever is set
#
# :input-start in the buffer, [line col], is where the input area begins.
# The rest of Dot goes by it: typing elsewhere goes to the input area
# (text/insert), and it's shown in the input table (formats/render-input).

(import ./native)
(import ./paths)
(import ./settings :prefix "" :only [defsetting defgroup])
(import ./settings)
(import ./text)
(import ./formats)
(import ./key)
(import ./cells)
(import ./editor)
(import ./buffer)
(import ./editing)
(import ./command :prefix "" :only [defcommand])
(import ./modes :prefix "" :only [defmode])

(defgroup interaction "Buffers with an input area: conversations, REPLs, stories." :parent :dot)

(defsetting save-history? false
  "Whether what you send is saved, to be brought back after Dot closes:
  one history for each mode, in history/ in your Dot folder. Off, it
  lasts as long as the buffer. An incognito conversation's never is."
  :type :boolean :group :interaction)

(defsetting history-limit 200
  "How many of the things you've sent are kept in a history."
  :type :number :group :interaction)

(defn state "What `buf` keeps as an interaction buffer, or nil." [buf] (buf :interaction))

(defn end-of "The end of the buffer, and of its input area: [line col]." [buf]
  (def l (dec (text/line-count buf)))
  [l (text/line-length buf l)])

# ------------------------------------------------------------------
# The input area

(defn setup
  "Make `buf` an interaction buffer; see the top of interaction.janet."
  [buf &named send enter empty closed private]
  (put buf :interaction @{:send send :enter enter :private private
                          :empty (if (nil? empty) "type something to send first" empty)
                          :history @[]})
  (unless (or closed (buf :input-start)) (put buf :input-start (end-of buf)))
  buf)

(defn in-input? "Whether the cursor is in the input area." [buf]
  (def s (buf :input-start))
  (and s (not (text/pos< (text/point buf) s))))

(defn input
  "What is typed in the input area, as print: braille typed there is
  read with the input table."
  [buf]
  (def lines (string/split "\n" (native/utf8-encode (text/slice-range buf (buf :input-start) (end-of buf)))))
  (if (formats/braille-canonical? buf)
    (string/join (map |(native/utf8-encode (editing/read-braille buf (native/utf8-decode $))) lines) "\n")
    (string/join lines "\n")))

(defn set-input "Put `cps` (code points, or a string) in the input area, in place of what's there." [buf cps]
  (text/delete-range buf (buf :input-start) (end-of buf))
  (text/goto buf (buf :input-start))
  (text/insert buf (if (bytes? cps) (native/utf8-decode cps) cps)))

# ------------------------------------------------------------------
# Output

(defn insert-output
  "Put `lines` (arrays of code points) above the line the input area
  begins on. What you're typing, and where you are, stay as they are.
  Returns the line they start at."
  [buf lines]
  (def [at col] (buf :input-start))
  (def n (length lines))
  (array/insert (buf :lines) at ;lines)
  (put buf :input-start [(+ at n) col])
  (when (>= (buf :line) at) (put buf :line (+ (buf :line) n)))
  (when-let [[l c] (buf :mark)] (when (>= l at) (put buf :mark [(+ l n) c])))
  (text/forget-undo buf)
  at)

(defn write-output
  "Call `f` with the cursor at the end of the output and the buffer open
  to writing; what it writes is output, and the input area comes after
  it, with what you were typing."
  [buf f]
  (def start (buf :input-start))
  (def typed (if start (text/slice-range buf start (end-of buf)) @[]))
  (def [l c] (text/point buf))
  # Where in the input area you were, if you were in it
  (def inside (when (and start (not (text/pos< [l c] start)))
                [(- l (first start)) (if (= l (first start)) (- c (last start)) c)]))
  (put buf :read-only false)
  (put buf :input-start nil)
  (unless (empty? typed) (text/delete-range buf start (end-of buf)))
  (text/goto buf (end-of buf))
  (defer (do
           (put buf :input-start (end-of buf))
           (text/goto buf (end-of buf))
           (text/insert buf typed)
           (def [sl sc] (buf :input-start))
           (text/goto buf (cond
                            inside [(+ sl (first inside)) (+ (last inside) (if (= 0 (first inside)) sc 0))]
                            start [l c]
                            (end-of buf)))
           (text/forget-undo buf))
    (f)))

# ------------------------------------------------------------------
# History

(defn- history-file [buf] (string (paths/dot-home) "/history/" (buf :mode) ".jdn"))

(defn- saving? [buf]
  (and (not ((state buf) :private)) (settings/setting buf :interaction/save-history?)))

(defn- trim-history [buf h]
  (def over (- (length h) (max 1 (settings/setting buf :interaction/history-limit))))
  (when (> over 0) (array/remove h 0 over))
  h)

(defn- read-history
  "The saved history, or an empty one: a file that can't be read isn't
  worth stopping you for."
  [buf]
  (def [ok h] (protect (parse (slurp (history-file buf)))))
  (if (and ok (indexed? h)) (filter string? h) @[]))

(defn- write-history [buf h]
  (def path (history-file buf))
  (os/mkdir (string (paths/dot-home) "/history"))
  # Yours alone to read, from the start; and never half written.
  (def new (string path ".new"))
  (when (os/stat new) (os/rm new))
  (def f (os/open new :wce 8r600))
  (defer (:close f) (:write f (string/format "%j" (tuple ;h))))
  (os/rename new path))

(defn history
  "What was sent from `buf`, oldest first; with save-history? on, what
  was saved before it too."
  [buf]
  (def st (state buf))
  (when (and (saving? buf) (not (st :loaded)))
    (put st :loaded true)
    (put st :history (array/concat (array ;(read-history buf)) (st :history))))
  (st :history))

(defn remember "Note `text` in the history, unless it's blank or the last thing there." [buf text]
  (def st (state buf))
  (put st :at nil)
  (put st :draft nil)
  (unless (empty? (string/trim text))
    (def h (history buf))
    (unless (= text (last h)) (trim-history buf (array/push h text)))
    (when (saving? buf)
      # Added to what's in the file now: another buffer may have saved.
      (def saved (array ;(read-history buf)))
      (unless (= text (last saved)) (array/push saved text))
      (def [ok err] (protect (write-history buf (trim-history buf saved))))
      (unless ok (editor/message (string "couldn't save the history: " err))))))

(defn accept
  "What was typed has been sent: note it in the history, and clear the
  input area, or with `keep` leave it as the end of the output and begin
  a new one on the next line."
  [buf text &opt keep]
  (remember buf text)
  (if keep
    (do (array/push (buf :lines) @[])
        (put buf :input-start (end-of buf)))
    (text/delete-range buf (buf :input-start) (end-of buf)))
  (text/goto buf (buf :input-start))
  (text/forget-undo buf))

(defn- step-history [dir]
  (editor/commit-composition)
  (def buf (buffer/current))
  (def st (or (state buf) (error "this buffer has no input area")))
  (unless (buf :input-start) (error "nothing can be typed here now"))
  (def h (history buf))
  (def at (+ (or (st :at) (length h)) dir))
  (cond
    (empty? h) (error "nothing sent yet")
    (< at 0) (error "nothing sent before that")
    (> at (length h)) (error "nothing sent after that")
    (do
      # What you were in the middle of is kept, cells and all.
      (unless (st :at)
        (put st :draft (text/slice-range buf (buf :input-start) (end-of buf))))
      (def newest (= at (length h)))
      (set-input buf (if newest (st :draft) (in h at)))
      (put st :at (unless newest at)))))

(defcommand previous-input "Bring back what you sent before this, to send again or change." :repeat [] (step-history -1))
(defcommand next-input "Bring back what you sent after this; after the last, what you were typing." :repeat [] (step-history 1))

# ------------------------------------------------------------------
# Return

(defcommand send "Send what you've typed." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def st (or (state buf) (error "this buffer has no input area")))
  (unless (buf :input-start) (error "nothing can be typed here now"))
  (def text (input buf))
  (when (and (st :empty) (empty? (string/trim text))) (error (st :empty)))
  ((st :send) buf text))

(defcommand enter "Do what return does here: send what you've typed, unless this is a place with something of its own to do." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def st (or (state buf) (error "this buffer has no input area")))
  (unless (and (st :enter) ((st :enter) buf))
    (send)))

(defmode interaction
  "A buffer you talk with: what was said above, and what you're typing at
  the end. The parent of the modes for conversations, REPLs and stories."
  :parent :text :title "Interaction"
  :settings {:wrap :lines}
  :bindings {[:dots (cells/dots "8")] :interaction/enter
             (key/chord "8") :interaction/enter}
  :mode-keys {"1234" :interaction/previous-input          # p
              "1345" :interaction/next-input              # n
              (key/chord "1") :interaction/previous-input
              (key/chord "4") :interaction/next-input
              [:key :up] :interaction/previous-input
              [:key :down] :interaction/next-input})
