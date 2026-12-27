---
title: Hacking Dot
---

For writing `init.janet`, apps and modes. The manual (`doc/manual.md`) is about using Dot; `doc/reference.md` lists every command, setting and function with its description.

# Configuration

Your Dot files live in `~/.dot.d` (or `$DOT_HOME`):

| File | Holds |
| --- | --- |
| `init.janet` | Your own Janet code, run at startup |
| `custom.janet` | What Customise saved: setting values, read as data, never run |
| `apps/*.janet` | Your apps, loaded at startup in name order |
| `autoload/*.janet` | Modules loaded only when first used (see below) |
| `cache/` | What Dot has worked out and can work out again; safe to delete |
| `tables/` | Your translation tables and rules |

At startup Dot applies `custom.janet`, loads the apps, then runs
`init.janet`, so your own code has the last word. A problem in any of
them is reported on the line and in the message log (spc+13478, then messages);
it doesn't stop Dot starting. `--no-init` skips them all.

## Loading an app only when it's used

An app needn't be loaded until someone uses it, and nothing has to be
written to make it so. Put a module in `~/.dot.d/autoload/`, say
`soup.janet`, and that is all:

```janet
(defcommand soup/make "Make soup." [ed] (message ed "soup"))
(defmode soup "Soup notes." :parent :text :files [".soup" "Soupfile"])
(register-application "soup" :soup/make)
```

When Dot starts it reads each such module once, in a separate Janet so
that nothing the module does touches the Dot you are using, and notes
what it provides: its commands and their descriptions, its modes and
the file names they claim, its menu entries. It keeps that in
`~/.dot.d/cache/lazy.jdn` and reads a module again only when its file
changes. From then on:

- The commands complete at spc+x, appear in apropos and the
  reference, and can be bound to keys.
- A `.soup` file opens in soup mode.
- The menu has its entry.

Nothing is loaded until a command is run or one of its files opened.
Then the module loads, once, and the command runs.

Dot's own modules work the same way. Mail and Claude are lazy simply
because `dot/startup.janet` doesn't import them; taking another
module's line out of that file makes it lazy too.

Each module in `~/.dot.d/autoload` is a Janet module of its own. It
sees what `init.janet` sees, so `defcommand` and the rest are there
bare, but what it defines stays its own: its private names are
private, and its public ones reach Janet buffers as `soup/make` once
it has loaded. A module can import Dot's modules, and other modules in
`~/.dot.d/autoload`, by name:

```janet
(import dot/buffer :as b)        # the very buffer module Dot is using
(import dot/commands :prefix "") # everything a module of Dot's sees
(import intfiction :as fic)      # ~/.dot.d/autoload/intfiction.janet
```

An app with more to it than one file (programs to build, tests, its
own documentation) can live in a repository of its own, with only its
module linked into `~/.dot.d/autoload`. Interactive fiction
(dot-intfiction) and Inform (dot-inform) are made that way.

Things to know:

- A lazy module must stand alone. It is read with Dot as it starts,
  before your apps and `init.janet`, so it can't rely on what they
  define.
- Keys bound into the global keymap by a lazy module don't exist until
  it loads. Bind the key in `init.janet` instead; a binding only names
  the command, so it needs nothing loaded.
- A module that can't be read is reported at startup with its error,
  and nothing else is affected. Its commands can still be run by their
  full names, which tries to load it.
- The first start after installing or changing a lazy module takes a
  moment longer (about 0.15 seconds here) while it is read.
- `autoload` is still there to declare a module by hand, for one that
  lives somewhere else: `(autoload "~/src/soup/soup.janet" :commands
  {:soup/make "Make soup."})`.

Settings an app declares don't exist until it loads. A value saved in
`custom.janet` for one waits and is applied when the app loads, and
Customise loads every such app when you open it, so all settings are
there to change. One consequence: a misspelt name in `custom.janet`
is no longer reported at startup, only when Customise is opened.

`init.janet` runs in Dot's own environment, so everything in the
Hacking section below works there, and what it defines can be used from Janet
buffers afterwards:

```janet
(set-global :status-cells [:modified :time])
(set-for-mode :janet :route-style :expand)
(defcommand hello "Say hello." [ed] (message ed "hello"))
(bind [:key :display1] :hello)
```

Apps such as Claude and mail load when first used, so their settings
don't exist yet when `init.janet` runs. Add `:declare` and the value is
kept until the setting is declared:

```janet
(set-global :claude/allowed-tools "Bash(make *)" :declare)
```

Dot can't check the name or the value until then. A misspelt name is
never used and a value of the wrong type is dropped, without a message,
so if a setting hasn't changed, look there first.

The core's names are there bare (`bind`, `message`, `set-global`,
`defcommand`). Everything else is under its module's name and a slash,
the module being the file in `dot/` that defines it:
`buffer/goto`, `files/open-folder`, `document/define-style`,
`places/remember?`, `native/louis-translate`. To have a module's names
bare, or under a prefix of your own:

```janet
(use-module "files")          # open-folder, as well as files/open-folder
(use-module "buffer" "b/")    # b/goto
```

Mail and Claude load when first used, so `mail/...` and `claude/...`
aren't there until they have; `(use-module "mail")` loads the module
there and then. `dot-reference` lists every name.

An app is a Janet file that adds commands and settings and, if it
likes, a place on the menu:

