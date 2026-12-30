---
title: Dot manual
---

How to use Dot: its keys, its settings, and each of the things it does. In Dot, the command `help/manual` opens this; c folds it to its sections, return opens the one you are on, and o lists every heading. Building and running Dot are in the README; writing code for it is in `doc/hacking.md`; every command, setting and function is listed in `doc/reference.md` (`help/reference`).

# Introduction

This is the user guide for Dot, the free, extensible, Braille-only editing, task and hacking environment that you never knew you were missing.

If you are reading this guide from inside Dot, congratulations! Use c to collapse all the sections, o to open them all, or enter to open the section under the cursor.

## Overview

A Braille user interface (BUI) is … well, it's not very much, actually. You read what's on the display, you write some stuff or you fiddle with the other controls, then you read the display again to see what happened. This doesn't have to be a bad thing. When it becomes a bad thing is when that cycle stops doing useful or pleasing things. When we use a Braille display to drive a screen-reader, most of what we do is euphemistically called "navigation". That is, we're getting to the part of the screen that we're interestined in, or exploring the screen to find something interesting in the first place and to get it to do what we need. There's a cost to our energy, our attention and our enjoyment every time we are forced to navigate excessively or unnecessarily.

Dot tries to not waste the effort we go to. When we interact with the display, it should be to do something necessary or enjoyable in the real world. When we go back and read the display, the thing we asked for should be right there, where we expect it to be. That way you can focus on what you want to do, not the arcane and arbitrary steps you need to take to do it.

Dot is playground, desktop and sanctuary. You shouldn't have to fight with it. It should serve you. As Larry Wall once put it, it should "make the easy things easy and the hard things possible".

And the playground is not locked. Most Braille note-takers come as a sealed black box. You can'that add to what they do, and you can only change the things the manufacturer decided to allow you to change. That's the price for having the device in the first place. Manufacturers might be receptive to feedback or not. They might have the capacity to act on feedback or not. Either way, you are a hostage that manufacturer's budget, priorities and gdwill. Dot isn't like that.

Dot can be customised and extended using a programming language called Janet. Janet is not "built in" to Dot. Dot is itself written almost entirely in Janet. This guide does not teach you how to do that those. See the Janet language reference (spc+h d j from inside Dot) and the Dot Programmers' Guide (spc⠰ffh d p from inside Dot).

Lastly you are free to copy Dot and share it with others. You are also free to change, improve and extend it, and to share those changes, improvements and extensions with others as well. They get the same freedoms you did. You aren't allowed to deny anyone those freedoms, and neither are they.

One caution: Dot will not protect you from yourself. You can do anything with it you like, including break it … and fix it again.

Dot does not (yet) run inside a self-contained device. Instead you run it on a computer with a Braille display attached. This may change one day, but would require either the cooperation of manufacturers or a lot of risky (and possibly illegal) trial and error.

 

# Default keys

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
| spc+17 / spc+48 | Previous / next completion, at a prompt or straight after completing a name; previous / next paragraph the rest of the time |
| spc+3 / spc+6 | Previous / next character |
| spc+k / spc+46 | Beginning / end of line: the display line where paragraphs are reflowed, else the line of text |
| spc+17 / spc+48 | Previous / next paragraph |
| spc+l / spc+456 | Beginning / end of buffer |
| Dot 7 / dot 8 (or spc+7 / spc+8) | Backspace / new line; in braille, spc+7 / spc+8 type dots 7 and 8. With `require-chord-for-backspace?` on, only spc+7 / spc+8, and dots 7 and 8 alone are typed |
| spc+e | New line (in lists: act on the item; in Janet buffers: evaluate and insert) |
| spc+d | Delete at the cursor |
| spc+z / spc+the (spc+2346) | Undo / redo |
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
| spc+c, spc+2578 | Copy, cut the region |
| spc+p | Paste the copy ring entry at the pointer |
| spc+12347 / spc+12348 | Move the pointer to an older / newer entry and paste it |
| spc+s / spc+r | Incremental search forward / backward |
| spc+123456 | Cancel one level; at top level, clear the mark |
| spc+x | Run a command by name. Then, if the command said nothing itself, which keys it's on, unless show-tips? is off |
| spc+u | Numeric argument: 4, 16 with a second spc+u, or typed digits |
| spc+q q | Quit: y or n to save each unsaved file, then yes or no if any are still unsaved |
| spc+q 1234578 | Quit at once, saving nothing |
| spc+2356 | Evaluate the Janet form before the cursor, show the result |
| spc+23568 | Evaluate it and insert the result |
| spc+i spc+i, or spc+i i | Where you are: name, line, column, state (modified, read-only, narrowed), modes, and what the modes add |
| spc+i l / c | The line, of how many; the column, of how long the line is |
| spc+i a | How far into the buffer, in characters (within any narrowing) |
| spc+i 17 | The same, counting the whole buffer however it's narrowed |
| spc+i w | Words, characters and lines in the buffer, or the region |
| spc+134578 / spc+245678 | Narrow to the region / widen again. Narrowed, every command works within the region; saving still writes the whole file |
| spc+t | The time and the date: 16:31, Sunday 22 November 2026 |
| spc+23 / spc+56 | The buffer you looked at before this (again: further back) / forward again |
| spc+25 | Toggle routing: park on a contraction or expand the word |
| spc+13478 | Application menu |
| spc+m | Kept for the current mode's own commands; spc+m spc+h lists them |
| F3 with a letter | The same as spc+m then that letter, on a display with an F3 |
| F3 / F4 | Previous / next heading |
| spc+45 | Complete (at prompts; in Janet buffers, the name before the cursor) |
| Outer thumb keys | The same as spc+2 / spc+5, on displays that have them |
| Inner thumb keys | Previous / next line (see Wrapping) |

Straight after a paste, spc+12347 and spc+12348 replace what was just
pasted; otherwise they insert.

What you copy from a braille buffer (a conversation with Claude, a
document, a `.brf` file) is read as print when pasted into a print
buffer, with that buffer's input table: code from an answer pastes into
a Janet buffer as exact Janet. Press spc+u before pasting to keep the
braille characters as they are.

Prefix keys show their name on the line. The next key can be typed with
or without space.

| Keys | Command |
| --- | --- |
| spc+b r | Toggle routing style |
| spc+b m | Region display: the whole region in dots 7-8, or only the mark |
| spc+b s | Status cells on or off |
| spc+b v | View: the braille, or the print in computer braille |
| spc+b w | Wrap: reflow paragraphs, or keep lines of text |
| spc+b t b | Translate the buffer: print to a braille copy, or braille to print |
| spc+b t m / i / o / s | Set the message table / this buffer's input, output, search table |
| spc+b t a | Add a translation rule (asks: output or input table) |
| spc+b t r / d / j | Save, discard, or merge (join) this mode's added rules |
| spc+f o / i | Open a file / insert a file here |
| spc+f ⣕ (o with 78) | Open the file named at the cursor; at file:line or file:line:column, that place |
| spc+f c | Create a buffer |
| spc+f s / a | Save / save as. A buffer with no file takes the name of the file it is saved to, as does one still named after its old file; a name you gave it is kept |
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
| spc+j d / ⣙ / backspace | Go to a definition you name / the one at the cursor / back again (see Tags) |
| spc+h a | Apropos: commands matching a word |
| spc+h b | Keys that work in this buffer |
| spc+h c / f / k / m | Describe a command, Janet function, key, or this mode |
| spc+h ⣋ (f with 78) | Describe the Janet function named at the cursor, without asking |
| spc+h ⠡ (ch) | The character at the cursor: its code point, and an emoji's name |
| spc+h v | Describe a setting |
| spc+h w | Where is: which keys run a command |
| spc+h d d / l / j | Read this manual, Dot's licence, or the Janet reference |

spc+j l and spc+j p use the numeric argument if there is one, so spc+u 12
spc+j l goes to line 12; otherwise they ask.

The same idea runs through several prefixes: a plain letter asks for
something, and the letter with 78 acts on what's at the cursor. spc+j d
and spc+j ⣙ go to a definition, spc+f o and spc+f ⣕ open a file, spc+h
f and spc+h ⣋ describe a function.

In list buffers (menus, managers, help lists) return acts on the line:
open the file, show the buffer, run the command.

What spc+h c, f, v and ⣋ describe stays up in a help buffer until you
leave it: q closes it, and dot 7 (or a computer keyboard's Escape) puts
it to the back, still there for spc+f b or the buffer list.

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
start), spc+123456 goes back to the start, and spc+q shows the search string.
The left cell shows s or r while searching, and all six dots when the
search fails.

## Regexps and replacing

These are commands by name (spc+x):

| Command | Does |
| --- | --- |
| search/regexp-forward | Go to the start of the next match of a regexp |
| search/regexp-backward | Go to the start of the previous match |
| search/replace | Replace every occurrence of a plain string |
| search/replace-regexp | Replace every match of a regexp |

