# Dot

A braille notetaking environment for a computer with a refreshable braille
display. Written in Janet, with BRLAPI (BRLTTY) for the display and liblouis
for translation. Early days: enough to use on a BI40 and to grow from
inside itself.

## What works

- A C shim (`native/dotnative.c`) for Janet, wrapping BRLAPI (connect, take
  the display, write dots, read raw keys) and liblouis (translate and
  back-translate with both position maps, add rules, reload tables,
  collect liblouis's messages).
- Buffers with a canonical side in a source format (print text, or
  Unicode braille; `.brf` files load and save as braille ASCII) and views
  derived from it: the braille, or the print in computer braille.
  Read-only list buffers serve menus and managers.
- Word-boundary line breaking, a blinking dots 7-8 cursor and a steady
  dots 7-8 region, and routing into contractions (park or expand).
- Contracted input through a composition stage.
- Your keymap, with nested prefix keys.
- Undo and redo, a copy ring with a pointer, incremental search both ways,
  a numeric argument, and commands by name.
- Prompts that commands call like ordinary functions: `read-string`,
  `read-number`, `y-or-n?`, `yes-or-no?`.
- Help: describe key, command, function and mode, apropos, and a list of
  the keys that work in the current buffer.
- An application menu, a file manager and a buffer manager.
- Interactive fiction: Z-machine and Glulx stories, through bocfel and glulxe.
- A document viewer: Word, EPUB, HTML and more as braille, through pandoc.
- Mail that works offline, through Himalaya and Neverest.
- Translation: copy a buffer into braille or back to print, set tables per
  buffer, and add liblouis rules to a mode's tables from Dot.
- A Janet interaction mode and an optional network REPL (`--repl PORT`).
- Reconnection when BRLTTY loses the display and comes back.

## Building

You need Janet with jpm, liblouis and BRLTTY's BRLAPI library and headers.

```
jpm deps        # installs spork, Janet's library of extras (may need sudo)
make            # builds build/dotnative.so
make test       # runs the tests (janet test/run.janet 07 runs one file)
```

`janet dot.janet --help` lists the command-line options. Each has a short
form (`-d terminal -w 20`); a wrong option or value says what's wrong and
stops.

The Makefile assumes `/usr/local`. On macOS with Homebrew, try
`make PREFIX=/opt/homebrew`. On Debian or Ubuntu, the packages are `janet`,
`libjanet-dev`, `liblouis-dev` and `libbrlapi-dev`, if your release has them.

### Installing

`sudo make install` puts Dot where everyone on the machine can run it
as `dot`:

| Path | Holds |
| --- | --- |
| `/usr/local/bin/dot` | The command: `dot [options] [file ...]` |
| `/usr/local/share/dot` | Dot's Janet source |
| `/usr/local/lib/dot` | The native shim, and in `bin/` any interpreters or mail programs you built with `make interpreters` or `make mail` |

`make install PREFIX=/opt/dot` installs somewhere else, and `DESTDIR`
works as usual for packaging. Run it again after pulling to update;
`sudo make uninstall` removes it all. Janet and spork still need to be
installed for whoever runs it, and your own files stay in `~/.dot.d`.

## Running on the BI40

Start BRLTTY headless: HumanWare driver, no screen driver, so Dot is the only
client. Over USB:

```
sudo brltty -n -b hw -d usb: -x no
```

Then, as a user who can read BRLTTY's key file (usually `/etc/brlapi.key`),
check the connection first. This shows one line for a second, then exits:

```
janet test/e2e-brlapi.janet
```

To see what each key on the display sends:

```
janet keylog.janet
```

Then run Dot:

```
janet dot.janet notes.txt
```

Use `-d bluetooth:` for Bluetooth. For a quick test you can add
`-A auth=none` to BRLTTY, but that lets any local program use the display.

If BRLTTY is already running as a service with a screen driver, showing
the console, just run Dot: BRLTTY gives it the display and keys, and takes
them back when Dot quits. Started by someone logged in at a Linux
console, Dot takes the display only on that console, so switching
consoles returns the display to BRLTTY (`--tty auto`). Started any other
way (over SSH, on a Mac), it holds the display on every console (`--tty
root`). Either can be asked for, and `--tty 2` names a console.

While Dot has the display it has every key as well, so BRLTTY's own
console keys don't reach BRLTTY. Dot does the same job on the same keys:
spc+12367 shows the previous Linux console and spc+12368 the next
(`shell/goto-console` by name takes a number). Dot then gives up the display
until you come back. This runs `chvt`, which works
for a user logged in at the console, not over SSH.

Dot asks BRLTTY for raw driver keys, so it sees every press and release and
assembles chords itself. `--display commands` uses BRLTTY's own key table
instead; that mapping is only partial.

### Other displays

Everything Dot needs is on the braille keyboard: every command has a
chord or a name, and spc+2 and spc+5 pan. So any display with a braille
keyboard that BRLTTY drives should work, and Dot finds out which keys
are which like this, each time it connects:

1. It asks BRLTTY which display is connected and for its name for
   every key on that model. Dot1 to Dot8 and Space are the keyboard, the
   RoutingKey group is the routing keys, and every other key becomes a
   named key: BRLTTY's name in lower case with hyphens, so
   `LeftScrollUp` is `:left-scroll-up` and `F1` is `:f1`. They can be
   bound straight away, with `bind-key-globally` or
   `(bind [:key :left-scroll-up] :pan-backward)`.
2. A key table of Dot's own for the display renames keys to the names
   the default bindings use (`:thumb-previous` and `:thumb-next` pan,
   `:thumb-left` and `:thumb-right` move by line), so they work without
   binding anything. In `init.janet`:

   ```janet
   (put keys/tables "HIMS/emotion"
        {:names {"LeftScrollUp" :thumb-previous "LeftScrollDown" :thumb-next}})
   ```

   Tables are found by `"Driver/model"`, then `"Driver"`, as BRLTTY
   reports them. Without one, Dot says so once at startup and carries
   on with BRLTTY's names.
3. If BRLTTY is too old to name the keys (before 6.1), a table's
   `:numbers` are used, as the Brailliant's built-in table has.
4. Failing that, BRLTTY's own key table runs the display and Dot takes
   the commands it sends.

`janet keylog.janet` prints the driver and model, how Dot knows the
keys, the name of each, and what every press sends.

## Running without a display

```
janet dot.janet --display terminal
```

The line is printed as Unicode braille whenever it changes. Type lines of
space-separated tokens: `d145` (dots 1-4-5), `_` (space), `c14` (space +
dots 1-4), `r5` (routing key 5), `sr5` (space + routing key 5),
`k:thumb-left`, Unicode braille like `⠓⠊`, or `t:hello` (print text typed
through computer braille).

## Default keys

"spc+" means chorded with space. Letters stand for their dots: spc+c is
space with dots 1-4. In a key of several presses, such as spc+f s, the
later presses are as written: s there is the letter alone, with space
let go. spc+f spc+s would be a different key. A key that does nothing says
so by name: "spc+f spc+s is not bound". After any prefix, spc+h lists the
keys that can follow it, each with its command; return on a line runs it.

| Keys | Action |
| --- | --- |
| spc+1 / spc+4 | Previous / next line |
| spc+2 / spc+5 | Previous / next display line; pan a message, prompt or completion longer than the display |
| spc+17 / spc+48 | Previous / next completion, at a prompt or straight after completing a name; free for other bindings the rest of the time |
| spc+3 / spc+6 | Previous / next character |
| spc+k / spc+46 | Previous / next paragraph |
| spc+l / spc+456 | Beginning / end of buffer |
| Dot 7 / dot 8 (or spc+7 / spc+8) | Backspace / new line |
| spc+e | New line (in lists: act on the item; in Janet buffers: evaluate and insert) |
| spc+d | Delete at the cursor |
| spc+the (spc+2346) / spc+23467 | Undo / redo |
| spc+357 | Join this line to the one before (with spc+u: the next line to this one) |
| spc+12356 | Put ( ) around the cursor (with a number: around that many expressions) |
| spc+23456 | Move past the next closing bracket and start a new, indented line |
| spc+sh (spc+146) | Run a shell command and wait for it |
| spc+and (spc+12346) | Run a shell command in the background |
| spc+123467 | Show *Async Shell Output* |
| spc+12367 / spc+12368 | Previous / next Linux console |
| Routing key / spc+routing key | Move the cursor / set the mark there |
| spc+36 | Set the mark at the cursor. With a mark already set, twice in a row swaps the cursor and the mark, leaving the region as it was |
| spc+3678 | Mark the whole buffer: cursor at its start, mark at its end |
| spc+1457 / spc+1458 | Cut this line and go to the one before / after it; repeated, the lines join one cut |
| spc+c, spc+x | Copy, cut the region |
| spc+p | Paste the copy ring entry at the pointer |
| spc+12347 / spc+12348 | Move the pointer to an older / newer entry and paste it |
| spc+s / spc+r | Incremental search forward / backward |
| spc+z | Cancel one level; at top level, clear the mark |
| spc+123456 | Run a command by name |
| spc+u | Numeric argument: 4, 16 with a second spc+u, or typed digits |
| spc+q | Quit (asks yes or no if files are unsaved) |
| spc+2356 | Evaluate the Janet form before the cursor, show the result |
| spc+23568 | Evaluate it and insert the result |
| spc+i | Where you are: name, line, column, state, modes, and what the modes add |
| spc+23 / spc+56 | The buffer you looked at before this (again: further back) / forward again |
| spc+25 | Toggle routing: park on a contraction or expand the word |
| spc+m | Application menu |
| spc+45 | Complete (at prompts; in Janet buffers, the name before the cursor) |
| Outer thumb keys | The same as spc+2 / spc+5, on displays that have them |
| Inner thumb keys | Previous / next line (see Wrapping) |

Straight after a paste, spc+12347 and spc+12348 replace what was just
pasted; otherwise they insert.

Prefix keys show their name on the line. The next key can be typed with
or without space.

| Keys | Command |
| --- | --- |
| spc+b r / d | Toggle routing style / dots 7-8 behaviour |
| spc+b m | Region display: the whole region in dots 7-8, or only the mark |
| spc+b s | Status cells on or off |
| spc+b v | View: the braille, or the print in computer braille |
| spc+b w | Wrap: reflow paragraphs, or keep lines of text |
| spc+b t b | Translate the buffer: print to a braille copy, or braille to print |
| spc+b t m / i / o / s | Set the message table / this buffer's input, output, search table |
| spc+b t a | Add a translation rule (asks: output or input table) |
| spc+b t r / d / j | Save, discard, or merge (join) this mode's added rules |
| spc+f o / i | Open a file / insert a file here |
| spc+f c | Create a buffer |
| spc+f s / a | Save / save as |
| spc+f b / k | Switch to a buffer by name / close this buffer |
| spc+f q | Leave this buffer without closing it (in a read-only buffer, just q) |
| spc+f r | Recent files, with how far through each you were |
| spc+f w | Count words (the region, or the whole buffer) |
| spc+f g | Find text in the files of this folder |
| spc+f e | Export to Word and other formats |
| spc+ch (spc+16) | Check spelling from the cursor on |
| spc+j a / b | Add a bookmark / this file's bookmarks |
| spc+f m f / b / m | File manager / buffer manager / mail |
| spc+j l / p / m | Jump to a line / character position / the mark |
| spc+h a | Apropos: commands matching a word |
| spc+h b | Keys that work in this buffer |
| spc+h c / f / k / m | Describe a command, Janet function, key, or this mode |
| spc+h v | Describe a setting |
| spc+h w | Where is: which keys run a command |

spc+j l and spc+j p use the numeric argument if there is one, so spc+u 12
spc+j l goes to line 12; otherwise they ask.

In list buffers (menus, managers, help lists) return acts on the line:
open the file, show the buffer, run the command.

Closing a buffer (spc+f k) goes back to the one you were looking at
before it. Leaving one (spc+f q, or q where nothing can be typed: a
document, the file manager, a list) does the same but keeps it, at the
back of the queue. A list that took you somewhere goes to the back by
itself. spc+23 walks back through buffers in the order you last looked
at them, and spc+56 walks forward again.

The display keys 1 to 6, and thumb keys pressed with dots, are free for
your own commands.

In incremental search: typed cells extend the search, spc+s and spc+r
find the next match forward or backward, return accepts (mark left at the
start), spc+z goes back to the start, and spc+q shows the search string.
The left cell shows s or r while searching, and all six dots when the
search fails.

## Source formats and views

Every buffer keeps one canonical text, the one you visit, edit and save,
in a source format (the `source-format` setting):

- `:text`: print text. Shown in braille through the output table.
- `:braille`: Unicode braille. Shown as it is.

The format is chosen from what the file looks like (braille characters,
or `.brf`), unless folder or file settings choose it.

A buffer can be shown in more than one view; spc+b v switches.

| Format | braille view | print view |
| --- | --- | --- |
| `:text` | the text translated (UEB grade 2 by default); typing is contracted | the exact text in computer braille; typing is a character per cell |
| `:braille` | the braille itself; typing inserts cells | print back-translated from the braille, in computer braille; read and search only |

The cursor is always kept in the canonical text, so it stays put when you
switch views, and routing keys work in either. Incremental search
searches what the view shows: in a braille buffer's print view, you
search the print and land on the braille it came from.

New formats are defined in Janet with `formats/define`: a canonical side,
and views that each render a line to cells with maps back to canonical
columns (see `dot/formats.janet`). Markup formats (HTML, Pandoc JSON)
will add a layout step, so one source block can become several lines.

### Braille mode

Braille mode is braille only. The buffer holds braille cells (Unicode
braille), shows them exactly as they are, and takes what you type as
the cells you typed. No translation table has any part in it, so a
contraction stays the cells you brailled. Dots 7 and 8 are typed like
any other dot; spc+7 deletes and spc+8 starts a line. Lines are kept as
they are.

`.brf` files and files of Unicode braille open in it, and a braille copy
made with spc+b t b is in it. `braille-mode` (by name) switches an empty
buffer, or one already in braille, to it; a buffer of print is refused,
since calling print braille would not make it so. It has no print view;
`text-mode` on the same buffer keeps the braille and allows spc+b v.

## Wrapping

How text fills the display is the `wrap` setting (spc+b w switches):

- `:reflow` joins each paragraph (lines up to a blank line), translates
  it as one, and wraps it so every display line is as full as the words
  allow. Print line breaks inside a paragraph don't show. No more long,
  short, long, short.
- `:lines` keeps each line of text on display lines of its own, wrapped
  at word boundaries when it's longer than the display. For code and
  preformatted text, where line breaks matter.
- `:auto` (the default) reflows print and keeps braille's lines. Janet
  and list buffers keep lines.

The outer thumb keys always move by display line. spc+1 and spc+4 move by
display line when reflowing and by line of text when lines are kept.
Very long paragraphs are laid out 24 lines of text at a time, so a book
with no blank lines stays quick.

Some braille runs words together with no space between them: grade 3's
sequencing, or "to" and "by" joined to the next word in older English
braille. Such a run may be split between its words at the end of a
display line, so the line is filled; the next line then starts with the
rest of the run. This works in text you are editing and in documents
being viewed, but not in a braille file, which no longer has the print
to say where its words begin. With the `split-sequences` setting off, a run is only
split when it is longer than the display, and otherwise moves whole to
the next line, which can leave the line before it short.

## Configuration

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
them is reported on the line and in the message log (spc+m messages);
it doesn't stop Dot starting. `--no-init` skips them all.

### Loading an app only when it's used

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

- The commands complete at spc+123456, appear in apropos and the
  reference, and can be bound to keys.
- A `.soup` file opens in soup mode.
- The menu has its entry.

Nothing is loaded until a command is run or one of its files opened.
Then the module loads, once, and the command runs.

Dot's own modules work the same way. Mail and interactive fiction are
lazy simply because `dot/startup.janet` doesn't import them; taking
another module's line out of that file makes it lazy too.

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
Hacking section works there, and what it defines can be used from Janet
buffers afterwards:

```janet
(set-global :status-cells [:modified :time])
(set-for-mode :janet :route-style :expand)
(defcommand hello "Say hello." [ed] (message ed "hello"))
(bind [:key :display1] :hello)
```

The core's names are there bare (`bind`, `message`, `set-global`,
`defcommand`). Everything else is under its module's name and a slash,
the module being the file in `dot/` that defines it:
`buffer/goto`, `files/open-folder`, `document/define-style`,
`places/remember`, `native/louis-translate`. To have a module's names
bare, or under a prefix of your own:

