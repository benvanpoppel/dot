---
title: Dot code audit, November 2026
---

An audit of the Dot source at commit 470c16b: about 9,900 lines of Janet
in `dot/`, 700 of C, and a 2,900-line test file. It looks at naming,
the API an app or `init.janet` sees, internal conventions, and
duplication and inefficiency. Nothing was changed while auditing.

Findings are numbered so they can be referred to. Each says what was
found, where, and what I'd do. The last section puts them in an order
to work through.

# Done since

Up to commit "Rename functions and definers by module", in the order
of section 8:

- **Step 1, hazards** (5.1, 5.2, 5.3): done. The file `openers` table
  is gone altogether; modes' `:open` serves.
- **Step 2, the public surface** (2.4): about fifty helpers made
  private; every public name that remains has a description.
  `commands/expose` removed.
- **Step 3, renames**, by the rule agreed afterwards: a name doesn't
  repeat its module. Core commands and settings are bare; the rest are
  `module/name` (`mail/compose`, `fiction/play`, `document/table`).
  This settles 1.1, 1.2, 1.5 (`markdown`, `program`; `files` kept),
  1.6 and 2.1 (`define-command`, `define-setting`, `define-group`,
  `document/define-style`, `document/define-renderer`,
  `formats/define`), and 1.7 (`registry` is `all-settings`). Functions
  that repeated their module were shortened (`buffer/new`,
  `places/file`, `keys/tables`, `display/brlapi`).
- **Step 7, generic heading movement** (1.3): done through
  `mode-syntax`'s `:move-heading`.

- **Lazy modules find themselves.** `dot/autoloads.janet` is gone:
  Dot reads each module it doesn't load at startup once, in a process
  of its own, and caches what it provides.

- **Keys and tables** (2.6, 2.7): `prompt-keymap` and `menu-keymap`;
  keys bound to moving by line or panning step through menus; prompts,
  menus and the time field use the message and prompt tables.
  `cancel-key` and `complete-key` are gone; `cancel?` asks.

- **Hooks** (2.2): `dot/hooks.janet` holds hooks; leaving a buffer and
  declaring a setting are the named hooks `:leave-buffer` and
  `:setting-declared`; `loaders` and `buffer/mode-hooks` are one
  internal table, `wiring`; the buffer protocol is written out at the
  top of `buffer.janet`; the folding fields are one, `:whole`. The mode
  line counts all lines in a folded document (5.4).

- **Duplication** (4.1 to 4.4): one `dot-home`; the copied helpers
  gone; both prefix-key walkers take their steps with one function;
  `list-buffer` takes `:braille`, `:keys` and `:at`, so its callers no
  longer patch the buffer it makes. Programs that keep running are
  started with `spawn-program` and stopped with `stop-program` (4.5).

- **Small API points** (2.5): `show-buffer`; `run-command` removed;
  `buffer-completer` takes the editor; Customise is a mode.
- **One form per mode** (2.3): `defmode` takes `:tables` and `:syntax`;
  `tables/mode-tables` is `tables/base-tables`, filled by `defmode`, so
  program mode no longer sets its tables as settings and user rules
  apply to every mode alike.

- **Structure, source** (3.2): `commands.janet` is split into
  `editing`, `evaluation`, `visiting`, `help` and a `commands` that
  gathers them; `editor.janet` into `session`, `prompts` and `editor`.
  All still pass their names on, so nothing that imports `commands` or
  `editor` changed. `document.janet` is left whole on purpose: its
  commands and functions are named `document/...` after the file, and
  splitting it would break that rule.

- **Tests** (3.3): eleven files by area, each run in a janet of its
  own with shared `test/helpers.janet`; `test/run.janet` reports
  failures and any file that stopped early. The same 703 checks, in
  half the time.

- **README** (3.4): the manual is `doc/manual.md` (`dot-manual` opens
  it) and the developer notes `doc/hacking.md`; the README keeps
  building, running and the layout.

Still open: speed (section 6), which needs nothing yet. Names in
the findings below are as they were when the audit was written.