A search leaves the mark where it began. Typing nothing at the regexp
prompt uses the last regexp again, so a search repeats with return, and
spc+1 and spc+4 step through earlier answers.

A replace covers the whole buffer, or with spc+u first just the region.
It doesn't ask about each one: it says how many it replaced, the cursor
stays where it was, and one undo puts them all back. Where a buffer has
an input area, as a conversation with Claude does, only what you're
typing is changed.

Regexps and their replacements are typed in computer braille, so every
character is exact. Plain strings are typed as you usually type in that
buffer, through its input table, or as the cells themselves in a braille
buffer. Regexps work on print: in a braille buffer, spc+b v shows it as
print to search it, and search/replace is the way to change it.

| In a regexp | Means |
| --- | --- |
| `.` `[abc]` `[^a-z]` | Any character, one of a set, one not in a set |
| `\d` `\w` `\s` | A digit, word character, space (`\D` `\W` `\S`: not those) |
| `^` `$` `\b` `\B` | Line start, line end, word boundary, not a boundary |
| `*` `+` `?` `{2}` `{2,}` `{2,5}` | Repeats, longest first; add `?` for shortest |
| `a\|b` `(x)` `(?:x)` `\1` | Either, a group, a group not kept, a group's text again |
| `\n` `\t` `\.` | Newline, tab, a character as itself |

In a replacement, `\0` is the whole match, `\1` to `\9` the groups, `\n`
a new line, `\t` a tab and `\\` a backslash. A match stays within one
line, though a replacement can split a line with `\n`.

# A computer keyboard

Besides your display's braille keyboard, Dot can take a computer
keyboard. Set `keyboard` to part of its name, as
`tools/keyboard-test.janet` lists the keyboards there are (`keychron`,
say), and start Dot again. It has two modes, and Caps Lock switches
between them, saying which: typing mode, where its keys type, and
Perkins mode, where it's a braille keyboard. It starts in typing mode;
`keyboard-start-mode` set to `perkins` starts it in Perkins mode
instead, for typing braille on a display without a braille keyboard of
its own.

## Typing mode

Keys type their characters, Shift for capitals and symbols, held keys
repeating. Commands are on Alt: Alt with a letter starts the same group
as space with that letter does on a braille keyboard, and the next key
is the letter that follows it there, so Alt+f then s saves, Alt+f then
o opens, Alt+j then l jumps to a line, and Alt+h then w says where a
command is. (Alt may be held through the second key or not.) A letter
with dots 7 and 8 there is its capital here: spc+h ⣋ is Alt+h then
Shift+f. Alt+m is spc+m, a mode's own commands. Alt+x cuts, Alt+a marks the whole buffer, and the Windows key
or the application key runs a command by name. Ctrl, and Alt with keys these don't use, are free to
bind: `(keymap/bind [:ctrl :s] :buffer/save)`, `(keymap/bind [:alt :shift :x] ...)`.

The Alt keys are a copy, made as Dot starts, of what space and a letter
do: after that they're keys of their own, so rebinding a chord doesn't
move them, nor rebinding them the chord. spc+h w lists both for a
command.

Typing into a braille buffer asks first, as does switching to typing
mode in one. Yes puts it in text mode: an empty one becomes print, and
one holding braille takes what you type forward-translated, word by
word, as you go. No puts the keyboard in Perkins mode, to type braille.

A buffer with an input area at the end (a conversation with Claude, a
game) asks nothing: what you type there is kept as print and sent just
as you typed it. It's shown in the buffer's input table, contracted and
with its words joined as that table joins them, and so is print pasted
in. Braille typed there, from the display or in Perkins mode, is shown
as you typed it and read with the same table when it's sent. The table
can be set for one kind of buffer, in init.janet:
`(settings/set-for-mode :claude :input-table "g3m.janet")`.

## Perkins mode

| Key | What it is |
| --- | --- |
| f d s j k l | Dots 1 to 6 |
| a and ; | Dots 7 and 8 |
| Space | Space, alone or with dots (a space chord) |

Keys held together are one chord, made when the last is let go, as on
a braille keyboard: everything bound to a chord works from the keyboard
as it is. Other keys but those below are left alone.

## In both modes

| Key | What it is |
| --- | --- |
| Arrows | Up and down a line, back and forward a character |
| Home, End | The start and end of the line |
| Page Up, Page Down | Pan back and forward |
| Backspace, Enter | Delete back, a new line; at a prompt, delete and accept. Where dot 8 does something else (sends in a conversation, opens in a list), so does Enter |
| Tab | At a prompt, complete (again, the next completion) |
| Escape | Cancel |
| Delete | Delete the character at the cursor |
| Caps Lock | Switch between typing and Perkins mode |

Outside prompts Tab is free to bind as `[:key :tab]`. If the keyboard is
unplugged, Dot finds it again when it's back.

Dot takes the keyboard for itself only while its own console is the
one showing, so its keys don't reach that console as well. Switch to
another console and Dot lets it go: it types there as usual, and Dot
ignores it until you come back. While Dot has it, Alt with F1 to F12
(or Ctrl, Alt and F1 to F12) switch consoles, as they would without
Dot. Dot running somewhere other than a text console (over ssh)
keeps the keyboard throughout.

## Choosing a keyboard

Eight-dot braille means up to nine keys at once (eight dots and
space), and most keyboards report only six: press more and some are
lost. A keyboard needs N-key rollover, over the connection you use
(some have it wired but not on Bluetooth). Check with
`janet tools/keyboard-test.janet` and part of its name: press chords,
and it says which keys arrived together; Escape twice ends it.

Keyboards with QMK firmware (Keychron's Q, V and Pro ranges, and many
others) can do it but often ship with it off. If the test stops at six,
`tools/keychron-nkro.py` turns it on through VIA, saved in the
keyboard: `sudo python3 tools/keychron-nkro.py probe` reads what it
needs, `on` makes the N key turn N-key rollover on, you press N once,
and `restore` puts N back. With it on, the keys may come through
another of the keyboard's devices; Dot reads all of them.

On a Raspberry Pi, a keyboard with N-key rollover on may be read only
every 16 milliseconds, as mice are there, if it sends its keys through
the same USB interface as its mouse keys. Chords then lag, lose dots or
split. `echo 0 | sudo tee /sys/module/usbhid/parameters/mousepoll`, then
unplugging the keyboard and plugging it in again, has it read as often
as it asks, until the Pi restarts; `usbhid.mousepoll=0` added to the one
line of `/boot/firmware/cmdline.txt` makes that permanent.

If chords come out wrong though all the keys arrive,
`tools/keyboard-record.janet` writes down when each key goes down and
up. Run it on a console other than Dot's, with part of the keyboard's
name and a file to write: `janet tools/keyboard-record.janet keychron
keys.txt`. Everything typed goes into the file, so type nothing private;
Escape twice ends it.

# Source formats and views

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

## Braille mode

Braille mode is braille only. The buffer holds braille cells (Unicode
braille), shows them exactly as they are, and takes what you type as
the cells you typed. No translation table has any part in it, so a
contraction stays the cells you brailled. Dots 7 and 8 alone are
backspace and return, as everywhere, and spc+7 and spc+8 type them. The
setting `require-chord-for-backspace?` on swaps them round: dots 7 and 8
are typed like any other dot, spc+7 deletes and spc+8 starts a line
(settings/change changes it for one buffer). Lines are kept as they are.

`.brf` files and files of Unicode braille open in it, and a braille copy
made with spc+b t b is in it. `braille-mode` (by name) switches an empty
buffer, or one already in braille, to it; a buffer of print is refused,
since calling print braille would not make it so. It has no print view;
`text-mode` on the same buffer keeps the braille and allows spc+b v.
An empty buffer, though (the notes buffer, with `translate-notes-buffer?`
off), becomes print with `text-mode`, so what you type is translated.

# Wrapping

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
rest of the run. The end of a display line ends the sequence just as the
end of a line does: the run is translated again as the end of one line
and the start of the next, so the table writes each edge as it would at
a line's. In G3M, "influence is physically" ends one display line
⠔⠋⠇⠥⠰⠑ and starts the next ⠊⠎⠀⠏⠓⠽⠎⠊⠉⠇⠸, IS spelled out and unjoined,
and TO and AT ending a display line are spelled out too, so none reads
as punctuation. This works in text you are editing and in documents
being viewed, but not in a braille file, which no longer has the print
to say where its words begin. With the `split-sequences?` setting off, a run is only
split when it is longer than the display, and otherwise moves whole to
the next line, which can leave the line before it short.

# Customise

Customise (spc+13478, then customise) shows Dot's settings by group, one per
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

spc+123456 goes up a group, and from the top leaves Customise, asking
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

# Settings