```janet
(use-module "files")          # open-folder, as well as files/open-folder
(use-module "buffer" "b/")    # b/goto
```

Mail and fiction load when first used, so `mail/...` and `fiction/...`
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

## Customise

Customise (spc+m, then customise) shows Dot's settings by group, one per
line as `name: value`, each group as `name: group`. Return (dot 8, spc+8
or spc+e) on a line:

| Setting's type | Return |
| --- | --- |
| group | opens it |
| on or off | toggles |
| one of a few (up to four) | cycles to the next: `salad preference: crisp`, `tired`, `glutinous` |
| one of many | opens a menu, one choice per line |
| some of several | opens a menu: dot 8 ticks a line, spc+8 finishes |
| number, text, table, Janet data | opens an edit field after the colon, starting from the value; spc+45 completes, spc+1 and spc+4 step through earlier answers |

spc+z goes up a group, and from the top leaves Customise, asking
whether to save. spc+i describes the setting on the line. Changes apply
at once to every buffer; the top line saves them to `custom.janet` for
future sessions, and says how many are unsaved.

Settings are found by their group: `defsetting` takes `:group`, and
`defgroup` makes groups, nested with `:parent`:

```janet
(defgroup kitchen "Food." :parent :dot)
(defsetting salad-preference :crisp "How you like your salad."
  :type :choice :choices [:crisp :tired :glutinous] :group :kitchen)
```

