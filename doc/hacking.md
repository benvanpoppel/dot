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
(defcommand make "Make soup." [] (message "soup"))
(defmode soup "Soup notes." :parent :text :files [".soup" "Soupfile"])
(apps/register "soup" :soup/make)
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
it has loaded.

A command defined in a module takes the module's name as its prefix,
so the module's own file needn't keep saying it: in `soup.janet`,
`(defcommand make ...)` defines the command soup/make, bound and run
by that name, and the function `make`, which the module calls as
`make` and other modules as `soup/make`. Dot's own modules are the
same: `mail.janet` defines `expunge`, the command mail/expunge.
Settings are the same: `(defsetting account ...)` in `mail.janet`
declares mail/account, and code reads it as `:mail/account`. Dot's
own settings, declared in `settings.janet`, have no prefix.
`defcommand` and `defsetting` refuse a name with a slash in it, since
in Dot a slash always means a module. A file in `apps/` gets its file's name as a
module does. Commands defined in `init.janet` or evaluated in a Janet
buffer belong to no module, so they are named as written (`hello`
below).

A module can import Dot's modules, and other modules in
`~/.dot.d/autoload`, by name:

```janet
(import dot/buffer)              # the very buffer module Dot is using
(import dot/commands :prefix "") # everything a module of Dot's sees
(import intfiction)              # ~/.dot.d/autoload/intfiction.janet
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
- `modules/autoload` is still there to declare a module by hand, for
  one that lives somewhere else: `(modules/autoload "~/src/soup/soup.janet"
  :commands {:soup/make "Make soup."})`.

Settings an app declares don't exist until it loads. A value saved in
`custom.janet` for one waits and is applied when the app loads, and
Customise loads every such app when you open it, so all settings are
there to change. One consequence: a misspelt name in `custom.janet`
is no longer reported at startup, only when Customise is opened.

`init.janet` runs in Dot's own environment, so everything in the
Hacking section below works there, and what it defines can be used from Janet
buffers afterwards:

```janet
(settings/set-global :status-cells [:modified :time])
(settings/set-for-mode :janet :route-style :expand)
(defcommand hello "Say hello." [] (message "hello"))
(keymap/bind [:key :display1] :hello)
```

Apps such as Claude and mail load when first used, so their settings
don't exist yet when `init.janet` runs. Add `:declare` and the value is
kept until the setting is declared:

```janet
(settings/set-global :claude/allowed-tools "Bash(make *)" :declare)
```

Dot can't check the name or the value until then. A misspelt name is
never used and a value of the wrong type is dropped, without a message,
so if a setting hasn't changed, look there first.

A few names are there bare: `editor`, `message`, `error-message`,
`call-command`, `with-editor` and the forms that define things
(`defcommand`, `defmode`, `defminor`, `defsetting`, `defgroup`).
Everything else has a prefix and a slash, and the prefix is always
the module the name comes from, the file in `dot/` that defines it:
`buffer/current` is `current` in `buffer.janet`, and so are
`keymap/bind`, `key/chord`, `prompts/read-string`, `program/run`,
`settings/set-global`, `hooks/add-hook`, `files/open-folder` and
`native/louis-translate`. Inside its own file a module's names are
short. To have a module's names bare, or under a prefix of your own:

```janet
(eval/use-module "files")            # open-folder, as well as files/open-folder
(eval/use-module "buffer" "buf/")    # buf/goto
```

Dot's own modules import one another by name, lower ones first: hooks,
paths and the other small modules at the bottom, then key, command,
settings and text (a buffer's text), keymap, editor, modes, buffer,
prompts and the rest, and `commands.janet` at the top, which passes
every one of them on to apps and `init.janet`. Janet won't let two
modules import each other, so where a lower module needs a function
from a higher one, it says so at its top, `(hooks/later prompts
prompts/y-or-n?)`, and the name means that module's function, looked
up when it is called. Macros and tables to change have to come from
below.

Mail and Claude load when first used, so `mail/...` and `claude/...`
aren't there until they have; `(eval/use-module "mail")` loads the module
there and then. `help/reference` lists every name.

An app is a Janet file that adds commands and settings and, if it
likes, a place on the menu. One in `apps/`, say `salad.janet`, runs
where `init.janet` does; its commands and settings take the file's
name, as a module's do (the setting is salad/preference):

```janet
(defsetting preference :crisp "How you like your salad."
  :type :choice :choices [:crisp :tired :glutinous] :safe true)
(defcommand report "Report on the salad." []
  (message (string "salad " (settings/current :salad/preference))))