Dot's variables are settings, declared with a default and a description.
An on/off setting's name ends in a question mark (`show-tips?`,
`split-sequences?`). The names these had before still work wherever a
setting is named, and Customise saves them with the new.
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
| settings/change | Change one for this buffer (spc+u first: for every buffer) |
| settings/unset-local | Drop this buffer's own value |
| settings/list | All settings with their values here; return describes one |
| settings/reload-file-settings | Read the folder and file settings again |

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
(settings/setting (buffer/current) :route-style)
(settings/set-global :status-side :left)
(settings/set-global :claude/model "opus" :declare)   # for an app not loaded yet
(settings/set-for-mode :janet :route-style :expand)
(defsetting tab-width 4 "Spaces per tab." :type :number :group :display :safe true)
```

# Region display and status cells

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
(put editor/status-fields :lines (fn [] ...))
```

When something goes wrong, the display first shows every dot of every
cell for a tenth of a second, a flash you feel, then says what it was.
`error-flash` is how long, in seconds; 0 turns it off.

# How things are named

A name says what it is about. A command's name is a prefix, a slash,
and a name that doesn't repeat the prefix: `cursor/next-line`,
`editing/cut`, `buffer/save`, `help/describe-key`; for a module's own,
the module's name: `mail/compose`, `files/rename`, `claude/open`,
`document/outline`. A module's settings are named the same way:
`mail/account`, `document/table`, `places/limit`; Dot's core settings
have plain names, such as `wrap`. The module is the file in `dot/` that
defines it, and the same prefixes are what `init.janet` uses for
functions.

- At spc+x, the part after the slash will do: `save` runs
  `buffer/save`, and `next-word` runs `cursor/next-word`. Commands'
  names from before they had prefixes (`save-as`, `jump-to-line`)
  still work there, in key bindings and in `init.janet`.
- At spc+x, typing a module's name and completing steps through
  what it offers: `mail/` then spc+45. A slash at the prompt is the UEB
  one, ⠸⠌.
- A module's name on its own runs its `open` command where it has one:
  `mail`, `files`, `customise`.
- In a settings file, `{:mail/account "work" :document/table "g3m.janet"}`.
  A `custom.janet` saved under the old hyphenated names (`mail-account`,
  `document-table`) is still read, and saved again with the new ones.

# Completion

spc+45 completes wherever Dot asks for a name: commands, buffers, files
and folders, table names, and Janet functions. The first press completes
as far as all the matches agree; pressing again cycles through them.
spc+48 and spc+17 step forward and back through the matches for what's
there, with or without spc+45 first. In a Janet buffer, spc+45 completes
the name before the cursor, and straight after it spc+48 and spc+17 step
through the matches.

What keys do at a prompt and in a menu is in keymaps too, so they can
be changed and so they follow your display:

- `keymap/at-prompt` maps keys to `:cancel` (spc+123456), `:delete` (dot 7),
  `:accept` (dot 8), `:complete` (spc+45), `:previous-history` and
  `:next-history` (spc+1, spc+4).
  `(keymap/bind (key/chord "13") :cancel keymap/at-prompt)` adds a key.
- `keymap/menu` maps keys to `:next`, `:previous`, `:accept`, `:finish`
  and `:cancel`. Whatever keys move by line or pan on your display step
  through a menu as well, with no table needed.

Prompt labels, menus and the time in the status cells are shown in your
`message-table`, and a letter typed to jump in a menu is read with your
`prompt-table`.

Those two keys are in a keymap of their own, `keymap/completion`, that
is in force only at a prompt that completes and straight after
completing a name. The rest of the time spc+17 and spc+48 are ordinary
keys: they move by paragraph, unless you bind them to something else. To step with other keys:
`(keymap/bind (key/chord "5") :eval/next-completion keymap/completion)`.

A prompt's label ends in a colon. A prompt for a file starts with the
current buffer's folder already typed (your home folder written `~`), so
a name in it is all you add. To go somewhere else, there's no need to
delete it: carry on with a path from the root or from `~`, as in
`~/notes//etc/hosts` or `~/notes/~/letters/a.txt`, and the path starts
again from there. Return on the folder alone opens it in the file
manager. spc+1 and spc+4 step through the files you've given before.

# Changing what keys do

Two commands, run by name (spc+x) so they can't be pressed by
accident:

- `keymap/bind-globally` changes what a key does everywhere.
- `keymap/bind-locally` changes it in the current buffer's mode, and the
  modes built on that one.

Each asks you to press the key on the display. A key can be several
presses: after a prefix such as spc+f, Dot waits for the next, which can
be any control on the display. spc+f f, spc+f spc+f and spc+f thumb-left
are three different keys, and none stands in for another: spc+f s saves,
and spc+f spc+s does nothing unless you bind it. Then it
asks for the command, with completion, naming what the key does now. An
empty answer takes the binding away; locally, that gives the key back
what it does everywhere. spc+123456 cancels at either step, so spc+123456 itself
can't be rebound this way.

A local binding after a prefix hides nothing else: bind spc+f s in
Janet mode and the rest of spc+f still works there.

These changes last until Dot quits. To keep one, put it in
`~/.dot.d/init.janet`:

```janet
(keymap/bind (key/chord "156") :cursor/end-of-buffer)                        # everywhere
(keymap/bind (key/chord "156") :cursor/end-of-buffer (keymap/modes :janet))  # in Janet mode
(keymap/bind (key/letter "1346") :writing/count-words (keymap/global (key/chord "124")))   # spc+f x
```

On a display with an F3 (the eMotion's Control), F3 pressed with a letter
does what spc+m and then the letter does. Each is a binding of its own,
in the mode it belongs to, so any of them can be changed or taken away
and the rest stay. F4 with other keys is left for you:

```janet
(modes/ensure :claude)                                                       # load the mode
(keymap/bind [:key :f3 (cells/dots "234")] nil (keymap/modes :claude))       # F3+s: nothing
(keymap/bind [:key :f4 (cells/dots "234")] :buffer/save)                    # F4+s, everywhere
```

A key added after spc+m by your own `keymap/bind` gets no F3 key unless you bind
that too; those in a `defmode`'s `:mode-keys` do.

# Modes

A buffer has one major mode (text, program, Janet, list) and any number
of minor modes. Modes are defined in Janet:

```janet
(defmode salad "Salad notes."
  :parent :text                 # inherits its keys and settings
  :files [".salad"]             # files that open in it
  :title "Salad"                # its name in spc+i spc+i
  :bindings {(key/chord "1256") :cursor/end-of-buffer}
  :settings {:route-style :expand}
  :info (fn [buf] "3 leaves"))   # added to spc+i spc+i

(defminor croutons "Crunchy." :title "crunchy" :settings {:status-side :left})
```

Each defines a command: `salad-mode` switches the buffer to it,
`croutons-mode` switches the minor mode on and off. Changing major mode
clears the buffer's own setting values (except permanent ones, such as
its source format) and its minor modes, then runs the hooks of the
mode's ancestors and the mode, oldest first. spc+h m describes the
modes and lists the keys the major mode adds.

Hooks are lists of functions: `(hooks/add-hook :salad-mode (fn [buf] ...))`.
Dot runs `:<mode>-mode`, `:after-major-mode`, `:<minor>-mode` (with
on or off), `:after-visit`, `:before-save`, `:after-save`,
`:leave-buffer` (a buffer stopped being the one showing, was closed, or
Dot is quitting) and `:setting-declared`. `dot/hooks.janet` lists them
with their arguments, and the top of `dot/text.janet` lists every
field a buffer may carry and which of them a mode or app may set.

| Mode | Parent | For |
| --- | --- | --- |
| text | | prose and notes; paragraphs reflow |
| braille | text | braille and nothing else: cells in, cells out, no translation table |
| program | text | source code, build files, scripts, configuration: lines kept, computer braille |
| Janet | program | `.janet` and `.jdn` files |
| Python, YAML, C, Rust, Shell | program | `.py`, `.yaml`, `.c` and `.h`, `.rs`, `.sh` files (Language modes, below) |
| list | text | menus, file and buffer lists, help |
| files | list | the file manager |
| archive | list | the inside of a tar archive |
| document | text | documents shown as braille |

## Which mode a file opens in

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
`Makefile`, `*.mk`, `Dockerfile`, source files in languages without a
mode of their own (`.js`, `.go`, `.java` and so on), and configuration and
data (`.json`, `.toml`, `.ini`, `.csv`, `.html` and the like). A file in the wrong mode can be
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

# File manager

spc+f m f, or file manager on the spc+13478 menu, lists the current
buffer's folder (or its file's folder), one entry a line:

```
../
notes/, 12 entries
budget.txt, 3 k, today 14:02
letter.brf, 812 bytes, 3 nov
old.txt, 2 k, 14 may 2025
```

Folders come first. Marked entries start with `* `. Typed letters act;
there's nothing to type into, so they need no space. The buffer is named
for the folder (`files: notes`), so moving between buffers says where it
is.

| Key | Action |
| --- | --- |
| return | Open the file (in the mode its name chooses), or go into the folder |
| backspace (dot 7) | Up to the parent folder, the cursor on the one you were in |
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
| spc+i spc+i | Where you are: folder, counts, marked, sort |

c, m and d act on the marked entries, or else the one under the
cursor. Copying or moving onto an existing name asks first. Going up
with `../` puts the cursor on the folder you came from.

