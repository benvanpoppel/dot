# dot/web.janet - the web in Dot: pages read through Chromium's accessibility
# tree, shown as documents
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

# Dot runs Chromium without a window and drives it over its DevTools
# protocol, on a pair of pipes: JSON messages, each ended by a null. For
# a page it asks for the accessibility tree - the page as a screen reader
# sees it, headings, links, lists and the rest, each with its role and
# name - and turns that into a document, as pandoc would give one, for
# Dot's document viewer. So a page reads like any document:
#
#   spc+35 / spc+26   next / previous heading; return folds
#   routing key       on a link, follow it (in this buffer); on a field
#                     or button, use it. Return does the same at the
#                     cursor, and folds elsewhere
#   n, p              the next / previous field or button
#   m                 the page's main content, where reading starts
#   spc+m f           the page's fields and buttons, to pick one
#   spc+m s           press Enter in the field at the cursor
#   backspace (dot 7) back to the page before
#   spc+m l           the page's links, to pick one
#   spc+m o           open another address; plain words search
#   spc+m g           fetch this page again
#
# Chromium keeps its cookies and logins in ~/.dot.d/web/profile.

(import spork/path)
(import ./native)
(import ./buffer)
(import ./json)
(import ./cells)
(import ./document)
(import ./commands :prefix "")

(defgroup web "The web." :parent :dot)

(defsetting web/program "chromium-headless-shell"
  "Chromium, to read pages with: chromium-headless-shell, or chromium
  (the whole browser, which a few sites treat better)."
  :type :string :group :web)

(defsetting web/search "https://marginalia-search.com/search?query="
  "Where plain words are searched for: an address the words go on the
  end of. With a key for Brave's search service (web/search-key),
  searches go there instead."
  :type :string :group :web)

(defsetting web/search-country "ALL"
  "The country Brave's results are for, as two letters (AU, GB), or ALL."
  :type :string :group :web)

(defsetting web/timeout 30
  "Seconds to wait for a page before giving up on it."
  :type :number :group :web)

(defn- log
  "With DOT_WEB_LOG set to a file name, everything said each way is
  added to that file."
  [dir text]
  (when-let [f (os/getenv "DOT_WEB_LOG")]
    (spit f (string dir " " (if (> (length text) 2000) (string (string/slice text 0 2000) "...") text) "\n") :a)))

# ------------------------------------------------------------------
# Chromium

(var- browser nil)

(defn- profile-dir [] (string (paths/dot-home) "/web/profile"))

(defn- stop-browser []
  (when-let [br browser]
    (set browser nil)
    (protect (:close ((br :proc) :in)))
    (protect (os/proc-kill (br :proc) true))))

(defn- start-browser
  "Chromium, running, with the protocol on its standard input and
  output. It wants it on file descriptors 3 and 4; the shell joins them."
  []
  (def prog (or (program/find (settings/setting nil :web/program))
                (error (string "can't find " (settings/setting nil :web/program)
                               "; sudo apt install chromium-headless-shell"))))
  (os/mkdir (string (paths/dot-home) "/web"))
  (def proc
    (program/track
      (os/spawn ["sh" "-c" (string "exec \"$0\" --remote-debugging-pipe --no-first-run "
                                   "--user-data-dir=\"$1\" 3<&0 4>&1 1>/dev/null 2>/dev/null")
                 prog (profile-dir)]
                :p {:in :pipe :out :pipe})))
  (def br @{:proc proc :next 0 :waiting @{} :events @[]})
  # Every message: an answer goes to whoever asked; an event to whoever
  # is listening for it.
  (ev/spawn
    (def pending @"")
    (while true
      (def chunk (:read (proc :out) 65536))
      (unless chunk (break))
      (buffer/push pending chunk)
      (while (def i (string/find "\0" pending))
        (def text (string/slice pending 0 i))
        (def rest (buffer/slice pending (inc i)))
        (buffer/clear pending)
        (buffer/push pending rest)
        (log "<<" text)
        (def [ok m] (protect (json/decode text)))
        (when (and ok (dictionary? m))
          (if-let [id (m :id)]
            (when-let [ch (get-in br [:waiting id])]
              (put-in br [:waiting id] nil)
              (ev/give ch m))
            (each l (array/slice (br :events)) (l m))))))
    (each [_ ch] (pairs (br :waiting)) (ev/give ch {:error {:message "Chromium has stopped"}}))
    (when (= browser br) (set browser nil)))
  br)

(defn- ensure-browser [] (or browser (set browser (start-browser))))

(defn call
  "Send Chromium a command and wait for its answer (in a fiber of its
  own: it waits). With `secret`, what's sent isn't logged."
  [method params &opt session secret]
  (def br (ensure-browser))
  (def id (++ (br :next)))
  (def ch (ev/chan 1))
  (put-in br [:waiting id] ch)
  (def msg @{:id id :method method :params params})
  (when session (put msg :sessionId session))
  (def text (json/encode msg))
  (log ">>" (if secret (string method " (not logged)") text))
  (:write ((br :proc) :in) (string text "\0"))
  (def answer (ev/take ch))
  (when (answer :error) (error (string method ": " (get-in answer [:error :message]))))
  (answer :result))

(defn- listen
  "Start listening for event `method` for `session`: a function that
  waits up to `secs` for it, true if it came. Listening starts now, so
  an event that comes before the wait isn't missed."
  [method session]
  (def br (ensure-browser))
  (def ch (ev/chan 1))
  (def listener (fn [m] (when (and (= (m :method) method) (= (m :sessionId) session))
                          (ev/give ch true))))
  (array/push (br :events) listener)
  (fn [secs]
    (defer (when-let [i (index-of listener (br :events))] (array/remove (br :events) i))
      (try (ev/with-deadline secs (ev/take ch)) ([_] false)))))

(defn- new-page
  "A tab of Chromium's of our own, attached: its session id."
  []
  (def target ((call "Target.createTarget" {:url "about:blank"}) :targetId))
  (def session ((call "Target.attachToTarget" {:targetId target :flatten true}) :sessionId))
  (call "Page.enable" {} session)
  (call "Accessibility.enable" {} session)
  # To hear of windows a page opens.
  (call "Target.setDiscoverTargets" {:discover true})
  {:target target :session session})

# ------------------------------------------------------------------
# From the accessibility tree to a document

(defn- words
  "Text as pandoc's inlines: words and the spaces between."
  [text]
  (def out @[])
  (each w (filter |(not (empty? $)) (string/split " " (string/replace-all "\n" " " text)))
    (unless (empty? out) (array/push out {:t "Space"}))
    (array/push out {:t "Str" :c w}))
  out)

(def- inline-roles
  {"StaticText" true "link" true "LineBreak" true "emphasis" true "strong" true
   "code" true "mark" true "superscript" true "subscript" true "time" true "abbr" true})

(def- transparent-roles
  {"generic" true "none" true "presentation" true "Unknown" true})

(defn- property [node name]
  (get-in (find |(= ($ :name) name) (get node :properties [])) [:value :value]))

(def- control-words
  "What each kind of control is called, by its role."
  {"textbox" "field" "searchbox" "search field" "combobox" "choice" "listbox" "list"
   "spinbutton" "number" "slider" "slider" "checkbox" "checkbox" "switch" "switch"
   "radio" "radio" "button" "button" "menuitem" "menu item" "tab" "tab"
   "menuitemcheckbox" "menu item" "menuitemradio" "menu item" "DisclosureTriangle" "section"
   "Date" "date" "DateTime" "date and time" "InputTime" "time" "ColorWell" "colour"
   "PopUpButton" "button" "ToggleButton" "button" "treeitem" "item"})