A setting's `:type` decides how it is shown and changed: `:boolean`,
`:choice` and `:set` (with `:choices`, a list or a function returning
one), `:number`, `:string`, `:keyword`, `:table` or `:data`.
`:nullable true` allows nil, shown as "none".

### Menus and fields for apps

The same pieces are there for any command:

```janet
(choose ed "dressing" [:oil :vinegar :tahini])          # one of
(choose-many ed "toppings" [:nuts :seeds :croutons])    # some of
(read-field ed "name:" :initial "Ben" :history :names)  # an edit field
```

A menu line can be `{:text "..." :value v :selectable false}`, for
headings and information. In a menu, spc+1 and spc+4 (or the thumb keys)
move, a typed letter jumps to the next line starting with it, return
picks, and spc+z cancels.

## Settings

Dot's variables are settings, declared with a default and a description.
A setting's value for a buffer comes from the first of these that sets
it:

1. the buffer itself
2. its minor modes, in order
3. the file's own settings
4. folder settings, nearest folder first
5. its major mode
6. global
7. the default

| Keys or command | Does |
| --- | --- |
| spc+h v | Describe a setting: value here, where it comes from, default, what it does |
| set-setting | Set one for this buffer (spc+u first: for every buffer) |
| kill-local-setting | Drop this buffer's own value |
| list-settings | All settings with their values here; return describes one |
| reload-file-settings | Read the folder and file settings again |

The toggles (spc+25, spc+b r, d, m) change this buffer only, or every
buffer with spc+u first. Values are typed as Janet data in computer
braille: `:expand`, `5`, `[:modified :time]`, `nil`.

**Folder settings** go in a file called `.dot`, in the folder or any
folder above it:

```janet
{:route-style :expand
 :status-cells [:modified :time]
 :modes {:janet {:output-table "en-us-comp8.ctb"}}}
```

**File settings** go on one of a file's first three lines after `dot:`,
inside whatever comment the format uses, or, for braille and other files
that shouldn't carry them, in a sidecar file named after the file plus
`.dot` (`song.brl.dot`):

```
# dot: {:route-style :park}
<!-- dot: {:mode :janet} -->
```

`:mode` chooses the buffer's major mode. Settings files are read as data
and never run, and only settings declared safe may be set in them;
anything else is ignored and reported when the file opens.

From Janet:

```janet
(setting (current editor) :route-style)
(set-global :status-side :left)
(set-for-mode :janet :route-style :expand)
(defsetting tab-width 4 "Spaces per tab." :type :number :group :display :safe true)
```

## Region display and status cells

The region shows in one of two ways, the `region-style` setting (spc+b m
switches it):

- `:block`: every cell of the region carries steady dots 7-8.
- `:mark`: only the mark's cell carries dots 7-8. It's steady unless
  `mark-blink` is set to a number of half-second ticks, such as 2.

Status cells (spc+b s) sit at one end of the line, with a blank cell
between them and the text: m when the buffer is modified, r when a mark
is set, and the time. The settings are `status-fields` (what spc+b s
turns on), `status-cells` (what shows now) and `status-side`. To add a
field of your own, give it a function returning cells, then name it in
`status-fields`:

```janet
(put status-field-functions :lines (fn [ed] ...))
```

## How things are named

A name says where it lives. What belongs to Dot's core has a plain
name: `next-line`, `cut`, `save`, the `wrap` setting. Everything else
is its module's name, a slash, and a name that doesn't repeat the
module: the commands `mail/compose`, `files/rename`, `fiction/play`,
`document/outline`; the settings `mail/account`, `document/table`,
`places/limit`. The module is the file in `dot/` that defines it, and
the same prefix is what `init.janet` uses for its functions.

- At spc+123456, typing a module's name and completing steps through
  what it offers: `mail/` then spc+45. A slash at the prompt is the UEB
  one, ⠸⠌.
- A module's name on its own runs its `open` command where it has one:
  `mail`, `files`, `customise`.