# Summary

- The design holds together. The core ideas (commands in a registry,
  keymaps as tables, settings with sources, modes with parents, buffers
  as plain tables) are used consistently, and nothing was found that
  needs rethinking.
- The public surface is much wider than intended. Of about 390 public
  definitions in `dot/` (commands aside), about 170 are used only
  inside their own file. Most should be private; that alone would
  shrink the functions part of the reference by a third or more.
- Naming has drifted in three places: the interactive fiction app uses
  three words for itself, extension points are defined with five
  different verbs, and settings that name outside programs follow no
  pattern.
- There are at least seven separate hook mechanisms. Each was
  reasonable when added; together they are the least clear part of the
  API.
- Several keys are still hard-wired in prompts and menus, including
  thumb key names, which works against the key-table independence added
  this week.
- Speed is not a problem. Everything measured is comfortably fast here;
  section 6 has the numbers and the two places that will scale badly.
- Two real hazards were found (findings 5.1 and 5.2) and a handful of
  small inconsistencies.

# 1. Naming

## 1.1 Interactive fiction has three names

The mode is `fiction`, its settings are `fiction-*`, most of its
commands are `story-*` (`story-return`, `story-windows`, `play-story`,
`restart-story`), its menu entry and one command are `games`, and
three commands have no prefix at all: `next-reply`, `previous-reply`,
`last-reply`, `send-key`.

Suggestion: one word. `story` reads best in commands
(`story-next-reply`, `story-send-key`, `stories` for the list), so
either rename the mode and settings to `story`, or keep `fiction` for
the app and settings and accept `story-` as the command prefix, but
prefix every command.

## 1.2 Commands that belong to an app but carry no prefix

Mail and the file manager prefix every command (`mail-*`, `file-*`).
Others don't:

- Documents: `next-heading`, `previous-heading`, `up-heading`,
  `fold-section`, `fold-document`, `redisplay-document`,
  `set-document-table`, beside `document-outline`, `document-links`,
  `document-route`.
- Janet: `forward-form`, `backward-form`, `up-form`, `next-definition`,
  `previous-definition`, `complete-symbol`, `eval-last-form`.
- Archives: `archive-open`, `archive-unpack` (prefixed) but
  `file-compress` lives in archives.

This is defensible where a command could apply in several modes, which
leads to the next finding.

## 1.3 The same idea under two command names

`next-heading` (documents) and `md-next-heading` (Markdown) do the same
thing in two modes, as do their `previous-` partners. `mail-next`,
`next-reply` and `next-definition` are the same shape again.

Suggestion: one generic pair, `next-heading` and `previous-heading`,
that asks the buffer's mode how to find headings. `mode-syntax` already
does this for indentation and brackets; a `:headings` entry there would
serve both modes and any future one (Org, reStructuredText).

## 1.4 Direction words

Three vocabularies are in use: `next-`/`previous-` (most commands),
`forward`/`backward` (`pan-forward`, `forward-form`, where the word
order also differs), and `up`/`down` (`cut-line-up`, `up-form`,
`up-heading`). `paste-older`/`paste-newer` is its own pair.

Suggestion: keep `next-`/`previous-` for moving among things of a
kind, `up-` for going to a parent. `pan-forward`/`pan-backward` and the
form commands follow Emacs and can stay; `cut-line-up`/`-down` is the
only one I'd reconsider (`cut-line-backward`/`-forward`, or leave).

## 1.5 Mode names

`md` and `prog` are abbreviated; `document`, `fiction`, `archive`,
`braille` are not. `files` is plural where `archive` is singular.
Commands follow (`md-mode`, `prog-mode`, `files-mode`).

Suggestion: `markdown`, `program`, and either `folder` or `file-manager`
for `files`. Cheap now, expensive after people write `init.janet`
against them.

## 1.6 Settings naming

- Outside programs: `document-pandoc`, `document-pdftotext`,
  `mail-himalaya`, `mail-neverest`, `spell-program`,
  `fiction-interpreters`. Four patterns. Suggest `*-program`
  throughout.