# A control is a link in the document, to its node in the page.
(def- control-scheme "dot-control:")
(defn- control-url [n] (string control-scheme (n :backendDOMNodeId)))

(defn- one-line [text]
  (string/join (filter |(not (empty? $)) (string/split " " (string/replace-all "\n" " " text))) " "))

(defn- control-text
  "How a control reads: what it is, its name, what it holds, its state."
  [n]
  (def role (get-in n [:role :value]))
  (def name (string/trimr (one-line (string (get-in n [:name :value] ""))) ":"))
  (def value (get-in n [:value :value]))
  (def state @[])
  (def checked (property n "checked"))
  (def pressed (property n "pressed"))
  (cond
    checked (array/push state (case (string checked) "true" "on" "mixed" "partly on" "off"))
    pressed (array/push state (case (string pressed) "true" "pressed" "mixed" "partly pressed" "not pressed"))
    (property n "selected") (array/push state "selected")
    (and value (not (empty? (string value)))) (array/push state (one-line (string value))))
  (def holds-value (index-of role ["textbox" "searchbox" "combobox" "spinbutton" "slider"
                                   "Date" "DateTime" "InputTime" "ColorWell" "listbox"]))
  (when (and holds-value (empty? state)) (array/push state "empty"))
  (unless (or (nil? (property n "expanded")) (= role "combobox"))
    (array/push state (if (property n "expanded") "open" "closed")))
  (when (property n "required") (array/push state "required"))
  (when (and (property n "invalid") (not= "false" (string (property n "invalid")))) (array/push state "not valid"))
  (when (property n "disabled") (array/push state "unavailable"))
  (string (control-words role) ": " name
          (if (empty? state) "" (string (if (empty? name) "" (if (or holds-value checked) ": " ", "))
                                        (string/join state ", ")))))

(defn ax->document
  "A document, as pandoc's JSON has it, from Chromium's accessibility
  tree (its nodes, a list). With it: :controls, the page's controls by
  the address they have in the document, and :live, what its alerts and
  status lines say."
  [nodes]
  (def by-id (tabseq [n :in nodes] (n :nodeId) n))
  (defn kids [n] (seq [id :in (get n :childIds []) :let [k (by-id id)] :when k] k))
  (defn role [n] (if (n :ignored) "none" (get-in n [:role :value] "none")))
  (defn name-of [n] (string/trim (string (get-in n [:name :value] ""))))
  (def controls @{})
  (def live @[])
  (defn control? [n] (and (control-words (role n)) (n :backendDOMNodeId)))
  (def control-names (tabseq [n :in nodes :when (control? n)] (one-line (name-of n)) true))
  (defn control [n]
    (def url (control-url n))
    (def text (control-text n))
    (put controls url {:node (n :backendDOMNodeId) :role (role n) :name (one-line (name-of n)) :text text
                       :disabled (property n "disabled") :readonly (property n "readonly")})
    @[{:t "Link" :c [["" [] []] (words text) [url ""]]}])
  (defn text-in [n]
    (cond (control? n) ""
          (= "StaticText" (role n)) (string (get-in n [:name :value] ""))
          (string/join (map text-in (kids n)) " ")))
  (var inline? nil)
  (set inline? (fn [n] (or (inline-roles (role n))
                           (and (transparent-roles (role n)) (not (empty? (kids n)))
                                (all inline? (kids n))))))
  (var inlines-of nil)
  (set inlines-of
       (fn [n]
         (def r (role n))
         (case r
           "StaticText" (words (name-of n))
           "LineBreak" @[{:t "LineBreak"}]
           "link" (let [inner (array/concat @[] ;(map inlines-of (kids n)))
                        url (string (or (property n "url") ""))
                        # A link that's really a button: pressed, not followed.
                        pressed (or (empty? url) (string/has-prefix? "javascript:" url))]
                    (if (and pressed (n :backendDOMNodeId))
                      (put controls (control-url n) {:node (n :backendDOMNodeId) :role "link" :name (name-of n)
                                                     :text (string "link: " (name-of n))}))
                    @[{:t "Link" :c [["" [] []]
                                     (if (empty? inner) (words (name-of n)) inner)
                                     [(if (and pressed (n :backendDOMNodeId)) (control-url n) url) ""]]}])
           "image" (let [nm (name-of n)] (if (empty? nm) @[] (words (string "image: " nm))))
           (if (control? n)
             (control n)
             (let [parts (filter |(not (empty? $)) (map inlines-of (kids n)))
                   inner @[]]
               (each p parts
                 # Controls and their neighbours stand apart.
                 (unless (empty? inner) (array/push inner {:t "Space"}))
                 (array/concat inner p))
               (if (and (empty? inner) (not (transparent-roles r)))
                 (words (name-of n))
                 inner))))))
  (var blocks-of nil)
  (var main-seen false)
  (defn plain [inl] (if (empty? inl) @[] @[{:t "Plain" :c inl}]))
  (defn gather
    "A container's children as blocks, runs of inline ones as one Plain."
    [n]
    (def out @[])
    (def run @[])
    (defn flush []
      (unless (empty? run)
        (array/concat out (plain (array/slice run)))
        (array/clear run)))
    (each k (kids n)
      (if (inline? k)
        (do (unless (or (empty? run) (= "Space" (get (last run) :t))) (array/push run {:t "Space"}))
            (array/concat run (inlines-of k)))
        (do (flush) (array/concat out (blocks-of k)))))
    (flush)
    out)
  (defn controls-in [n]
    (if (control? n) (plain (control n)) (array/concat @[] ;(map controls-in (kids n)))))
  (set blocks-of
       (fn [n]
         (def r (role n))
         (when (index-of r ["alert" "status"])
           (def said (one-line (text-in n)))
           (unless (empty? said) (array/push live said)))
         (cond
           (control? n) (plain (control n))
           # A label that only says a control's name again isn't repeated.
           (and (= r "LabelText") (control-names (one-line (text-in n)))) (controls-in n)
           (case r
             "heading" @[{:t "Header" :c [(or (property n "level") 2)
                                          [(string (get n :backendDOMNodeId "")) [] []] (inlines-of n)]}]
             "paragraph" (let [inl (inlines-of n)] (if (empty? inl) @[] @[{:t "Para" :c inl}]))
             "list" @[{:t "BulletList" :c (seq [k :in (kids n) :let [bs (gather k)] :when (not (empty? bs))] bs)}]
             "separator" @[{:t "HorizontalRule"}]
             "image" (plain (inlines-of n))
             "row" (plain (array/concat @[] ;(interpose @[{:t "Space"} {:t "Str" :c "|"} {:t "Space"}]
                                                       (map inlines-of (kids n)))))
             "main" (if main-seen
                      (gather n)
                      (do (set main-seen true)
                          (array/concat @[{:t "WebMain"}] (gather n))))
             (if (inline? n) (plain (inlines-of n)) (gather n))))))
  (def root (first nodes))
  (def title (name-of root))
  # Blocks first: they fill in the controls and what's live.
  (def blocks (gather root))
  @{:blocks blocks :controls controls :live live :has-main main-seen
    :meta (if (empty? title) @{} @{:title {:t "MetaInlines" :c (words title)}})})

# Where the main content starts: nothing to show, a line to remember.
(document/define-renderer "WebMain" (fn [ctx c] (put (ctx :buf) :main-line (length (ctx :lines)))))