- In a settings file, `{:mail/account "work" :document/table "g3m.janet"}`.
  A `custom.janet` saved under the old hyphenated names (`mail-account`,
  `document-table`) is still read, and saved again with the new ones.

## Completion

spc+45 completes wherever Dot asks for a name: commands, buffers, files
and folders, table names, and Janet functions. The first press completes
as far as all the matches agree; pressing again cycles through them.
spc+48 and spc+17 step forward and back through the matches for what's
there, with or without spc+45 first. In a Janet buffer, spc+45 completes
the name before the cursor, and straight after it spc+48 and spc+17 step
through the matches.

What keys do at a prompt and in a menu is in keymaps too, so they can
be changed and so they follow your display:

- `prompt-keymap` maps keys to `:cancel` (spc+z), `:delete` (dot 7),
  `:accept` (dot 8), `:complete` (spc+45), `:previous-history` and
  `:next-history` (spc+1, spc+4).
  `(bind (chord "13") :cancel prompt-keymap)` adds a key.
- `menu-keymap` maps keys to `:next`, `:previous`, `:accept`, `:finish`
  and `:cancel`. Whatever keys move by line or pan on your display step
  through a menu as well, with no table needed.

Prompt labels, menus and the time in the status cells are shown in your
`message-table`, and a letter typed to jump in a menu is read with your
`prompt-table`.

Those two keys are in a keymap of their own, `completion-keymap`, that
is in force only at a prompt that completes and straight after
completing a name. The rest of the time spc+17 and spc+48 are free to
bind to anything. To step with other keys:
`(bind (chord "5") :next-completion completion-keymap)`.

A prompt's label ends in a colon. A prompt for a file starts with the
current buffer's folder already typed (your home folder written `~`), so
a name in it is all you add. To go somewhere else, there's no need to
delete it: carry on with a path from the root or from `~`, as in
`~/notes//etc/hosts` or `~/notes/~/letters/a.txt`, and the path starts
again from there. Return on the folder alone opens it in the file
manager. spc+1 and spc+4 step through the files you've given before.

## Changing what keys do

Two commands, run by name (spc+123456) so they can't be pressed by
accident:

- `bind-key-globally` changes what a key does everywhere.
- `bind-key-locally` changes it in the current buffer's mode, and the
  modes built on that one.

Each asks you to press the key on the display. A key can be several
presses: after a prefix such as spc+f, Dot waits for the next, which can
be any control on the display. spc+f f, spc+f spc+f and spc+f thumb-left
are three different keys, and none stands in for another: spc+f s saves,
and spc+f spc+s does nothing unless you bind it. Then it
asks for the command, with completion, naming what the key does now. An
empty answer takes the binding away; locally, that gives the key back
what it does everywhere. spc+z cancels at either step, so spc+z itself
can't be rebound this way.

A local binding after a prefix hides nothing else: bind spc+f s in
Janet mode and the rest of spc+f still works there.

These changes last until Dot quits. To keep one, put it in
`~/.dot.d/init.janet`:

```janet
(bind (chord "156") :end-of-buffer)                        # everywhere
(bind (chord "156") :end-of-buffer (mode-keymaps :janet))  # in Janet mode
(bind (letter "1346") :writing/count-words (global-keymap (chord "124")))   # spc+f x
```

## Modes

A buffer has one major mode (text, program, Janet, list) and any number
of minor modes. Modes are defined in Janet:

```janet
(defmode salad "Salad notes."
  :parent :text                 # inherits its keys and settings
  :files [".salad"]             # files that open in it
  :title "Salad"                # its name in spc+i
  :bindings {(chord "1256") :end-of-buffer}
  :settings {:route-style :expand}
  :info (fn [ed buf] "3 leaves"))   # added to spc+i

(defminor croutons "Crunchy." :title "crunchy" :settings {:status-side :left})
```

Each defines a command: `salad-mode` switches the buffer to it,
`croutons-mode` switches the minor mode on and off. Changing major mode
clears the buffer's own setting values (except permanent ones, such as
its source format) and its minor modes, then runs the hooks of the
mode's ancestors and the mode, oldest first. spc+h m describes the
modes and lists the keys the major mode adds.

Hooks are lists of functions: `(add-hook :salad-mode (fn [ed buf] ...))`.
Dot runs `:<mode>-mode`, `:after-major-mode`, `:<minor>-mode` (with
on or off), `:after-visit`, `:before-save`, `:after-save`,
`:leave-buffer` (a buffer stopped being the one showing, was closed, or
Dot is quitting) and `:setting-declared`. `dot/hooks.janet` lists them
with their arguments, and the top of `dot/buffer.janet` lists every
field a buffer may carry and which of them a mode or app may set.

| Mode | Parent | For |
| --- | --- | --- |
| text | | prose and notes; paragraphs reflow |
| braille | text | braille and nothing else: cells in, cells out, no translation table |
| program | text | source code, build files, scripts, configuration: lines kept, computer braille |
| Janet | program | `.janet` and `.jdn` files |
| list | text | menus, file and buffer lists, help |
| files | list | the file manager |
| archive | list | the inside of a tar archive |
| fiction | text | interactive fiction stories |
| document | text | documents shown as braille |

### Which mode a file opens in

When Dot opens a file it picks the mode by, in order:

1. The file's own setting: a `dot: {:mode :janet}` line in its first
   three lines, or a `<file>.dot` beside it.
2. The nearest folder's `.dot` mapping names to modes:
   `{:file-modes {"*.log" :list "notes-*" :text}}`.
3. A `#!` line: the mode that claims its interpreter
   (`#!/usr/bin/env janet` opens in Janet mode), or program mode for any
   other script, even if the name says otherwise.
4. What the file starts with, for modes with `:content`.
5. Its name, in the `auto-modes` table: file name pattern to mode.
   The patterns are globs: `".janet"` is short for `"*.janet"`, and `*`,
   `?` work as usual. A whole name ("Makefile") beats a pattern, and a
   longer pattern beats a shorter one.
6. Otherwise text mode.

`auto-modes` is the one place file names are tied to modes. A mode's
`:files` puts its patterns there, and `init.janet` can put more:

```janet
(put auto-modes ".log" :list)
(put auto-modes "TODO" :markdown)
```

A mode with `:open` (a function of the editor and the path) isn't for
text read into a buffer: files `auto-modes` gives it are shown by that
function instead. That is how documents (`.docx`, `.epub`, `.pdf`),
tar archives and stories open.

Program mode claims the names where every line and character matters:
`Makefile`, `*.mk`, `Dockerfile`, source files (`.c`, `.py`, `.sh`, `.rs`
and so on), and configuration and data (`.json`, `.toml`, `.yaml`,
`.ini`, `.csv`, `.html` and the like). A file in the wrong mode can be
switched by name: `program-mode` or `text-mode`.

Markdown mode (`markdown-mode`) claims `.md` and `.markdown` files. It is
text mode, contracted braille and all, except that every line stays a
line of its own, so list items, table rows and code keep their shape
instead of being run together as a paragraph. spc+35 and spc+26 move to
the next and previous heading. `document/view` shows the finished document.

`:interpreters ["janet"]` and `:content ["<!doctype html" (fn [text] ...)]`
go in `defmode` beside `:files`. A mode defined later (in init.janet,
say) takes over a pattern an earlier one claimed.

