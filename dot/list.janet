# dot/list.janet - list buffers: an item a line, return acting on it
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
(import ./key)
(import ./settings)
(import ./text)
(import ./editor)
(import ./buffer)
(import ./command :prefix "" :only [defcommand])

# ------------------------------------------------------------------
# List buffers
#
# A list buffer is read-only, one item per line. Return (dot 8, spc+8 or
# spc+e) acts on the item under the cursor.

(defn open
  "Show `items` in a read-only buffer called `name`, replacing any old
  one. `line-of` makes an item's line; `activate` is called with ed and
  the item when the reader presses return on it. Options:
  :braille  (fn [item]) making an item's line as braille cells (code
            points), to show as it is, in place of `line-of`
  :keys     more keys for this list: key -> (fn [item index]), as
            {(key/letter \"145\") (fn [item i] ...)}
  :at       the item to start on (its index)"
  [name items line-of activate &named braille keys at]
  (def old (find |(= ($ :name) name) (editor/buffers)))
  (when old (buffer/remove old))
  (def buf (text/make :name name :mode :list :read-only true
                  :text (if braille "" (string/join (map line-of items) "\n"))))
  (when braille
    (settings/set-local buf :source-format :braille)
    (put buf :lines (if (empty? items) @[@[]] (map |(array ;(braille $)) items))))
  (put buf :items items)
  (put buf :activate activate)
  (when keys
    (put buf :key-handler
         (fn [ev]
           (when-let [f (get keys (key/of-event ev))]
             (fn []
               (def i (buf :line))
               (when (< i (length (buf :items))) (f (in (buf :items) i) i)))))))
  (buffer/add buf)
  (when at (text/goto buf [(max 0 (min at (dec (text/line-count buf)))) 0]))
  buf)

(defn remove-item
  "Take the item at `index` out of list buffer `buf`, leaving the cursor
  on the one that follows."
  [buf index]
  (array/remove (buf :items) index)
  (array/remove (buf :lines) index)
  (when (empty? (buf :lines)) (array/push (buf :lines) @[]))
  (text/goto buf [(max 0 (min index (dec (length (buf :items))))) 0]))

(defcommand activate "Act on the list item under the cursor." []
  (def buf (buffer/current))
  (def item (get-in buf [:items (buf :line)]))
  (when (and item (buf :activate))
    ((buf :activate) item)
    # A list that led somewhere else has done its job: it goes to the
    # back, so leaving where it led doesn't come back to it.
    (when (and (not= buf (buffer/current)) (index-of buf (editor/buffers)))
      (def now (buffer/current))
      (buffer/bury buf)
      (buffer/show now))))

(defn set-items
  "Show other items in list buffer `buf`, keeping the cursor on the item
  it was on, as `key-of` knows it, if that's still there."
  [buf items line-of key-of]
  (def line (buf :line))
  (def here (when-let [it (get (buf :items) line)] (key-of it)))
  (put buf :items (array ;items))
  (put buf :lines (if (empty? items) @[@[]] (map |(array ;(native/utf8-decode (line-of $))) items)))
  (def at (or (find-index |(= here (key-of $)) items) (min line (max 0 (dec (length items))))))
  (text/goto buf [at 0]))