- `document-pandoc` is also used by mail (HTML messages) and by export
  in the writing tools, so it isn't a document setting. Suggest
  `pandoc-program` in a general group.
- Limits: `places-kept`, `mail-list-size`, `search-file-limit`. Suggest
  one word (`-limit`).
- Four limits are constants, not settings: `message-log-limit`,
  `buffer/undo-limit`, `formats/cache-limit`, `render/max-block-lines`.
  Fine, but they are public names with no description.
- `file-hidden` and `file-sort` are each both a setting and a command
  with the same name.
- `message-timeout` is in the `prompts` group; `dots78-keys` is the
  only setting named after dot numbers.

## 1.7 Registries

The tables that hold things are named by three patterns:

- plural noun: `commands`, `modes`, `minor-modes`, `groups`, `hooks`,
  `styles`, `renderers`, `applications`, `autoloads`, `places`
- role suffix: `arg-readers`, `status-field-functions`,
  `leave-functions`, `declared-hooks`, `transient-keymaps`,
  `key-tables`, `auto-modes`
- neither: `registry` (the settings), `loaders`, `openers`,
  `mode-syntax`, `waiting`, `customised`, `state` (in three modules, two
  of them public)

`registry` is the one that matters: `settings/registry` is fine with
its prefix, but it is also re-exported bare, where `registry` says
nothing. Suggest `settings`.

## 1.8 Same name, different things