# ------------------------------------------------------------------
# Pages

(defn- percent-encode [text]
  (string/join (seq [c :in (string/bytes text)]
                 (if (peg/match '(+ :w (set "-._~")) (string/from-bytes c))
                   (string/from-bytes c)
                   (string/format "%%%02X" c)))))

(defn- percent-decode [text]
  (string (peg/replace-all ~(* "%" (/ (<- (2 :h)) ,|(string/from-bytes (scan-number $ 16)))) |$1 text)))

# Brave's search service, for programs: it answers in JSON, for a key of
# your own. A search there has an address of Dot's own, so that going
# back and fetching again work as for any page: brave-search:PAGE:WORDS.
(def- brave-scheme "brave-search:")
(var- brave-address "https://api.search.brave.com/res/v1/web/search")

(defn- key-file [] (string (paths/dot-home) "/web/brave-key"))

(defn- search-key
  "Your key for Brave's search service, or nil."
  []
  (def [ok text] (protect (slurp (key-file))))
  (def key (if ok (string/trim (string text)) ""))
  (unless (empty? key) key))

(defn- brave-search? [url] (string/has-prefix? brave-scheme (or url "")))

(defn- search-address
  "The address that searches for `text`."
  [text]
  (def words (percent-encode (string/trim text)))
  (if (search-key)
    (string brave-scheme "0:" words)
    (string (settings/setting nil :web/search) (string/replace-all "%20" "+" words))))

(defn- address
  "What you typed as an address: as it is with a scheme, https:// put
  in front of what looks like a site, and anything else searched for."
  [text]
  (def text (string/trim text))
  (cond
    (peg/match '(* (some (range "az")) "://") text) text
    (and (not (string/find " " text)) (string/find "." text)) (string "https://" text)
    (search-address text)))

(var- show-page nil)
(var- open-link nil)
(var- load-page nil)

(defn- page-buffer [page] (find |(= page ($ :page)) (editor/buffers)))

(defn- in-background
  "Run `work` where it can wait for Chromium, then `done` with the editor
  and what it gave, unless `page` has been closed or sent elsewhere."
  [page work done]
  (def turn (get page :turn 0))
  (ev/spawn
    (def [ok res] (protect (work)))
    (editor/post (fn []
               (when (and (page-buffer page) (= turn (get page :turn 0)))
                 (if ok (done res) (error-message (string res))))))))

(defn- new-turn
  "What was being waited for, on this page, isn't any more."
  [page]
  (put page :turn (inc (get page :turn 0))))

(defn- evaluate [page js]
  (get-in (call "Runtime.evaluate" {:expression js :returnByValue true} (page :session)) [:result :value]))

(defn- settle
  "Wait for the page to have loaded and to have stopped changing, within
  reason."
  [page secs]
  (def until (+ (os/clock) secs))
  # Some pages never stop: a few seconds once loaded is enough.
  (var since nil)
  (var before nil)
  (var done false)
  (while (and (not done) (< (os/clock) until))
    (ev/sleep 0.25)
    (def [ok now] (protect (evaluate page (string "document.readyState + ' ' + document.getElementsByTagName('*').length"
                                                  " + ' ' + (document.body ? document.body.textContent.length : 0)"))))
    (def loaded (and ok (string? now) (string/has-prefix? "complete" now)))
    (when (and loaded (nil? since)) (set since (os/clock)))
    (unless loaded (set since nil))
    (when (and loaded (or (= now before) (> (- (os/clock) since) 4))) (set done true))
    (set before (if ok now nil))))

(defn- frames-under [tree]
  (array/concat @[] ;(map |(array/concat @[(get-in $ [:frame :id])] (frames-under $)) (get tree :childFrames []))))

(defn- read-page
  "The page as it is now: {:url :loader :tree}."
  [page]
  (def frames ((call "Page.getFrameTree" {} (page :session)) :frameTree))
  (def nodes (array ;((call "Accessibility.getFullAXTree" {} (page :session)) :nodes)))
  # Frames within the page hang from the elements that hold them. One
  # from another site may be in a process of its own, out of reach.
  (each f (frames-under frames)
    (protect
      (do
        (def owner ((call "DOM.getFrameOwner" {:frameId f} (page :session)) :backendNodeId))
        (def inner ((call "Accessibility.getFullAXTree" {:frameId f} (page :session)) :nodes))
        (defn named [id] (string f "/" id))
        (def at (find-index |(= owner ($ :backendDOMNodeId)) nodes))
        (when (and at (not (empty? inner)))
          (each n inner
            (array/push nodes (merge n {:nodeId (named (n :nodeId)) :childIds (map named (get n :childIds []))})))
          (put nodes at (merge (in nodes at) {:ignored false :childIds [(named ((first inner) :nodeId))]}))))))
  {:url (or (evaluate page "location.href") (get-in frames [:frame :url]))
   :loader (get-in frames [:frame :loaderId])
   :tree (ax->document nodes)})

(defn- ask
  "Ask something of the reader once no other prompt is open: `f` runs as
  a command of its own."
  [f]
  (def ed (editor))
  (if (editor/waiting)
    (ev/spawn (ev/sleep 0.3) (editor/post (fn [] (ask f))))
    (do
      # A message would hide the question.
      (put ed :message nil)
      (command/start f))))

(defn- dialog
  "A page's alert, or a question it asks, which it stops for."
  [page params]
  (defn answer [accept &opt text]
    (ev/spawn (protect (call "Page.handleJavaScriptDialog"
                             {:accept accept :promptText (or text "")} (page :session)))))
  (def said (one-line (get params :message "")))
  (case (params :type)
    "alert" (do (message said) (put page :said said) (answer true))
    "beforeunload" (answer true)
    (ask (fn []
              (def [ok res]
                (protect (if (= "confirm" (params :type))
                           (prompts/y-or-n? said)
                           (prompts/read-field (string said ":") :initial (get params :defaultPrompt "")))))
              (if (= "confirm" (params :type))
                (answer (and ok res))
                (answer ok (when ok res)))))))

(defn- may-lead?
  "Whether a page may send the reader to `url`. Opening an address goes
  by Dot's own say-so, so a page on the web mustn't lead to this
  machine's files, as Chromium itself wouldn't let it."
  [page url]
  (or (peg/match '(* "http" (? "s") "://") url)
      # More of the same search, from its own results only.
      (and (brave-search? url) (brave-search? (page :url)))
      (and (string/has-prefix? "file://" url) (string/has-prefix? "file://" (get page :url "")))))

(defn- attach
  "Give `page` a tab of Chromium's, and listen to it."
  [page]
  (merge-into page (new-page))
  (def br (ensure-browser))
  (defn heard [m]
    (def params (get m :params {}))
    (cond
      (and (= (m :sessionId) (page :session)) (= (m :method) "Page.javascriptDialogOpening"))
      (editor/post (fn []
                 (if (page-buffer page)
                   (dialog page params)
                   (ev/spawn (protect (call "Page.handleJavaScriptDialog" {:accept false} (page :session)))))))
      # A window the page opens comes to this buffer instead.
      (and (= (m :method) "Target.targetCreated")
           (= (page :target) (get-in params [:targetInfo :openerId])))
      (ev/spawn
        (def id (get-in params [:targetInfo :targetId]))
        (ev/sleep 0.5)
        (def [ok info] (protect (call "Target.getTargetInfo" {:targetId id})))
        (def url (if ok (get-in info [:targetInfo :url] "") ""))
        (protect (call "Target.closeTarget" {:targetId id}))
        (editor/post (fn []
                   (when-let [buf (page-buffer page)]
                     (if (may-lead? page url)
                       (do (array/push (page :back) (page :url))
                           (load-page buf url))
                       (message "the page opened a window with nothing to read"))))))))
  (put page :heard heard)
  (array/push (br :events) heard))

(defn- detach
  "A page is closed: forget its tab, and, if Chromium is to carry on for
  others, close it."
  [page others]
  (new-turn page)
  (when-let [br browser i (index-of (page :heard) (br :events))] (array/remove (br :events) i))
  (def target (page :target))
  (when (and browser others target) (ev/spawn (protect (call "Target.closeTarget" {:targetId target}))))
  (put page :session nil))

(defn- config-quote [text]
  (string "\"" (string/replace-all "\"" "\\\"" (string/replace-all "\\" "\\\\" text)) "\""))

(defn- plain-text
  "A result's title or description, without the marks it may have."
  [text]
  (def named {"lt" "<" "gt" ">" "quot" "\"" "apos" "'" "nbsp" " " "amp" "&"})
  (def bare (peg/replace-all '(* "<" (? "/") (+ "strong" "em" "b") ">") "" (if (string? text) text "")))
  (one-line (string (peg/replace-all
                      ~(+ (/ (* "&" (<- (+ "lt" "gt" "quot" "apos" "nbsp" "amp")) ";") ,named)
                          (/ (* "&#" (+ "x27" "39" "039") ";") "'"))
                      (fn [whole &opt c] (or c "'")) bare))))

(defn- results->document
  "Brave's answer as a document: each result a heading that's a link, then
  its address and what it says."
  [text at res]
  (def link (fn [text url] {:t "Link" :c [["" [] []] (words text) [url ""]]}))
  (def head (fn [level inl] {:t "Header" :c [level ["" [] []] inl]}))
  (def title (string "Search: " text))
  (def found (filter |(and (string? ($ :url)) (peg/match '(* "http" (? "s") "://") ($ :url)))
                     (get-in res [:web :results] [])))
  (def blocks @[{:t "WebMain"} (head 1 (words title))])
  (each r found
    (def name (plain-text (r :title)))
    (def about (plain-text (r :description)))
    (array/push blocks (head 2 @[(link (if (empty? name) (r :url) name) (r :url))]))
    (array/push blocks {:t "Para" :c (words (r :url))})
    (unless (empty? about) (array/push blocks {:t "Para" :c (words about)})))
  (when (empty? found) (array/push blocks {:t "Para" :c (words "nothing found")}))
  # Ten pages is as far as it goes.
  (when (and (get-in res [:query :more_results_available]) (< at 9))
    (array/push blocks {:t "Para" :c @[(link "more results" (string brave-scheme (inc at) ":" (percent-encode text)))]}))
  @{:blocks blocks :controls @{} :live @[] :has-main true
    :meta @{:title {:t "MetaInlines" :c (words title)}}})

(defn- brave-results
  "Ask Brave for the search at `url`, as read-page gives a page."
  [url wait]
  (def [at text] (or (peg/match ~(* ,brave-scheme (number :d+) ":" (<- (any 1))) url) (error "that isn't a search")))
  (def text (percent-decode text))
  (def key (or (search-key) (error "no Brave search key; web/search-key puts one in")))
  (def prog (or (program/find "curl") (error "can't find curl, to search with; sudo apt install curl")))
  (def query (string "?q=" (percent-encode text) "&count=20&offset=" at "&text_decorations=false"
                     "&country=" (percent-encode (settings/setting nil :web/search-country))))
  # Given on its standard input, where others can't see the key.
  (def r (program/result [prog "--silent" "--show-error" "--compressed" "--max-time" (string wait)
                          "--write-out" "\n%{http_code}" "--config" "-"]
                         (string "url = " (config-quote (string brave-address query)) "\n"
                                 "header = \"Accept: application/json\"\n"
                                 "header = " (config-quote (string "X-Subscription-Token: " key)) "\n")))
  (unless (= 0 (r :status)) (error (string "couldn't search: " (string/trim (r :err)))))
  (def cut (last (string/find-all "\n" (r :out))))
  (def status (string/slice (r :out) (inc cut)))
  (def [ok res] (protect (json/decode (string/slice (r :out) 0 cut))))
  (def res (if (and ok (dictionary? res)) res {}))
  (unless (= "200" status)
    (error (string "Brave wouldn't search: " (get-in res [:error :detail] (string "error " status)))))
  {:url url :loader (string url " " (os/clock)) :tree (results->document text at res)})

(set load-page
  # Fetch `url` in `buf`'s tab, in the background, and show it there.
  (fn [buf url]
    (def page (buf :page))
    (def wait (settings/setting buf :web/timeout))
    (def search (brave-search? url))
    (message (if search "searching" (string "opening " url)))
    (new-turn page)
    (in-background page
      (if search
       (fn []
        (def got (brave-results url wait))
        # The page left isn't to carry on unseen.
        (when (and browser (page :session) (= browser (page :browser)))
          (protect (call "Page.navigate" {:url "about:blank"} (page :session))))
        got)
       (fn []
        # Chromium may have stopped since; a new one knows nothing of the tab.
        (unless (and browser (page :session) (= browser (page :browser)))
          (attach page)
          (put page :browser browser))
        (def loaded (listen "Page.loadEventFired" (page :session)))
        (def res (call "Page.navigate" {:url url} (page :session)))
        (when (res :errorText) (error (string "couldn't open " url ": " (res :errorText))))
        # A place within the same page loads nothing.
        (when (res :loaderId) (loaded wait))
        (settle page 5)
        (read-page page)))
      (fn [got] (show-page page got)))))

(defn- spans [buf] (get-in buf [:document :spans] []))

(defn- span-at [buf line col]
  (find |(and (= ($ :line) line) ($ :link) (<= ($ :from) col) (< col ($ :to))) (spans buf)))

(defn- here [buf]
  [((get-in buf [:whole :line]) buf (buf :line)) (buf :col)])

(defn- go [buf line col] ((get-in buf [:whole :goto]) buf line col))

(defn- main-line
  "The line the page's main content starts on, if it's there yet: its top
  heading, if it has one not far down (some put a button or two before
  it), else its first line."
  [buf]
  (def lines (get-in buf [:document :lines] []))
  (def meta (get-in buf [:document :meta] []))
  (when-let [at (buf :main-line)]
    (or (find |(= 1 (get-in meta [$ :level])) (range at (min (length lines) (+ at 20))))
        (find |(not (empty? (in lines $))) (range at (length lines))))))

(defn- when-there
  "Do `(f buf)`, which says whether it could, now or as the rest of the
  page arrives; not once the reader has moved."
  [buf f]
  (unless (f buf)
    (when (get-in buf [:document :loading])
      (def was (buffer/point buf))
      (def old (buf :on-progress))
      (put buf :on-progress
           (fn [buf]
             (when old (old buf))
             (when (or (not (deep= was (buffer/point buf))) (f buf)
                       (not (get-in buf [:document :loading])))
               (put buf :on-progress old)))))))

(defn- place-of
  "Where the reader is: the line, what it says, and the link or control
  at the cursor."
  [buf]
  (when (and (buf :document) (buf :whole))
    (def [l c] (here buf))
    (def s (span-at buf l c))
    {:line l :col c :cells (array ;(get-in buf [:document :lines l] [])) :url (get-in s [:link :url])}))

(defn- go-back-to
  "Put the cursor where `place` was, in the page as it is now: on the
  same control, else the nearest line saying the same, else as far down.
  False if that part isn't there yet."
  [buf place]
  (def lines (get-in buf [:document :lines]))
  (def loading (get-in buf [:document :loading]))
  (defn nearest [ls] (first (sort-by |(math/abs (- $ (place :line))) ls)))
  (def control (when (and (place :url) (string/has-prefix? control-scheme (place :url)))
                 (find |(= (place :url) (get-in $ [:link :url])) (spans buf))))
  (def same (nearest (filter |(deep= (place :cells) (in lines $)) (range (length lines)))))
  (cond
    control (do (go buf (control :line) (control :from)) true)
    same (do (go buf same (place :col)) true)
    loading false
    (do (go buf (min (place :line) (dec (length lines))) 0) true)))

(defn- display-page
  "Show `page` as last read, in place of its buffer. Returns the new one."
  [page]
  (def old (page-buffer page))
  (def shown (= old (buffer/current)))
  (def was (buffer/current))
  (def tree (page :tree))
  (def title (document/plain-text (get-in tree [:meta :title :c] [])))
  (def buf (document/view-tree (string "web: " (if (empty? title) (page :url) title)) tree
                          :mode :web :table (page :table)))
  (put buf :page page)
  (put buf :follow-link (fn [buf link] (open-link buf link)))
  (put buf :reshow (fn [buf table]
                     (def place (place-of buf))
                     (put (buf :page) :table table)
                     (def new (display-page (buf :page)))
                     (when place (when-there new |(go-back-to $ place)))
                     new))
  (put buf :on-close (fn []
                       (put buf :closed true)
                       (def others (find |(and ($ :page) (not= $ buf)) (editor/buffers)))
                       (detach page others)
                       (unless others (stop-browser))))
  # The page this one replaced goes, its place taken.
  (when (and old (not= old buf))
    (put old :on-close nil)
    (put old :closed true)
    (buffer/remove old))
  # Something else was being read: leave it showing.
  (unless shown (buffer/show was))
  buf)

(set show-page
     (fn [page {:url url :loader loader :tree tree}]
       (put page :url url)
       (put page :loader loader)
       (put page :tree tree)
       (def buf (display-page page))
       (when (tree :has-main)
         (when-there buf (fn [buf]
                           (when-let [l (main-line buf)] (go buf l 0) true))))
       (message (string (buf :name)))))

(defn- show-changes
  "Show the page as it is after something was done to it: the same page,
  the place in it kept, or the one it has gone on to."
  [page got]
  (def before (page :tree))
  (def new-page (not= (got :loader) (page :loader)))
  (when (and (page :url) (not= (got :url) (page :url)))
    (array/push (page :back) (page :url)))
  (if new-page
    (show-page page got)
    (let [place (place-of (page-buffer page))]
      (put page :url (got :url))
      (put page :tree (got :tree))
      (unless (deep= (before :blocks) (get-in got [:tree :blocks]))
        (def buf (display-page page))
        (when place (when-there buf |(go-back-to $ place))))
      # What the page has to say about it, if anything.
      (def news (filter |(not (index-of $ (before :live))) (get-in got [:tree :live])))
      (cond
        (not (empty? news)) (message (string/join news "; "))
        (page :said) nil
        (deep= (before :blocks) (get-in got [:tree :blocks])) (message "nothing changed"))))
  (put page :said nil))

# ------------------------------------------------------------------
# Fields and buttons

(defn- node-object [page node]
  (def [ok res] (protect (call "DOM.resolveNode" {:backendNodeId node} (page :session))))
  (unless ok (error "that's gone from the page; spc+m g fetches it again"))
  (get-in res [:object :objectId]))

(defn- on-node
  "Run a JavaScript function on a node of the page, as if you had."
  [page node js &opt args secret]
  (def res (call "Runtime.callFunctionOn"
                 {:objectId (node-object page node) :functionDeclaration js :userGesture true
                  :returnByValue true :arguments (map |{:value $} (or args []))}
                 (page :session) secret))
  (when (res :exceptionDetails)
    (error (string "the page couldn't: " (get-in res [:exceptionDetails :exception :description]
                                                 (get-in res [:exceptionDetails :text])))))
  (get-in res [:result :value]))

(defn- act
  "Do something to the page, then show what came of it."
  [page f]
  (new-turn page)
  (def wait (settings/setting (page-buffer page) :web/timeout))
  (in-background page
    (fn []
      (f)
      (settle page wait)
      (read-page page))
    (fn [got] (show-changes page got))))

(defn- tolerant
  "`f`, but a page left as a result of it isn't an error."
  [f]
  (try (f) ([err] (unless (or (string/find "navigated" (string err)) (string/find "context was destroyed" (string err)))
                    (error err)))))

(defn- press [page node]
  (act page (fn [] (tolerant |(on-node page node "function() { this.focus && this.focus(); this.click(); }")))))

(def- describe-js
  ``function() {
    const t = this.tagName.toLowerCase(), type = (this.type || '').toLowerCase();
    const d = {tag: t, type: type, editable: !!this.isContentEditable, multiple: !!this.multiple};
    if (t === 'select') d.options = Array.from(this.options).map(o =>
      ({text: o.label || o.text, on: o.selected, off: o.disabled || !!(o.parentNode && o.parentNode.disabled)}));
    else if (type === 'password') d.value = '';
    else if (t === 'input' || t === 'textarea') d.value = type === 'file' ? '' : this.value;
    else if (d.editable) d.value = this.innerText;
    return d;
  }``)

(def- set-js
  # As the browser itself sets it, so a page's own script hears of it.
  ``function(v) {
    this.focus();
    const p = Object.getPrototypeOf(this);
    Object.getOwnPropertyDescriptor(p, 'value').set.call(this, v);
    this.dispatchEvent(new Event('input', {bubbles: true}));
    this.dispatchEvent(new Event('change', {bubbles: true}));
    return this.value === v;
  }``)

(def- choose-js
  ``function(...on) {
    this.focus();
    Array.from(this.options).forEach((o, i) => { o.selected = on.includes(i); });
    this.dispatchEvent(new Event('input', {bubbles: true}));
    this.dispatchEvent(new Event('change', {bubbles: true}));
  }``)

(defn- key-press [page key code text]
  (call "Input.dispatchKeyEvent" {:type (if (empty? text) "rawKeyDown" "keyDown") :key key :code key
                                  :windowsVirtualKeyCode code :text text} (page :session))
  (call "Input.dispatchKeyEvent" {:type "keyUp" :key key :code key :windowsVirtualKeyCode code} (page :session)))

(defn- fill
  "Put `text` in a field, typed over what was there."
  [page node what text]
  (def secret (= "password" (what :type)))
  (act page
    (fn []
      (if (or (what :editable)
              (index-of (what :type) ["text" "search" "email" "url" "tel" "password" "number" "textarea" ""]))
        (do
          (on-node page node (string "function() { this.focus(); if (this.select) this.select(); "
                                     "else { const r = document.createRange(); r.selectNodeContents(this); "
                                     "const s = getSelection(); s.removeAllRanges(); s.addRange(r); } }"))
          (if (empty? text)
            (key-press page "Backspace" 8 "")
            (call "Input.insertText" {:text text} (page :session) secret)))
        (unless (on-node page node set-js [text] secret)
          (error (case (what :type)
                   "date" "the page wants a date as 2026-11-30"
                   "time" "the page wants a time as 21:30"
                   "datetime-local" "the page wants a date and time as 2026-11-30T21:30"
                   "month" "the page wants a month as 2026-11"
                   "week" "the page wants a week as 2026-W49"
                   "color" "the page wants a colour as #ff0000"
                   "the page wouldn't take that")))))))

(defn- edit-in-buffer
  "A field of several lines, in a buffer of its own."
  [page control what]
  (def buf (buffer/make :name (string "field: " (control :name)) :mode :web-field
                  :text (string/replace-all "\r" "" (get what :value ""))))
  (modes/set-major buf :web-field)
  (put buf :field {:page page :node (control :node) :what what})
  (buffer/add buf)
  (message "spc+m s puts this in the page; closing the buffer leaves it"))

(defn- ask-field
  "Ask for what goes in a control, and put it there."
  [page control what]
  (def lbl (string (if (empty? (control :name)) (control-words (control :role))
                       (string/trimr (control :name) ":")) ":"))
  (def node (control :node))
  (cond
    (= "file" (what :type))
    (let [path (paths/expand-home (string/trim (command/read-arg :file "file to send")))]
      (unless (= :file (os/stat path :mode)) (error (string "no file " path)))
      (def full (os/realpath path))
      (act page (fn [] (call "DOM.setFileInputFiles" {:files [full] :backendNodeId node} (page :session)))))
    (what :options)
    (let [opts (what :options)
          items (seq [i :range [0 (length opts)] :let [o (in opts i)] :when (not (o :off))]
                  {:text (o :text) :value i})
          on (filter |(get-in opts [$ :on]) (range (length opts)))]
      (when (empty? items) (error "nothing to choose from"))
      # prompts/choose-many shows its choices as they are, so they're the words.
      (def picked
        (if (what :multiple)
          (let [label-of (fn [i] (string (inc i) " " (get-in opts [i :text])))
                labels (map |(label-of ($ :value)) items)
                got (prompts/choose-many lbl labels :chosen (map label-of on))]
            (map |(in (map (fn [it] (it :value)) items) (index-of $ labels)) got))
          [(prompts/choose lbl items :initial (first on))]))
      # Those that can't be chosen stay as they are.
      (def kept (if (what :multiple) (filter |(get-in opts [$ :off]) on) []))
      (act page (fn [] (tolerant |(on-node page node choose-js [;picked ;kept])))))
    (or (= "textarea" (what :tag)) (and (what :editable) (string/find "\n" (string/trimr (get what :value "")))))
    (edit-in-buffer page control what)
    (let [plain (index-of (what :type) ["text" "search" "textarea" "" "select-one"])
          text (prompts/read-field lbl :initial (string/trimr (get what :value "") "\n")
                           :tables (settings/current (if plain :prompt-table :code-table)))]
      (fill page node what text))))

(def- filled-roles
  {"textbox" true "searchbox" true "combobox" true "spinbutton" true "slider" true "listbox" true
   "Date" true "DateTime" true "InputTime" true "ColorWell" true})

(defn- use-control [page control]
  (when (control :disabled) (error (string (control :text) " can't be used now")))
  (when (and (control :readonly) (filled-roles (control :role))) (error "that field is only for reading"))
  (def node (control :node))
  (if (index-of (control :role) ["link" "checkbox" "radio" "switch" "tab" "DisclosureTriangle"])
    (press page node)
    # What it really is decides how it's used: it may call itself anything.
    (in-background page
      (fn [] (on-node page node describe-js))
      (fn [what]
        (if (or (what :options) (= "file" (what :type)) (what :editable) (= "textarea" (what :tag))
                (and (= "input" (what :tag))
                     (not (index-of (what :type) ["button" "submit" "reset" "image" "checkbox" "radio"]))))
          (ask (fn [] (ask-field page control what)))
          (press page node))))))

(defn- go-to-fragment
  "Go to the place a link within the page leads to: the heading at it,
  or the first one after."
  [page url]
  (def name (string/slice url (inc (string/find "#" url))))
  (in-background page
    (fn []
      (def found
        (call "Runtime.evaluate"
              {:expression
               (string "(() => { const raw = " (json/encode name) "; let n = raw; try { n = decodeURIComponent(raw); } catch (e) {} "
                       "const t = document.getElementById(n) || document.getElementsByName(n)[0]; if (!t) return null; "
                       "const h = 'h1,h2,h3,h4,h5,h6,[role=heading]'; "
                       "return t.closest(h) || Array.from(document.querySelectorAll(h)).find(x => "
                       "t.compareDocumentPosition(x) & (Node.DOCUMENT_POSITION_FOLLOWING | Node.DOCUMENT_POSITION_CONTAINED_BY)); })()")}
              (page :session)))
      (def object (get-in found [:result :objectId]))
      (def main (evaluate page (string "(() => { const t = document.getElementById(" (json/encode name) "); "
                                       "return !!t && (t.matches('main,[role=main]') || !!t.querySelector('main,[role=main]')); })()")))
      {:main main
       :heading (when object
                  (string (get-in (call "DOM.describeNode" {:objectId object} (page :session)) [:node :backendNodeId])))})
    (fn [{:heading id :main main}]
      (def buf (page-buffer page))
      (def line (and id (find-index |(= id ($ :id)) (get-in buf [:document :meta]))))
      (cond
        (and main (main-line buf)) (go buf (main-line buf) 0)
        line (go buf line 0)
        (message "that place in the page isn't there to go to")))))

(defn- without-fragment [url] (first (string/split "#" url)))

(set open-link
  # Follow `link` from page `buf`: in the same buffer, the page left
  # kept for backspace. Chromium gives links whole, so they need no
  # resolving. A control is used.
  (fn [buf link]
    (def page (buf :page))
    (cond
      (string/has-prefix? control-scheme link)
      (use-control page (or (get-in page [:tree :controls link]) (error "that's gone from the page")))
      (and (string/find "#" link) (page :url) (= (without-fragment link) (without-fragment (page :url)))
           # #/ and #! are pages of their own, on some sites.
           (not (index-of (get link (inc (string/find "#" link))) [(chr "/") (chr "!")])))
      (go-to-fragment page link)
      (not (may-lead? page link)) (error (string "a page can't lead there: " link))
      (do (array/push (page :back) (page :url))
          (load-page buf link)))))

(defn open
  "Open `text` (an address, or words to search for) in a new page."
  [text]
  (def holder (buffer/make :name "web" :mode :web :read-only true))
  (put holder :page @{:back @[]})
  (buffer/add holder)
  (load-page holder (address text))
  holder)

(defn- web-buffer []
  (def buf (buffer/current))
  (unless (buf :page) (error "this isn't a web page"))
  buf)

(defn- link-here [buf]
  (when (and (buf :document) (buf :whole))
    (def [l c] (here buf))
    (span-at buf l c)))

(defcommand web/activate
  "Follow the link, or use the field or button, at the cursor; elsewhere,
  fold or unfold the section." []
  (def buf (web-buffer))
  (if-let [s (link-here buf)]
    (open-link buf (get-in s [:link :url]))
    (call-command :document/fold-section)))

(defn- control-spans [buf]
  (def all (filter |(string/has-prefix? control-scheme (get-in $ [:link :url] "")) (spans buf)))
  (sort-by |[($ :line) ($ :from)] all))

(defn- move-control [dir]
  (def buf (web-buffer))
  (def at (here buf))
  (def cs (control-spans buf))
  (def s (if (> dir 0)
           (find |(buffer/pos< at [($ :line) ($ :from)]) cs)
           (last (filter |(buffer/pos< [($ :line) ($ :from)] at) cs))))
  (unless s (error (if (> dir 0) "no more fields or buttons" "no field or button before this")))
  (go buf (s :line) (s :from)))

(defcommand web/next-control "Move to the page's next field or button." :repeat [] (move-control 1))
(defcommand web/previous-control "Move to the field or button before this." :repeat [] (move-control -1))

(defcommand web/main "Move to the page's main content." []
  (def buf (web-buffer))
  (go buf (or (main-line buf) (error "this page doesn't say where its main content is")) 0))

(defcommand web/controls "List the page's fields and buttons; return goes to one." []
  (def buf (web-buffer))
  (def page (buf :page))
  (def cs (control-spans buf))
  (when (empty? cs) (error "no fields or buttons"))
  (list/open "fields" cs
               (fn [s] (get-in page [:tree :controls (get-in s [:link :url]) :text] ""))
               (fn [s]
                 # The page may have been shown again since.
                 (def buf (or (page-buffer page) (error "that page is closed")))
                 (def now (find |(= (get-in s [:link :url]) (get-in $ [:link :url])) (spans buf)))
                 (buffer/show buf)
                 (if now (go buf (now :line) (now :from)) (error "that's gone from the page")))))

(defcommand web/submit "Press Enter in the field at the cursor, which sends most forms." []
  (def buf (web-buffer))
  (def page (buf :page))
  (def s (link-here buf))
  (def control (and s (get-in page [:tree :controls (get-in s [:link :url])])))
  (unless control (error "no field here"))
  (act page (fn []
                 (on-node page (control :node) "function() { this.focus(); }")
                 (tolerant |(key-press page "Enter" 13 "\r")))))

(defcommand web/put-field "Put this in the page's field, and go back to the page." []
  (editor/commit-composition)
  (def buf (buffer/current))
  (def field (or (buf :field) (error "this isn't a page's field")))
  (def page (field :page))
  (def web (or (page-buffer page) (error "that page is closed")))
  # Asked first, while what's typed is still here to keep.
  (def text (buffer/text buf))
  (in-background page
    (fn [] (node-object page (field :node)))
    (fn [_]
      (buffer/remove buf)
      (buffer/show web)
      (fill page (field :node) (field :what) text))))

(defmode web-field "A field of a web page, several lines long, being filled in."
  :parent :text :title "Web field"
  :mode-keys {"234" :web/put-field})       # s

(defcommand web/open "Open a web address, or search for words." [(text :string "address or search")]
  (if (and (= :web ((buffer/current) :mode)) ((buffer/current) :page))
    (let [buf (buffer/current)]
      (when-let [url (get-in buf [:page :url])] (array/push (get-in buf [:page :back]) url))
      (load-page buf (address text)))
    (open text)))

(defcommand web/search "Search the web." [(text :string "search")]
  (open (search-address text)))

(defcommand web/search-key
  "Put in your key for Brave's search service, so that searches go
  there; with nothing put in, forget it. It's kept in
  ~/.dot.d/web/brave-key, which only you can read." []
  (def key (string/trim (prompts/read-field "Brave search key (empty for none):" :tables (settings/current :code-table))))
  (def file (key-file))
  (if (empty? key)
    (do
      (when (os/stat file) (os/rm file))
      (message "no Brave key: searches go to web/search's address"))
    (do
      (unless (peg/match '(* (some (range "!~")) -1) key) (error "that doesn't look like a key"))
      (os/mkdir (string (paths/dot-home) "/web"))
      # Made private before the key goes in.
      (def f (os/open file :wct 8r600))
      (os/chmod file 8r600)
      (:write f (string key "\n"))
      (:close f)
      (message "searches go to Brave now"))))

(defcommand web/back "Back to the page before this one." []
  (def buf (web-buffer))
  (def back (get-in buf [:page :back]))
  (when (empty? back) (error "no page before this one"))
  (load-page buf (array/pop back)))

(defcommand web/reload "Fetch this page again." []
  (def buf (web-buffer))
  (load-page buf (get-in buf [:page :url])))

(defcommand web/address "Say this page's address." []
  (message (get-in (web-buffer) [:page :url] "")))

(defn- source-name
  "A file name for a page's source: its title, or the last part of its
  address, without what a name can't have, ending .html."
  [buf]
  (def title (string/trim (string/replace "web: " "" (buf :name))))
  (def base (if (or (empty? title) (string/find "://" title))
              (or (last (filter |(not (empty? $)) (string/split "/" (first (string/split "?" (get-in buf [:page :url] "")))))) "page")
              title))
  (def clean (string/trim (string/from-bytes ;(map |(if (or (< $ 32) (index-of $ (string/bytes "/\\:*?\"<>|"))) 32 $)
                                                     (string/bytes base)))
                          " ."))
  (def clean (string/slice clean 0 (min 90 (length clean))))
  (def clean (if (empty? clean) "page" clean))
  (if (or (string/has-suffix? ".html" clean) (string/has-suffix? ".htm" clean)) clean (string clean ".html")))

(defcommand web/save-source
  "Save the page's source, its HTML as it stands now (with what its
  scripts have added), to a file. spc+f s saves what you read, the
  braille." []
  (editor/commit-composition)
  (def buf (web-buffer))
  (def page (buf :page))
  (when (brave-search? (page :url)) (error "search results have no source to save"))
  (def folder (string/trimr (paths/expand-home (or (buf :directory) "~")) "/"))
  (def typed (paths/typed (prompts/read-field "save source as:" :tables (settings/current :code-table)
                                     :initial (paths/short-home (string folder "/" (source-name buf)))
                                     :completer paths/completer :history :file)))
  (when (empty? typed) (command/abandon))
  (def to (paths/absolute (if (= :directory (os/stat typed :mode))
                      (string (string/trimr typed "/") "/" (source-name buf))
                      typed)))
  (unless (= :directory (os/stat (path/dirname to) :mode))
    (error (string "no folder " (paths/short-home (path/dirname to)))))
  (when (and (os/lstat to) (not (prompts/y-or-n? (string (path/basename to) " is there; replace it?")))) (command/abandon))
  (in-background page
    (fn [] (evaluate page "(document.doctype ? new XMLSerializer().serializeToString(document.doctype) + '\\n' : '') + document.documentElement.outerHTML + '\\n'"))
    (fn [html]
      (unless (string? html) (error "the page gave no source"))
      (spit to html)
      (message (string "saved " (paths/short-home to))))))

(defn- download-name
  "A file name for what `url` leads to: the last part of its path, else
  its site's name, without what a name can't have."
  [url]
  (def path (first (string/split "?" (first (string/split "#" url)))))
  (def parts (filter |(not (empty? $)) (string/split "/" (string/replace "://" "/" path))))
  (def base (if (> (length parts) 2) (percent-decode (last parts)) (string (get parts 1 "download") ".html")))
  (def clean (string/trim (string/from-bytes ;(map |(if (or (< $ 32) (index-of $ (string/bytes "/\\:*?\"<>|"))) 32 $)
                                                   (string/bytes base)))
                          " ."))
  (if (empty? clean) "download" (string/slice clean 0 (min 120 (length clean)))))

(defn- cookie-header
  "The browser's cookies for `url`, as a Cookie header's value, so what
  needs you signed in downloads as it would in the page; nil if none."
  [page url]
  (def [ok res] (protect (call "Network.getCookies" {:urls [url]} (page :session) true)))
  (def cs (if ok (get res :cookies []) []))
  (unless (empty? cs)
    (string/join (map |(string ($ :name) "=" ($ :value)) cs) "; ")))

# Downloads under way, for spc+m d: @{:name :to :part :headers :total}.
(def- downloads @[])

(defn- amount
  "A number of bytes, briefly: 300 bytes, 12.5 KB, 3.4 MB, 1.2 GB."
  [n]
  (cond
    (< n 1024) (string n " bytes")
    (< n 1048576) (string/format "%.1f KB" (/ n 1024))
    (< n 1073741824) (string/format "%.1f MB" (/ n 1048576))
    (string/format "%.1f GB" (/ n 1073741824))))

(defn- total-of
  "How big a download is, from the headers curl has written so far (the
  last response's Content-Length, after any redirects), or nil."
  [d]
  (or (d :total)
      (when-let [h (d :headers)]
        (def [ok text] (protect (slurp h)))
        (when ok
          (def blocks (string/split "\r\n\r\n" (string text)))
          (def last-block (last (filter |(not (empty? (string/trim $))) blocks)))
          (when last-block
            (some |(when (string/has-prefix? "content-length:" (string/ascii-lower $))
                     (scan-number (string/trim (string/slice $ 15))))
                  (string/split "\r\n" last-block)))))))

(defn- download-line [d]
  (def got (or (os/stat (d :part) :size) 0))
  (def total (total-of d))
  (string (d :name) ", "
          (if (and total (> total 0))
            (string (amount got) " of " (amount total) ", " (math/floor (* 100 (/ got total))) "%")
            (string (amount got) " so far"))))

(defcommand web/download
  "Download what the link at the cursor leads to, to a file: you're asked
  where, the name it has offered. It comes in the background, with any
  cookies the page has for it (as if you'd followed it signed in)." []
  (editor/commit-composition)
  (def buf (web-buffer))
  (def page (buf :page))
  (def s (or (link-here buf) (error "no link here")))
  (def url (get-in s [:link :url]))
  (when (string/has-prefix? control-scheme url) (error "that's a field or button, not a link"))
  (when (brave-search? url) (error "that's more results, not a file"))
  (unless (may-lead? page url) (error (string "a page can't lead there: " url)))
  (def folder (string/trimr (paths/expand-home (or (buf :directory) "~")) "/"))
  (def typed (paths/typed (prompts/read-field "download to:" :tables (settings/current :code-table)
                                     :initial (paths/short-home (string folder "/" (download-name url)))
                                     :completer paths/completer :history :file)))
  (when (empty? typed) (command/abandon))
  (def to (paths/absolute (if (= :directory (os/stat typed :mode))
                      (string (string/trimr typed "/") "/" (download-name url))
                      typed)))
  (unless (= :directory (os/stat (path/dirname to) :mode))
    (error (string "no folder " (paths/short-home (path/dirname to)))))
  (when (= :directory (os/stat to :mode)) (error (string (paths/short-home to) " is a folder")))
  (when (and (os/lstat to) (not (prompts/y-or-n? (string (path/basename to) " is there; replace it?")))) (command/abandon))
  (def name (path/basename to))
  (def part (string to "." (os/getpid) ".part"))
  (def headers (string part ".headers"))
  (def local (string/has-prefix? "file://" url))
  (def d @{:name name :to to :part part :headers (unless local headers)
           :total (when local (os/stat (percent-decode (string/slice url 7)) :size))})
  (array/push downloads d)
  (message (string "downloading " name))
  (ev/spawn
    (def [ok err]
      (protect
        (if (string/has-prefix? "file://" url)
          (spit part (slurp (percent-decode (string/slice url 7))))
          (let [prog (or (program/find "curl") (error "can't find curl, to download with; sudo apt install curl"))
                cookie (cookie-header page url)
                # Given on its standard input, where others can't see it.
                config (string "url = " (config-quote url) "\n"
                               "output = " (config-quote part) "\n"
                               "dump-header = " (config-quote headers) "\n"
                               (if-let [r (unless (brave-search? (page :url)) (page :url))] (string "referer = " (config-quote r) "\n") "")
                               (if cookie (string "header = " (config-quote (string "Cookie: " cookie)) "\n") ""))
                r (program/result [prog "--silent" "--show-error" "--fail" "--location"
                                   "--proto" "=http,https" "--proto-redir" "=http,https" "--config" "-"]
                                  config)]
            (unless (= 0 (r :status))
              (error (let [e (string/trim (r :err))] (if (empty? e) "the download failed" e))))))
        (os/rename part to)))
    (unless ok (protect (os/rm part)))
    (protect (os/rm headers))
    (when-let [i (index-of d downloads)] (array/remove downloads i))
    (editor/post (fn [] (if ok
                        (message (string "downloaded " (paths/short-home to)))
                        (error-message (string name ": " err)))))))

(defn- show-downloads
  "Put the downloads as they are now in list buffer `buf`, the cursor
  kept on the same download and in the same place on its line."
  [buf]
  (def [l c] (buffer/point buf))
  (def here (get (buf :items) l))
  (def items (array/slice downloads))
  (put buf :items items)
  (put buf :lines (if (empty? items) @[@[]] (map |(array ;(native/utf8-decode (download-line $))) items)))
  (def at (or (index-of here items) (min l (max 0 (dec (length items))))))
  (buffer/goto buf [at (min c (length (in (buf :lines) at)))]))

(defcommand web/downloads
  "List the downloads under way: each file, how much of it has come and
  of how much, and the percentage, kept up to date as you read. Return
  says where one is going." []
  (def ed (editor))
  (editor/commit-composition)
  (when (empty? downloads) (error "no downloads"))
  (def buf (list/open "downloads" downloads download-line
                        (fn [d] (message (paths/short-home (d :to))))))
  # Once a second, while the list is open.
  (ev/spawn
    (forever
      (ev/sleep 1)
      (unless (index-of buf (editor/buffers)) (break))
      (editor/post (fn []
                 (when (index-of buf (editor/buffers))
                   (def before (length (buf :items)))
                   (show-downloads buf)
                   (when (and (> before 0) (empty? (buf :items)))
                     (message "all downloads finished"))))))))

# spc+f s saves the braille as usual; spc+f S (dots 2347) the page's
# source. The rest of spc+f is as everywhere else.
(def- web-file-keys
  (table/setproto (keymap/prefix "file" "2347" :web/save-source)
                  (get keymap/global (key/chord "124"))))

(defmode web "A web page, read as a document."
  :parent :document :title "Web"
  :bindings {(key/chord "124") web-file-keys      # spc+f, with S for the source
             (key/letter "7") :web/back            # backspace
             (key/chord "7") :web/back
             [:dots (cells/dots "8")] :web/activate    # return
             (key/chord "8") :web/activate
             (key/letter "145") :web/download              # d
             (key/letter "1345") :web/next-control         # n
             (key/letter "1234") :web/previous-control     # p
             (key/letter "134") :web/main                  # m
             (key/letter "1245") :web/reload}              # g
  :mode-keys {"135" :web/open                  # o
              "145" :web/downloads             # d
              "1245" :web/reload               # g
              "1" :web/address                 # a
              "124" :web/controls              # f
              "234" :web/submit                # s
              "123" :document/links})          # l

(apps/register "web" :web/open)
