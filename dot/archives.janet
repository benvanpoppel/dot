# dot/archives.janet - archives and compressed files, in the file
# manager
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

# Archives and compressed files, in the file manager.
#
#   z        compress or decompress: on a .zip, .gz, .bz2, .xz or tar
#            archive, unpack it here; on anything else (or the marked
#            entries), pack it
#   return   on a tar archive, look inside it
#
# Unpacking never replaces anything. An archive holding one thing puts
# it in this folder; one holding several gets a folder of its own, named
# after the archive. A single compressed file (notes.txt.gz) becomes the
# file beside it. The archive itself is kept.
#
# Packing makes a .zip by default; the compress-format setting chooses
# gz, bz2 or xz instead, where one file becomes file.gz and a folder or
# several entries become a .tar.gz. The originals are kept.
#
# Inside a tar archive, return goes into a folder or opens a file to
# read (a copy: changes aren't put back), ../ goes up and out, and z
# unpacks the whole archive.
#
# The work is done by tar, zip, unzip, gzip, bzip2 and xz.

(import spork/path)
(import spork/sh)
(import ./native)
(import ./buffer)
(import ./cells)
(import ./commands :prefix "")
(import ./files)

(defsetting archives/format :zip
  "What z in the file manager packs into: zip, or gz, bz2 or xz (a
  .tar of that kind for a folder or several entries)."
  :type :choice :choices [:zip :gz :bz2 :xz] :group :files :safe true)

# ------------------------------------------------------------------
# What a file is

(def- tar-endings
  [".tar" ".tar.gz" ".tgz" ".tar.bz2" ".tbz2" ".tbz" ".tar.xz" ".txz"])

(def- single-endings {".gz" "gzip" ".bz2" "bzip2" ".xz" "xz"})

(defn- ending-of [name endings]
  (def lower (string/ascii-lower name))
  (find |(and (string/has-suffix? $ lower) (> (length lower) (length $))) endings))

(defn kind-of
  "What kind of packed file a name says it is: :tar (compressed or
  not), :zip, :single (one compressed file), or nil."
  [name]
  (cond
    (ending-of name tar-endings) :tar
    (ending-of name [".zip"]) :zip
    (ending-of name (keys single-endings)) :single))

(defn- without-ending
  "A packed file's name without what marks it as packed."
  [name]
  (def e (or (ending-of name tar-endings) (ending-of name [".zip"])
             (ending-of name (keys single-endings))))
  (if e (string/slice name 0 (- (length name) (length e))) name))

# ------------------------------------------------------------------
# Looking inside

(defn members
  "The names of everything in a tar or zip archive, as the archive has
  them."
  [archive]
  (def out (case (kind-of (path/basename archive))
             :tar (program/run ["tar" "-tf" archive] "to read tar archives")
             :zip (program/run ["unzip" "-Z1" archive] "to read zip files")
             (error (string (path/basename archive) " isn't an archive"))))
  (filter |(not (empty? $)) (string/split "\n" out)))

(defn- clean
  "A member's name without ./ at the front or / at the end."
  [name]
  (var s name)
  (while (string/has-prefix? "./" s) (set s (string/slice s 2)))
  (while (string/has-suffix? "/" s) (set s (string/slice s 0 -2)))
  s)

(defn- check-safe
  "Refuse an archive that would write outside where it's unpacked."
  [names]
  (each name names
    (when (or (string/has-prefix? "/" name)
              (index-of ".." (string/split "/" name)))
      (error (string "not unpacking: " name " would land outside this folder")))))

# ------------------------------------------------------------------
# Unpacking

(defn- to-file
  "Run a program with what it prints going into a new file `target`;
  if it fails, no file is left and the error says why."
  [args target]
  (def [ok why]
    (protect
      (with [f (file/open target :wb)]
        (with [proc (os/spawn args :p {:out f :err :pipe})]
          (def err (ev/read (proc :err) :all))
          (unless (= 0 (os/proc-wait proc))
            (error (string (first args) ": " (string/trim (string (or err "failed"))))))))))
  (unless ok
    (protect (os/rm target))
    (error (if (string/has-prefix? (first args) (string why)) why
             (string "can't run " (first args) ": " why)))))

