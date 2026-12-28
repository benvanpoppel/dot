# dot/view.janet - how a buffer is shown: panning, wrapping, its views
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

(import ./settings)
(import ./formats)
(import ./render)
(import ./editor)
(import ./buffer)
(import ./cursor)
(import ./command :prefix "" :only [defcommand])
(import ./editor :prefix "" :only [message])

(defcommand pan-forward "Show the next display line." :repeat [] (cursor/display-line-move :forward))

(defcommand pan-backward "Show the previous display line." :repeat [] (cursor/display-line-move :backward))

(defcommand toggle-route-style
  "Switch between parking on a contraction and expanding the word under
  the cursor (spc+u first: for every buffer)." []
  (def v (settings/change :route-style
                         (if (= (settings/current :route-style) :park) :expand :park)))
  (message (string "routing " v)))

(defcommand toggle-wrap
  "Reflow paragraphs to fill the display, or keep every line of text on
  lines of its own (spc+u first: for every buffer)." []
  (def v (settings/change :wrap (if (= (render/wrap-mode (buffer/current)) :reflow) :lines :reflow)))
  (message (string "wrap " v)))

(defcommand toggle-region-style
  "Show the region as a block of dots 7-8, or only the mark's cell
  (spc+u first: for every buffer)." []
  (def v (settings/change :region-style
                         (if (= (settings/current :region-style) :block) :mark :block)))
  (message (string "region " v)))

(defcommand toggle-status-cells
  "Show or hide the status cells, everywhere. Which ones is the
  status-fields setting." []
  (def on (empty? (settings/current :status-cells)))
  (settings/set-global :status-cells (if on (settings/current :status-fields) []))
  (message (if on "status cells on" "status cells off")))

(defcommand switch
  "Show this buffer the other way: its braille, or its print in computer
  braille. Print derived from braille can be read and searched but not
  typed into." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (when (index-of :braille (settings/mode-chain (buf :mode)))
    (error "braille mode is braille only; text-mode gives this buffer a print view"))
  (def views (sort (keys ((formats/format-of buf) :views))))
  (def now (formats/view-name buf))
  (def next (in views (% (inc (index-of now views)) (length views))))
  (put buf :view next)
  (message (string next " view")))