```janet
(defsetting salad-preference :crisp "How you like your salad."
  :type :choice :choices [:crisp :tired :glutinous] :safe true)
(defcommand salad "Report on the salad." [ed]
  (message ed (string "salad " (ed-setting ed :salad-preference))))
(register-application "salad" :salad)
```

# Menus and fields for apps

The same pieces are there for any command:

```janet
(choose ed "dressing" [:oil :vinegar :tahini])          # one of
(choose-many ed "toppings" [:nuts :seeds :croutons])    # some of
(read-field ed "name:" :initial "Ben" :history :names)  # an edit field
```

A menu line can be `{:text "..." :value v :selectable false}`, for
headings and information. In a menu, spc+1 and spc+4 (or the thumb keys)
move, a typed letter jumps to the next line starting with it, return
picks, and spc+123456 cancels.

# Hacking

Open the Janet buffer (spc+13478, then janet), type a form, and evaluate it
with spc+2356:

```janet
(defcommand hello "Say hi." [] (message "hi"))
(bind [:key :display1] :hello)
(bind (chord "12356") :hello)        # spc+of
(put (global-keymap (chord "245")) (letter "125") :hello)  # spc+j h
```

Most of Dot's functions take the editor first, but you can leave it
out: `(current)`, `(message "hi")` and `(call-command :save)` use the
editor in force, which `(editor)` returns. It's the one running, or
the one handling the key just pressed. A function you define with
`defed` instead of `defn` takes the editor first in the same way, so
callers may leave it out. A command whose arguments start with `ed`,
as in `(defcommand hello "Say hi." [ed] (message ed "hi"))`, is given
the editor as before. Only code that works with more than one editor
(tests, mostly) needs to pass it, or bind it with
`(with-dyns [:editor ed] ...)`.

Commands declare the arguments they need. Run from a key or by name,
Dot asks for each (with completion where it applies); called from code,
you pass them:

```janet
(defcommand jump-to-line "Go to a line." [(l :number "line")]
  (b/goto (current) [(dec l) 0]))

(call-command :jump-to-line 12)   # no prompt
```

Argument kinds: `:string`, `:code` (computer braille), `:number` (uses
spc+u if given), `:y-or-n`, `:yes-or-no`, `:file`, `:buffer`,
`:command`, `:table`, `:symbol`, `:region`, `:point` and `:arg` (the raw
numeric argument). Add your own to `arg-readers`:

```janet
(put arg-readers :colour
     (fn [ed p] (read-string ed p nil (fn [_] ["red" "green"]))))
```

Commands can also ask questions part way through; the command waits for
the answer:

```janet
(defcommand greet "Greet someone." []
  (def name (read-string "name"))
  (when (y-or-n? (string "greet " name "?"))
    (message (string "hello " name))))
```

While a prompt waits, other command keys still work: the command runs,
and the prompt carries on afterwards. A command that prompts too gives a
prompt within a prompt; spc+123456 backs out one level.

`read-string` takes an optional table (`(ed :code-table)` for computer
braille) and an optional completer, a function from the text so far to
candidates: `(read-string ed "colour" nil (fn [_] ["red" "green"]))`.
`command-completer`, `buffer-completer`, `file-completer`,
`table-completer` and `symbol-completer` are ready made. `read-number` uses the numeric argument if given.
`yes-or-no?` wants the whole word. spc+123456 cancels any prompt.

Running a command by name that also has a key ends with a reminder of
the key, as Emacs does.

Other conventions:

- `(defcommand name "doc" :repeat [ed] ...)` repeats with spc+u.
- `(prefix-keymap "name" "dots" binding ...)` makes a prefix; bindings can
  be further prefixes.
- `(list-buffer ed name items line-of activate)` shows a menu.
- `(register-application "name" :command)` adds to spc+13478.
- spc+m is kept for a mode's own commands, as Emacs keeps C-c; nothing
  global is bound to it. The rule for what goes there: a chord that
  does a general thing, which a mode only specialises, stays where it
  is in every mode (spc+35 and spc+26 move by the mode's unit, be it a
  heading, a form or a reply; spc+e and spc+8 accept; spc+45
  completes). A command that only makes sense in the mode goes after
  spc+m (sending a message, a story's other windows). A mode that edits text has few keys to spare,
  so it puts its commands after spc+m with `defmode`'s `:mode-keys`:
  `:mode-keys {"234" :mail/send "1" :mail/attach}` makes spc+m s and
  spc+m a. A mode inherits its parent's, and spc+m spc+h lists them.
  In `init.janet`, `(bind-sequence (mode-keymaps :markdown)
  [mode-prefix-key (letter "1235")] :document/view)` adds one to an
  existing mode.
- Minor modes are keymaps in `minor-mode-keymaps`, named in a buffer's
  `:minor-modes`, searched before the major mode.
- Messages stay up for `message-timeout` seconds (a setting), or until a
  key if that is nil. spc+13478, then messages, shows the log.

# Reference

`doc/reference.md` lists every command (with its keys), setting, mode
and the functions, macros and tables code can use, each with the
description from its source. `make reference` writes it again, and the
tests fail if it's out of date. The command `dot-reference` opens it in
the viewer: c folds it to its sections, return opens the one you're on,
o lists every entry, and searching that list finds a name. It ends with
the names that have no description yet.