A mode's own translation tables and what it knows of its text's
structure go in `defmode` too:
`:tables {:in "..." :out "..." :isearch "..."}` and `:syntax {...}`
(indenting, brackets, headings; `dot/modes.janet` lists the entries). A
mode without tables uses its parent's.

## File manager

spc+f m f, or file manager on the spc+m menu, lists the current
buffer's folder (or its file's folder), one entry a line:

```
../
notes/, 12 entries
budget.txt, 3 k, today 14:02
letter.brf, 812 bytes, 3 nov
old.txt, 2 k, 14 may 2025
```

Folders come first. Marked entries start with `* `. Typed letters act;
there's nothing to type into, so they need no space.

| Key | Action |
| --- | --- |
| return | Open the file (in the mode its name chooses), or go into the folder |
| c | Copy to a folder or a new name (completes on spc+45) |
| m | Move |
| r | Rename |
| d | Delete: moves to the trash, after asking |
| n | New folder |
| x | Mark or unmark, and move to the next entry |
| u | Unmark all |
| s | Sort by name, size (largest first) or date (newest first), in turn |
| h | Show or hide hidden files |
| g | List again |
| z | Compress or decompress (below) |
| spc+s | Find a name |
| spc+i | Where you are: folder, counts, marked, sort |

c, m and d act on the marked entries, or else the one under the
cursor. Copying or moving onto an existing name asks first. Going up
with `../` puts the cursor on the folder you came from.

The trash is `~/.dot.d/trash`. `files/restore-from-trash` (run by name, spc+123456) lists what's
in it, with where it came from; return puts one back.
`files/empty-trash` deletes it all, after you type yes.

### Archives and compressed files

z is one command for both directions. On a `.zip`, `.gz`, `.bz2`, `.xz`
or tar archive (`.tar`, `.tar.gz`, `.tgz`, `.tar.bz2`, `.tar.xz`) it
unpacks here; on anything else, or the marked entries, it packs.

Unpacking never replaces anything: if what would appear is already
there, it says so and stops. An archive holding one thing puts it in
this folder; one holding several gets a folder of its own, named after
the archive. `notes.txt.gz` becomes `notes.txt` beside it. An archive
whose contents would land outside the folder is refused. The packed
file is kept.

Packing makes a `.zip` by default: `notes.txt` becomes `notes.zip`, a
folder `notes` becomes `notes.zip`, and several marked entries ask for a
name. The `archives/format` setting chooses gz, bz2 or xz instead, where
one file becomes `notes.txt.gz` and a folder or several entries become
a `.tar.gz`. The originals are kept.

Return on a tar archive looks inside it, like a folder: return goes
into a folder or opens a file as a copy to read, `../` goes up and, at
the top, back to the file manager; z unpacks the whole archive; spc+i
says where you are in it.

This uses `tar`, `zip`, `unzip`, `gzip`, `bzip2` and `xz` from your
system.

Settings, in the files group of Customise: `files/fields` (size, date),
`files/sort`, `files/hidden` and `archives/format`. Like any setting they can be set for a
folder in its `.dot`.

## Mail

Your mail lives on this computer, in a store kept in step with your mail
server whenever there's a connection. Reading, searching, filing,
deleting and writing all work without one: what you did is passed on at
the next sync, and what you wrote leaves then. A sync cut off part-way
is picked up by the next.