The trash is `~/.dot.d/trash`. `files/restore-from-trash` (run by name, spc+x) lists what's
in it, with where it came from; return puts one back.
`files/empty-trash` deletes it all, after you type yes.

## Archives and compressed files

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
the top, back to the file manager; z unpacks the whole archive; spc+i spc+i
says where you are in it.

This uses `tar`, `zip`, `unzip`, `gzip`, `bzip2` and `xz` from your
system.

Settings, in the files group of Customise: `files/fields` (size, date),
`files/sort`, `files/hidden?` and `archives/format`. Like any setting they can be set for a
folder in its `.dot`.

# Mail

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

## Setting up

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

## Using it

spc+f m m, or mail on the spc+13478 menu. The list is a mailbox, newest
first: who, the subject, when. Unread messages start with `* `, flagged
ones with `! `, ones you've marked with `+ `, and ones marked for
deletion with `- `.

d, x, m, u and t act on the messages you've marked with space, if there
are any; else on those in the region (spc+36 at one end, the cursor at
the other); else on the one under the cursor. Marks are Dot's own, not
kept on the server, and are done with once a command has used them.

| Key | In the list | 
| --- | --- |
| return | Read the message ("more", at the end, fetches older ones) |
| space | Mark or unmark the message |
| c | Write a new message |
| r / a / f | Reply / reply to everyone / forward |
| d | Mark for deletion and move to the next message, or, if all are marked so, unmark them and stay |
| x | Move every message marked for deletion to the trash |
| m | Move to another mailbox |
| b | Show another mailbox |
| u / t | Mark unread or read / flag or unflag: all of them, or if all already are, none |
| / | Find messages by criteria (below) |
| ⣁ (dots 1-7-8) / ⣥ (dots 1-3-6-7-8) | Mark / unmark every message shown, the whole list or what a search found |
| g | List the mailbox again (leaving a search) |
| s | Sync now |
| spc+i spc+i | The mailbox, how many unread, when it last synced, how many are waiting to go |

/ asks what to search by, and then what to look for, again and again
until you give an empty answer; the messages found meet every one. The
criteria are from, to, cc, bcc, subject, body, all text (the subject,
the body and every address), before, after and date (a day, such as
2026-12-10 or 10/12/2026), and minimum size, maximum size and size
(such as 500k or 2m; 1k is 1024 bytes). spc+45 completes a criterion's
name, and its start is enough where only one criterion starts so (fr
for from). The message after a search says what it searched by; g
lists the whole mailbox again.

A message opens on its words, with From, To, Date, Subject and any
attachments on the lines above. A message written as a web page is
shown as text. The same letters act on it, and:

| Key | In a message |
| --- | --- |
| n / p | Read the next / previous message |
| d / x | Mark this message for deletion and read the next / move what's marked to the trash |
| v | Save its attachments, in `~/Downloads` (`mail/attachments-folder`) |
| q, or backspace (dot 7) | Close it and go back to the list |

A message written as a web page usually lays itself out with tables.
Where a table holds more than a line of text in a cell, its cells are
read in turn, one after another, rather than as a grid; a table of
data is a row a line, its cells separated by `|`.

A message you're writing is an ordinary buffer: `To:`, `Cc:` and
`Subject:` lines (add `Bcc:` if you want one), a blank line, then your
words. Several addresses are separated by commas. A reply comes with
the message quoted, the cursor above it, and a `Source:` line that ties
it to the message it answers; leave that line as it is.

The header lines each keep a line of their own on the display, so it's
plain which one you're typing in, while your words below reflow to
fill it. spc+b w keeps every line of the message apart instead, for
this buffer only, and switches back. The same goes for a message you're
reading, whose buffer is named `message:` and its subject.

| Keys | Writing |
| --- | --- |
| spc+m s | Send. It asks first, then queues the message, which goes straight away (or at the next sync, with `mail/send-at-once?` off) |
| spc+m a | Attach a file (it adds an `Attach:` line; delete the line to take it off) |
| spc+f s | Save as a draft, in `~/.dot.d/mail/drafts`; open it from there to carry on |

