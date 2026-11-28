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
- A document viewer: Word, EPUB, HTML and more as braille, through pandoc.
- Mail that works offline, through Himalaya and Neverest.
- Translation: copy a buffer into braille or back to print, set tables per
  buffer, and add liblouis rules to a mode's tables from Dot.
- A Janet interaction mode and an optional network REPL (`--repl PORT`).
- Reconnection when BRLTTY loses the display and comes back.
- Apps kept apart from Dot, each in a repository of its own, loading when
  first used: interactive fiction (dot-intfiction) and Inform 7
  (dot-inform). See "Loading an app only when it's used" in
  `doc/hacking.md`.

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

`make install`, with no sudo, puts Dot in your Dot folder, `~/.dot.d`:

| Path | Holds |
| --- | --- |
| `~/.dot.d/bin/dot` | The command: `dot [options] [file ...]`; and any mail programs you built with `make mail` |
| `~/.dot.d/janet` | Dot's Janet source and documents |
| `~/.dot.d/lib` | The native shim |

Put `~/.dot.d/bin` on your PATH once, for example with this line in
`~/.profile`:

```
PATH="$HOME/.dot.d/bin:$PATH"
```

Run `make install` again after pulling to update; `make uninstall`
removes what it put there. Installing writes only those three places
and never your own files (init.janet, custom.janet, your apps, games
and conversations). `DOT_HOME=... make install` installs for another
Dot folder.

What else Dot uses installs into the same folder, also without sudo:

| From | `make install` puts |
| --- | --- |
| janet-braille | the library, its tables and word lists in `~/.dot.d/janet`, and the `braille` command in `~/.dot.d/bin` |
| g3m | the G3M liblouis tables in `~/.dot.d/tables` |
| dot-intfiction, dot-inform | the app in `~/.dot.d/autoload`, and their programs in `~/.dot.d/bin` |

Dot looks in `~/.dot.d/janet` for Janet modules before Janet's own, and
has liblouis look in `~/.dot.d/tables` before its own tables. Janet,
jpm, spork, liblouis, BRLTTY and pandoc stay installed for everyone, as
the system's packages or with sudo.

Dot used to install under `/usr/local`. If you installed it that way,
`sudo make uninstall-system` removes that copy, so the `dot` you run is
the one in `~/.dot.d/bin`.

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

## Documentation

| File | What it is |
| --- | --- |
| `doc/manual.md` | Using Dot: keys, settings, files, mail, documents, stories and the rest. In Dot: spc+h d d |
| `doc/hacking.md` | Writing `init.janet`, apps and modes |
| `doc/reference.md` | Every command, setting, mode and function, written out from the source. In Dot: `dot-reference` |
| `doc/janet-reference.md` | The Janet guide from janet-lang.org, then every core function, from Janet's own documentation (`make janet-reference`). In Dot: spc+h d j |
| `COPYING` | The GNU General Public License, version 3. In Dot: spc+h d l |
| `doc/renames.md` | Names that changed in November 2026 |
| `doc/audit.md` | A review of the code, and what was done about it |

All are Markdown, written to be read in Dot's own viewer, which folds
them by heading.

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
| `dot/claude.janet` | Talking with a Claude Code agent |
| `test/claude/` | A stand-in for Claude Code, for the tests |
| `dot/mail.janet` | Mail, through Himalaya and Neverest |
| `tools/build-mail.sh` | Builds Himalaya and Neverest at pinned versions |
| `test/mail/` | A test mail server's helpers |
| `dot/json.janet` | JSON through spork, plus splitting a stream into values |
| `dot/paths.janet` | The few path helpers spork/path lacks |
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

## Licence

Dot is free software: you can redistribute it and/or modify it under
the terms of the GNU General Public License as published by the Free
Software Foundation, either version 3 of the License, or (at your
option) any later version. It is distributed in the hope that it will
be useful, but WITHOUT ANY WARRANTY; without even the implied warranty
of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See `COPYING`
for the full text.

`doc/janet-reference.md` includes the Janet guide from janet-lang.org,
copyright Calvin Rose and contributors, under the MIT licence.