(defn unpack-into
  "Unpack a packed file into folder `dir`, replacing nothing. Returns
  the path of what appeared: a file or a folder."
  [archive dir]
  (def name (path/basename archive))
  (case (kind-of name)
    :single
    (let [target (path/join dir (without-ending name))
          prog (single-endings (ending-of name (keys single-endings)))]
      (when (os/stat target) (error (string (path/basename target) " is there already")))
      # -c writes to standard output, so the result can go anywhere and
      # the packed file is kept.
      (to-file [prog "-dc" archive] target)
      target)
    nil (error (string name " isn't packed"))
    (do
      (def names (members archive))
      (check-safe names)
      (def tops (distinct (map |(first (string/split "/" (clean $))) (filter |(not (empty? (clean $))) names))))
      (when (empty? tops) (error (string name " is empty")))
      # One thing goes here; several get a folder of their own.
      (def [dest result]
        (if (= 1 (length tops))
          [dir (path/join dir (first tops))]
          (let [d (path/join dir (without-ending name))] [d d])))
      (when (os/stat result) (error (string (path/basename result) " is there already")))
      (sh/create-dirs dest)
      (if (= :zip (kind-of name))
        (program/run ["unzip" "-q" archive "-d" dest] "to unpack zip files")
        (program/run ["tar" "-xf" archive "-C" dest] "to unpack tar archives"))
      result)))

# ------------------------------------------------------------------
# Packing

(defn pack
  "Pack `names` (files and folders in folder `dir`) in `fmt` (:zip, :gz,
  :bz2 or :xz) as `out-name`, or a name made from them. Replaces
  nothing. Returns the path of what was made."
  [dir names fmt &opt out-name]
  (def one (when (= 1 (length names)) (first names)))
  (def one-file (and one (= :file (os/stat (path/join dir one) :mode))))
  (def base (or out-name
                (cond one-file (if (= fmt :zip) (paths/stem one) one)
                      one one
                      (path/basename dir))))
  (def ending (cond (= fmt :zip) ".zip"
                    one-file (string "." fmt)
                    (string ".tar." fmt)))
  (def out (path/join dir (if (string/has-suffix? ending base) base (string base ending))))
  (when (os/stat out) (error (string (path/basename out) " is there already")))
  (cond
    (= fmt :zip)
    # zip names things as it's given them, so it runs in the folder.
    (let [was (os/cwd)]
      (os/cd dir)
      (defer (os/cd was)
        (program/run ["zip" "-r" "-q" out "--" ;names] "to make zip files")))
    one-file
    (to-file [({:gz "gzip" :bz2 "bzip2" :xz "xz"} fmt) "-c" "--" (path/join dir one)] out)
    (program/run ["tar" ({:gz "-czf" :bz2 "-cjf" :xz "-cJf"} fmt) out "-C" dir "--" ;names]
                 "to make tar archives"))
  out)

(defcommand archives/compress
  "Compress or decompress: unpack the packed file under the cursor
  here, or pack the marked entries (or this one)." []
  (def buf (buffer/current))
  (def dir (buf :directory))
  (def es (files/targets))
  (def result
    (if (and (= 1 (length es)) (not ((first es) :dir)) (kind-of ((first es) :name)))
      (unpack-into ((first es) :path) dir)
      (let [fmt (settings/setting buf :archives/format)
            names (map |($ :name) es)
            name (when (> (length es) 1)
                   (string/trim (prompts/read-field "archive name:" :tables (settings/current :code-table)
                                         :initial (path/basename dir))))]
        (when (and name (or (empty? name) (string/find "/" name))) (error "a name, without slashes"))
        (pack dir names fmt name))))
  (table/clear (buf :marks))
  (files/relist result)
  (message (string "made " (path/basename result))))

(keymap/bind (key/letter "1356") :archives/compress (keymap/modes :files))           # z

# ------------------------------------------------------------------
# Browsing a tar archive