- `render-text` in `formats` (a buffer's text to cells) and in `render`
  (a print string to a display frame).
- `openers` is defined twice in `commands.janet` (finding 5.1).
- `run` is the event loop in `editor` and a private helper in `mail`.
- `status-text`, `size-text`, `tidy`, `where`, `state`, `letter` each
  exist in two to five modules (section 4).

# 2. The API an app sees

## 2.1 Five verbs for defining things

| Thing | Macro | Function |
| --- | --- | --- |
| Command | `defcommand` | `register-command` |
| Setting | `defsetting` | `declare-setting` |
| Settings group | `defgroup` | `declare-group` |
| Major mode | `defmode` | `define-mode` |
| Minor mode | `defminor` | `define-minor-mode` |
| Source format | none | `define-format` |
| Document style | none | `defstyle` (a function) |
| Document renderer | none | `defrenderer` (a function) |
| Menu entry | none | `register-application` |
| Hook | none | `add-hook`, `remove-hook` |
| Lazy module | none | `autoload` |

And these are extended by writing into a table directly: `auto-modes`,
`key-tables`, `arg-readers`, `status-field-functions`, `mode-syntax`,
`completion-keymap`, and (by `array/push`) `leave-functions`,
`transient-keymaps`, `declared-hooks`.

Suggestion: one rule. `defX` is a macro that takes a bare name;
`define-X` is the function it calls. That renames `register-command`,
`declare-setting`, `declare-group` to `define-*`, and makes `defstyle`
and `defrenderer` either macros or `define-style`/`define-renderer`.
Writing into a table stays the way to extend simple name-to-value
tables, and the reference should list which tables those are.

## 2.2 Seven hook mechanisms

1. Named hooks: `hooks`, `add-hook`, `run-hooks` (`:after-visit`,
   `:before-save`, `:after-save`, `:after-major-mode`, mode hooks).
2. `leave-functions`: an array called when a buffer stops showing.
3. `declared-hooks`: an array called when a setting is declared.
4. `loaders`: a table through which `editor` calls up into `modes` and
   `commands` (`:module`, `:file`, `:application`, `:loaded`).
5. `buffer/mode-hooks`: the same trick for `buffer` calling `modes`.
6. Fields on a buffer that other code calls: `:on-close`,
   `:on-progress`, `:key-handler`, `:activate`, `:true-line`,
   `:true-lines`, `:goto-true`, `:cell-breaks`.
7. Fields on a mode: `:info`, `:open`.

Plus `nested-runner`, a private variable set later in the same file.

Suggestion:

- Make 2 and 3 named hooks (`:leave-buffer`, `:setting-declared`). They
  are hooks in everything but name.
- Merge 4 and 5 into one clearly internal table (say
  `editor/internal`), documented as wiring, not API.
- Write down 6 as "the buffer protocol": one list in `buffer.janet` of
  every field a buffer may carry, who sets it and who calls it. There
  are 49 distinct buffer fields in use across modules and no single
  place that names them.
- The three folding fields (`:true-line`, `:true-lines`, `:goto-true`)
  and `:cell-breaks` are really one idea, "this buffer shows a view of
  something else", and could be one table on the buffer.

## 2.3 A mode is spread over seven tables

`modes` (description), `settings/mode-parents`, `settings/mode-settings`,
`editor/mode-keymaps`, `commands/mode-syntax`, `modes/mode-autoloads`,
`buffer/auto-modes`, and `tables/mode-tables`.

The last is a second way to do something `defmode` already does:
`tables.janet` holds default tables for `text`, `janet` and `list`,
while `prog` sets its tables through `defmode`'s `:settings`. Suggest
dropping `mode-tables` in favour of `:settings` everywhere.

The rest is historical layering and works, but `defmode` could take
`:syntax` so that a mode is defined in one form.

## 2.4 The public surface is too wide

About 170 public names are used only within their own file (the list
is in section 7). Examples: every helper in `janet-mode` (`scan`,
`forms-of`, `enclosing`), most of `tables`, `render/locate`,
`editor/read-cells`, `fiction/story-id`. Each appears in the reference
as if it were API.

85 public names have no description; almost all are in this group.

Suggestion: go through the list once. Anything not meant for apps
becomes private (`defn-`). What remains gets a description. This is
the single change that most clarifies the API.

Also now unused: `commands/expose` (replaced by `expose-modules`) and
the `openers` table, which holds two entries (`"folder"`, `"view"`)
that modes' `:open` now covers. `places` is its only other user.

## 2.5 Small API inconsistencies

- `run-command` is `call-command` with no arguments. One is enough.
- `read-string` takes positional options; `read-field`, which it wraps,
  takes named ones. Suggest keeping `read-field` (named) and making
  `read-string` the same or removing it.
- Completers receive the typed text but not the editor, so
  `buffer-completer` reaches for the global `editor` variable. It is
  the only code that does. Suggest completers take `[ed text]`.
- There is no `show-buffer`. Switching buffers is `(put ed :buffer x)`
  in 20 places across nine modules, relying on the next redraw to
  notice and run the leave functions. A function would make the intent
  clear and give one place for future behaviour.
- Customise pushes `:customise` onto a buffer's minor modes and has a
  minor-mode keymap, but no minor mode of that name is defined.
- User-facing failures are raised with `(error "text")` (157 places)
  and shown as messages. That is a clean convention, but a genuine bug
  looks the same as "no mark set" and its stack trace is dropped.
  Suggest a small `fail` function for expected failures, so that
  anything else can be logged with its trace.

## 2.6 Keys still hard-wired

- Menus step on spc+1 and spc+4 and on the names `:thumb-left`,
  `:thumb-right`, `:thumb-previous`, `:thumb-next`, in `menu-step`. On
  a display without those names (the eMotion) only the chords work,
  and nothing can be rebound.
- Prompts: history on spc+1 and spc+4, return and delete on dots 8 and
  7, return also on spc+e in menus.
- The cancel key (spc+z) and complete key (spc+45) are constants.

Suggestion: a `prompt-keymap` and a `menu-keymap` in the manner of
`completion-keymap`, consulted by `read-cells` and `menu-loop`.

## 2.7 Translation tables named in code

`en-ueb-g2.ctb` and `en-us-comp8-ext.utb` appear as literals in 13
places. Most are defaults, but three ignore the user's settings:

- Prompt labels are always translated with `en-ueb-g2.ctb`
  (`show-input`), though `message-table` and `prompt-table` exist.
- The time status field uses `en-ueb-g2.ctb`.
- Jumping to a menu line by its first letter back-translates with
  `en-ueb-g1.ctb`.

A reader using G3M, or another language, gets UEB in those places.

# 3. Internal conventions

## 3.1 Import aliases

Consistent where it matters: `native :as n`, `buffer :as b`,
`render :as r`, `formats :as f`, `settings :as s`, `files :as fm`, and
apps import `commands` bare. Two exceptions: `writing` imports
`document :as doc` while `mail` imports it as `document`; and
`settings` is `s` in some modules and bare (re-exported through
`editor`) in others.

Given the decision to prefer word prefixes for the public API, the
single-letter aliases are now an internal convention that differs from
the public one. That is tolerable, but worth stating in the hacking
notes.

## 3.2 Where things live

- `settings.janet` holds `glob-match?`, `glob-weight` and `mode-chain`,
  none of which is about settings. Globs belong in `paths`.
- `commands.janet` is 1,750 lines and holds at least eight things:
  motion and editing commands, the copy ring, completion, Janet
  evaluation, list buffers, visiting files, running programs, key
  rebinding and help, the built-in modes, and the default keymap.
  Suggest splitting along those lines (`editing`, `help`, `visit`,
  `keymap`), with `commands` left as the module that gathers them.
- `document.janet` is 1,330 lines: styles, rendering, PDF reading, the
  viewer, folding, navigation. Folding and navigation would split off
  cleanly.
- `editor.janet` mixes the event loop with prompts and menus (about
  300 lines) that would read better as `prompts.janet`.

## 3.3 Tests

One file, 2,870 lines, 659 checks, 33 seconds. It works and has caught
real regressions, but:

- Order matters: helpers are defined mid-file and state leaks between
  sections (several of this month's failures were of that kind).
- A failure early in a section can stop the run without a message
  (seen twice this week when a form didn't parse or a helper was
  missing).
- Roughly a third of the time is mail and fiction, which need outside
  programs.

Suggest one file per module with a shared helper file, and a runner
that reports a section that died.

## 3.4 README

1,390 lines, kept current feature by feature. It is now part manual,
part design notes, part reference. With `doc/reference.md` generated,
the tables of keys and settings in the README duplicate it and will
drift. Suggest the README shrinks to building, running and a tour, and
a user manual in `doc/` takes the rest, written to fold.

# 4. Duplication

## 4.1 The home folder

Four implementations of "where is `~/.dot.d`": `native/dot-home`,
`tables/config-dir`, an inline copy in `modes.janet`, and
`config/dot-dir` (which calls `tables`). `~` expansion is in
`paths/expand-home` and again inline in `modes.janet`. Suggest one
`paths/dot-home`.

## 4.2 Small helpers copied between modules

- `letter` (a key for a typed cell): public in `editor`, private copies
  in `document` and `files`, which both import it already.
- `size-text`: public in `files`, private copy in `mail`, which imports
  `files`.
- `braille-text?`: public in `buffer`, private copy in `document`.
- `blank-line?`: private in both `buffer` and `render`.
- The bracket tables `openers` and `closers`: in `commands` and again
  in `janet-mode`.
- Cells to a braille string, `(n/utf8-encode (map cells/cell->cp x))`,
  written out five times; `cells` could offer it.
- `tidy` and `status-text` exist in both `fiction` and `shell` with
  different bodies; not duplicates, but the same names.

## 4.3 Prefix keys handled twice

`handle-event` and `nested-runner` each walk prefix keymaps, collect
key names, handle spc+h and report unbound keys: once for ordinary
use, once for keys pressed during a prompt. The two have already
drifted slightly (only one tracks `:prefix-keys`). Suggest one function
both call.

## 4.4 List buffers

`list-buffer` is used by bookmarks, recent files, the outline, links,
search results, help, Customise, the file manager, archives and mail.
Each then patches the result differently: some replace `:lines`, some
set `:key-handler` for an extra key (bookmarks' `d`), some define a
mode. Suggest `list-buffer` takes the extra keys and the braille lines
as options, so the patching stops.

## 4.5 Running programs

Four styles: `run-program` (wait, error with a helpful message),
`sh/exec-slurp` directly, `os/spawn` with pipes, and `os/execute`. The
three long-running users (`fiction`, `mail`, `shell`) each manage
process lifetime, `/dev/null` for stdin, and cleanup on their own. One
`spawn-program` helper would carry the lessons already learned (stdin
must not be inherited; kill the whole process tree).

## 4.6 Where a file's mode is decided

Now in one table (`auto-modes`), which is good. Left over:
`buffer/load-file-contents` still special-cases `.brf` and braille
content before consulting it, and `files-mode`, `archive-mode`,
`document-mode`, `fiction-mode` exist as commands (made by `defmode`)
though switching an ordinary buffer into those modes makes no sense.

# 5. Hazards and bugs

## 5.1 `openers` is defined twice in `commands.janet`

First as the private table of opening brackets (line 150), then as the
public table of ways to open files (line 1015). Code between the two
sees the first, code after sees the second. It works today only
because of where each use happens to sit. Rename one.

## 5.2 `fiction` reaches into undo internals

`fiction.janet` clears a buffer's undo history by setting `:undo`,
`:redo` and `:undo-open` itself. Any change to how `buffer` records
undo will break stories silently. `buffer` should offer a
`forget-undo` for it.

## 5.3 A buffer's key handler is called twice per key

In `key-binding`, `(buf :key-handler)` is called once to test and again
to get its result. Harmless while handlers are pure; a handler with a
side effect would do it twice.

## 5.4 The mode line counts folded lines

In a folded document, spc+i says "line 12 of 40" from the lines on
show, and then the document's own part says where you are among all of
them. Places and bookmarks use the true lines. Suggest the mode line
ask the buffer the same way.

## 5.5 Minor things

- `places` reads its file with `parse`, which is data-only and safe,
  but a file with more than one form is silently read as its first.
- `view-messages` and `view-file` share a verb for different things.
- `kill-buffer`, `kill-local-setting` use "kill" for close and unset,
  while the copy ring uses "cut". Consistent with Emacs for buffers,
  but nothing here "kills" text.

# 6. Speed

Measured on this machine (a Pi will be several times slower):

| Operation | Time |
| --- | --- |
| A setting lookup | 0.005 ms |
| Redraw with nothing changed (each cursor blink) | 3.7 ms |
| Move one character and redraw | 3.7 ms |
| Type a letter and redraw | 3.1 ms |
| Next heading in a 19,500-line document | 4.8 ms |
| spc+i in that document | 3.0 ms |
| Fold a section in that document | 61 ms |
| Fold the whole of that document | 96 ms |
| Open that document | 3.0 s (first lines appear at once) |

So nothing needs doing now. Two places will not scale:

- **Layout is redone on every redraw**, including every blink of the
  cursor (twice a second). Translation is cached, so the cost is
  rebuilding position tables for the paragraph. A paragraph's layout
  could be kept until the buffer changes. Worth doing only if the Pi
  feels slow in long paragraphs.
- **Folding a document** works out the heading tree afresh on every
  fold, and that is quadratic in the number of headings, with a pass
  over all lines per heading to place the fold markers. A book with
  many thousands of headings would notice. The tree can be computed
  once when the document finishes loading.

Smaller ones, none urgent: `headings` sorts all headings on every
call; `setting` builds its list of sources on every lookup;
`dot-modules` scans the module cache each time a module is exposed;
`word-breaks` scans a range per cell.

# 7. Public names used only in their own file

Candidates to make private, by module. Those marked (T) are used by
the tests, which could reach them another way.

- archives: archive-kind (T), members, unpack, pack, open-archive
- buffer: mode-for-file (T), undo-limit
- cells: brf-chars
- commands: join-line, line-indentation, indent-line-to, keys-for,
  command-completer, buffer-completer, path-typed (T),
  complete-command, isearch-start, last-form-start (T), visit-text,
  read-key-sequence, change-setting
- config: dot-dir, custom-file (T), init-file (T), apps-dir,
  customised (T), load-custom, load-apps, run-init
- customise: new-value
- display: poll-interval, reconnect-interval, parse-terminal-tokens (T)
- document: styles, plain-text (T), inline-cells, gap, emit (T),
  render-blocks, renderers (T), defrenderer (T), document-table (T),
  text-tree (T), structure-tree (T), read-pdf, read-document (T),
  reveal
- editor: run-leave, message-log-limit, squash-spaces, command-entry,
  prompt-label (T), complete-key, common-prefix, completions,
  read-cells, read-number, self-insert, read-arg, dot-names,
  prefix-help-key, say-unbound, handle-event (T),
  status-field-functions
- fiction: story-types, story?, story-format (T), games-dir, story-id,
  save-dir (T), has-autosave? (T), reply-starts, new-story-buffer, play
- files: dir? (T), move-path (T), trash-dir (T), trash-index (T),
  trash (T), untrash, entry-here
- formats: cache-limit, translate (T), back-translate,
  uncontracted-at, define-format (T)
- janet-mode: offset-of, pos-of, scan (T), forms-of, enclosing,
  form-forward, form-backward, symbol-at, indent-for (T)
- keys: key-tables (T), key-table, key-name (T), keymap-from-names (T)
- mail: mail-dir, drafts-dir, account (T), himalaya, drain,
  parse-date (T), mailboxes, sync, message-text, parse-draft (T)
- modes: hooks (T), define-mode, minor-mode-on?, set-minor-mode,
  define-minor-mode, mode-info
- native: engine (T), janet-table-dirs, resolve-janet-table,
  louis-compile-string
- places: places-file (T), place-key (T), remember
- render: segments (T), segment-for, max-block-lines, block-of (T),
  sentence-units (T), layout-block (T), locate
- settings: declare-group, declare-setting (T), folder-files,
  header-settings
- shell: async-buffer-name, output-buffer-name, folder-for,
  run-and-wait (T), start-async, console (T), current-console (T),
  switch-console
- tables: mode-tables, rule-file, merged-file (T), has-user-rules?,
  reload (T), pending-rules, saved-rules (T), table-dirs,
  resolve-table, flatten-table
- writing: count-text, start-speller (T), stop-speller (T),
  misspellings (T), learn, search-folder (T), plain-tree

Some of these are clearly API and should stay public with a
description (`document/emit`, `document/inline-cells`, `keys/key-tables`,
`editor/handle-event`, `modes/define-mode`). The list is where to
decide, not a verdict.

# 8. A suggested order

Ordered so that each step makes the next smaller, and so that renames
happen before anyone depends on the old names.

1. **Fix the hazards**: 5.1, 5.2, 5.3. Small, no visible change.
2. **Narrow the public surface** (2.4, section 7): decide what is API,
   make the rest private, describe what stays. The reference then shows
   the real API, which makes every later naming decision easier to see.
3. **Renames that affect `init.janet`**, in one go so they are one
   notice to users: modes (1.5), the fiction vocabulary (1.1), the
   program settings (1.6), the definers (2.1), `registry` (1.7).
4. **Hooks** (2.2): named hooks for leaving a buffer and declaring a
   setting; the buffer protocol written down.
5. **Keys** (2.6) and **tables** (2.7): prompt and menu keymaps;
   prompts and status honouring the user's tables. These are the two
   findings a user on another display or another braille code would
   meet first.
6. **Duplication** (section 4): the home folder, the copied helpers,
   one prefix-key walker, `list-buffer` options, one way to spawn.
7. **Generic heading movement** (1.3) through `mode-syntax`.
8. **Structure** (3.2, 3.3, 3.4): split `commands`, `document` and
   `editor`; split the tests; move the manual out of the README. Best
   done last, since it touches everything and changes no behaviour.
9. **Speed** (section 6): only if the Pi asks for it.