(apps/register "salad" :salad/report)
```

# Menus and fields for apps

The same pieces are there for any command:

```janet
(prompts/choose "dressing" [:oil :vinegar :tahini])          # one of
(prompts/choose-many "toppings" [:nuts :seeds :croutons])    # some of
(prompts/read-field "name:" :initial "Ben" :history :names)  # an edit field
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
(keymap/bind [:key :display1] :hello)
(keymap/bind (key/chord "12356") :hello)                    # spc+of
(put (keymap/global (key/chord "245")) (key/letter "125") :hello)  # spc+j h
```

There is one editor, and functions find it themselves: nothing takes
it as an argument. `(buffer/current)` is the buffer showing,
`(editor/buffers)` all of them, `(editor/message-text)` the message on
the line, `(editor/waiting)` what a command is waiting for, and
`(editor)` the editor itself, a table, for anything else. Only code
that works with more than one editor (tests, mostly) needs
`(with-editor ed ...)`, which makes `ed` the one in force for a while.

A command is a function too. `defcommand` defines a function of the
command's name, which code calls with its arguments like any other;
keys, spc+x and `call-command` run it as a command, asking for any
argument not given (with completion where it applies):

```janet
(defcommand to-line "Go to a line." [(l :number "line")]
  (buffer/goto (buffer/current) [(dec l) 0])
  (when (called-as-command?) (message (string "line " l))))

(to-line 12)                   # a function call: no prompt, no message
(call-command :to-line 12)     # run as a command: the message too
(call-command :to-line)        # asks for the line, as the key does
```

`(called-as-command?)` is true in the body of a command run as a
command, and false when it was called from Janet, as from another
command. A command defined in a module has the module's name as its
prefix, like the module's functions (`buffer/save`, `cursor/next-word`);
spc+x also finds it by the part
after the slash, and commands' names from before they had prefixes
(`save`, `next-word`) still work wherever a command is named.

Argument kinds: `:string`, `:code` (computer braille), `:number` (uses
spc+u if given), `:y-or-n`, `:yes-or-no`, `:file`, `:buffer`,
`:command`, `:table`, `:symbol`, `:region`, `:point` and `:arg` (the raw
numeric argument). Add your own to `command/arg-readers`:

```janet
(put command/arg-readers :colour
     (fn [p] (prompts/read-string p nil (fn [_] ["red" "green"]))))
```

Commands can also ask questions part way through; the command waits for
the answer:

```janet
(defcommand greet "Greet someone." []
  (def name (prompts/read-string "name"))
  (when (prompts/y-or-n? (string "greet " name "?"))
    (message (string "hello " name))))
```

While a prompt waits, other command keys still work: the command runs,
and the prompt carries on afterwards. A command that prompts too gives a
prompt within a prompt; spc+123456 backs out one level.

`prompts/read-string` takes an optional table (`(settings/current
:code-table)` for computer braille) and an optional completer, a
function from the text so far to candidates:
`(prompts/read-string "colour" nil (fn [_] ["red" "green"]))`.
`command/completer`, `buffer/completer`, `paths/completer`,
`tables/completer` and `eval/completer` are ready made.
`prompts/read-number` uses the numeric argument if given.
`prompts/yes-or-no?` wants the whole word. spc+123456 cancels any
prompt.

Help Dot volunteers, such as which key a command run by name is on, goes
through `(editor/tip text)`, which says it only while the `show-tips?`
setting is on.

Other conventions:

- `(defcommand name "doc" :repeat [] ...)` repeats with spc+u.
- `(keymap/prefix "name" "dots" binding ...)` makes a prefix; bindings
  can be further prefixes.
- `(list/open name items line-of activate)` shows a list.
- `(apps/register "name" :command)` adds to spc+13478.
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
  In `init.janet`, `(keymap/bind-sequence (keymap/modes :markdown)
  [modes/prefix-key (key/letter "1235")] :document/view)` adds one to
  an existing mode.
- A buffer that takes what you type at its end and shows output above it
  (a conversation, a REPL, a game of words) is an interaction buffer:
  its mode has `:parent :interaction`, and `(interaction/setup buf :send
  (fn [buf text] ...))` gives it its input area, return, history and
  tables. `:send` gets what was typed as print and calls
  `(interaction/accept buf text)` once it's taken; output goes in with
  `interaction/insert-output` or `interaction/write-output`. A mode of
  two kinds lists both: `:parent [:janet :interaction]`. See the top of
  `dot/interaction.janet`.
- Minor modes are keymaps in `keymap/minor-modes`, named in a buffer's
  `:minor-modes`, searched before the major mode.
- Messages stay up for `message-timeout` seconds (a setting), or until a
  key if that is nil. spc+13478, then messages, shows the log.

# Reference

`doc/reference.md` lists every command (with its keys), setting, mode
and the functions, macros and tables code can use, each with the
description from its source. `make reference` writes it again, and the
tests fail if it's out of date. The command `help/reference` opens it in
the viewer: c folds it to its sections, return opens the one you're on,
o lists every entry, and searching that list finds a name. It ends with
the names that have no description yet.
