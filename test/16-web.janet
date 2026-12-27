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
(import ../dot/native :as n)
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
    # d downloads what the link at the cursor leads to.
    (def second-link (find |(= "the second page" (get-in $ [:link :text])) (get-in sample-page [:document :spans])))
    (b/goto sample-page [(second-link :line) (inc (second-link :from))])
    (send ed (typed "145"))
    (check "d asks where to download the link at the cursor to" (ed :waiting))
    (send ed (typed "8"))
    (def got (string src-dir "/second.html"))
    (check "and downloads it, under its own name" (until ed |(os/stat got)))
    (check "as it is" (= (string (slurp (string (os/cwd) "/test/web/second.html"))) (string (slurp got))))
    (check "saying so" (until ed |(string/has-prefix? "downloaded" (get-in ed [:message :text] ""))))
    (b/goto sample-page [0 0])
    (put ed :message nil)
    (send ed (typed "145"))
    (check "d away from a link says there's none" (= "no link here" (get-in ed [:message :text])))
    # Over the web, with curl.
    (if (not (e/find-program "python3"))
      (print "(no python3 here: downloading over the web not tested)")
      (do
        (def serve-dir (string src-dir "-served"))
        (sh/rm serve-dir)
        (os/mkdir serve-dir)
        (spit (string serve-dir "/served file.txt") "salad leaves\n")
        (def server (os/spawn ["python3" "-m" "http.server" "8766" "--bind" "127.0.0.1" "--directory" serve-dir] :p
                              {:out :pipe :err :pipe}))
        (ev/sleep 1)
        (def spans (get-in sample-page [:document :spans]))
        (def at (index-of second-link spans))
        (put spans at (merge second-link {:link {:url "http://127.0.0.1:8766/served%20file.txt" :text "served"}}))
        (def page-url (get-in sample-page [:page :url]))
        (put (sample-page :page) :url "http://127.0.0.1:8766/")
        (b/goto sample-page [(second-link :line) (inc (second-link :from))])
        (send ed (typed "145"))
        (send ed (typed "8"))
        (def fetched (string src-dir "/served file.txt"))
        (check "a link on the web downloads, named from its address" (until ed |(os/stat fetched)))
        (check "with what it holds" (= "salad leaves\n" (string (slurp fetched))))
        (put spans at second-link)
        (put (sample-page :page) :url page-url)
        (os/proc-kill server true)
        (sh/rm serve-dir)))
    # spc+m d: the downloads under way.
    (put ed :message nil)
    (send ed (chord "134") (typed "145"))
    (check "spc+m d with nothing downloading says so" (= "no downloads" (get-in ed [:message :text])))
    (def W (require "../dot/web"))
    (def downloads (get-in W ['downloads :value]))
    (def part (string src-dir "/big.iso.part"))
    (def hdrs (string part ".headers"))
    (spit part (string/repeat "x" 1572864))
    (spit hdrs "HTTP/1.1 302 Found\r\nLocation: /b\r\nContent-Length: 0\r\n\r\nHTTP/1.1 200 OK\r\nContent-Length: 6291456\r\n\r\n")
    (def d @{:name "big.iso" :to (string src-dir "/big.iso") :part part :headers hdrs})
    (array/push downloads d)
    (send ed (chord "134") (typed "145"))
    (def dl (e/current ed))
    (check "spc+m d lists the downloads: name, how much of how much, the percentage"
           (and (= "downloads" (dl :name))
                (= "big.iso, 1.5 MB of 6.0 MB, 25%" (n/utf8-encode (in (dl :lines) 0)))))
    (b/goto dl [0 12])
    (spit part (string/repeat "x" 3145728))
    (check "the list keeps up as they come"
           (until ed |(= "big.iso, 3.0 MB of 6.0 MB, 50%" (n/utf8-encode (in (dl :lines) 0)))))
    (check "keeping your place on the line" (deep= [0 12] (b/point dl)))
    (array/remove downloads (index-of d downloads))
    (check "and says when they've all finished" (until ed |(= "all downloads finished" (get-in ed [:message :text] ""))))
    (e/remove-buffer ed dl)
    (e/show-buffer ed sample-page)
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
    (e/remove-buffer ed (e/current ed))
    # Searching: an address the words go on, or Brave's service with a key.
    (def search-address (get-in W ['search-address :value]))
    (check "a search goes to the setting's address, its words made safe"
           (= (string (s/setting nil :web/search) "C%23+%26+salad") (search-address " C# & salad ")))
    (if (not (and (e/find-program "python3") (e/find-program "curl")))
      (print "(no python3 or curl here: Brave's search not tested)")
      (do
        (def server (os/spawn ["python3" "test/web/brave-server.py"] :p))
        (ev/sleep 1)
        (put (get-in W ['brave-address :ref]) 0 "http://127.0.0.1:8767/search")
        (def key-file ((get-in W ['key-file :value])))
        (defn says [t]
          (def text (map (fn [block] (case (block :t)
                                       "Header" (doc/plain-text (get-in block [:c 2]))
                                       "Para" (doc/plain-text (block :c))
                                       ""))
                         (get-in (page) [:page :tree :blocks] [])))
          (string/find t (string/join text "\n")))
        (defn put-key [k]
          (e/start-command ed (fn [] (e/call-command ed :web/search-key)))
          (until-asked)
          (send ed ;(comp k) (typed "8")))
        (put-key "good-key")
        (check "web/search-key keeps the key" (until ed |(and (os/stat key-file) (= "good-key\n" (string (slurp key-file))))))
        (check "where only you can read it" (= "rw-------" (os/stat key-file :permissions)))
        (web/open ed "C# & salad")
        (check "with a key, words are searched for with Brave"
               (until ed |(= "web: Search: C# & salad" ((page) :name))))
        (def links (filter |($ :link) (get-in (page) [:document :spans])))
        (check "each result is a link, only to the web"
               (deep= @["https://example.org/salad" "brave-search:1:C%23%20%26%20salad"]
                      (map |(get-in $ [:link :url]) links)))
        (check "its title without marks" (= "Salad & leaves 0" (get-in links [0 :link :text])))
        (check "the words arrive as typed" (says "Asked for C# & salad"))
        (((page) :follow-link) ed (page) (get-in links [1 :link :url]))
        (check "more results are the next page" (until ed |(says "leaves 1")))
        (check "the last page offers no more" (not (says "more results")))
        (e/call-command ed :web/back)
        (check "backspace goes back to the first" (until ed |(says "leaves 0")))
        (def results (page))
        (put (results :page) :url "https://example.org/")
        (check "a page on the web can't start a search"
               (not (first (protect ((results :follow-link) ed results "brave-search:0:x")))))
        (put (results :page) :url "brave-search:0:C%23%20%26%20salad")
        (spit key-file "bad-key\n")
        (put ed :message nil)
        (e/call-command ed :web/reload)
        (check "a refusal says why"
               (until ed |(string/find "The key is invalid" (get-in ed [:message :text] ""))))
        (put-key "")
        (check "an empty key forgets it" (until ed |(not (os/stat key-file))))
        (os/proc-kill server true)
        (e/remove-buffer ed (page))))))

(finish)
