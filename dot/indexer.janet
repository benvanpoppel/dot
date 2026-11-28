# dot/indexer.janet - finds what the modules that load when first used
# provide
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

# Says what lazy modules provide, for index-modules (see modes.janet).
#
#   janet dot/indexer.janet fiction mail soup
#
# Loads Dot as it starts, then each module named, and prints a line for
# each: DOT-INDEX and a table of the commands, modes and menu entries
# that loading it added. Run in a janet of its own, so loading them
# changes nothing in the Dot that asked.

(import ./startup)
(import ./commands :as e)
(import ./buffer :as b)

(defn- index [name]
  (def commands-before (table/clone e/commands))
  (def modes-before (table/clone e/modes))
  (def menu-before (length e/applications))
  (e/load-module name)
  # What this module's own file defined is its: a module may load another
  # (Inform loads interactive fiction), and may itself have been loaded
  # already by one named before it. What says no file is its if new.
  (defn own? [x new]
    (if-let [f (get x :file)]
      (= name (string/slice (last (string/split "/" f)) 0 -7))
      new))
  {:name name
   :commands (tabseq [[k c] :pairs e/commands :when (own? c (nil? (commands-before k)))]
               k (get c :doc ""))
   :modes (tabseq [[m entry] :pairs e/modes :when (own? entry (nil? (modes-before m)))]
            m (sort (seq [[glob mode] :pairs b/auto-modes :when (= mode m)] glob)))
   :applications (tabseq [[i a] :pairs e/applications :when (own? a (>= i menu-before))]
                   (a :name) (a :command))})

(defn main [_ & names]
  (each name names
    (try (printf "DOT-INDEX %j" (index name))
      ([err] (eprint name ": " err))))
  (os/exit 0))
