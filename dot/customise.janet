# dot/customise.janet - Customise: browsing Dot's settings by group, and
# changing them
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

# Customise: browse Dot's settings by group and change them.
#
# Each line is a group or a setting, as "name: value". Return (dot 8,
# spc+8 or spc+e) on a line:
#
#   a group             opens it
#   on or off           toggles
#   one of a few        cycles to the next (a choice of up to cycle-limit)
#   one of many         opens a menu, one choice per line
#   some of several     opens a menu where dot 8 ticks and spc+8 finishes
#   anything else       opens an edit field after the colon, starting from
#                       the value, with completion and history
#
# spc+123456 goes up a group, and leaves Customise from the top (asking
# whether to save unsaved changes). spc+i describes the setting on the
# line. Changes apply at once to every buffer; saving writes them to
# custom.janet for future sessions.

(import ./native :as n)
(import ./buffer :as b)
(import ./commands :prefix "")
(import ./config)

(defn- words [k] (string/replace-all "-" " " (string k)))

(defn- items-for [g]
  (def [subgroups settings] (group-members g))
  (array/concat
    (if (= g :dot) @[{:kind :save}] @[])
    (map |{:kind :group :name $} subgroups)
    (map |{:kind :setting :name $} settings)))

(defn- line-for [item]
  (case (item :kind)
    :save (string "save for future sessions: "
                  (case (config/state :unsaved) 0 "nothing to save" 1 "1 change"
                    (string (config/state :unsaved) " changes")))
    :group (string (words (item :name)) ": group")
    (string (words (item :name)) ": " (value-text (setting nil (item :name))))))

(defn- refresh [buf]
  # A Customise buffer is read-only to typing; its lines are rewritten here.
  (def items (buf :items))
  (put buf :lines (map |(n/utf8-decode (line-for $)) items))
  (b/clamp-point buf))

(defn- open-group [ed g &opt line]
  (def old (find |(= ($ :name) "customise") (ed :buffers)))
  (when old (remove-buffer ed old))
  (def buf (list-buffer ed "customise" (items-for g) line-for
                        (fn [ed item] (call-command ed :customise/activate))))
  (set-major-mode ed buf :customise)
  (put buf :customise-group g)
  (b/goto buf [(or line 0) 0])
  buf)

# ------------------------------------------------------------------
# Changing one setting

(defn- parse-or-nil [s text parse]
  (if (and (empty? (string/trim text)) (s :nullable)) nil (parse (string/trim text))))

(defn- new-value
  "Ask for setting `name`'s new value in the way its type calls for."
  [ed name]
  (def s (all-settings name))
  (def v (setting nil name))
  (def lbl (string (words name) ":"))
  (def code (ed-setting ed :code-table))
  (case (s :type)
    :boolean (not v)
    :choice (let [cs (array/concat (array/slice (choices-of s))
                                   (if (and (s :nullable) (not (index-of nil (choices-of s)))) @[nil] @[]))]
              (if (<= (length cs) cycle-limit)
                (in cs (% (inc (or (index-of v cs) -1)) (length cs)))
                (choose ed lbl cs :initial v)))
    :set (choose-many ed lbl (choices-of s) :chosen v)
    :number (parse-or-nil s (read-field ed lbl :initial (if v (string v) "") :history name)
                          |(or (scan-number $) (error (string $ " isn't a number"))))
    :string (parse-or-nil s (read-field ed lbl :tables code :initial (or v "") :history name)
                          identity)
    :keyword (parse-or-nil s (read-field ed lbl :tables code :initial (if v (string v) "") :history name)
                           |(keyword (string/trimr (if (string/has-prefix? ":" $) (string/slice $ 1) $))))
    :table (parse-or-nil s (read-field ed lbl :tables code :initial (or v "")
                                       :completer table-completer :history name)
                         |(if (n/louis-check-table $) $
                            (error (string "bad table: "
                                           (first (string/split "\n" (n/louis-messages)))))))
    # :data and anything else: Janet data, read but never run.
    (parse-or-nil s (read-field ed lbl :tables code :initial (string/format "%j" v) :history name)
                  |(let [[ok x] (protect (parse $))]
                     (if ok x (error (string "can't read " $)))))))

(defcommand customise/activate "Open the group, or change the setting, on this line of Customise." [ed]
  (def buf (current ed))
  (def item (get-in buf [:items (buf :line)]))
  (when item
    (case (item :kind)
      :save (message ed (string "saved in " (config/save-custom)))
      :group (open-group ed (item :name))
      :setting (let [name (item :name)]
                 (config/customise-setting name (check-value name (new-value ed name)))))
    (when (= buf (current ed)) (refresh buf))))

(defcommand customise/up "Go up a group in Customise; from the top, leave it." [ed]
  (def buf (current ed))
  (def g (buf :customise-group))
  (def parent (get-in groups [g :parent]))
  (if parent
    (open-group ed parent (index-of g (map |($ :name) (items-for parent))))
    (do
      (when (and (> (config/state :unsaved) 0)
                 (y-or-n? ed "save changes for future sessions?"))
        (config/save-custom))
      (remove-buffer ed buf))))

(defcommand customise/describe "Describe the setting on this line of Customise." [ed]
  (def item (get-in (current ed) [:items ((current ed) :line)]))
  (if (= :setting (get item :kind))
    (call-command ed :describe-setting (item :name))
    (message ed (if item (get-in groups [(item :name) :doc] "") ""))))

(defcommand customise/save "Save Customise's changes for future sessions." [ed]
  (message ed (string "saved in " (config/save-custom))))

(defcommand customise/open "Browse and change Dot's settings." [ed]
  (commit-composition ed)
  # Every app's settings, whether or not it has been used yet.
  (each problem (load-all-modules) (message ed problem))
  # What custom.janet has that still nothing knows of.
  (unless (empty? config/waiting)
    (message ed (string "custom.janet: no setting called "
                        (string/join (map string (sort (keys config/waiting))) ", "))))
  (open-group ed :dot))

(defmode customise "Customise: groups and settings, one a line; return opens or changes one."
  :parent :list :title "Customise"
  :bindings {(chord "123456") :customise/up        # spc+123456
             (chord "24") :customise/describe})    # spc+i

(register-application "customise" :customise/open)