(defn- level
  "What's in folder `inside` of an archive (\"\" for the top):
  [{:name :dir :member}], folders first."
  [names inside]
  (def prefix (if (empty? inside) "" (string inside "/")))
  (def seen @{})
  (each name names
    (def c (clean name))
    (when (and (not (empty? c)) (string/has-prefix? prefix c) (> (length c) (length prefix)))
      (def rest (string/slice c (length prefix)))
      (def parts (string/split "/" rest))
      (def folder (or (> (length parts) 1) (string/has-suffix? "/" name)))
      (def old (seen (first parts)))
      (put seen (first parts)
           {:name (first parts) :dir (or folder (get old :dir false))
            :member (if (> (length parts) 1) (get old :member) name)})))
  (sort-by |[(not ($ :dir)) (string/ascii-lower ($ :name))] (values seen)))

(defn- show-level [buf inside &opt on]
  (def a (buf :archive))
  (put a :inside inside)
  (def items (array/concat @[{:name ".." :dir true :up true}] (level (a :names) inside)))
  (put buf :items items)
  (put buf :lines (map |(native/utf8-decode (string ($ :name) (if ($ :dir) "/" ""))) items))
  (buffer/goto buf [(or (and on (find-index |(= ($ :name) on) items)) 0) 0]))

(defn show
  "Show what's in a tar archive, to look through like a folder."
  [archive]
  (def archive (paths/absolute archive))
  (def names (members archive))
  (def from (buffer/current))
  (def old (find |(= ($ :name) "archive") (editor/buffers)))
  (when old (buffer/remove old))
  (def buf (buffer/add (buffer/make :name "archive" :read-only true)))
  (modes/set-major buf :archive)
  (put buf :archive @{:path archive :names names :inside ""})
  (put buf :directory (paths/folder-of archive))
  (put buf :activate (fn [e] (call-command :archives/open)))
  # Files opened from it are copies; they go when the archive is closed.
  (put buf :on-close (fn [] (when-let [tmp (get-in buf [:archive :tmp])] (protect (sh/rm tmp)))))
  (show-level buf "")
  buf)

(defcommand archives/open "Go into the folder, or open the file, under the cursor." []
  (def buf (buffer/current))
  (def a (buf :archive))
  (def e (get-in buf [:items (buf :line)]))
  (def inside (a :inside))
  (cond
    (nil? e) nil
    (and (e :up) (empty? inside))
    # Out of the archive: back to the folder it's in, on it.
    (do (buffer/remove buf)
        (def files (files/open-folder (paths/folder-of (a :path))))
        (files/list-folder files (files :directory) (a :path)))
    (e :up) (show-level buf (let [d (paths/folder-of inside)] (if (= d ".") "" d)) (path/basename inside))
    (e :dir) (show-level buf (if (empty? inside) (e :name) (string inside "/" (e :name))))
    (do
      (check-safe [(e :member)])
      (unless (a :tmp)
        (put a :tmp (path/join (os/getenv "TMPDIR" "/tmp") (string "dot-archive-" (os/time) "-" (math/floor (* 100000 (math/random))))))
        (sh/create-dirs (a :tmp)))
      (def target (path/join (a :tmp) (clean (e :member))))
      (unless (os/stat target)
        (program/run ["tar" "-xf" (a :path) "-C" (a :tmp) "--" (e :member)] "to read tar archives"))
      (def opened (buffer/visit target))
      # A copy to read: not to be edited as if it were the real thing,
      # nor remembered as a place.
      (when (and opened (not= opened buf))
        (settings/set-local opened :places/remember? false)
        (unless (or (opened :document) (opened :game))
          (put opened :file nil)
          (put opened :read-only true))))))

(defcommand archives/unpack "Unpack the whole archive into the folder it's in." []
  (def a ((buffer/current) :archive))
  (def result (unpack-into (a :path) (paths/folder-of (a :path))))
  (message (string "made " (path/basename result))))

(defn- where [buf]
  (when-let [a (buf :archive)]
    (def items (filter |(not ($ :up)) (get buf :items [])))
    (def folders (count |($ :dir) items))
    (string/join
      [(string (path/basename (a :path)) (if (empty? (a :inside)) "" (string ", in " (a :inside))))
       (string folders (if (= folders 1) " folder, " " folders, ")
               (- (length items) folders) (if (= 1 (- (length items) folders)) " file" " files"))]
      ", ")))

(defmode archive "A tar archive, looked through like a folder."
  :parent :list :title "Archive"
  :files tar-endings
  :open show
  :info where
  :bindings {(key/letter "1356") :archives/unpack})                         # z

