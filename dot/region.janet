# dot/region.janet - the mark and the region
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

(import ./text)
(import ./editor)
(import ./buffer)
(import ./editing)
(import ./command :prefix "" :only [defcommand])
(import ./editor :prefix "" :only [editor message])

# ------------------------------------------------------------------
# Mark, region and copy ring
#
# The ring has a pointer. spc+p pastes the entry at the pointer;
# spc+12347 and spc+12348 move it to older or newer entries and paste
# that instead, replacing what was just pasted if the previous command
# was a paste.

(defcommand narrow
  "Show only the region, until widen: every command then works within it,
  and saving still writes the whole. Narrowed already, narrow further." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (unless (buf :mark) (error "no region"))
  # Buffers whose lines Dot manages itself (a folded document, a story or
  # a conversation taking input at its end) aren't narrowed.
  (when (or (buf :whole) (buf :input-start)) (error "this buffer can't be narrowed"))
  (text/narrow buf (buf :mark) (text/point buf))
  (message "narrowed"))

(defcommand widen "Show the whole buffer again, after narrow-to-region." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (unless (text/narrowed? buf) (error "not narrowed"))
  (text/widen buf)
  (message "widened"))

(defcommand set-mark-at-route "Set the mark at the routed cell." []
  (editor/commit-composition)
  (when-let [p (editing/route-pos)]
    (put (buffer/current) :mark p)
    (message "mark set")))

(defcommand set-mark
  "Set the mark at the cursor. If there was a mark already, pressing
  again straight away swaps the cursor and that mark instead: the
  region is as it was, with the cursor at its other end. Each further
  press swaps them back and forth." []
  (def ed (editor))
  (editor/commit-composition)
  (def buf (buffer/current))
  (def again (= (ed :last-command) :region/set-mark))
  (cond
    # The second press: the mark this command just replaced comes back
    # as the cursor, and the cursor's place becomes the mark.
    (and again (buf :mark-before))
    (let [old (buf :mark-before)]
      (put buf :mark-before nil)
      (put buf :mark (text/point buf))
      (text/goto buf old)
      (put buf :swapping true)
      (message "cursor and mark swapped"))
    (and again (buf :swapping) (buf :mark))
    (let [here (text/point buf)]
      (text/goto buf (buf :mark))
      (put buf :mark here)
      (message "cursor and mark swapped"))
    (do (put buf :mark-before (buf :mark))
        (put buf :swapping nil)
        (put buf :mark (text/point buf))
        (message "mark set"))))

(defcommand whole-buffer
  "Make the whole buffer the region: the cursor at its start, the mark
  at its end." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def end (dec (text/line-count buf)))
  (put buf :mark [end (text/line-length buf end)])
  (text/goto buf [0 0])
  (message "whole buffer marked"))
