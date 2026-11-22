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
  {:name name
   :commands (tabseq [[k c] :pairs e/commands :when (nil? (commands-before k))] k (get c :doc ""))
   :modes (tabseq [m :keys e/modes :when (nil? (modes-before m))]
            m (sort (seq [[glob mode] :pairs b/auto-modes :when (= mode m)] glob)))
   :applications (tabseq [a :in (array/slice e/applications menu-before)] (a :name) (a :command))})

(defn main [_ & names]
  (each name names
    (try (printf "DOT-INDEX %j" (index name))
      ([err] (eprint name ": " err))))
  (os/exit 0))
