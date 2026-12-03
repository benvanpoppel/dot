# test/17-gutenberg.janet - tests: finding and saving Gutenberg's books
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

# The mirror is a folder of files made here, so no network is needed.

(use ./helpers)
(import spork/sh)
(import ../dot/buffer :as b)
(import ../dot/commands :as e)
(import ../dot/settings :as s)
(import ../dot/native :as n)

(e/load-module "gutenberg")
(def gm (module/cache (first (filter |(and (string? $) (string/has-suffix? "dot/gutenberg.janet" $)) (keys module/cache)))))
(defn- from [name] (get-in gm [name :value]))
(def gutenberg/fold (from 'fold))
(def gutenberg/author-text (from 'author-text))
(def gutenberg/file-name (from 'file-name))

(def top (string (os/getenv "TMPDIR" "/tmp") "/dot-gutenberg-test"))
(sh/rm top)
(each d ["" "/cache" "/cache/epub" "/cache/epub/feeds" "/cache/epub/7" "/cache/epub/9" "/books"] (os/mkdir (string top d)))
(def csv (string "Text#,Type,Issued,Title,Language,Authors,Subjects,LoCC,Bookshelves\n"
                 "7,Text,2021-01-01,\"Carry On, Jeeves\",en,\"Wodehouse, P. G. (Pelham Grenville), 1881-1975\",Humour,PR,x\n"
                 "8,Text,2021-01-01,\"Jane Eyre:\nAn \"\"Autobiography\"\"\",en,\"Brontë, Charlotte, 1816-1855; Someone, A. [Editor]\",a,b,c\n"
                 "9,Text,2021-01-01,Right Ho Jeeves,en,\"Wodehouse, P. G. (Pelham Grenville), 1881-1975\",,,\n"
                 "10,Sound,2021-01-01,Jeeves Aloud,en,\"Wodehouse, P. G.\",,,\n"
                 "11,Text,2021-01-01,Jeeves en français,fr,\"Wodehouse, P. G.\",,,\n"))
(spit (string top "/cache/epub/feeds/pg_catalog.csv") csv)
(sh/exec "gzip" (string top "/cache/epub/feeds/pg_catalog.csv"))
(spit (string top "/cache/epub/7/pg7-images.epub") "PK the book")
(spit (string top "/cache/epub/9/pg9-images-3.epub") "<html>try later</html>")
(s/set-global :gutenberg/mirror (string "file://" top "/"))
(s/set-global :gutenberg/folder (string top "/books"))

(defn until [ed ok?]
  (var t 0)
  (while (and (not (ok?)) (< t 800)) (ev/sleep 0.01) (e/run-posted ed) (++ t))
  (e/redraw ed)
  (ok?))
(defn msg [ed] (get-in ed [:message :text] ""))
(defn lines [ed] (string/split "\n" (text-of ed)))
(defn find-by [ed key words]
  (put ed :message nil)
  (e/start-command ed (fn [] (e/call-command ed :gutenberg/find)))
  (send ed (typed key) ;(type-braille (get (n/louis-translate "en-ueb-g1.ctb" words) :braille)) (typed "8")))

(print "-- gutenberg")
(check "folding takes off capitals and accents" (= "bronte aether" (gutenberg/fold "Brontë Æther")))
(check "authors are said without dates or what initials stand for"
       (= "Wodehouse, P. G.; Someone, A." (gutenberg/author-text "Wodehouse, P. G. (Pelham Grenville), 1881-1975; Someone, A. [Editor]")))
(check "a file's name has nothing a name can't"
       (= "Who What A B" (gutenberg/file-name "Who? / What: \"A\" <B>.")))
(check "and can't climb out of its folder" (= "etc passwd" (gutenberg/file-name "../../etc/passwd")))

(let [ed (editor-with "notes")]
  (find-by ed "1" "wodehouse")
  (check "the first time, the catalogue is fetched" (string/find "fetching Gutenberg's catalogue" (msg ed)))
  (check "then the author's books are listed, by title: only texts, in your languages"
         (until ed |(deep= @["Carry On, Jeeves, by Wodehouse, P. G." "Right Ho Jeeves, by Wodehouse, P. G."] (lines ed))))
  (find-by ed "2345" "jeeves carry")
  (check "by title, with every word, in any order" (deep= @["Carry On, Jeeves, by Wodehouse, P. G."] (lines ed)))
  (send ed (typed "8"))
  (check "return asks where to save it" (ed :waiting))
  (send ed (typed "8"))
  (def file (string top "/books/Carry On, Jeeves.epub"))
  (check "and saves it, trying each kind of epub" (until ed |(os/stat file)))
  (check "whole" (= "PK the book" (string (slurp file))))
  (until ed |(string/find "saved" (msg ed)))
  (check "saying so" (string/has-suffix? "/books/Carry On, Jeeves.epub" (msg ed)))
  (send ed (typed "8") (typed "8"))
  (check "a second goes beside it, not over it"
         (until ed |(os/stat (string top "/books/Carry On, Jeeves 2.epub"))))
  (until ed |(string/find "saved" (msg ed)))
  (find-by ed "2345" "right ho")
  (send ed (typed "8") (typed "8"))
  (check "a web page in place of a book isn't saved as one"
         (and (until ed |(string/find "no epub of that" (msg ed)))
              (= 2 (length (os/dir (string top "/books"))))))
  (find-by ed "1" "bronte")
  (check "accents don't matter, and a title's lines and quotes are put right"
         (deep= @[`Jane Eyre: An "Autobiography", by Brontë, Charlotte; Someone, A.`] (lines ed)))
  (find-by ed "1" "jeeves")
  (check "an author isn't a title" (= "nothing at Gutenberg by that author" (msg ed)))
  (s/set-global :gutenberg/languages "")
  (find-by ed "2345" "jeeves")
  (check "no languages set means all" (= 3 (length (lines ed))))
  (put ed :message nil)
  (e/start-command ed (fn [] (e/call-command ed :gutenberg/find)))
  (send ed (chord "123456"))
  (check "spc+123456 cancels" (nil? (ed :waiting))))

(sh/rm top)
(finish)
