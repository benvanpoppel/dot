# test/run.janet - runs every numbered test file, each in a janet of its
# own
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

# Runs every numbered test file, each in a janet of its own, and says
# which checks failed and which files stopped before they finished.
#
#   janet test/run.janet            all of them
#   janet test/run.janet 07 10      those whose names start so

(import spork/sh)

(defn main [_ & wanted]
  (def dir (string (os/cwd) "/test"))
  (def files (sort (filter |(and (string/has-suffix? ".janet" $)
                                 (peg/match '(* :d :d "-") $)
                                 (or (empty? wanted) (some (fn [w] (string/has-prefix? w $)) wanted)))
                           (os/dir dir))))
  (var bad 0)
  (var checks 0)
  (each f files
    (def start (os/clock))
    (def res (sh/exec-slurp-all ;(or (dyn :dot/janet-command) [(or (dyn :executable) "janet")]) (string "test/" f)))
    (def lines (string/split "\n" (string (res :out) "\n" (res :err))))
    (def passed (length (filter |(string/has-prefix? "ok   " $) lines)))
    (def failed (filter |(string/find "FAIL: " $) lines))
    (+= checks passed)
    (def finished (some |(or (= $ "all passed") (string/find "failure(s)" $)) lines))
    (printf "%-34s %4d ok  %3d failed  %5.1f s%s" f passed (length failed) (- (os/clock) start)
            (if finished "" "  STOPPED EARLY"))
    (each l failed (print "    " (string/slice l (string/find "FAIL: " l))))
    (unless finished
      # The last few lines say where and why.
      (let [said (filter |(not (empty? $)) lines)]
        (each l (array/slice said (max 0 (- (length said) 5))) (print "    | " l))))
    (when (or (not finished) (not (empty? failed)) (not= 0 (res :status))) (++ bad)))
  (printf "%d checks passed in %d files" checks (length files))
  (if (> bad 0)
    (do (printf "%d file(s) with failures" bad) (os/exit 1))
    (print "all core tests passed"))
  (os/exit 0))