Mail syncs when you open it, every ten minutes after that
(`mail/sync-minutes`; 0 for never), as soon as you send (unless
`mail/send-at-once?` is off, when what you send waits for the next
one), and on s. A sync tells you only when there's news or trouble:
"mail: 2 new, 1 sent". Trouble is named with its reason ("couldn't
send "Hello": ..."), the first in the message and any more in the
message log. Without a connection it says so and keeps what's waiting.

Not yet: setting up from inside Dot, several accounts at once, links in
web-page messages, threads, address completion, signatures.

# Claude

`claude` on the spc+13478 menu (or `claude/open` by name) opens a
conversation with a Claude agent. The agent is
[Claude Code](https://code.claude.com), running on this machine: it
works in a folder of yours, where it can read and change files and run
commands, so it can be asked to do things and not only to explain them.

It's an interaction buffer (see [Buffers you talk
with](#buffers-you-talk-with)): above is the conversation so far, which
can only be read; at the end is what you are typing.

| Keys | Action |
| --- | --- |
| return (dot 8 or spc+8) | Send what you've typed; on a line above that names a file, open it |
| spc+e | A new line in what you're typing |
| spc+35 / spc+26 | The next / previous answer |
| spc+m p, or spc+m spc+1 / spc+m spc+4 | What you sent before / after |
| spc+m a | Attach a file to what you send next |
| spc+m s | Stop Claude answering |
| spc+m n | A new conversation, working in the folder of the buffer you were in |
| spc+m i | A new incognito conversation, which nothing keeps |
| spc+b t o | Show the conversation with another table |
| spc+m c | Your conversations, newest first; return opens one, r names it, d marks for deletion, x deletes those marked |
| spc+m r | Name this conversation, for the list; an empty name goes back to what you first said |
| spc+i spc+i | The folder it is working in, and whether it is answering |

Braille you type is read with your input table when you send it. Print,
typed on a computer keyboard or pasted in, is shown in that table and
goes to Claude exactly as it is.

To say something while Claude is still answering, start what you type
with /btw and press return: what follows goes to it straight away, and
it takes it into what it's doing, without stopping. In G3M, /btw typed
without a letter sign reads as /btward, which works as well. Return
without /btw while it's answering says that it is still busy. A /btw
sent just as it finishes goes as the next thing you say, and one sent
when it isn't answering is sent as usual, without the /btw.
Claude answers in Markdown, and each answer is shown as a document is,
in your table for documents: headings, lists, emphasis, and code
uncontracted so that names can be read exactly. What you said starts
with ⠶. While Claude works, each thing it does is noted on a line
starting ⠒ (the command it ran, the file it changed), and what it says
arrives a message at a time, not letter by letter. When it starts to
answer, the cursor goes to the start of the answer, unless you are
typing or reading elsewhere. A message says when it has finished, in
whatever buffer you are.

A file attached with spc+m a goes with the next thing you send: its
whole text, after your words, with its path, so Claude can read it
without being allowed into its folder. Attach several if you like; the
same file twice counts once, and spc+i spc+i says how many are waiting. The
conversation notes each one on a ⠒ line, not its text. A file must be
text, and no bigger than the `claude/attach-limit` setting (200,000
bytes to start with). You can send files with nothing typed.

Return on a line of the conversation that names a file or folder opens
it, as spc+f o would: `notes.txt` in the conversation's folder, a whole
path, or one starting with ~/. With a line number after it
(`dot/mail.janet:40`) it opens there. If a line names several, the one
at the cursor opens, or a menu asks which. Only names of things that
were there when the line was shown count; on any other line return sends
what you've typed.

A file Claude has for you, one you asked it to fetch or make, goes in
`~/.dot.d/claude/files`, and when Claude has finished Dot asks whether
to save it, and where (your home folder, unless you change it). It has a
line of its own in the conversation, `for you:`, and return there saves
or opens it later if you said n, or were typing when it came. Claude is
told of this when a conversation begins; one begun before Dot could do
it may put files elsewhere until it's told.

`claude/open` goes back to the conversation that is open, else the last
one you had, else starts one. Claude Code keeps each conversation, so
it remembers what was said; Dot keeps its own copy of the words in
`~/.dot.d/claude` to show them again.

A long conversation opens at its end, and the rest is filled in above
while you carry on. Changing its table works the same way: it goes on
showing as it was until all of it is ready. spc+i spc+i says how far
along it is. A slow table may take some minutes over a very long one.

An incognito conversation, begun with spc+m i or `claude/incognito`,
is one you'd rather wasn't kept. Its buffer is called `claude
incognito`, and spc+i spc+i says it is incognito. Dot keeps no copy of
it, so it isn't in the list of conversations, and Claude Code's own
record of it is erased when you close it, start another conversation,
or quit Dot; if Dot is stopped before it can erase it, the next
conversation you start does. Claude is told not to save anything from
it to its memory, and auto-memory is off for it. What you say still goes
to Anthropic to be answered, as every conversation does, and a file
Claude gives you, or writes because you asked, is yours to keep or
delete.

In the list of conversations, d marks one for deletion and moves to the
next; d on a marked one unmarks it. A - at the start of the line shows
the mark. x deletes Dot's copies of those marked, for good. One that is
open has to be closed first. Claude Code's own record is left alone.

## What it may do

Some things Claude may do without asking, by its settings. For the
rest, Dot asks you, y or n: "claude: allow Bash: make test?". The whole
command is in the question; the keys that pan show the rest of a long
one. y lets it go ahead; n, or spc+123456, refuses it, and Claude is
told so. Either way the conversation notes it (`allowed: Bash: make
test`, `refused: ...`). A question waits while another prompt is
open, and one not answered within `claude/permission-timeout` minutes
is a no.

| Setting | What it does |
| --- | --- |
| `claude/permission-mode` | What it may do without asking. `acceptEdits` (the default) lets it change files in its folder. `plan` lets it look and propose, and change nothing. `dontAsk` refuses anything that would need asking, without asking you. `auto` has a classifier judge each action. `bypassPermissions` allows everything |
| `claude/allowed-tools` | More it may do without asking, as Claude Code's rules, separated by commas: `Bash(git *),Bash(make *)` lets it run git and make |
| `claude/ask-permission?` | Whether Dot asks you about the rest (on); off, it is refused at once |
| `claude/permission-timeout` | Minutes a question waits for your y or n, 10 |
| `claude/folder` | The folder a new conversation works in; unset, the folder of the buffer you start from |
| `claude/model` | The model to ask for; unset, Claude Code's own choice |
| `claude/program` | The Claude Code program, `claude` |

With the default, Claude can read, search and edit, and asks before a
command such as `make test` unless `claude/allowed-tools` covers it.
Something refused without asking you (with `claude/ask-permission?`
off, or in `dontAsk` mode) is noted as `not allowed: Bash: git push`,
so you can widen the settings and ask again.

Dot asks through a small helper, `dot/claude-permit.janet`, that Claude
Code runs for each turn as an MCP server; it passes the question to Dot
over a socket only you can use, which is open only while Claude is
answering.

## Setting up

Claude Code needs installing and signing in once, from a terminal:

```
curl -fsSL https://claude.ai/install.sh | bash
claude
```

The first run asks you to sign in with your Claude account. On a
machine with no browser it gives a link to open on another machine and
asks for the code that page shows. After that, Dot can run it.

## Carrying on a conversation from elsewhere

A conversation begun outside Dot can be carried on by its id with
`claude/resume-conversation`: one from Claude Code in a terminal, or a cloud session
brought to this machine with `claude --teleport <session-id>`, run in a
checkout of the same repository. What was said before isn't shown in
Dot, but Claude has it. A teleported session is a copy: what you do
with it here doesn't appear in the cloud session.

# Shell commands

Both kinds run with your shell (`$SHELL`, or `sh`) in the folder of the
current buffer: its file's folder, or the folder the file manager is
showing. `buffer/pwd` (spc+x, then pwd) says what that folder is, and
`buffer/cd` changes it for the buffer you're in; in the file manager, it shows the folder you give. They have nothing to read from, so a command that waits for
typing gets end of input. Output and errors come together, without
colour codes.

**spc+sh** runs a command and waits. The display says "running" until
it's done; spc+123456 stops it, along with anything it started. Then:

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

# Places, bookmarks and recent files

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
| spc+f r | Recent files, newest first: name, how far through, when. Return opens one where you left it. Also "recent files" on the spc+13478 menu |

It's all kept in `~/.dot.d/places.jdn`, as data. `places/remember?`
turns it off; `places/limit` (300) is how many files are remembered.
Bookmarks in a file you go on editing stay on their line numbers, not
with their text.

# Stopwatch

`stopwatch/start` (spc+x, then stopwatch) gets the stopwatch ready:
any key starts it (spc+123456 instead cancels), and the key does nothing
else. It then shows the time going by, changing every second (the
`stopwatch/refresh-interval` setting: 0.1 for tenths, 0.01 for
hundredths). Any key stops it: the time, to a
thousandth of a second, is said as a message, "stopwatch: 1:05.432",
and put in the copy ring, so spc+p pastes it. The key does nothing
else.

# WiFi

`wifi` on the spc+13478 menu (or `wifi/networks`) lists the networks in
range, strongest first, then those saved but not in range. A * marks the
one joined. It needs NetworkManager.

| Keys | Action |
| --- | --- |
| return (dot 8) | Join the network, asking for its passphrase if it's new; on the one joined, leave it |
| d / x | Mark a saved network to be forgotten / forget those marked |
| g | Look again |
| h | Join a network that hides its name |
| o | WiFi off, or on again |

A passphrase is typed in computer braille (your code table). Dot gives
it to NetworkManager in private and doesn't keep it. A network that
can't be joined isn't saved. Those that need a login (802.1X) can't be
joined from Dot yet.

# Bluetooth

`bluetooth` on the spc+13478 menu (or `bluetooth/devices`) lists the
devices connected, those paired, and any others found. A * marks those
connected. It needs BlueZ.

| Keys | Action |
| --- | --- |
| return (dot 8) | Connect the device, pairing first if it's new; on one connected, disconnect it |
| d / x | Mark a paired device to be forgotten / forget those marked |
| g | Look for devices, for `bluetooth/scan-seconds` (10) |
| o | Bluetooth off, or on again |

Pairing may ask whether the device shows a certain code, ask for a code,
or tell you one to type on the device.

Your braille display may be on Bluetooth too. Dot won't disconnect or
forget the one BRLTTY is using, or was told to use, nor turn Bluetooth
off while it's connected. Anything else that could be a display, a
keyboard say, is only disconnected or forgotten once you've typed yes.

# The web

Dot reads web pages through Chromium, run without a window. For each page
it asks for the accessibility tree, the page as a screen reader sees it,
and shows it with the document viewer: headings to fold and jump
between, links to follow, lists, tables and images by their
descriptions. It needs `sudo apt install chromium-headless-shell`;
`web/program` names another Chromium, such as the whole browser
(`chromium`), which a few sites treat better.

Choose web on the spc+13478 menu, or run `web/open`, and give an address
(`example.com` will do) or words to search for (`web/search` searches
too). The page opens as a document:

| Keys | |
| --- | --- |
| spc+35 / spc+26 | Next / previous heading; return folds a section |
| routing key on a link | Follow it, in the same buffer |
| backspace (dot 7) | Back to the page before |
| spc+m l | The page's links, to pick one |
| d | Download what the link at the cursor leads to, to a file: you're asked where, its own name offered. It comes in the background, with the page's cookies for it, as if you'd followed it signed in |
| spc+m d | The downloads under way: each file, how much has come of how much, and the percentage, kept up to date once a second. "no downloads" if there are none |
| m | The page's main content, where reading starts |
| spc+m o | Open another address, or search |
| spc+m g | Fetch the page again |
| spc+m a | Say the page's address |
| spc+f s | Save the page as you read it, in braille |
| spc+f S (dots 2347) | Save the page's source: its HTML as it stands now, with what its scripts have added. The name offered is the page's title |

Searches go to the address in the `web/search` setting, Marginalia to
start with: a small, independent search engine, best for blogs, manuals
and small sites, and weak on news and shops. Most of the big ones turn
Dot's Chromium away as a robot.

For results from the whole web, Dot can use Brave's search service,
which is made for programs. It needs a key of your own, from
`https://api-dashboard.search.brave.com`; Brave asks for a payment card,
and charges past a monthly allowance. Run `web/search-key` and put the
key in, and searches go there from then on; run it again with nothing
put in to go back to `web/search`. The key is kept in
`~/.dot.d/web/brave-key`, which only you can read. Each result is a
heading that's a link, so spc+35 goes from one to the next and return
follows it; "more results" is at the end. `web/search-country` (`AU`,
say) favours a country's results.

Chromium keeps its cookies and logins in `~/.dot.d/web/profile`, and
stops when the last page is closed. `DOT_WEB_LOG=file` logs everything
said with Chromium, for finding what went wrong.

A page that says where its main content is opens there, at its top
heading; what comes before is still above. A page on the web can't lead
to this machine's own files.

## Fields and buttons

They read as what they are, their name, and what they hold: `field:
Name: Ben`, `checkbox: Agree: off`, `button: Send`.

| Keys | |
| --- | --- |
| return (dot 8), or a routing key | Use the field or button (elsewhere, return folds) |
| n / p | The next / previous field or button |
| spc+m f | The page's fields and buttons, to pick one |
| spc+m s | Press Enter in the field, which sends most forms |

A button, checkbox or the like is pressed. A field asks for what goes in
it, starting from what it holds (a password starts empty); a choice is a
menu. A field of several lines opens in a buffer: spc+m s puts it in the
page, and closing the buffer leaves the page as it was. A date is typed
as 2026-11-30.

After each, the page is read again and shown as it is now, with your
place kept; folds open again. What its status lines or alerts then say
comes as a message, and a question it asks (a confirm box, say) is asked
at a prompt. A window it opens comes to the same buffer, with backspace
to go back.

Still to come: pages that change by themselves as you read (spc+m g
fetches one again), and frames that Chromium keeps in another process,
as it may with those from other sites.

# Project Gutenberg

Project Gutenberg's books, found by author or title and saved as epubs
to read in Dot. It needs curl and gzip.

Choose gutenberg on the spc+13478 menu, or run `gutenberg/find-books`. Press a
for author or t for title, then type some words of it: every one must be
there, in any order, capitals and accents aside. `wodehouse p` or `jeeves`
will do.

The books that match are listed by title. Return on one asks where to
save it, with a name ready, and fetches it while you carry on.

Nothing you look for leaves your computer. Gutenberg publishes its
catalogue for programs to use; the app fetches it the first time (under
6 MB), searches its own copy, and fetches a new one when that is a month
old. `gutenberg/refresh` does so at once. Recordings are left out.

| Setting | What it does |
| --- | --- |
| `gutenberg/languages` | Codes of the languages to list, `en`; empty for all |
| `gutenberg/folder` | Where books are saved unless you say otherwise, `~` |
| `gutenberg/days` | How old the catalogue may get, 30 |
| `gutenberg/mirror` | The mirror it all comes from |

Gutenberg's books are free of copyright in the USA. Elsewhere it depends
on where you are, often on how long ago the author died.

# Games

Games made for one line of braille: each lays its board along the line and waits for you to read it. All four are on the spc+13478 menu.

## FourFall

Falling blocks. A braille cell is four dots high, so the well is four dots wide, lying on its side along the display. The floor is the left end of the line. Pieces, the seven shapes of four squares, come in at the right and slide leftwards towards the floor. Each cell holds two rows of the well: its left column (dots 1 2 3 7) is the row nearer the floor, its right column (dots 4 5 6 8) the one beyond. Fill a row, all four dots of a column, and it goes; everything beyond it moves in to close the gap.

Choose fourfall on the spc+13478 menu, or run `fourfall/play`. The line
is the well (ten cells unless you change it), a blank cell, the next
piece in two cells, a blank, and how many rows you have cleared.

| Keys | |
| --- | --- |
| dot 1, dot 3 | Move the piece up, down the cell (towards dot 1, towards dot 7) |
| dot 2, dot 5 | Turn it one way, the other |
| dot 4 | One step towards the floor |
| space | All the way to the floor |
| dot 8 | Pause; dot 8 again carries on |
| spc+123456 | Stop |

When the game ends, its rows, level and score are a message, and your
best score is kept in `~/.dot.d/fourfall.jdn`.

### Settings

In Customise, under fourfall:

| Setting | |
| --- | --- |
| `fourfall/timed?` | On, pieces fall by themselves. Off, a piece moves only when you move it, and lands when dot 4 can take it no further: as long as you like to read the line. |
| `fourfall/speed` | Seconds a step takes at the first level (1.5); each level is a tenth quicker. |
| `fourfall/depth` | How deep the well is, in cells (10, so 20 rows). |
| `fourfall/rows-a-level` | Rows to clear for each new level (10). |
| `fourfall/blink-piece?` | Whether the falling piece blinks with the cursor, to tell it from what has landed. |

## Codebreaker

Dot thinks of a code, four letters from a to f unless you change it, and you guess it. Each guess is marked with how close it came, and you have ten guesses.

Choose codebreaker on the spc+13478 menu, or run `codebreaker/play`.

The line is your guess as you type it, a blank, how many guesses you
have left, then your earlier guesses, the last first, each after a
blank. In the guess, dots 3 6 stand for a letter still to come, and
dots 7 8 blink where the next one goes.

Each earlier guess has its clue, as `codebreaker/clues` says:

- **counts** (the usual game): a cell after the guess. A dot in its
  right-hand column (4 5 6 8, from the top) for each letter in its
  right place; a dot in its left-hand column (1 2 3 7) for each letter
  in the code but in the wrong place. Which letters they are is for you
  to work out. A code longer than four letters has two clue cells.
- **places** (an easier game): no clue cell. Each letter of the guess
  has dot 8 if it's in its right place, dot 7 if it's in the code
  somewhere else.

A letter guessed more times than the code has it counts only as many
times as the code has it.

| Keys | |
| --- | --- |
| a to h | Put a letter in the guess |
| dot 7 | Take out the letter before the cursor |
| dot 8 | Make the guess, once it's whole |
| routing key | On a letter of the guess, move the cursor there to change it; on an earlier guess, copy it into the guess |
| panning keys | Through earlier guesses that don't all fit |
| spc+123456 | Stop |

A computer keyboard's letters, Backspace, Enter, Escape and the left
and right arrows work too.

When the game ends the code shows in place of the guess, and dot 8
starts another. How many games you've won of how many played is kept
in `~/.dot.d/codebreaker.jdn`.

### Settings

In Customise, under codebreaker:

| Setting | |
| --- | --- |
| `codebreaker/pegs` | How many letters the code has (4). |
| `codebreaker/letters` | How many letters it's made from, from a (6, so a to f; at most 8). |
| `codebreaker/guesses` | How many guesses you have (10). |
| `codebreaker/repeats?` | Whether a letter can be in the code more than once (on). |
| `codebreaker/clues` | counts or places, as above (counts). |

## Backgammon

Backgammon against Dot. New to the game? `doc/backgammon.md` explains it from scratch, on this board (`backgammon/rules` opens it).

Choose backgammon on the spc+13478 menu, or run `backgammon/play`.
### The line

The 24 points lie along the line, your home board at the left:

```
off  1-6  |  7-12  bar  13-18  |  19-24  off   dice
```

That's 29 cells for the board, a blank, then the dice still to play:
34 cells at most, so on a 40-cell display it all fits. On a shorter one
the panning keys move along it.

You move leftwards, from 24 towards 1, and bear off past the left end,
into your off cell. Dot moves rightwards and bears off past the right
end, into its off cell.

Each point is one cell. Your checkers fill its left-hand column (dots 1
2 3 7) from the top, and Dot's fill its right-hand column (dots 4 5 6
8). A fifth to eighth checker spills into the other column from the
top, so on a busy point the full column tells you whose they are; past
eight, every dot is up, and spc+routing gives the number. The off cells
count the same way.

The two cells marked `|` above are dots 7 8, and so is the bar while
it's empty. With checkers on the bar, yours are in its left-hand column
and Dot's in its right.

The dice are lettered numbers, a for 1 up to f for 6. Doubles show four
dice, and a die goes from the line once it's used.

### Moving

Press the routing key on one of your points, or on the bar, to pick up
a checker: the point blinks. Then press the routing key on the point it
goes to, or on your off cell to bear it off. If the move needs both
dice (8 to 4 with a 3 1, say), it's made with both. The same routing
key again puts the checker back down.

Only moves the rules allow are taken: a checker on the bar comes in
first, both dice are played where they can be, and if only one can be,
it's the higher where possible.

When you've played what you can, dot 8 ends your turn. Dot plays, and
a message says what it rolled and played, then what you've rolled: for
example `Dot 3 1: 17/20 19/20; you 6 5`. Points are numbered your way
round, and `*` marks a hit. If you rolled no move, dot 8 passes.

| Keys | |
| --- | --- |
| routing key | Pick up a checker, then put it down where it goes |
| spc+routing | What's on that point, in words |
| dot 7 | Take back a move this turn |
| dot 8 | End your turn |
| p | The pip counts |
| r | Dot's last move again |
| h | A hint: what Dot would play in your place |
| panning keys | Along the line, where it doesn't fit |
| spc+123456 | Stop |

A computer keyboard's letters, Backspace, Enter and Escape work too.

Stopping keeps the game, and `backgammon/play` carries on from the
start of the turn you stopped in. `backgammon/new-game` starts afresh.

### Scoring

There's no doubling cube. A game is a point, a gammon (the loser has
borne off none) two, a backgammon (and still has a checker on the bar
or in the winner's home board) three. Your points and Dot's are kept in
`~/.dot.d/backgammon.jdn`.

### How Dot plays

Dot tries every way to play its roll and picks the one that leaves the
best position by a simple reckoning: the race, the points it holds
(more for those in its home board), how long a run of them it has, and
its single checkers, by how many rolls would hit them and what being
hit would cost. It isn't strong, but it won't give much away.

## Chess

Chess against an engine that speaks UCI, the usual protocol between chess programs and the boards that drive them: Stockfish unless you say otherwise (`sudo apt install stockfish`). Dot keeps the rules itself, so it knows your moves are legal and can write the engine's in notation.

Choose chess on the spc+13478 menu, or run `chess/play`.

### The board

The line shows the board a few ranks at a time, as many as fit: four
on a 40-cell display, two on a 20-cell one, all eight on 80 cells. The
panning keys move between them. Playing white, the first four are
ranks 8 to 5, the far side of the board; panning shows ranks 4 to 1,
your side. Playing black, it's the other way round, and each rank runs
from h to a, so the board is always as you'd see it from your side.

Each rank is its number as a lower digit, then its eight squares from
your left:

| Rank | Lower digit |
| --- | --- |
| 1 | dot 2 |
| 2 | dots 2 3 |
| 3 | dots 2 5 |
| 4 | dots 2 5 6 |
| 5 | dots 2 6 |
| 6 | dots 2 3 5 |
| 7 | dots 2 3 5 6 |
| 8 | dots 2 3 6 |

A piece is its letter, k q r b n p, with dot 7 if it's yours and dot 8
if it's the engine's. An empty square is blank. To help count across a
rank, turn on `chess/dark-squares?`, and empty dark squares show dot 3.

While the engine thinks, dots 7 8 blink after the board.

### Moving

There are two ways, and you can use either at any time:

- **Routing keys:** press the routing key on one of your pieces to pick
  it up; it blinks. Then press the one on the square it goes to. The
  same piece again puts it down; another of yours picks that up
  instead. A pawn reaching the far side becomes a queen; to choose
  anything else, type the move.
- **Typing:** type the move and press dot 8. It shows on the line as
  you type, and dot 7 takes out the last letter. Dot understands the
  usual notation and from-to squares: `e4`, `nf3`, `exd5`, `o-o`,
  `o-o-o`, `e8=n` or `e8n`, `g1f3`. Capitals, x, + and = don't matter.
  A rank can be a lower digit, an ordinary digit from a keyboard, or
  the letter of its number: `ed` is e4.

Lower case can't always tell a bishop from the b-pawn: `bxc4`, say,
when both could take on c4. Dot then asks you to give the move from
square to square, `b3c4`.

The engine's move comes as a message in notation, such as
`chess: engine Nf6`, with `+` for check and `#` for mate.

| Keys | |
| --- | --- |
| routing key | Pick up a piece, then put it down where it goes |
| letters, digits | Type a move |
| dot 8 | Make the typed move |
| dot 7 | Take out the last letter typed |
| spc+routing | What's on that square, in words |
| spc+p | The pieces, in words: `you: K e1, Q d1, R a1 h1, ...` |
| spc+m | The moves so far: `1. e4 e5 2. Nf3` |
| spc+l | The engine's last move again |
| spc+h | A hint: the engine's move in your place |
| spc+t | Take back your last move and the engine's reply |
| panning keys | Through the ranks |
| spc+123456 | Stop |

With a computer keyboard in typing mode, letters, digits, Backspace,
Enter and Escape work as you'd expect, and Alt with p, m, l, h or t is
the same as spc with it.

### Ending, stopping and saving

The game ends at checkmate, stalemate, the same position three times,
fifty moves without a capture or a pawn move, or when neither side has
enough left to mate. The message says how, and dot 8 starts another
game. Your wins, losses and draws are kept in `~/.dot.d/chess.jdn`.

Stopping keeps the game, and `chess/play` carries on with it.
`chess/new-game` starts afresh. `chess/save-pgn` saves the game going
on, or the one stopped, as a PGN file, the usual format for chess
games, in `~/.dot.d/chess`.

### Settings

In Customise, under chess:

| Setting | |
| --- | --- |
| `chess/engine` | The engine to play: its name or path, and anything it needs after it (`stockfish`; `gnuchess --uci` for GNU Chess). |
| `chess/skill` | How well the engine plays, 0 to 20 (3). Stockfish at 20 is far beyond any human. |
| `chess/think-time` | Seconds the engine thinks over each move (1). |
| `chess/colour` | white, black or random (white). |
| `chess/dark-squares?` | Dot 3 on empty dark squares (off). |

# Man pages and info manuals

The system's own documentation, read in Dot. Both are on the spc+13478
menu, and by name.

`man` asks for a page: a name (`ls`), a section then a name (`3 printf`),
or `printf(3)`. It starts with the word under the cursor, and spc+45
completes names. The page is man's own, with its indentation taken in
(two cells a level) and each paragraph on one line, wrapped by the
display. It reads in your text table, as prose does.

`info` asks for a manual (`coreutils`) or a topic (`ls`, `sort`): a
topic is found in the directory of manuals, else as a node called
"ls invocation" or "Invoking ls" in any manual. Nothing at all gives the
directory itself, every manual on the computer by section. Dot reads the
`.info` files itself, so no info program is needed. It shows one node at
a time, with paragraphs joined into one line each.

| Keys | Man | Info |
| --- | --- | --- |
| return | Show the page named under the cursor (`dircolors(1)`) | Follow the reference under the cursor (a menu entry or `*note`) |
| n / p | Next / previous reference | Next / previous reference |
| spc+35 / spc+26 | Next / previous heading | Next / previous heading (and the menu) |
| backspace | Back to the buffer before | Back to the node before, where you were in it |
| f / b | | Next / previous node |
| u | | Up to the node this is part of |
| t / d | | The manual's first node / the directory |
| l | | Back, as backspace |
| spc+i | | Which manual and node this is |

Each man page is a buffer of its own ("man ls"); info has one buffer,
which remembers the way you came.

# Small utilities

Run by name, with spc+x:

| Command | What it does |
| --- | --- |
| `buffer/pwd` | Say the folder this buffer works in |
| `buffer/cd` | Change it (see Shell commands) |
| `buffer/revert` | Read the buffer's file again, after asking if you've changes that would be lost |
| `buffer/save-some` | Save the files with changes, asking about each |
| `editing/insert-date` | Put today's date at the cursor (Thursday 4 December 2026); with spc+u first, the time too |
| `buffer/copy-file-name` | Put the whole path of the buffer's file in the copy ring, for spc+p |
| `buffer/rename` | Give the buffer another name; its file keeps its own |
| `editing/delete-blank-lines` | On a blank line, delete those around it but one, or that one if it's alone; on a line with text, those after it |

# Writing tools

| Keys | Action |
| --- | --- |
| spc+f w | Count words, characters and lines: in the region if there's a mark, else the buffer |
| spc+ch (spc+16) | Check spelling from the cursor to the end |
| spc+f g | Find text in the files of this buffer's folder and the folders inside it; return on a line opens the file there |
| spc+f e | Export this buffer to another format |

**Spelling** uses aspell (`brew install aspell`) or hunspell; the
`writing/spell-program` and `writing/spell-language` settings (aspell, en_AU) choose. At
each word the checker doesn't know, a menu opens on the word and the
text around it. The suggestions are on the lines after; return on one
replaces the word. From any line of the menu:

| Key | Action |
| --- | --- |
| s | Skip this word |
| Full cell (dots 123456) | Skip it everywhere in this check |
| a | Add it to your dictionary |
| n | Type a correction, starting from the word as it is |
| spc+123456 | Stop checking |

The same four are the last lines of the menu, for return. Print
buffers only.

**Export** runs pandoc the other way. The name you give decides the
format: `.docx` (offered by default), `.odt`, `.html`, `.epub`, `.rtf`
and the rest of what pandoc writes; PDF needs a LaTeX installation.
Markdown, HTML, Org, LaTeX and reStructuredText files are read as what
they are. Anything else is plain text: each paragraph (lines up to a
blank line, or every line where lines are kept) becomes a paragraph,
and asterisks and the like are left as they are. Braille buffers aren't
exported; they save as they are, `.brf` for braille ASCII.

# Viewing documents

`document/view` (run by name, spc+x) shows a document as braille to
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
and fills in behind you; spc+i spc+i says how far it has got.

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
| spc+i spc+i | The heading you're under, which of how many, and what this line is |
| spc+f a | Save as Unicode braille (`.brf` for braille ASCII); the buffer becomes that file, editable |

Folding works as Org's does. A heading's section runs to the next
heading of its level or higher; folding hides lines and changes
nothing. A heading with something folded away under it ends in an ellipsis, as
the document's table writes one: ⠲⠲⠲ in UEB, ⠄⠄⠄ in G3M (the `:folded`
style's `:after`, to change with `document/define-style`), and
spc+i spc+i says how many lines are out of sight. spc+35 and spc+26 move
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
| Bullet list | A bullet (•) before each item, in the document's table: ⠸⠲ in UEB, ⢎⡱ in G3M; a list inside a list is indented 2 cells |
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

## Changing how elements look

The common choices are settings, in the documents group of Customise:

| Setting | Choices |
| --- | --- |
| `document/paragraphs` | `blank-line`, `indent` (two cells, no blank line), `plain` |
| `document/run-in-headings` | The level from which headings run in (4); 7 for none |
| `document/emphasis?` | Indicators on or off |
| `document/tables` | `rows`, or `cells`: a cell a line, after its column's heading |
| `document/table` | The translation table, if not your output table |
| `document/code-table` | The table for code, both code blocks and code within a line. Unset, code blocks use `code-table` (computer braille) and code within a line is the document's table, uncontracted |
| `document/styles` | Your own changes, as data (below) |

Settings take effect when a document is next shown: `document/redisplay`
shows this one again. Claude's answers are shown the same way, so these
settings apply to them too.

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

# Janet mode

For reading and writing Janet, Dot's own source included:

| Keys | Action |
| --- | --- |
| spc+17 / spc+48 | Previous / next top-level form (a definition) |
| spc+26 / spc+35 | Back / forward a form |
| spc+236 | Up to the start of the form holding the cursor |
| spc+e | Evaluate the form before the cursor, insert the result |
| spc+2356 | Evaluate it, show the result |
| spc+45 | Complete the name before the cursor |
| spc+h f | Describe a function, starting from the name under the cursor |
| spc+h ⣋ | Describe the one under the cursor straight away; on a command's keyword (`:open-file`), the command |

Anywhere, by name with spc+x:

| Command | What it does |
| --- | --- |
| `eval/expression` | Type a Janet form and see its result |
| `eval/region` | Evaluate the forms in the region |
| `eval/this-buffer` | Evaluate the whole buffer: a module you're changing, so what it defines takes effect now |
| `eval/backtrace` | Show where the last error came from, its stack trace |
| `repl/eval-region` / `repl/eval-buffer` | Evaluate the region, or this buffer, in the Janet REPL (below), where what it printed and its value are kept; the value is said where you are too |

Whatever way a form is evaluated, what it prints comes first, then its
value: evaluating `(do (print "hi") 42)` says `hi => 42`. An error is
said in one line, and `eval/backtrace` shows the rest.

## Tags: going to definitions

A tags table says where each top-level definition is, so you can go
straight to one, in whatever file it is. Three have keys under spc+j:
spc+j d asks for a name, spc+j ⣙ (d with 78) takes the name at the
cursor, and spc+j backspace (dot 7) comes back, as backspace does in
the file manager. The rest are by name, with spc+x:

| Command | What it does |
| --- | --- |
| `tags/build-file` | Make a tags table for a file or a folder: for a folder, asks whether to take in the folders inside too |
| `tags/goto-definition` | Type a name (spc+45 completes from the table) and go to where it is defined |
| `tags/goto-this-definition` | Go to where the name at the cursor is defined |
| `tags/set-local-table` | Choose the table this buffer uses: a tags file, or a folder with one |
| `tags/set-global-table` | Choose the table every other buffer uses |
| `tags/go-back` | Go back to where you were before the last jump to a definition; again, to before the one before |

`tags/build-file` has Universal Ctags make the table
(`sudo apt install universal-ctags`; the `tags/ctags-program` setting names
it if it isn't `ctags` on your PATH), so every language ctags knows
has tags: C, Python, shell, Markdown headings and well over a hundred
more. Janet, which ctags doesn't know, Dot teaches it: a definition is
any form at the start of a line that begins with def or var, by kind:
`defn` a function, `defmacro` a macro, `def` and `var` a variable,
`defcommand` a command, and the rest (`defsetting`, `defmode` ...) a
definition.

For a folder the table is a file named `tags` in that folder; hidden
folders and `build` are left out. For a single file, only that file's
definitions are replaced: in the table in use if the file is in its
folder or one inside it, otherwise in a `tags` file next to it. The
first table you make becomes the global one.

The table is the `tags/table` setting, so a folder's `.dot` file can
choose one for everything in it. A table ctags made outside Dot works
as well.

Going to a name opens its file, or uses the buffer already showing it,
and puts the cursor on the name. A name defined in several places gives
a menu of them, each its file, kind and line. In Janet,
`tags/goto-this-definition` drops a module prefix that isn't itself defined,
so `buf/goto` finds `goto`, and a keyword finds the command of that name:
on `:open-file` it goes to `buffer/open-file`.

## Buffers you talk with

A conversation with Claude, the Janet REPL and a story are all
interaction buffers. What was said is above, to be read and copied but
not changed. What you type is at the end, and return (dot 8, spc+8, or
Enter) sends it. These work the same in all of them:

| Keys | Action |
| --- | --- |
| spc+m p, or spc+m spc+1 | Bring back what you sent before this |
| spc+m n, or spc+m spc+4 | What you sent after it; past the last, what you were in the middle of typing |

Claude's spc+m n starts a new conversation, and a story's sends one key,
so there it's spc+m spc+4. On a computer keyboard they're Alt+m with p,
n, or the up and down arrows.

What you type is shown in the input table, and what's above in the
output table (a conversation's answers in the document tables).

Settings can be given for all of these at once, for one kind, or for one
buffer; the nearest wins. In init.janet:

```janet
(settings/set-for-mode :interaction :input-table "g3m.janet")     # all of them
(settings/set-for-mode :janet-repl :interaction/save-history? true) # one kind
```

`:claude`, `:janet-repl` and `:intfiction` are the kinds. The REPL is
for code, so a table set for all of them leaves it alone. It uses
Janet's tables, computer braille unless you choose another, for all
Janet code or for the REPL only:

```janet
(settings/set-for-mode :janet :input-table "en-gb-comp8.ctb")
(settings/set-for-mode :janet-repl :output-table "en-gb-comp8.ctb")
```

`:program` in place of `:janet` is all code, in any language. For one
buffer, use `settings/change` there. With `interaction/save-history?`
on, what you send is kept in `history/` in your Dot folder, to be
brought back next time; it's off unless you say so, and an incognito
conversation's is never saved. `interaction/history-limit` is how many
are kept (200).

## The Janet REPL

`janet repl` on the spc+13478 menu (or `repl/show`) is a buffer for
trying Janet a form at a time. Type a form at the end and press return:
if it's whole, it's evaluated, and what it printed and its value
(`=> 3`) follow it; if not, return starts a new line of it. What's above
can be read and copied, but not changed. spc+m p and spc+m n bring back
what you typed before (see [Buffers you talk
with](#buffers-you-talk-with)). `eval/this-buffer` refuses here, as the REPL's buffer is a
record of what was said, not a program. It runs in the same environment as init.janet,
with every Dot module's names, so it can look at and change Dot as it
runs. The `janet` buffer (`janet`, by name) is for writing Janet to
evaluate a form at a time with spc+e, as Emacs's `*scratch*` is.

## From another computer, or a terminal

`dot --repl 9365` also serves a REPL on that port, to this computer only,
in the same environment. From another console:

```
janet -e '(import spork/netrepl) (netrepl/client "127.0.0.1" 9365)'
```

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
under the first element in square and curly brackets. `editing/indent-line`
(by name) indents the current line. In other modes a new line starts
under the one above.

spc+i adds the definition holding the cursor and how deeply nested it
is: "Janet, in defn render-buffer, depth 3". Strings, long strings and
comments are skipped when moving by form, so a bracket inside them never
misleads it.

# Language modes

Python, YAML, C, Rust and shell scripts each have a mode, a program mode
that knows a little of the language: where its definitions are, what
holds a line, and how far in a new line goes. They open by name (`.py`
and `.pyw`; `.yaml` and `.yml`; `.c` and `.h`; `.rs`; `.sh` and `.bash`),
and Python and shell scripts by their `#!` line too.

| Keys | Action |
| --- | --- |
| spc+17 / spc+48 | Previous / next definition: a function, class, struct, impl and so on; in YAML, the previous / next key at this level or above |
| spc+236 | Up to the line holding this one (the nearest line above indented less) |
| return | A new line, indented: as far as the line above, a step further after a line that opens a block (`:` in Python and YAML, `{` in C and Rust, `then` or `do` in shell), a step less for one that closes it (`else`, `}`, `fi`) |
| spc+m r | Run the file (not YAML): `python3`, `sh`, `cc` then the program, `cargo run` for Rust (in the crate); the output comes in `*Async Shell Output*` |

A step is the smallest indentation the file already uses, else the
language's usual one (four, two in YAML). `editing/indent-line` (by name) indents
the current line the same way.

spc+i says what holds the cursor and how far the line is indented:
"Python, in method save, in class Store, indent 8". In YAML it gives the
path to the key: "server.ports[1].proto, indent 6".

The `language/run-command` setting (group programs) replaces the way a
file runs, for one file or a folder in its `.dot`: `%f` is the file,
`%n` its name without the extension, for example `"make %n && ./%n"`.
Dot offers to save the file first.

## Indentation as a number

Indentation shown as blank cells can take half the display. With the
`indent-display` setting (group display) at `number`, a line kept as it
is (program source of any kind) shows how far in it is as a number at the
left end of the display, then a blank, then the line from its first
character, as the isearch indicator shows on the left. Routing keys land
where they should. A line with no indentation shows as it is. At
`blanks`, the default, indentation is shown cell for cell.

# Translation engines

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

janet-braille is a Janet library of its own, installed for the whole
system. In its folder:

```
sudo jpm install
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

Tables are read once and kept. After changing a table file, liblouis's
or janet-braille's, run `translation/reload-tables` (spc+x) to read every table
again without restarting Dot. If the current buffer's table no longer
loads, it says why.

# Translation rules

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