Two programs do the work: [Neverest](https://github.com/pimalaya/neverest)
syncs the store, [Himalaya](https://github.com/pimalaya/himalaya) reads
and changes it. Neverest has no released version yet, so both are built
from source, at the exact versions Dot was written against:

```
make mail       # needs Rust 1.89 or later; ten minutes or more each
```

### Setting up

Each program has a file in `~/.dot.d/mail`. For Gmail, turn on 2-step
verification and make an app password (Google account, Security, App
passwords); your ordinary password won't work. This Gmail example has
not been tried against Gmail itself yet, only the general shape against
a test server.

`~/.dot.d/mail/neverest.toml`:

```toml
[accounts.gmail]
imap.server = "imaps://imap.gmail.com:993"
imap.sasl.plain.username = "you@gmail.com"
imap.sasl.plain.password.command = ["security", "find-generic-password", "-s", "dot-mail", "-w"]
imap.collection.filter.exclude = ["[Gmail]/All Mail", "[Gmail]/Important", "[Gmail]/Starred"]
imap.collection.create = true
imap.collection.delete = false
imap.item.create = true
imap.item.delete = true
item.filter.since = "1y"                  # only the last year's mail
store.root = "~/.dot.d/mail/store"        # where the mail is kept

smtp.server = "smtps://smtp.gmail.com:465"
smtp.sasl.plain.username = "you@gmail.com"
smtp.sasl.plain.password.command = ["security", "find-generic-password", "-s", "dot-mail", "-w"]
```

`~/.dot.d/mail/himalaya.toml`:

```toml
[accounts.gmail]
email = "you@gmail.com"
display-name = "Your Name"
pimdir.root = "~/.dot.d/mail/store"       # the same place as above
pimdir.account = "gmail"
mailbox.alias.trash = "gmail/imap/[Gmail]/Trash"
mailbox.alias.sent = "gmail/imap/[Gmail]/Sent Mail"
```

The password command above reads the macOS keychain; store the app
password there once with `security add-generic-password -s dot-mail -a
you@gmail.com -w`. Elsewhere use `pass` or the like. `password.raw =
"..."` in place of `password.command` also works, but leaves the
password readable in the file.

Then open mail. The first time, Dot sets the store up and fetches your
mail, and opens it when it has come. `neverest -c
~/.dot.d/mail/neverest.toml check` tests the connection by hand.

### Using it

spc+f m m, or mail on the spc+m menu. The list is a mailbox, newest
first: who, the subject, when. Unread messages start with `* `, flagged
ones with `! `.

| Key | In the list | 
| --- | --- |
| return | Read the message ("more", at the end, fetches older ones) |
| c | Write a new message |
| r / a / f | Reply / reply to everyone / forward |
| d | Delete: move to the trash |
| m | Move to another mailbox |
| b | Show another mailbox |
| u / t | Mark unread or read / flag or unflag |
| / | Find messages by words in them, their subject or their people |
| g | List the mailbox again (leaving a search) |
| s | Sync now |
| spc+i | The mailbox, how many unread, when it last synced, how many are waiting to go |

A message opens on its words, with From, To, Date, Subject and any
attachments on the lines above. A message written as a web page is
shown as text. The same letters act on it, and:

| Key | In a message |
| --- | --- |
| n / p | Read the next / previous message |
| v | Save its attachments, in `~/Downloads` (`mail/attachments-folder`) |
| q | Back to the list |

A message you're writing is an ordinary buffer: `To:`, `Cc:` and
`Subject:` lines (add `Bcc:` if you want one), a blank line, then your
words. Several addresses are separated by commas. A reply comes with
the message quoted, the cursor above it, and a `Source:` line that ties
it to the message it answers; leave that line as it is.

| Keys | Writing |
| --- | --- |
| spc+t | Send. It asks first, then queues the message; it leaves at the next sync |
| spc+345 | Attach a file (it adds an `Attach:` line; delete the line to take it off) |
| spc+f s | Save as a draft, in `~/.dot.d/mail/drafts`; open it from there to carry on |

Mail syncs when you open it, every ten minutes after that
(`mail/sync-minutes`; 0 for never), after you send, and on s. A sync
tells you only when there's news: "mail: 2 new, 1 sent". Without a
connection it says so and keeps what's waiting.

Not yet: setting up from inside Dot, several accounts at once, links in
web-page messages, threads, address completion, signatures.

## Shell commands

Both kinds run with your shell (`$SHELL`, or `sh`) in the folder of the
current buffer: its file's folder, or the folder the file manager is
showing. They have nothing to read from, so a command that waits for
typing gets end of input. Output and errors come together, without
colour codes.

**spc+sh** runs a command and waits. The display says "running" until
it's done; spc+z stops it, along with anything it started. Then:

- one line of output shows as a message, in computer braille;
- more goes to `*Shell Output*`, which is shown (q leaves it);
- no output says "done";
- a failure adds the exit code;
- with spc+u first, the output is inserted at the cursor.

**spc+and** runs a command in the background and leaves you where you
are. Its output goes to `*Async Shell Output*`, which stays at the back
of the queue until you ask for it with spc+123467. Each command's output
starts with a line `$ ` and the command. A message says when it's done,
with the exit code if it failed. In that buffer, k stops the commands
still running; closing the buffer stops them too.

The prompts keep a history (spc+1, spc+4) and complete file names
(spc+45).

## Places, bookmarks and recent files

Dot remembers where you were in every file. When you leave a file's
buffer, by switching away, closing it or quitting, the cursor's place is
saved, and the file opens there next time. That goes for documents in
the viewer as much as files you edit; a long document goes to your place
as soon as that part has loaded. If a document is shown with different
styles, so that its lines have changed, you land the same way through.

| Keys | Action |
| --- | --- |
| spc+j a | Bookmark this line |
| spc+j b | This file's bookmarks, each shown as its line (in braille, for a document); return goes to one, d removes it |
| spc+f r | Recent files, newest first: name, how far through, when. Return opens one where you left it. Also "recent files" on the spc+m menu |

It's all kept in `~/.dot.d/places.jdn`, as data. `places/remember`
turns it off; `places/limit` (300) is how many files are remembered.
Bookmarks in a file you go on editing stay on their line numbers, not
with their text.

## Writing tools

| Keys | Action |
| --- | --- |
| spc+f w | Count words, characters and lines: in the region if there's a mark, else the buffer |
| spc+ch (spc+16) | Check spelling from the cursor to the end |
| spc+f g | Find text in the files of this buffer's folder and the folders inside it; return on a line opens the file there |
| spc+f e | Export this buffer to another format |

**Spelling** uses aspell (`brew install aspell`) or hunspell; the
`writing/spell-program` and `writing/spell-language` settings (aspell, en_AU) choose. At
each word the checker doesn't know, a menu opens on its suggestions,
followed by skip, skip everywhere, add to dictionary and type a
correction. The line above the suggestions gives the word and the text
around it. spc+z stops. Print buffers only.

**Export** runs pandoc the other way. The name you give decides the
format: `.docx` (offered by default), `.odt`, `.html`, `.epub`, `.rtf`
and the rest of what pandoc writes; PDF needs a LaTeX installation.
Markdown, HTML, Org, LaTeX and reStructuredText files are read as what
they are. Anything else is plain text: each paragraph (lines up to a
blank line, or every line where lines are kept) becomes a paragraph,
and asterisks and the like are left as they are. Braille buffers aren't
exported; they save as they are, `.brf` for braille ASCII.

## Viewing documents

`document/view` (run by name, spc+123456) shows a document as braille to
read: Word, EPUB, HTML, Markdown, OpenDocument, RTF and whatever else
[pandoc](https://pandoc.org) reads. Pandoc must be installed (`brew
install pandoc`). `.docx`, `.odt`, `.epub`, `.rtf`, `.fb2` and `.pdf` files open
this way from the file manager and spc+f o too.

PDFs open too, through poppler (`brew install poppler`). A tagged PDF,
one made with accessibility in mind, as Word and LibreOffice can
export, carries its structure, and Dot reads it (`pdfinfo
-struct-text`): headings, paragraphs, lists and tables work as in any
other document, though emphasis and link targets don't come through. An
untagged PDF, or one whose tags hold less than half its text, is shown
as plain paragraphs from `pdftotext`.

The result is a read-only braille buffer, translated once when it's
shown. The table is the `document/table` setting if you've set it, else
your output table (`output-table`), else text mode's own. t in a
document shows it with another table, for that document; with spc+u
first, for every document from then on. A janet-braille table (a name
ending `.janet`) works, but italics, bold and uncontracted code aren't
marked with it yet: emphasis is only passed to liblouis. A long book appears at once
and fills in behind you; spc+i says how far it has got.

| Keys | Action |
| --- | --- |
| spc+35 / spc+26 | Next / previous heading |
| return, or f | Fold the section you're in: folded, then its sub-headings only, then all of it |
| c | Fold the whole document: top headings only, then every heading, then everything |
| u | Up to the heading this section is under |
| o | The outline: every heading, in the document's braille; return goes to one |
| l | The links; return goes to one |
| t | Show it with another translation table (spc+b t o does the same here); empty for the usual one |
| g | Show it again from its file, as the settings are now |
| routing | On a link: where it goes, or go there if it's inside the document. On a note's number: read the note |
| spc+i | The heading you're under, which of how many, and what this line is |
| spc+f a | Save as Unicode braille (`.brf` for braille ASCII); the buffer becomes that file, editable |

Folding works as Org's does. A heading's section runs to the next
heading of its level or higher; folding hides lines and changes
nothing. A heading with something folded away under it ends in ⠲⠲⠲
(the `:folded` style's `:after`, to change with `document/define-style`), and
spc+i says how many lines are out of sight. spc+35 and spc+26 move
among the headings on show. The outline, the links, links inside the
document and bookmarks still reach everything, and unfold what they
need to get there; your place and bookmarks are kept in the document's
own lines, so they hold however it's folded. Saving saves the whole
document. Search only finds what's on show, and a document can't be
folded until it has finished loading.

How elements look by default. Everything starts in cell 1:

| Element | Shown as |
| --- | --- |
| Paragraph | One line, wrapped at words; a blank line between blocks |
| Heading, levels 1 to 3 | A line of its own, a blank line before, its text straight after |
| Heading, level 4 and deeper | Runs into its text after two blank cells |
| Bullet list | ⠸⠲ before each item; a list inside a list is indented 2 cells |
| Numbered list | The number as written (1. a. iv.) |
| Quotation | Indented 2 cells |
| Code block | Lines kept, computer braille |
| Italic, bold, underline | UEB indicators |
| Inline code, maths | Uncontracted (maths as its TeX) |
| Link | Its text; the routing key says where it goes |
| Picture | Its description between transcriber's note indicators |
| Note | ⠰⠔ and its number in the text; the notes themselves at the end |
| Table | A row a line, cells separated by ⠸ |
| Rule | ⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒ |

### Changing how elements look

The common choices are settings, in the documents group of Customise:

| Setting | Choices |
| --- | --- |
| `document/paragraphs` | `blank-line`, `indent` (two cells, no blank line), `plain` |
| `document/run-in-headings` | The level from which headings run in (4); 7 for none |
| `document/emphasis` | Indicators on or off |
| `document/tables` | `rows`, or `cells`: a cell a line, after its column's heading |
| `document/table` | The translation table, if not your output table |
| `document/styles` | Your own changes, as data (below) |

Every element has a style, a struct of fields: `:gap` (blank lines
before), `:indent`, `:prefix`, `:before` and `:after` (around inline
elements), `:typeform` (liblouis emphasis), `:separator`, `:layout`,
`:text`. Text in a style is translated like the document unless it is
already braille. The elements are `:paragraph`, `:heading-1` to
`:heading-6`, `:title`, `:list`, `:bullet-item`, `:numbered-item`,
`:quote`, `:code-block`, `:line-block`, `:rule`, `:table`,
`:definition-term`, `:definition`, `:figure`, `:notes`, `:emphasis`,
`:strong`, `:underline`, `:code`, `:math`, `:link`, `:image`, `:note-ref`.

As data, in Customise, a folder's `.dot`, or anywhere a setting goes:

```janet
{:document/styles {:heading-1 {:prefix "⠿⠀"} :quote {:indent 0 :prefix "⠦⠀"}}}
```

From Janet, in init.janet (the viewer's functions are there as `document/...`):

```janet
(document/define-style :link {:before "⠸⠣" :after "⠸⠜"})      # mark links

# Anything a style can't say: replace how an element is rendered.
(document/define-renderer "HorizontalRule"
  (fn [ctx c] (document/emit ctx (document/braille ctx "* * *") {:kind :rule})))
```

A renderer gets the rendering context and the element's pandoc content;
`document/emit` adds a line, `document/gap` asks for blank lines, `document/inline-cells`
turns inline content into braille, `document/render-blocks` renders nested
blocks. The built-in renderers in `dot/document.janet` are the examples.

Not yet: maths as braille, table cells that span, superscripts and
subscripts (shown as plain text), structure in untagged PDFs.

## Interactive fiction

Dot plays Z-machine stories (`.z3`, `.z5`, `.z8`, `.zblorb`...) and Glulx
stories (`.ulx`, `.gblorb`...) with real interpreters: bocfel and glulxe,
built with RemGlk so they talk to Dot in JSON instead of drawing a
screen. Build them once:

```
make interpreters
```

That fetches RemGlk, glulxe and bocfel from GitHub and builds them into
`build/bin` (a C and a C++17 compiler are needed: Xcode's command line
tools on a Mac, build-essential on a Pi). Dot also looks in `~/.dot.d/bin`
and on your PATH, and the `fiction/interpreters` setting can name others.

To play, open a story from the file manager or with spc+f o, or choose
games on the spc+m menu: it lists the stories in `~/.dot.d/games` (the
`fiction/folder` setting), the ones you're part way through first.

The story is a buffer you read with every usual key. Each paragraph is a
line, wrapped at words. After each command the cursor goes to the start
of the reply. Type your command (contracted is fine) and press return;
typing anywhere goes to the command line at the end, and anything you
type while the story is still thinking is kept.

| Keys | Action |
| --- | --- |
| return | Send the command |
| spc+1 / spc+4 | On the command line: earlier / later commands. Elsewhere: lines |
| spc+26 / spc+35 | Back / forward a reply |
| spc+t | The start of the last reply |
| spc+i | The status line (room, score, moves) and what the story is waiting for |
| spc+w | The story's other windows: quotations, boxes, menus |
| spc+n | Send a key you can't type: up, down, escape, function keys |
| routing | On a link, follow it; elsewhere, move the cursor |

When the story wants a single key ("press any key"), typing a letter,
space, return (dot 8) or backspace (dot 7) sends it. A quotation or box
the story shows appears as a message (the `fiction/show-windows` setting
can turn that off); spc+w shows it again.

Saving and restoring ask for a file name, starting in
`~/.dot.d/games/saves/<story>/`. Stories are also saved every turn, so
closing one (or Dot) and opening it again carries on where you were.
`fiction/restart` starts from the beginning; `quit` in the story ends it.

To see everything Dot and an interpreter say to each other, start Dot
with `DOT_FICTION_LOG=/tmp/fiction.log`.

Not yet: text styles (emphasis isn't shown), pictures and sound (ignored),
timed input is supported but untested with a real game.

## Janet mode

For reading and writing Janet, Dot's own source included:

| Keys | Action |
| --- | --- |
| spc+k / spc+46 | Previous / next top-level form (a definition) |
| spc+26 / spc+35 | Back / forward a form |
| spc+236 | Up to the start of the form holding the cursor |
| spc+e | Evaluate the form before the cursor, insert the result |
| spc+2356 | Evaluate it, show the result |
| spc+45 | Complete the name before the cursor |
| spc+h f | Describe a function, starting from the name under the cursor |

Three keys for brackets and lines work in any print buffer, and know
Janet's structure here:

- **spc+357** joins this line to the one before. The line break and the
  blanks around it become one space, or none after an opening bracket or
  before a closing one. With spc+u first, it joins the next line to this
  one.
- **spc+12356** inserts `()` with the cursor between. With a number, it
  wraps that many expressions after the cursor (words, in text). It adds
  a space where the brackets would otherwise run into a word.
- **spc+23456** moves past the bracket closing the form you're in. If
  that bracket was alone on a line it is brought up to the text before
  it (never into a comment). Then it starts a new line, indented.

Indentation follows `janet-format`: two cells in for control forms such
as `defn`, `let` and `when`, under the first argument for calls, and
under the first element in square and curly brackets. `indent-line`
(by name) indents the current line. In other modes a new line starts
under the one above.

spc+i adds the definition holding the cursor and how deeply nested it
is: "Janet, in defn render-buffer, depth 3". Strings, long strings and
comments are skipped when moving by form, so a bracket inside them never
misleads it.

## Translation engines

Dot translates with liblouis, and with janet-braille when it's
installed. Which one runs is decided by the table's name: a name ending
in `.janet` is a janet-braille table, anything else is liblouis's. Set
it like any table, per buffer, mode, folder or file:

```janet
{:output-table "g3m.janet"}            # in a .dot file
```

or spc+b t o, completing with spc+45. Names are looked for as given,
then in Dot's tables folder (`~/.dot.d/tables`), then among the
tables installed with janet-braille.

To install janet-braille, in its folder:

```
jpm install
```

Without it, Dot works as before with liblouis; only `.janet` tables
report that janet-braille isn't installed.

With either engine, the expand routing style shows the word under the
cursor uncontracted. liblouis's own mode for this gives computer braille,
so Dot translates that word again without contractions and splices it in.

Reflowed paragraphs are translated a sentence at a time, so an edit
retranslates only its sentence: about 7 ms with janet-braille's UEB,
15 ms with G3M. Sentences split only after a word ending in lower case,
so capitals passages stay whole; the output is the same as translating
whole paragraphs.

Adding rules from Dot (spc+b t a) is liblouis's: janet-braille tables
are Janet, and their rules go in the table file.

## Translation rules

spc+b t a adds a liblouis rule, typed in computer braille, to the current
mode's output or input table, e.g. `word knowledge 1-2-3`. It takes
effect at once. If liblouis rejects it, you get liblouis's reason and the
table carries on as before.

Rules live in `~/.dot.d/tables` (or `$DOT_HOME/tables`):

- `text-out.new.cti`: rules added since the last save (spc+b t r saves,
  spc+b t d discards).
- `text-out.cti`: saved rules.
- `text-out.ctb`: a merged table (spc+b t j): the saved rules followed by
  a full copy of the mode's base table, with every table it includes
  copied in, so it stands alone. Once it exists it becomes the mode's
  base, and new rules fork it again.

Both rule files come before the base table in the table list, so they
override it: in liblouis the first rule for a string wins. Newer rules
go before older ones.

## Hacking

Open the Janet buffer (spc+m, then janet), type a form, and evaluate it
with spc+2356:

```janet
(defcommand hello "Say hi." [ed] (message ed "hi"))
(bind [:key :display1] :hello)
(bind (chord "12356") :hello)        # spc+of
(put (global-keymap (chord "245")) (letter "125") :hello)  # spc+j h
```

Commands declare the arguments they need. Run from a key or by name,
Dot asks for each (with completion where it applies); called from code,
you pass them:

```janet
(defcommand jump-to-line "Go to a line." [ed (l :number "line")]
  (b/goto (current ed) [(dec l) 0]))

(call-command editor :jump-to-line 12)   # no prompt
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
(defcommand greet "Greet someone." [ed]
  (def name (read-string ed "name"))
  (when (y-or-n? ed (string "greet " name "?"))
    (message ed (string "hello " name))))
```

While a prompt waits, other command keys still work: the command runs,
and the prompt carries on afterwards. A command that prompts too gives a
prompt within a prompt; spc+z backs out one level.

`read-string` takes an optional table (`(ed :code-table)` for computer
braille) and an optional completer, a function from the text so far to
candidates: `(read-string ed "colour" nil (fn [_] ["red" "green"]))`.
`command-completer`, `buffer-completer`, `file-completer`,
`table-completer` and `symbol-completer` are ready made. `read-number` uses the numeric argument if given.
`yes-or-no?` wants the whole word. spc+z cancels any prompt.

Running a command by name that also has a key ends with a reminder of
the key, as Emacs does.

Other conventions:

- `(defcommand name "doc" :repeat [ed] ...)` repeats with spc+u.
- `(prefix-keymap "name" "dots" binding ...)` makes a prefix; bindings can
  be further prefixes.
- `(list-buffer ed name items line-of activate)` shows a menu.
- `(register-application "name" :command)` adds to spc+m.
- Minor modes are keymaps in `minor-mode-keymaps`, named in a buffer's
  `:minor-modes`, searched before the major mode.
- Messages stay up for `message-timeout` seconds (a setting), or until a
  key if that is nil. spc+m messages shows the log.

## Reference

`doc/reference.md` lists every command (with its keys), setting, mode
and the functions, macros and tables code can use, each with the
description from its source. `make reference` writes it again, and the
tests fail if it's out of date. The command `dot-reference` opens it in
the viewer: c folds it to its sections, return opens the one you're on,
o lists every entry, and searching that list finds a name. It ends with
the names that have no description yet.

## Layout

| Path | Contents |
| --- | --- |
| `native/dotnative.c` | BRLAPI, liblouis and UTF-8 shim |
| `dot/keys.janet` | Which key is which on a display; key tables; chord assembly |
| `dot/display.janet` | BRLAPI, terminal and test displays |
| `dot/buffer.janet` | Buffers, editing, motion, search, files |
| `dot/render.janet` | Translation cache, line breaking, cursor, routing |
| `dot/tables.janet` | Per-mode tables and user translation rules |
| `dot/settings.janet` | Settings and their global, mode, folder, file and buffer values |
| `dot/formats.janet` | Source formats and their views |
| `dot/session.janet` | The editor's state, the command registry, keymaps |
| `dot/prompts.janet` | Prompts, completion, menus |
| `dot/editor.janet` | Command fibers, arguments, the event loop |
| `dot/editing.janet` | Moving, typing, lines and brackets, mark and copy ring, search |
| `dot/evaluation.janet` | Evaluating Janet; the environment of init.janet |
| `dot/visiting.janet` | Completers, list buffers, files, running programs, the menu |
| `dot/help.janet` | Commands by name, describing things, rebinding keys |
| `dot/commands.janet` | Gathers the core; translation commands, default bindings, the basic modes |
| `dot/hooks.janet` | Hooks, and the table Dot's lower modules reach its higher ones through |
| `dot/modes.janet` | Defining modes and minor modes; the mode line; lazy modules |
| `dot/janet.janet` | Janet mode |
| `dot/files.janet` | The file manager and the trash |
| `dot/archives.janet` | Packing, unpacking and looking inside tar archives |
| `dot/document.janet` | Viewing documents through pandoc; element styles |
| `dot/places.janet` | Remembered places, bookmarks, recent files |
| `dot/writing.janet` | Word count, spelling, search across files, export |
| `dot/shell.janet` | Shell commands, waited for and in the background |
| `dot/mail.janet` | Mail, through Himalaya and Neverest |
| `tools/build-mail.sh` | Builds Himalaya and Neverest at pinned versions |
| `test/mail/` | A test mail server's helpers |
| `dot/fiction.janet` | Interactive fiction |
| `dot/json.janet` | JSON through spork, plus splitting a stream into values |
| `dot/paths.janet` | The few path helpers spork/path lacks |
| `tools/build-interpreters.sh` | Builds glulxe and bocfel with RemGlk |
| `test/stories/` | A small test story (Inform 6 source, Z-machine and Glulx) |
| `dot/startup.janet` | What loads at startup; anything else in `dot/` is lazy |
| `dot/indexer.janet` | Run in a Janet of its own to say what lazy modules provide |
| `dot/config.janet` | `~/.dot.d`: custom.janet, apps, init.janet |
| `dot/customise.janet` | Customise |
| `tools/reference.janet` | Writes `doc/reference.md` |
| `dot.janet` | Command-line entry point |
| `keylog.janet` | Show raw key events from the display |

## If the display stops responding

If BRLTTY loses the display, Dot keeps running and reconnects when BRLTTY
is back, showing "display reconnected".

The BI40 seems to stop responding after a few idle minutes. One likely
cause: the display's own power saving. BRLTTY's HumanWare driver handles
the display's "powering off" message, but never sends the "keep awake"
message the protocol has. To check, run BRLTTY with driver logging:

```
sudo brltty -n -b hw -d usb: -x no -l debug,brldrv -L /tmp/brltty.log
```

and look for "powering off" in the log after the display goes quiet. If
it's there, turning off the BI40's sleep or power-off timer (in its own
settings) should help, and it's worth reporting to BRLTTY.

## Tested and not yet tested

Tested here:

- liblouis translation, positions and routing.
- The editing model, driven through key events.
- An end-to-end write through a real headless BRLTTY, using its TTY driver
  on a pseudo-terminal, and reconnection after BRLTTY is restarted.
- The network REPL against a running Dot.

Not yet tested on hardware:

- Bluetooth.
- Asking BRLTTY for a display's key names. No display was connected
  here, so only the case where BRLTTY has none to give was run; the
  rest is tested against the names in BRLTTY's source for the
  Brailliant and the HIMS eMotion. `janet keylog.janet` shows what a
  real display reports.
- Thumb keys pressed together with dots on the BI40 (keylog.janet shows
  whether they arrive together).

## Known gaps

- Key input is polled every 20 ms; it could use the BRLAPI file descriptor.
- No narrowing, no status cells outside isearch.
- Completion matches from the start of a name only.
- No tutorial or user guide yet (spc+h t and spc+h u in your notes).
- Inserting a braille file into a print buffer (or the reverse) needs a
  translate step first.
- Contracted composition commits on space and return, not on punctuation.
