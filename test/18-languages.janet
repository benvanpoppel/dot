# test/18-languages.janet - tests: the modes for programming languages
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

# Tests: the modes for programming languages.

(import ../dot/buffer :as b)

(import ../dot/buffer :as b)
(import ../dot/commands :as e)
(import ../dot/settings :as s)
(import ../dot/native :as n)
(import ../dot/render :as r)
(import ../dot/languages :as lang)
(use ./helpers)

(print "-- languages")

(defn info [ed] (send ed (chord "24") (chord "24")) (get-in ed [:message :text]))
(defn at-line [ed] ((e/current ed) :line))
(defn go [ed l c] (b/goto (e/current ed) [l c]) (e/redraw ed))

(check "files open in their language's mode"
       (deep= @[:python :yaml :c :c :rust :sh] (map b/auto-mode ["a.py" "b.yaml" "c.c" "d.h" "e.rs" "f.sh"])))

# Python
(def py ``import os

class Store:
    """Things kept."""

    def __init__(self, path):
        self.path = path

    async def save(self, data):
        if data:
            write(data)
        else:
            pass

def main():
    Store("x").save(1)
``)
(let [ed (editor-with py :mode :python)]
  (go ed 10 12)
  (check "spc+i says where you are in Python, and the indent"
         (string/has-suffix? "in method save, in class Store, indent 12" (info ed)))
  (go ed 0 0)
  (send ed (chord "48"))
  (check "spc+48 goes to the next definition" (= 2 (at-line ed)))
  (send ed (chord "48") (chord "48") (chord "48"))
  (check "methods count, and on to the next" (= 14 (at-line ed)))
  (send ed (chord "17"))
  (check "spc+17 goes back" (= 8 (at-line ed)))
  (go ed 10 12)
  (send ed (chord "236"))
  (check "spc+236 goes up to what holds the line" (= 9 (at-line ed)))
  (send ed (chord "236") (chord "236"))
  (check "and on up" (= 2 (at-line ed)))
  (go ed 9 16)
  (send ed (typed "8"))
  (check "return after a colon indents a level more"
         (= "            " (n/utf8-encode (b/line-at (e/current ed) 10)))))

# YAML
(def yml ``server:
  name: web
  ports:
    - port: 80
      proto: tcp
    - port: 443
      proto: tcp
db:
  host: local
``)
(let [ed (editor-with yml :mode :yaml)]
  (go ed 6 6)
  (check "in YAML, the path to the key" (string/has-prefix? "server.ports[1].proto" (lang/yaml-path (e/current ed) 6)))
  (check "and spc+i says it" (string/find "server.ports[1].proto, indent 6" (info ed)))
  (check "an item's own key is in its path" (= "server.ports[0].port" (lang/yaml-path (e/current ed) 3)))
  (go ed 1 2)
  (send ed (chord "48"))
  (check "spc+48 goes to the next key at this level or above" (= 2 (at-line ed)))
  (send ed (chord "48"))
  (check "skipping deeper ones" (= 7 (at-line ed)))
  (go ed 2 8)
  (send ed (typed "8"))
  (check "return after a key with nothing after it indents" (= "    " (n/utf8-encode (b/line-at (e/current ed) 3)))))

# C
(def csrc ``#include <stdio.h>

struct point {
    int x;
};

static int add(int a, int b)
{
    return a + b;
}

int main(void) {
    if (add(1, 2)) {
        puts("yes");
    }
    return 0;
}
``)
(let [ed (editor-with csrc :mode :c)]
  (def ds (lang/definitions (e/current ed)))
  (check "C's functions and structs are found, not its statements or #include"
         (deep= @[[2 :struct "point"] [6 :function "add"] [11 :function "main"]]
                (map |[($ :line) ($ :kind) ($ :name)] ds)))
  (check "a function's extent runs to its closing brace" (= 9 ((in ds 1) :end)))
  (go ed 13 8)
  (check "spc+i in C" (string/find "in function main, indent 8" (info ed)))
  (go ed 12 20)
  (send ed (typed "8"))
  (check "return after { indents a level more" (= "        " (n/utf8-encode (b/line-at (e/current ed) 13))))
  (b/insert-string (e/current ed) "}")
  (e/call-command ed :indent-line)
  (check "and a closing brace comes back out" (= "    }" (n/utf8-encode (b/line-at (e/current ed) 13)))))

# Rust
(def rs ``use std::fmt;

pub struct Point { x: i32 }

impl fmt::Display for Point {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "{}", self.x)
    }
}

pub(crate) async fn run() {}
``)
(let [ed (editor-with rs :mode :rust)]
  (check "Rust's items, with an impl named by what it's for"
         (deep= @[[2 :struct "Point"] [4 :impl "fmt::Display for Point"] [5 :fn "fmt"] [10 :fn "run"]]
                (map |[($ :line) ($ :kind) ($ :name)] (lang/definitions (e/current ed)))))
  (go ed 6 8)
  (check "spc+i in Rust" (string/find "in fn fmt, in impl fmt::Display for Point" (info ed))))

# Shell
(def shsrc ``#!/bin/sh
build() {
    if [ -f x ]; then
        make
    fi
}
function clean {
    rm -f x
}
``)
(let [ed (editor-with shsrc :mode :sh)]
  (check "shell functions, both ways of writing them"
         (deep= @[[1 "build"] [6 "clean"]] (map |[($ :line) ($ :name)] (lang/definitions (e/current ed)))))
  (go ed 2 26)
  (send ed (typed "8"))
  (check "return after then indents" (= "        " (n/utf8-encode (b/line-at (e/current ed) 3)))))

# Running the file
(let [dir (string (os/getenv "TMPDIR" "/tmp") "/dot-lang-run")
      ed (editor-with "")]
  (os/mkdir dir)
  (spit (string dir "/hi.sh") "echo ran it\n")
  (e/call-command ed :open-file (string dir "/hi.sh"))
  (check "a .sh file opens in Shell mode" (= :sh ((e/current ed) :mode)))
  (send ed (chord "134") (typed "1235"))
  (check "spc+m r runs it" (string/has-prefix? "running sh " (get-in ed [:message :text])))
  (var t 0)
  (while (and (< t 300) (not (find |(and (= ($ :name) "*Async Shell Output*") (string/find "ran it" (b/text $))) (ed :buffers))))
    (ev/sleep 0.01) (e/run-posted ed) (++ t))
  (check "and its output comes" (find |(string/find "ran it" (b/text $)) (ed :buffers)))
  (os/rm (string dir "/hi.sh")) (os/rmdir dir))

# Indentation as a number
(defn whole-display [ed] (braille-of (map |(band $ 0x3F) (last ((ed :display) :frames)))))
(let [ed (editor-with "def f():\n        return 1" :mode :python)]
  (go ed 1 8)
  (def plain (whole-display ed))
  (s/set-global :indent-display :number)
  (e/redraw ed)
  (def shown (whole-display ed))
  (check "with indent-display number, the indentation is a number at the left, then the text"
         (string/has-prefix? (string (label-braille "8") "⠀⠗⠑⠞⠥⠗⠝") shown))
  (go ed 0 0)
  (check "a line with none shows as it is" (string/has-prefix? "⠙⠑⠋" (whole-display ed)))
  (go ed 1 8)
  (route-at ed [1 9])
  (check "routing keys still land where they should" (deep= [1 9] (b/point (e/current ed))))
  (s/set-global :indent-display :blanks)
  (e/redraw ed)
  (check "blanks again shows it as it is" (= plain (whole-display ed))))

(finish)
