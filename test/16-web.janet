# test/16-web.janet - tests: web pages read through Chromium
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

# Pages read are local files, so no network is needed; without Chromium
# (sudo apt install chromium-headless-shell) they're skipped.

(import spork/sh)
(use ./helpers)
(import ../dot/buffer :as b)
(import ../dot/commands :as e)
(import ../dot/settings :as s)
(import ../dot/document :as doc)

(e/load-module "web")
(def web-module (module/cache (first (filter |(and (string? $) (string/has-suffix? "dot/web.janet" $)) (keys module/cache)))))
(defn web/open [& args] ((get-in web-module ['open :value]) ;args))

(print "-- web")

(def pages (string "file://" (os/cwd) "/test/web"))

(defn until
  "Let the page load until `ok?` holds, or some seconds pass."
  [ed ok?]
  (var t 0)
  (while (and (not (ok?)) (< t 3000)) (ev/sleep 0.01) (e/run-posted ed) (++ t))
  (e/redraw ed)
  (ok?))

(if (not (e/find-program (s/setting nil :web/program)))
  (print "skipped: no " (s/setting nil :web/program) " (sudo apt install chromium-headless-shell)")
  (do
    (def ed (editor-with ""))
    (web/open ed (string pages "/sample.html"))
    (check "a page opens as a web buffer named for its title"
           (until ed |(= "web: Sample page" ((e/current ed) :name))))
    (def buf (e/current ed))
    (check "it's a document" (= :web (buf :mode)))
    (def links (filter |($ :link) (get-in buf [:document :spans])))
    (check "its links are links, with their addresses"
           (some |(and (= "the second page" (get-in $ [:link :text]))
                       (string/has-suffix? "/second.html" (get-in $ [:link :url])))
                 links))
    (def hs (map |((last $) :title)
                 (sort (seq [[l m] :pairs (get-in buf [:document :meta]) :when (= (m :kind) :heading)] [l m]))))
    (check "its headings are headings, the title first" (deep= @["Sample page" "Lettuce" "Kinds"] hs))
    # Follow the link with a routing key.
    (def link (find |(= "the second page" (get-in $ [:link :text])) links))
    # The page's own message has had its say.
    (put ed :message nil)
    (route-at ed [(link :line) (inc (link :from))])
    (check "a routing key on a link follows it, in the same place"
           (until ed |(= "web: Second page" ((e/current ed) :name))))
    (check "the page it left is gone" (not (find |(= "web: Sample page" ($ :name)) (ed :buffers))))
    (send ed (typed "7"))
    (check "backspace goes back" (until ed |(= "web: Sample page" ((e/current ed) :name))))
    (def sample-page (e/current ed))
    (check "reading starts at the main content"
           (= "Lettuce" (get-in sample-page [:document :meta (sample-page :line) :title])))
    (b/goto sample-page [0 0])
    (send ed (typed "134"))
    (check "m goes to the main content"
           (= "Lettuce" (get-in sample-page [:document :meta (sample-page :line) :title])))
    # spc+f S saves the page's source; spc+f s still saves the braille.
    (def src-dir (string (os/getenv "TMPDIR" "/tmp") "/dot-web-source"))
    (sh/rm src-dir)
    (os/mkdir src-dir)
    (put sample-page :directory src-dir)
    (send ed (chord "124") (typed "2347"))
    (check "spc+f S asks where to save the source" (ed :waiting))
    (send ed (typed "8"))
    (def saved (string src-dir "/Sample page.html"))
    (check "and saves it, named for the page's title" (until ed |(os/stat saved)))
    (check "as HTML, as the page stands"
           (let [t (slurp saved)] (and (string/has-prefix? "<!DOCTYPE html>" t) (string/find "Lettuce" t))))
    (check "spc+f s in a web page is save, as everywhere"
           (= :save (get (get-in e/mode-keymaps [:web (e/chord "124")]) (e/letter "234"))))
    (check "and the rest of spc+f is there too"
           (= :save-as (get (get-in e/mode-keymaps [:web (e/chord "124")]) (e/letter "1"))))
    (sh/rm src-dir)
    (def real-url (get-in sample-page [:page :url]))
    (put (sample-page :page) :url "https://example.org/")
    (check "a page on the web can't lead to this machine's files"
           (let [[ok err] (protect ((sample-page :follow-link) ed sample-page (string pages "/second.html")))]
             (and (not ok) (string/find "can't lead there" err))))
    (put (sample-page :page) :url real-url)
    (check "a relative link to the page's own heading goes there, loading nothing"
           (do ((sample-page :follow-link) ed sample-page (string pages "/sample.html#kinds"))
               (until ed |(= "Kinds" (get-in sample-page [:document :meta (sample-page :line) :title])))))

    # Forms.
    (e/remove-buffer ed (e/current ed))
    (web/open ed (string pages "/form.html"))
    (until ed |(= "web: Form" ((e/current ed) :name)))
    (defn page [] (e/current ed))
    (defn texts [] (map |($ :text) (values (get-in (page) [:page :tree :controls]))))
    (defn has [t] (index-of t (texts)))
    (defn goto-control [t]
      (def [url _] (find (fn [[u c]] (string/has-prefix? t (c :text)))
                         (pairs (get-in (page) [:page :tree :controls]))))
      (def s (find |(= url (get-in $ [:link :url])) (get-in (page) [:document :spans])))
      (b/goto (page) [(s :line) (s :from)]))
    (defn until-asked [] (until ed |(ed :waiting)))
    (defn use-on [t] (goto-control t) (e/redraw ed) (send ed (typed "8")))
    (check "fields and buttons say what they are and hold"
           (all has ["field: Name: Ben" "checkbox: Agree: off" "choice: Colour: Blue" "field: Secret: •••"
                     "button: Add" "field: Locked: fixed" "section: More, closed" "link: Script link"]))
    (check "a label isn't said twice"
           (= 1 (length (string/find-all "Colour" (string/format "%q" (get-in (page) [:page :tree :blocks]))))))
    (b/goto (page) [0 0])
    (send ed (typed "1345"))
    (check "n goes to the first field" (deep= "field: Name: Ben" (get-in (page) [:page :tree :controls
            (get-in (find |(and (= ($ :line) ((page) :line)) (= ($ :from) ((page) :col)))
                          (get-in (page) [:document :spans])) [:link :url]) :text])))
    (def form-page (page))
    (e/call-command ed :web/controls)
    (check "spc+m f lists them" (string/has-prefix? "field: Name: Ben" (text-of ed)))
    (send ed (typed "8"))
    (check "return goes to one" (= form-page (page)))
    (use-on "field: Name")
    (check "return on a field asks for it" (until-asked))
    (send ed (typed "7") (typed "7") (typed "7") (typed "7") ;(type-braille "⠁⠙⠁") (typed "8"))
    (check "what's typed goes in the page" (until ed |(has "field: Name: ada")))
    (check "the page's own script heard" (until ed |(has "field: Echo: ada")))
    (check "the cursor is still on the field"
           (string/has-prefix? "field: Name" (get-in (page) [:page :tree :controls
             (get-in (find |(= ($ :line) ((page) :line)) (get-in (page) [:document :spans])) [:link :url]) :text])))
    (use-on "checkbox: Agree")
    (check "return on a checkbox turns it on" (until ed |(has "checkbox: Agree: on")))
    (use-on "choice: Colour")
    (until-asked)
    (send ed ;(type-braille "⠗") (typed "8"))
    (check "a choice is chosen from a menu" (until ed |(has "choice: Colour: Red")))
    (use-on "section: More")
    (check "a section opens" (until ed |(has "button: Inside")))
    (use-on "field: Locked")
    (check "a read-only field says so" (= "that field is only for reading" (get-in ed [:message :text])))
    (put ed :message nil)
    (use-on "button: Add")
    (check "what a status line says is a message" (until ed |(= "added one" (get-in ed [:message :text]))))
    (use-on "link: Script link")
    (check "a script's link is pressed" (until ed |(= "scripted" (get-in ed [:message :text]))))
    (put ed :message nil)
    (use-on "field: Notes")
    (check "a field of several lines opens in a buffer"
           (until ed |(and (= :web-field ((page) :mode)) (= "one\ntwo" (text-of ed)))))
    (b/goto (page) [1 3])
    (b/insert-string (page) " more")
    (e/call-command ed :web/put-field)
    (check "and goes back in the page" (until ed |(and ((page) :page) (has "field: Notes: one two more"))))
    (use-on "date: When")
    (until-asked)
    (send ed ;(comp "2026-11-30") (typed "8"))
    (check "a date is set" (until ed |(has "field: Date echo: 2026-11-30")))
    (use-on "button: Ask")
    (check "a page's question is asked" (until-asked))
    (send ed (typed "13456"))
    (check "and answered" (until ed |(= "you said true" (get-in ed [:message :text]))))
    (use-on "button: Framed")
    (check "a button in a frame is there to press" (until ed |(has "button: Pressed")))
    (use-on "button: Window")
    (check "a window the page opens comes to this buffer" (until ed |(= "web: Second page" ((page) :name))))
    (e/call-command ed :web/back)
    (until ed |(= "web: Form" ((page) :name)))
    (use-on "field: Secret")
    (until-asked)
    (send ed ;(comp "hunter2") (typed "8"))
    (until ed |(has "field: Secret: •••••••"))
    (check "a password shows as dots" (has "field: Secret: •••••••"))
    (goto-control "field: Name")
    (e/call-command ed :web/submit)
    (check "spc+m s sends the form" (until ed |(= "web: Second page" ((page) :name))))
    (check "with what was filled in" (string/find "who=Ben" (get-in (page) [:page :url])))
    (e/remove-buffer ed (e/current ed))))

(finish)
