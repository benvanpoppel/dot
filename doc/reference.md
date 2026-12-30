---
title: Dot reference
---

Everything here is written out by `make reference` from the descriptions in Dot's source, so it describes the Dot it was made from. Read it in Dot with `view-file`: c folds it to its sections, return opens the one you are on, o lists every entry, and search in that list finds a name.

# Commands

Run any command by name with spc+123456. Keys are the ones Dot binds itself; a mode's keys work in buffers of that mode.

## `apps/menu`

Choose an application to run.

Keys: spc+13478.

## `archive-mode`

Switch this buffer to Archive mode: A tar archive, looked through like a folder.

## `archives/compress`

Compress or decompress: unpack the packed file under the cursor here, or pack the marked entries (or this one).

Keys: z in Files mode.

## `archives/open`

Go into the folder, or open the file, under the cursor.

## `archives/unpack`

Unpack the whole archive into the folder it's in.

Keys: z in Archive mode.

## `backgammon/new-game`

Start a new game of backgammon, leaving any game stopped.

## `backgammon/play`

Play backgammon against Dot, the board along the line, your home at the left. Routing keys pick up a checker and put it down, dot 7 takes a move back, dot 8 ends your turn; p the pips, r Dot's last move, h a hint. spc+123456 stops; this carries on a game stopped.

## `backgammon/rules`

Read how backgammon is played, explained from scratch on Dot's board.

## `bluetooth/devices`

List Bluetooth devices. Return connects one, pairing first if it's new, or disconnects one connected (a \* marks it); d marks a paired one to be forgotten and x forgets those marked; g looks for devices; o turns Bluetooth off or on. Your braille display is never disconnected.

## `braille-mode`

Switch this buffer to braille mode: braille cells in, braille cells out, no translation. For an empty buffer or one already in braille; a print buffer has spc+b t b to make a braille copy.

## `buffer/backward`

Show the buffer you were looking at before this one; again goes further back.

Keys: spc+23; 7 in Man mode.

A number given first with spc+u repeats it.

## `buffer/bury`

Leave a buffer without closing it, this one if none is given: show the one you were looking at before, and put this one at the back of the queue. Returns the buffer now showing, or nil if there is no other.

Keys: alt+f alt+q, alt+f q, q, spc+f q; 7, escape in Help mode.

## `buffer/cd`

Change the folder this buffer works in: where shell commands run, and where spc+f o and the like start. In the file manager, show that folder.

## `buffer/copy-file-name`

Put the whole path of this buffer's file (or the folder it shows) in the copy ring, for spc+p.

## `buffer/create`

Make a new empty buffer.

Keys: alt+f alt+c, alt+f c, spc+f c.

Asks for: name (string).

## `buffer/forward`

Show the buffer at the back of the queue: the one spc+23 last left, or the one not looked at for longest.

Keys: spc+56.

A number given first with spc+u repeats it.

## `buffer/info`

Say where you are and what the buffer is: its name, position, state, modes, and whatever the modes add (like Emacs's mode line).

Keys: alt+i alt+i, alt+i i, spc+i i, spc+i spc+i.

## `buffer/insert-file`

Insert a file's contents at the cursor.

Keys: alt+f alt+i, alt+f i, spc+f i.

Asks for: path (file).

## `buffer/kill`

Close this buffer.

Keys: alt+f alt+k, alt+f k, spc+f k; q, q in Help mode.

## `buffer/manager`

List buffers; return shows one.

Keys: alt+f alt+m alt+b, alt+f alt+m b, alt+f m alt+b, alt+f m b, spc+f m b.

## `buffer/open-file`

Open a file.

Keys: alt+f alt+o, alt+f o, spc+f o.

Asks for: path (file).

## `buffer/open-file-at-cursor`

Open the file named at the cursor, its path from this buffer's folder if it doesn't start / or ~. Written file:line or file:line:column, as compilers, tests and grep give it, it goes to that line. A file already open is shown, not opened again.

Keys: alt+f O, spc+f 13578.

## `buffer/pwd`

Say the folder this buffer works in: where shell commands run, and where spc+f o and the like start.

## `buffer/rename`

Give this buffer another name. Its file keeps its own.

## `buffer/revert`

Read this buffer's file again, as it is now, after asking if you've changes that would be lost. The cursor stays where it was, as near as it can.

## `buffer/save`

Save the buffer to its file.

Keys: alt+f alt+s, alt+f s, spc+f s.

## `buffer/save-as`

Save the buffer to a new file. A buffer with no file, or still named after the file it had, takes the new file's name.

Keys: alt+f a, alt+f alt+a, spc+f a.

Asks for: path (file).

## `buffer/save-some`

Save the files with unsaved changes: each, y saves it and n leaves it.

## `buffer/switch`

Show a buffer by name.

Keys: alt+f alt+b, alt+f b, spc+f b.

Asks for: buf (buffer).

## `c-mode`

Switch this buffer to C mode: C source.

## `chess/new-game`

Start a new game of chess, leaving any game stopped.

## `chess/play`

Play chess against an engine, the board along the line a few ranks at a time. Routing keys pick up a piece and put it down, or type a move and press dot 8. spc+p the pieces, spc+m the moves, spc+h a hint, spc+t take back; spc+123456 stops, and this carries on a game stopped.

## `chess/save-pgn`

Save the game going on, or the one stopped, as a PGN file in the chess folder in Dot's home.

## `claude-mode`

Switch this buffer to Claude mode: A conversation with Claude: what was said, and what you're typing at the end.

## `claude/attach`

Attach a text file to what you send next: it goes to Claude whole, after your words. Attaching the same file again replaces it.

Keys: alt+m a, alt+m alt+a, f3+a, spc+m a in Claude mode.

Asks for: file (file).

## `claude/conversations`

List your conversations with Claude, newest first; return opens one, r names one, d marks one for deletion (a - at the start of its line shows it), x deletes those marked.

Keys: alt+m alt+c, alt+m c, f3+c, spc+m c in Claude mode.

## `claude/incognito`

Start an incognito conversation with Claude, working where claude/new would: Dot keeps no copy of it, and Claude Code's own record of it is erased when you close it, start another, or quit. Claude is told not to remember anything from it.

Keys: alt+m alt+i, alt+m i, f3+i, spc+m i in Claude mode.

## `claude/new`

Start a new conversation with Claude, working in this buffer's folder (or the claude/folder setting's).

Keys: alt+m alt+n, alt+m n, f3+n, spc+m n in Claude mode.

## `claude/next-reply`

Move to the start of Claude's next answer.

Keys: spc+35 in Claude mode.

A number given first with spc+u repeats it.

## `claude/open`

Talk with Claude: the conversation that is open, else the last one you had, else a new one.

## `claude/previous-reply`

Move to the start of this answer, or the one before.

Keys: spc+26 in Claude mode.

A number given first with spc+u repeats it.

## `claude/rename-conversation`

Name a conversation, for the list of them: this one, or in that list the one under the cursor. An empty name goes back to what you first said.

Keys: alt+m alt+r, alt+m r, f3+r, spc+m r in Claude mode.

Asks for: name (string).

## `claude/resume-conversation`

Carry on a Claude Code conversation by its id: one begun outside Dot, or brought from the cloud with claude --teleport. What was said before isn't shown, but Claude has it.

Asks for: id (code).

## `claude/set-table`

Show this conversation with another translation table (spc+u first: use it for every document and conversation from now on); empty for the usual one: your output table, else text mode's own.

Keys: spc+b t o in Claude mode.

Asks for: table-name (table).

## `claude/stop`

Stop Claude answering.

Keys: alt+m alt+s, alt+m s, f3+s, spc+m s in Claude mode.

## `codebreaker/play`

Play codebreaker: guess a code of letters, a to f unless you change it. Type a guess and press dot 8; each is marked with how close it came. Dot 7 takes a letter out, routing keys move the cursor or copy an earlier guess, spc+123456 stops.

## `command/back-out`

Back out one level: pending input, then the mark.

Keys: escape, spc+123456.

## `command/execute`

Run a command by name.

Keys: menu, spc+x.

## `command/universal-argument`

Give the next command a number: 4, or 16 if pressed twice, or type digits (with or without the number sign).

Keys: alt+u, spc+u.

## `cursor/beginning-of-buffer`

Move to the start of the buffer.

Keys: alt+l, spc+l.

## `cursor/beginning-of-line`

Move to the start of the line: the display line when paragraphs are reflowed, the line of text when lines matter (the wrap setting).

Keys: alt+k, home, spc+k.

## `cursor/end-of-buffer`

Move to the end of the buffer.

Keys: spc+456.

## `cursor/end-of-line`

Move to the end of the line: the display line when paragraphs are reflowed, the line of text when lines matter (the wrap setting).

Keys: end, spc+46.

## `cursor/next-character`

Move forward one character.

Keys: right, spc+6.

A number given first with spc+u repeats it.

## `cursor/next-heading`

Move to the next heading.

Keys: f4; spc+35 in Document mode; spc+35 in Info mode; spc+35 in Man mode; spc+35 in Markdown mode.

A number given first with spc+u repeats it.

## `cursor/next-line`

Move to the next line: the next display line when paragraphs are reflowed, the next line of text when lines matter (the wrap setting).

Keys: down, left-rocker-down, right-rocker-down, right-scroll-down, spc+4, thumb-right.

A number given first with spc+u repeats it.

## `cursor/next-paragraph`

Move to the start of the next paragraph.

Keys: spc+48.

A number given first with spc+u repeats it.

## `cursor/next-word`

Move to the next word.

A number given first with spc+u repeats it.

## `cursor/previous-character`

Move back one character.

Keys: left, spc+3.

A number given first with spc+u repeats it.

## `cursor/previous-heading`

Move to this heading, or the one before.

Keys: f3; spc+26 in Document mode; spc+26 in Info mode; spc+26 in Man mode; spc+26 in Markdown mode.

A number given first with spc+u repeats it.

## `cursor/previous-line`

Move to the previous line: the previous display line when paragraphs are reflowed, the previous line of text when lines matter.

Keys: left-rocker-up, right-rocker-up, right-scroll-up, spc+a, thumb-left, up.

A number given first with spc+u repeats it.

## `cursor/previous-paragraph`

Move to the start of this or the previous paragraph.

Keys: spc+17.

A number given first with spc+u repeats it.

## `cursor/previous-word`

Move to the previous word.

A number given first with spc+u repeats it.

## `cursor/to-line`

Go to a line: the numeric argument, or ask.

Keys: alt+j alt+l, alt+j l, spc+j l.

Asks for: l (number).

## `cursor/to-mark`

Swap the cursor and the mark.

Keys: alt+j alt+m, alt+j m, spc+j m.

## `cursor/to-position`

Go to a character position in the buffer, counting from 1: the numeric argument, or ask.

Keys: alt+j alt+p, alt+j p, spc+j p.

Asks for: pos (number).

## `cursor/to-route`

Move the cursor to the routed cell.

Keys: routing.

## `customise-mode`

Switch this buffer to Customise mode: Customise: groups and settings, one a line; return opens or changes one.

## `customise/activate`

Open the group, or change the setting, on this line of Customise.

## `customise/describe-setting`

Describe the setting on this line of Customise.

Keys: spc+i in Customise mode.

## `customise/open`

Browse and change Dot's settings.

## `customise/save`

Save Customise's changes for future sessions.

## `customise/up`

Go up a group in Customise; from the top, leave it.

Keys: spc+123456 in Customise mode.

## `document-mode`

Switch this buffer to Document mode: A document shown as braille to read.

## `document/fold-all`

Fold the whole document: top headings only, then every heading, then everything.

Keys: c in Document mode.

## `document/fold-section`

Fold or unfold the section the cursor is in: folded, then its sub-headings only, then all of it.

Keys: 8, f, spc+8 in Document mode.

## `document/links`

List the document's links; return goes to one.

Keys: l in Document mode; alt+m alt+l, alt+m l, f3+l, spc+m l in Web mode.

## `document/outline`

List the document's headings; return goes to one.

Keys: o in Document mode.

## `document/redisplay`

Show this document again from its file, as the settings are now: after changing how elements look, or if the file has changed.

Keys: g in Document mode.

## `document/route`

On a link, say where it goes (or go there, inside the document); on a note's number, read the note; elsewhere, move the cursor.

Keys: routing in Document mode.

## `document/set-table`

Show this document with another translation table (spc+u first: use it for every document from now on); empty for the usual one.

Keys: spc+b t o, t in Document mode.

Asks for: table-name (table).

## `document/up-heading`

Move to the heading this section is under.

Keys: u in Document mode.

A number given first with spc+u repeats it.

## `document/view`

Show the document in file `path` (Word, EPUB, HTML, Markdown...) as braille, in a new read-only buffer. A long document appears at once and fills in behind you. `table`, if given, is the table for this showing of it.

Asks for: path (file).

## `editing/backspace`

Delete the cell being composed, or the character before the cursor.

Keys: 7, backspace.

A number given first with spc+u repeats it.

## `editing/chord-7`

Backspace; in a braille buffer where dot 7 alone is backspace (require-chord-for-backspace? off), type dot 7.

Keys: spc+7.

A number given first with spc+u repeats it.

## `editing/chord-8`

New line; in a braille buffer where dot 8 alone is return (require-chord-for-backspace? off), type dot 8.

Keys: spc+8.

A number given first with spc+u repeats it.

## `editing/copy`

Copy the region to the copy ring.

Keys: alt+c, spc+c.

## `editing/cut`

Cut the region to the copy ring.

Keys: alt+x, spc+2578.

## `editing/cut-line-down`

Cut this line to the copy ring and go to the line after it. Again straight away adds that line to the same cut.

Keys: spc+1458.

## `editing/cut-line-up`

Cut this line to the copy ring and go to the line before it. Again straight away adds that line to the same cut.

Keys: spc+1457.

## `editing/delete`

Delete the character at the cursor.

Keys: alt+d, delete, spc+d.

A number given first with spc+u repeats it.

## `editing/delete-blank-lines`

On a blank line, delete the blank lines around it but one (or that one, if it's alone); on a line with text, delete the blank lines after it.

## `editing/delete-indentation`

Join this line to the one before, leaving one space where they meet (none after an opening bracket or before a closing one). With a numeric argument, join the next line to this one.

Keys: spc+357.

## `editing/indent-line`

Indent this line as its mode says it should be.

## `editing/insert-date`

Put today's date at the cursor; with spc+u first, the time too. In a braille buffer it goes in as braille, in your output table.

## `editing/insert-parentheses`

Put ( and ) around the cursor, with the cursor between them. With a numeric argument, put them around that many expressions after the cursor (words, where the mode has no expressions). A space is added before or after if they would otherwise run into a word.

Keys: spc+12356.

## `editing/move-past-close-and-reindent`

Move past the next closing bracket, bringing it up to the text before it if it was on a line of its own, then start a new, indented line.

Keys: spc+23456.

## `editing/newline`

Start a new line.

Keys: 8, alt+e, enter, spc+e.

A number given first with spc+u repeats it.

## `editing/paste`

Paste the copy ring entry at the pointer. Braille copied from a braille buffer is read as print when pasted into a print buffer, with that buffer's input table; spc+u first pastes the characters as they are.

Keys: alt+p, spc+p.

## `editing/paste-newer`

Move the ring pointer to a newer entry and paste it.

Keys: spc+12348.

## `editing/paste-older`

Move the ring pointer to an older entry and paste it.

Keys: spc+12347.

## `editing/redo`

Redo the last change undone.

Keys: spc+the.

A number given first with spc+u repeats it.

## `editing/undo`

Undo the last change.

Keys: alt+z, spc+z.

A number given first with spc+u repeats it.

## `editor/exit`

Leave Dot. For each file with unsaved changes, y saves it and n leaves it; if any are still unsaved, asks yes or no before leaving.

Keys: alt+q alt+q, alt+q q, spc+q q.

## `editor/exit-silently`

Leave Dot at once, saving nothing and asking nothing.

Keys: alt+q Q, spc+q 1234578.

## `eval/backtrace`

Show where the last Janet error came from: its stack trace.

## `eval/complete-symbol`

Complete the Janet name before the cursor; again to cycle. Straight after, spc+48 and spc+17 step forward and back through the candidates.

Keys: spc+45 in Janet mode.

## `eval/expression`

Type a Janet form, from any buffer, and see its result.

## `eval/last-form`

Evaluate the Janet form before the cursor and show the result, after anything it printed.

Keys: spc+2356.

## `eval/next-completion`

Show the next completion of the name before the cursor.

## `eval/previous-completion`

Show the previous completion of the name before the cursor.

## `eval/print-last-form`

Evaluate the form before the cursor and insert what it printed, then the result.

Keys: spc+23568; spc+e in Janet mode.

## `eval/region`

Evaluate the Janet forms in the region, and show the last one's result.

## `eval/this-buffer`

Evaluate the whole buffer as Janet: a module you're changing, say, so that what it defines takes effect now.

## `files-mode`

Switch this buffer to Files mode: The file manager: a folder, one entry a line.

## `files/copy`

Copy the marked entries, or this one, to a folder or a new name.

Keys: c in Files mode.

## `files/delete`

Move the marked entries, or this one, to the trash.

Keys: d in Files mode.

## `files/empty-trash`

Delete everything in the trash, for good.

## `files/mark`

Mark or unmark the entry under the cursor, and move on.

Keys: x in Files mode.

## `files/move`

Move the marked entries, or this one, to a folder or a new name.

Keys: m in Files mode.

## `files/new-folder`

Make a new folder here.

Keys: n in Files mode.

## `files/open`

List the files in the current buffer's folder.

Keys: alt+f alt+m alt+f, alt+f alt+m f, alt+f m alt+f, alt+f m f, spc+f m f.

## `files/refresh`

List the folder again.

Keys: g in Files mode.

## `files/rename`

Rename the entry under the cursor.

Keys: r in Files mode.

## `files/restore-from-trash`

List the trash; return puts an entry back where it was.

## `files/set-sort`

Sort by name, size or date, in turn.

Keys: s in Files mode.

## `files/toggle-hidden`

Show or hide hidden files.

Keys: h in Files mode.

## `files/unmark-all`

Unmark every entry.

Keys: u in Files mode.

## `files/up`

Go up to the parent folder, the cursor on the one you were in.

Keys: 7, spc+7 in Files mode.

## `files/visit`

Open the file, or go into the folder, under the cursor.

## `fourfall/play`

Play fourfall: pieces come in from the right and slide to the floor at the left of the line. Dots 1 and 3 move a piece up and down, dots 2 and 5 turn it, dot 4 steps it towards the floor and space drops it. Dot 8 pauses, spc+123456 stops.

## `gutenberg/find-books`

Find books at Project Gutenberg, by author (a) or title (t); return in the list saves one.

## `gutenberg/refresh`

Fetch Gutenberg's catalogue again now.

## `help-mode`

Switch this buffer to Help mode: Help: what help/describe-function, help/describe-command, help/describe-mode and help/describe-setting show. q closes it; dot 7, or a computer keyboard's Escape, puts it to the back, still there.

## `help/apropos`

List commands whose name or description contains a word.

Keys: alt+h a, alt+h alt+a, spc+h a.

Asks for: word (string).

## `help/describe-char`

Say what the character at the cursor is: its Unicode name and code point (in a document shown as braille, of the print the cell under the cursor begins); an emoji by its name, the whole emoji however many characters it takes (a skin tone, a flag's two letters, people joined into a family). Names come from Unicode's own lists, as the system has them (the package unicode-data) or where unicode-data-path says, read only when asked for; without them, the code points alone. Read in your message table like any message.

Keys: spc+h 16.

## `help/describe-command`

Show what a command does, and its keys, in the help buffer.

Keys: alt+h alt+c, alt+h c, spc+h c.

Asks for: cmd (command).

## `help/describe-function`

Show the documentation of a Janet function, variable or special form.

Keys: alt+h alt+f, alt+h f, spc+h f.

Asks for: name (symbol).

## `help/describe-key`

Say what the next key does.

Keys: alt+h alt+k, alt+h k, spc+h k.

## `help/describe-mode`

Describe this buffer's modes, its tables, and the keys its modes add.

Keys: alt+h alt+m, alt+h m, spc+h m.

## `help/describe-prefix`

List the keys that follow the prefix just pressed. Pressing spc+h after any prefix runs this.

## `help/describe-setting`

Show a setting: its value here, where that comes from, and what it does.

Keys: alt+h alt+v, alt+h v, spc+h v.

Asks for: name (setting).

## `help/janet`

Show the Janet interaction buffer.

## `help/janet-reference`

Read the Janet reference: the language guide from janet-lang.org, then every function, macro and value Janet has, from its own documentation.

Keys: alt+h alt+d alt+j, alt+h alt+d j, alt+h d alt+j, alt+h d j, spc+h d j.

## `help/licence`

Read Dot's licence, the GNU General Public License.

Keys: alt+h alt+d alt+l, alt+h alt+d l, alt+h d alt+l, alt+h d l, spc+h d l.

## `help/manual`

Read Dot's manual: its keys, its settings, and each thing it does.

Keys: alt+h alt+d alt+d, alt+h alt+d d, alt+h d alt+d, alt+h d d, spc+h d d.

## `help/messages`

Show recent messages in a buffer.

## `help/reference`

Read Dot's reference: every command, setting, mode and function, from the descriptions in its source.

## `help/time`

Say the time and the date.

Keys: alt+t, spc+t.

## `help/where-is`

Say which keys run a command.

Keys: alt+h alt+w, alt+h w, spc+h w.

Asks for: cmd (command).

## `info-mode`

Switch this buffer to Info mode: A node of an info manual.

## `info/back`

Go back to the node you were reading before.

Keys: 7, l in Info mode.

## `info/directory`

Go to the directory of every manual.

Keys: d in Info mode.

## `info/follow`

Go where the reference under the cursor leads.

Keys: 8, spc+8 in Info mode.

## `info/manual`

Read an info manual: its name (coreutils), or a topic in the directory of manuals; nothing for the directory itself.

## `info/next-node`

Go to the next node.

Keys: f in Info mode.

## `info/next-reference`

Go to the next reference.

Keys: n in Info mode.

## `info/previous-node`

Go to the previous node.

Keys: b in Info mode.

## `info/previous-reference`

Go to the previous reference.

Keys: p in Info mode.

## `info/top`

Go to this manual's first node.

Keys: t in Info mode.

## `info/up`

Go up to the node this one is part of.

Keys: u in Info mode.

## `info/where`

Say which manual and node this is.

## `interaction-mode`

Switch this buffer to Interaction mode: A buffer you talk with: what was said above, and what you're typing at the end. The parent of the modes for conversations, REPLs and stories.

## `interaction/enter`

Do what return does here: send what you've typed, unless this is a place with something of its own to do.

Keys: 8, spc+8 in Interaction mode; 8, spc+8, spc+e in Janet REPL mode.

## `interaction/next-input`

Bring back what you sent after this; after the last, what you were typing.

Keys: alt+m alt+n, alt+m down, alt+m n, f3+n, spc+m down, spc+m n, spc+m spc+4 in Interaction mode; alt+m alt+n, alt+m down, alt+m n, f3+n, spc+m down, spc+m n, spc+m spc+4 in Janet REPL mode.

A number given first with spc+u repeats it.

## `interaction/previous-input`

Bring back what you sent before this, to send again or change.

Keys: alt+m alt+p, alt+m p, alt+m up, f3+p, spc+m p, spc+m spc+a, spc+m up in Interaction mode; alt+m alt+p, alt+m p, alt+m up, f3+p, spc+m p, spc+m spc+a, spc+m up in Janet REPL mode.

A number given first with spc+u repeats it.

## `interaction/send`

Send what you've typed.

## `janet-mode`

Switch this buffer to Janet mode: Janet source code.

## `janet-repl-mode`

Switch this buffer to Janet REPL mode: A Janet REPL: forms typed at the end are evaluated.

## `janet/backward-form`

Move back to the start of the form before the cursor.

Keys: spc+26 in Janet mode.

A number given first with spc+u repeats it.

## `janet/describe-this-function`

Show the documentation of the Janet function, variable or special form named at the cursor, in any buffer, without asking. On a keyword that names a command (:open-file), that command's.

Keys: alt+h F, spc+h 12478.

## `janet/forward-form`

Move past the next form.

Keys: spc+35 in Janet mode.

A number given first with spc+u repeats it.

## `janet/next-definition`

Move to the start of the next top-level form.

Keys: spc+48 in Janet mode.

A number given first with spc+u repeats it.

## `janet/previous-definition`

Move to the start of this top-level form, or the one before.

Keys: spc+17 in Janet mode.

A number given first with spc+u repeats it.

## `janet/up-form`

Move to the start of the form holding the cursor.

Keys: spc+236 in Janet mode.

A number given first with spc+u repeats it.

## `keyboard/toggle-mode`

Switch a computer keyboard between typing mode, where keys type their characters, and Perkins mode, where f d s j k l a ; are dots 1 to 8 (Caps Lock does this). Switching to typing mode in a braille buffer asks first, as typing there does.

Keys: capslock.

## `keymap/bind-globally`

Change what a key does everywhere: press the key, then name the command. An empty answer takes the binding away.

## `keymap/bind-locally`

Change what a key does in this buffer's mode: press the key, then name the command. An empty answer gives the key back what it does everywhere.

## `keymap/list-local`

List the keys that work in this buffer.

Keys: alt+h alt+b, alt+h b, spc+h b.

## `language/newline`

Start a new line, indented as the language has it.

Keys: 8, spc+8 in C mode; 8, spc+8 in Python mode; 8, spc+8 in Rust mode; 8, spc+8 in Shell mode; 8, spc+8 in YAML mode.

## `language/next-definition`

Move to the next definition (in YAML, the next key at this level or above).

Keys: spc+48 in C mode; spc+48 in Python mode; spc+48 in Rust mode; spc+48 in Shell mode; spc+48 in YAML mode.

A number given first with spc+u repeats it.

## `language/previous-definition`

Move to the definition before this one (in YAML, the key).

Keys: spc+17 in C mode; spc+17 in Python mode; spc+17 in Rust mode; spc+17 in Shell mode; spc+17 in YAML mode.

A number given first with spc+u repeats it.

## `language/run`

Run this buffer's file, in its folder, its output in \*Async Shell Output\*: by language/run-command, else the language's own way.

Keys: alt+m alt+r, alt+m r, f3+r, spc+m r in C mode; alt+m alt+r, alt+m r, f3+r, spc+m r in Python mode; alt+m alt+r, alt+m r, f3+r, spc+m r in Rust mode; alt+m alt+r, alt+m r, f3+r, spc+m r in Shell mode.

## `language/up`

Move to the line this one is inside: the nearest line above with text that is indented less.

Keys: spc+236 in C mode; spc+236 in Python mode; spc+236 in Rust mode; spc+236 in Shell mode; spc+236 in YAML mode.

A number given first with spc+u repeats it.

## `list-mode`

Switch this buffer to List mode: A read-only list, one item a line: menus, file and buffer lists, help. Return acts on the item.

## `list/activate`

Act on the list item under the cursor.

Keys: 8, spc+8, spc+e in List mode.

## `mail-compose-mode`

Switch this buffer to Writing mail mode: A message being written: To, Cc, Subject, a blank line, your words.

## `mail-message-mode`

Switch this buffer to Message mode: A message being read.

## `mail-mode`

Switch this buffer to Mail mode: A mailbox: one message a line, newest first.

## `mail/attach`

Attach a file to the message you're writing.

Keys: alt+m a, alt+m alt+a, f3+a, spc+m a in Writing mail mode.

Asks for: file (file).

## `mail/close`

Close this message and go back to the mailbox (or, if that has been closed, to the buffer before).

Keys: 7, q, spc+7 in Message mode.

## `mail/compose`

Write a new message.

Keys: c in Mail mode; c in Message mode.

## `mail/delete`

Mark messages for deletion (x then moves them to the trash) and move on to the next, or, if they all are, unmark them and stay: the marked messages, the region's, or this one. The - at the start of a line shows it.

Keys: d in Mail mode; d in Message mode.

## `mail/expunge`

Move the messages marked for deletion to the trash.

Keys: x in Mail mode; x in Message mode.

## `mail/forward`

Forward this message.

Keys: f in Mail mode; f in Message mode.

## `mail/mailboxes`

Show another mailbox.

Keys: b in Mail mode.

## `mail/mark-all`

Mark every message shown, the whole list or what a search found.

Keys: 178 in Mail mode.

## `mail/move`

Move messages to another mailbox: the marked ones, the region's, or this one.

Keys: m in Mail mode; m in Message mode.

## `mail/next-message`

Read the next message in the list.

Keys: n in Message mode.

## `mail/open`

Read and write mail.

Keys: alt+f alt+m alt+m, alt+f alt+m m, alt+f m alt+m, alt+f m m, spc+f m m.

## `mail/previous-message`

Read the previous message in the list.

Keys: p in Message mode.

## `mail/read`

Read the message under the cursor.

## `mail/refresh`

List the mailbox again, leaving any search.

Keys: g in Mail mode.

## `mail/reply`

Reply to the sender of this message.

Keys: r in Mail mode; r in Message mode.

## `mail/reply-all`

Reply to everyone on this message.

Keys: a in Mail mode; a in Message mode.

## `mail/save-attachments`

Save this message's attachments.

Keys: v in Message mode.

## `mail/search`

Find messages in this mailbox: it asks what to search by (from, to, cc, bcc, subject, body, all text, before, after, date, minimum size, maximum size, size; spc+45 completes) until the answer is empty, and for each what to look for. The messages found meet them all.

Keys: 34 in Mail mode.

## `mail/send`

Send the message you're writing.

Keys: alt+m alt+s, alt+m s, f3+s, spc+m s in Writing mail mode.

## `mail/sync`

Sync mail with the server now.

Keys: s in Mail mode; s in Message mode.

## `mail/toggle-flag`

Flag messages, or take their flags off: the marked ones, the region's, or this one.

Keys: t in Mail mode; t in Message mode.

## `mail/toggle-mark`

Mark the message under the cursor, or unmark it: commands then act on the marked messages. The + at the start of its line shows it.

Keys: space in Mail mode.

## `mail/toggle-unread`

Mark messages unread, or read: the marked ones, the region's, or this one.

Keys: u in Mail mode; u in Message mode.

## `mail/unmark-all`

Unmark every message.

Keys: 13678 in Mail mode.

## `man-mode`

Switch this buffer to Man mode: A manual page.

## `man/follow`

Show the page named under the cursor (ls(1)).

Keys: 8, spc+8 in Man mode.

## `man/next-reference`

Go to the next reference to another page.

Keys: n in Man mode.

## `man/page`

Show a manual page: a name (ls), or a section then a name (3 printf). spc+45 completes the name.

## `man/previous-reference`

Go to the previous reference to another page.

Keys: p in Man mode.

## `markdown-mode`

Switch this buffer to Markdown mode: Markdown, to write. Contracted like text, but every line stays a line of its own, so lists, tables and code keep their shape. view-file shows the finished document.

## `places/add-bookmark`

Bookmark this place in the file.

Keys: spc+j a.

## `places/bookmarks`

List this file's bookmarks; return goes to one, d removes it.

Keys: spc+j b.

## `places/recent-files`

List the files you've had open lately, newest first, with how far through each you were; return opens one where you left it.

Keys: spc+f r.

## `position/column`

Say which column the cursor is in, and how long the line is.

Keys: alt+i alt+c, alt+i c, spc+i c.

## `position/line`

Say which line the cursor is on, and how many there are.

Keys: alt+i alt+l, alt+i l, spc+i l.

## `position/percent`

Say how far into the buffer the cursor is, in characters: into the narrowed part, if it's narrowed.

Keys: alt+i a, alt+i alt+a, spc+i a.

## `position/whole-percent`

Say how far into the buffer the cursor is, in characters, counting the whole of it, whatever it's narrowed to.

Keys: spc+i 17.

## `program-mode`

Switch this buffer to Program mode: Program source. Lines are kept as they are, in computer braille, so every character shows exactly. The parent of the modes for particular languages.

## `python-mode`

Switch this buffer to Python mode: Python source.

## `region/narrow`

Show only the region, until widen: every command then works within it, and saving still writes the whole. Narrowed already, narrow further.

Keys: spc+134578.

## `region/set-mark`

Set the mark at the cursor. If there was a mark already, pressing again straight away swaps the cursor and that mark instead: the region is as it was, with the cursor at its other end. Each further press swaps them back and forth.

Keys: spc+36.

## `region/set-mark-at-route`

Set the mark at the routed cell.

Keys: spc+routing.

## `region/whole-buffer`

Make the whole buffer the region: the cursor at its start, the mark at its end.

Keys: alt+a, spc+3678.

## `region/widen`

Show the whole buffer again, after narrow-to-region.

Keys: spc+245678.

## `repl/eval-buffer`

Evaluate this buffer's Janet in the REPL, where what it printed and its value are kept; its value is said here too.

## `repl/eval-region`

Evaluate the region's Janet in the REPL, where what it printed and its value are kept; its value is said here too.

## `repl/show`

Show the Janet REPL, starting it if need be.

## `rust-mode`

Switch this buffer to Rust mode: Rust source.

## `search/incremental`

Search forward incrementally.

Keys: alt+s, spc+s.

## `search/incremental-backward`

Search backward incrementally.

Keys: alt+r, spc+r.

## `search/regexp-backward`

Go to the start of the previous match of a regexp, typed in computer braille. Nothing typed uses the last one again.

Asks for: pattern (regexp).

## `search/regexp-forward`

Go to the start of the next match of a regexp, typed in computer braille. Nothing typed uses the last one again.

Asks for: pattern (regexp).

## `search/replace`

Replace every occurrence of a plain string in the buffer (spc+u first: in the region). It is one change to undo.

Asks for: from (replace from), to (replace to).

## `search/replace-regexp`

Replace every match of a regexp in the buffer (spc+u first: in the region), both typed in computer braille. In the replacement, \0 is the match and \1 to \9 its groups. It is one change to undo.

Asks for: pattern (regexp), to (regexp replacement).

## `settings/change`

Change a setting for this buffer, or for every buffer if a numeric argument (spc+u) was given. Typed, the value is Janet data, e.g. :expand, 5, \[:modified :time]. Returns the value.

Asks for: name (setting), value (data).

## `settings/list`

List every setting with its value here; return describes one.

## `settings/reload-file-settings`

Read this buffer's folder and file settings again.

## `settings/unset-local`

Drop this buffer's own value of a setting, so it inherits again.

Asks for: name (setting).

## `sh-mode`

Switch this buffer to Shell mode: Shell scripts.

## `shell-output-mode`

Switch this buffer to Shell mode: What shell commands printed. Lines are kept, in computer braille.

## `shell/async-command`

Run a shell command in the background. Its output goes to \*Async Shell Output\*; a message says when it's done.

Keys: spc+and.

## `shell/command`

Run a shell command and wait for it. Its output is shown: one line as a message, more in \*Shell Output\*. With a numeric argument, the output is inserted at the cursor.

Keys: spc+146.

## `shell/goto-console`

Show a Linux console by number.

Asks for: k (number).

## `shell/next-console`

Show the next Linux console.

Keys: spc+12368.

## `shell/previous-console`

Show the previous Linux console.

Keys: spc+12367.

## `shell/show-async-output`

Show \*Async Shell Output\*, if there is one.

Keys: spc+123467.

## `shell/stop`

Stop the background commands still running.

Keys: k in Shell mode.

## `stopwatch/start`

Get the stopwatch ready: any key starts it (spc+123456 instead cancels), and any key then stops it, saying the time to a thousandth of a second and putting it in the copy ring.

## `tags/build-file`

Make a tags table, a file named tags, of the definitions in a file or folder. For a folder it asks whether to take in the folders inside; the table goes in that folder and covers just what was read. For a file, only that file's definitions are replaced: in the table in use if the file is in its folder or one inside it, else in a table in the file's own folder. It becomes the global table if there isn't one yet.

Asks for: p (file).

## `tags/go-back`

Go back to where you were before the last tags/goto-definition or tags/goto-this-definition; again, to where you were before that.

Keys: spc+j 7.

## `tags/goto-definition`

Ask for a name, completing from the tags table, and go to where it is defined. If it's defined in several places, a menu asks which.

Keys: alt+j alt+d, alt+j d, spc+j d.

## `tags/goto-this-definition`

Go to where the name at the cursor is defined, as the tags table says. A Janet name with a module prefix, buffer/goto, finds goto if buffer/goto itself isn't there, and a keyword, :open-file, finds the command open-file.

Keys: alt+j D, spc+j 14578.

## `tags/set-global-table`

Choose the tags table every buffer uses unless it has its own: a tags file, or a folder with one.

Asks for: p (file).

## `tags/set-local-table`

Choose the tags table this buffer uses: a tags file, or a folder with one. Other buffers keep the global one.

Asks for: p (file).

## `text-mode`

Switch this buffer to text mode: print, typed through your input table. An empty buffer that held braille becomes print; one with braille in it keeps its braille (spc+b v shows its print, spc+b t b makes a print copy).

## `translation/add-rule`

Add a liblouis rule to this mode's output or input table. It takes effect at once and is kept until saved or discarded.

Keys: alt+b alt+t a, alt+b alt+t alt+a, alt+b t a, alt+b t alt+a, spc+b t a.

Asks for: output (y or n), rule (code).

## `translation/discard-rules`

Drop this mode's rules added since the last save.

Keys: alt+b alt+t alt+d, alt+b alt+t d, alt+b t alt+d, alt+b t d, spc+b t d.

## `translation/merge-rules`

Fold this mode's saved rules into a table of its own that includes the base table.

Keys: alt+b alt+t alt+j, alt+b alt+t j, alt+b t alt+j, alt+b t j, spc+b t j.

## `translation/reload-tables`

Read every braille table again from its file, so changes to a table take effect without restarting Dot.

## `translation/save-rules`

Keep this mode's added rules for later sessions.

Keys: alt+b alt+t alt+r, alt+b alt+t r, alt+b t alt+r, alt+b t r, spc+b t r.

## `translation/set-input-table`

Set this buffer's input table (spc+u first: every buffer's); empty for the mode's own.

Keys: alt+b alt+t alt+i, alt+b alt+t i, alt+b t alt+i, alt+b t i, spc+b t i.

Asks for: table-name (table).

## `translation/set-isearch-table`

Set this buffer's search table (spc+u first: every buffer's); empty for the mode's own.

Keys: alt+b alt+t alt+s, alt+b alt+t s, alt+b t alt+s, alt+b t s, spc+b t s.

Asks for: table-name (table).

## `translation/set-message-table`

Set the table used for messages.

Keys: alt+b alt+t alt+m, alt+b alt+t m, alt+b t alt+m, alt+b t m, spc+b t m.

Asks for: table-name (table).

## `translation/set-output-table`

Set this buffer's output table (spc+u first: every buffer's); empty for the mode's own.

Keys: alt+b alt+t alt+o, alt+b alt+t o, alt+b t alt+o, alt+b t o, spc+b t o.

Asks for: table-name (table).

## `translation/translate-buffer`

Make a braille copy of a print buffer, or a print copy of a braille buffer, using this buffer's tables.

Keys: alt+b alt+t alt+b, alt+b alt+t b, alt+b t alt+b, alt+b t b, spc+b t b.

## `view/pan-backward`

Show the previous display line.

Keys: left-bumper-up, left-scroll-up, page-up, pan-left, right-bumper-up, spc+2, thumb-previous.

A number given first with spc+u repeats it.

## `view/pan-forward`

Show the next display line.

Keys: left-bumper-down, left-scroll-down, page-down, pan-right, right-bumper-down, spc+5, thumb-next.

A number given first with spc+u repeats it.

## `view/switch`

Show this buffer the other way: its braille, or its print in computer braille. Print derived from braille can be read and searched but not typed into.

Keys: alt+b alt+v, alt+b v, spc+b v.

## `view/toggle-region-style`

Show the region as a block of dots 7-8, or only the mark's cell (spc+u first: for every buffer).

Keys: alt+b alt+m, alt+b m, spc+b m.

## `view/toggle-route-style`

Switch between parking on a contraction and expanding the word under the cursor (spc+u first: for every buffer).

Keys: alt+b alt+r, alt+b r, spc+25, spc+b r.

## `view/toggle-status-cells`

Show or hide the status cells, everywhere. Which ones is the status-fields setting.

Keys: alt+b alt+s, alt+b s, spc+b s.

## `view/toggle-wrap`

Reflow paragraphs to fill the display, or keep every line of text on lines of its own (spc+u first: for every buffer).

Keys: alt+b alt+w, alt+b w, spc+b w.

## `web-field-mode`

Switch this buffer to Web field mode: A field of a web page, several lines long, being filled in.

## `web-mode`

Switch this buffer to Web mode: A web page, read as a document.

## `web/activate`

Follow the link, or use the field or button, at the cursor; elsewhere, fold or unfold the section.

Keys: 8, spc+8 in Web mode.

## `web/address`

Say this page's address.

Keys: alt+m a, alt+m alt+a, f3+a, spc+m a in Web mode.

## `web/back`

Back to the page before this one.

Keys: 7, spc+7 in Web mode.

## `web/controls`

List the page's fields and buttons; return goes to one.

Keys: alt+m alt+f, alt+m f, f3+f, spc+m f in Web mode.

## `web/download`

Download what the link at the cursor leads to, to a file: you're asked where, the name it has offered. It comes in the background, with any cookies the page has for it (as if you'd followed it signed in).

Keys: d in Web mode.

## `web/downloads`

List the downloads under way: each file, how much of it has come and of how much, and the percentage, kept up to date as you read. Return says where one is going.

Keys: alt+m alt+d, alt+m d, f3+d, spc+m d in Web mode.

## `web/main`

Move to the page's main content.

Keys: m in Web mode.

## `web/next-control`

Move to the page's next field or button.

Keys: n in Web mode.

A number given first with spc+u repeats it.

## `web/open`

Open a web address, or search for words.

Keys: alt+m alt+o, alt+m o, f3+o, spc+m o in Web mode.

Asks for: text (string).

## `web/previous-control`

Move to the field or button before this.

Keys: p in Web mode.

A number given first with spc+u repeats it.

## `web/put-field`

Put this in the page's field, and go back to the page.

Keys: alt+m alt+s, alt+m s, f3+s, spc+m s in Web field mode.

## `web/reload`

Fetch this page again.

Keys: alt+m alt+g, alt+m g, f3+g, g, spc+m g in Web mode.

## `web/save-source`

Save the page's source, its HTML as it stands now (with what its scripts have added), to a file. spc+f s saves what you read, the braille.

Keys: spc+f 2347 in Web mode.

## `web/search`

Search the web.

Asks for: text (string).

## `web/search-key`

Put in your key for Brave's search service, so that searches go there; with nothing put in, forget it. It's kept in ~/.dot.d/web/brave-key, which only you can read.

## `web/submit`

Press Enter in the field at the cursor, which sends most forms.

Keys: alt+m alt+s, alt+m s, f3+s, spc+m s in Web mode.

## `wifi/networks`

List WiFi networks. Return joins one, or leaves the one joined (a \* marks it); d marks a saved one to be forgotten and x forgets those marked; g looks again; h joins one that hides its name; o turns WiFi off or on.

## `writing/check-spelling`

Check spelling from the cursor to the end of the buffer. At each word the checker doesn't know you are shown it where it stands, with the suggestions on the lines after: return on one replaces the word. From any line, s skips it, the full cell skips it everywhere, a adds it to your dictionary and n asks for a correction.

Keys: spc+16.

## `writing/count-words`

Count the words, characters and lines in the region, or in the whole buffer if there is no mark.

Keys: alt+i alt+w, alt+i w, spc+f w, spc+i w.

## `writing/export`

Export this buffer to another format: the name you give decides which (.docx Word, .odt OpenDocument, .html, .epub, .rtf...).

Keys: spc+f e.

## `writing/search-files`

Find text in the files of this buffer's folder and the folders inside it; return on a line opens the file there.

Keys: spc+f g.

Asks for: text (string).

## `yaml-mode`

Switch this buffer to YAML mode: YAML data.

# Settings

Change them in Customise, or from code with `(set-global :name value)`. Those marked safe may also be set in a file's `dot:` line or a folder's `.dot`.

## General

#### `pandoc-program`

The pandoc program, which reads and writes documents for the viewer, for export and for mail: a name on your PATH, or a full path.

Type: string. Default: `"pandoc"`.

#### `translate-notes-buffer?`

Whether the notes buffer Dot starts with, or opens when the last buffer is closed, is print, translated (text mode), or braille and nothing else (braille mode).

Type: boolean. Default: `true`.

#### `unicode-data-path`

The folder with Unicode's lists of names (UnicodeData.txt, and emoji-test.txt in it or in its emoji folder), for describe-char. nil: where systems put them (/usr/share/unicode: Debian's and Raspberry Pi OS's package unicode-data; Fedora's, Arch's and Homebrew's places).

Type: string, or nothing. Default: `nil`.

## Backgammon

Backgammon against Dot.

## Bluetooth

Bluetooth.

#### `bluetooth/program`

BlueZ's program, which Dot sets Bluetooth up through.

Type: string. Default: `"bluetoothctl"`.

#### `bluetooth/scan-seconds`

How long to look for devices, in seconds.

Type: number. Default: `10`.

## Braille

Braille input and reading.

#### `keyboard`

A computer keyboard: part of its name (keychron), as tools/keyboard-test.janet lists them, or nil for none. In typing mode its keys type, and Alt with a letter starts the same groups of commands as space with that letter on a braille keyboard (Alt+f s saves); Alt+x cuts, Alt+a marks the whole buffer, and the Windows or application key runs a command by name. In Perkins mode f d s j k l are dots 1 to 6, a and ; dots 7 and 8, the space bar space. Caps Lock switches modes (keyboard-start-mode says which comes first). In both, the arrows, Home, End, Page Up and Down, Backspace, Enter, Escape and Delete do what their names say, and Tab completes at a prompt. While Dot's console is showing, Dot has the keyboard to itself, and Alt with F1 to F12 switch consoles; on another console it types as usual. It needs to report eight keys at once (N-key rollover) for eight-dot braille. Read when Dot starts.

Type: string, or nothing. Default: `nil`. Safe in files.

#### `keyboard-start-mode`

The mode a computer keyboard (the keyboard setting) starts in: typing, where its keys type their characters, or perkins, where f d s j k l a ; are dots 1 to 8 - for typing braille on a display without a braille keyboard of its own, say. Caps Lock switches between them.

Type: choice (typing, perkins). Default: `:typing`. Safe in files.

#### `require-chord-for-backspace?`

Whether backspace and return need space with dot 7 or dot 8 (on), so that dots 7 and 8 alone are typed as dots, or dots 7 and 8 alone are backspace and return (off). Off, in braille buffers, spc+7 and spc+8 type dots 7 and 8; in print they are backspace and return as well.

Type: boolean. Default: `false`. Safe in files.

#### `route-style`

Routing into contracted braille: park puts the cursor on the first print letter of the contraction; expand shows the word under the cursor uncontracted.

Type: choice (park, expand). Default: `:park`. Safe in files.

#### `show-unhandled-characters`

How a character the table has no braille for is shown (an emoji, a letter of a script it doesn't know), with janet-braille and liblouis tables alike. An emoji with its skin tone, a flag, people joined into a family count as one. false: left out. mark: the full cell ⣿. code: its Unicode value, as the table writes one. compact: ⢥ then its value in three cells, a byte each (é ⢥⠀⠀⣩). spc+h ⠡ says what the character at the cursor is.

Type: choice (false, mark, code, compact). Default: `:mark`. Safe in files.

#### `source-format`

What a buffer's text is: :text for print, :braille for Unicode braille, or another format defined in formats.janet.

Type: choice. Default: `:text`. Safe in files. Kept when the mode changes.

### Tables

Translation tables.

#### `code-table`

Table for file names, table names, rules and code typed at prompts.

Type: table. Default: `"en-us-comp8-ext.utb"`. Safe in files.

#### `input-table`

Table for typing into print buffers; none uses the mode's own (with any user rules).

Type: table, or nothing. Default: `nil`. Safe in files.

#### `isearch-table`

Table for incremental search input; none uses the mode's own.

Type: table, or nothing. Default: `nil`. Safe in files.

#### `message-table`

Table for messages.

Type: table. Default: `"en-ueb-g2.ctb"`. Safe in files.

#### `output-table`

Table for showing print buffers; none uses the mode's own (with any user rules).

Type: table, or nothing. Default: `nil`. Safe in files.

#### `prompt-table`

Table for names and numbers typed at prompts.

Type: table. Default: `"en-ueb-g1.ctb"`. Safe in files.

## Chess

Chess against an engine.

#### `chess/colour`

Which side you play: white, black, or random each game.

Type: choice (white, black, random). Default: `:white`. Safe in files.

#### `chess/dark-squares?`

Whether an empty dark square shows dot 3, to help you count across a rank. Off, every empty square is blank.

Type: boolean. Default: `false`. Safe in files.

#### `chess/engine`

The chess engine to play, a program that speaks UCI: its name on the PATH, or its whole path, and anything it needs after it (gnuchess --uci).

Type: string. Default: `"stockfish"`. Safe in files.

#### `chess/skill`

How well the engine plays, from 0 (weakest) to 20 (as well as it can). Engines without a Skill Level option ignore it.

Type: number. Default: `3`. Safe in files.

#### `chess/think-time`

Seconds the engine thinks over each move.

Type: number. Default: `1`. Safe in files.

## Claude

Talking with Claude.

#### `claude/allowed-tools`

Tools Claude may use without asking, beyond what the permission mode allows, in Claude Code's rule syntax, separated by commas: Bash(git \*),Bash(make \*). Empty for none.

Type: string. Default: `""`.

#### `claude/ask-permission?`

Whether Dot asks you, y or n, when Claude wants to do something the permission mode doesn't allow. Off, it is refused at once.

Type: boolean. Default: `true`.

#### `claude/attach-limit`

The largest file spc+m a attaches, in bytes: what's attached is sent whole, in what you say.

Type: number. Default: `200000`.

#### `claude/folder`

The folder a new conversation works in; none uses the folder of the buffer you start it from.

Type: string, or nothing. Default: `nil`.

#### `claude/model`

The model to ask for (sonnet, opus...); none uses Claude Code's own choice.

Type: string, or nothing. Default: `nil`.

#### `claude/note-prefix`

Braille put before a note of something Claude did or couldn't do.

Type: string. Default: `"\xE2\xA0\x92\xE2\xA0\x80"`.

#### `claude/permission-mode`

What Claude may do without asking: acceptEdits lets it change files in its folder; plan lets it look and propose but change nothing; dontAsk refuses whatever would need asking; auto has a classifier judge each action; bypassPermissions allows everything. What the mode doesn't allow, Dot asks you about (claude/ask-permission?). See Claude Code's permission modes.

Type: string. Default: `"acceptEdits"`.

#### `claude/permission-timeout`

Minutes Claude waits for your y or n before taking it as no.

Type: number. Default: `10`.

#### `claude/program`

The Claude Code program: a name on your PATH, or a full path.

Type: string. Default: `"claude"`.

#### `claude/your-prefix`

Braille put before what you said, to tell it from what Claude said.

Type: string. Default: `"\xE2\xA0\xB6\xE2\xA0\x80"`.

## Codebreaker

Codebreaker, guessing a code of letters.

#### `codebreaker/clues`

How a guess is marked. counts: a cell after it, a dot on the right for each letter in its place, one on the left for each in the code elsewhere. places: dot 8 on each letter in its place, dot 7 on each in the code elsewhere.

Type: choice (counts, places). Default: `:counts`. Safe in files.

#### `codebreaker/guesses`

How many guesses you have.

Type: number. Default: `10`. Safe in files.

#### `codebreaker/letters`

How many letters it's made from, from a: 6 is a to f.

Type: number. Default: `6`. Safe in files.

#### `codebreaker/pegs`

How many letters the code has.

Type: number. Default: `4`. Safe in files.

#### `codebreaker/repeats?`

Whether a letter can be in the code more than once. Off, the code needs at least as many letters to choose from as it is long.

Type: boolean. Default: `true`. Safe in files.

## Display

How things show on the line.

#### `cursor-blink?`

Whether the cursor blinks. Off, it is a steady dots 7-8, and the display is written only when something on it changes: for a display slow to take each line.

Type: boolean. Default: `true`.

#### `display-write-interval`

The least time between lines written to the display, in seconds. While changes come faster, only the newest is written once the time is up, so a display slow to take each line shows where you are rather than catching up with where you were. 0 writes every change at once.

Type: number. Default: `0`.

#### `error-flash`

When something goes wrong, the display shows every dot of every cell for this many seconds before saying what: a flash you feel. 0 for none.

Type: number. Default: `0.10000000000000001`. Safe in files.

#### `indent-display`

How a line's indentation shows where lines are kept (program source): blanks shows it as it is; number shows how far it's indented as a number at the left end of the display, and the line's text from its first character.

Type: choice (blanks, number). Default: `:blanks`. Safe in files.

#### `mark-blink`

In mark region style: none keeps the mark steady; a number blinks it every that many half-second ticks.

Type: number, or nothing. Default: `nil`. Safe in files.

#### `region-style`

How the region shows: block puts dots 7-8 on every cell of it, mark only on the mark's cell.

Type: choice (block, mark). Default: `:block`. Safe in files.

#### `split-sequences?`

Whether words the braille runs together with no space between them (grade 3's sequencing) may be split between words at the end of a display line, to fill the line. The display line's end then ends the sequence as a line's end does: the run is translated again as the end of one line and the start of the next (G3M writes IS out there, unjoined). Off, such a run moves whole to the next line whenever it fits there, leaving the line before it short.

Type: boolean. Default: `true`. Safe in files.

#### `wrap`

How text fills the display: reflow joins each paragraph (lines up to a blank line) and wraps it to fill every display line; lines keeps each line of text on display lines of its own, for code and preformatted text. auto reflows print and keeps braille's lines.

Type: choice (auto, reflow, lines). Default: `:auto`. Safe in files.

### Status

Status cells.

#### `status-cells`

The status cells showing now, at one end of the line.

Type: set. Default: `()`. Safe in files.

#### `status-fields`

The status cells spc+b s turns on.

Type: set. Default: `(:modified :region :time)`. Safe in files.

#### `status-side`

Which end of the line the status cells go.

Type: choice (left, right). Default: `:right`. Safe in files.

## Documents

Viewing documents.

#### `document/code-table`

Table for code in documents, both code blocks and code within a line. None uses the code-table setting for code blocks, and the document's own table, uncontracted, for code within a line.

Type: table, or nothing. Default: `nil`. Safe in files.

#### `document/emphasis?`

Whether italics, bold and underlining are shown with braille indicators.

Type: boolean. Default: `true`. Safe in files.

#### `document/paragraphs`

How paragraphs are told apart: a blank line between them, two blank cells at the start of each, or nothing.

Type: choice (blank-line, indent, plain). Default: `:blank-line`. Safe in files.

#### `document/pdftotext-program`

The pdftotext program (part of poppler), for PDFs: a name on your PATH, or a full path.

Type: string. Default: `"pdftotext"`.

#### `document/run-in-headings`

Headings of this level and deeper run into their text instead of standing on a line of their own. 7 means none do.

Type: number. Default: `4`. Safe in files.

#### `document/styles`

Your changes to how elements look: {element {field value}}, e.g. {:heading-1 {:prefix "⠿⠀"} :quote {:indent 4}}. See document.janet.

Type: data. Default: `{}`. Safe in files.

#### `document/table`

Table for translating documents; none uses your output table, or failing that text mode's (with your rules). A .janet table works, but without emphasis indicators for now.

Type: table, or nothing. Default: `nil`. Safe in files.

#### `document/tables`

How tables read: rows puts a row on a line, its cells separated; cells puts each cell on a line after its column's heading.

Type: choice (rows, cells). Default: `:rows`. Safe in files.

## Files

The file manager.

#### `archives/format`

What z in the file manager packs into: zip, or gz, bz2 or xz (a .tar of that kind for a folder or several entries).

Type: choice (zip, gz, bz2, xz). Default: `:zip`. Safe in files.

#### `files/fields`

What each line shows after the name: size, date changed.

Type: set (size, date). Default: `(:size :date)`. Safe in files.

#### `files/hidden?`

Whether the file manager shows hidden files (names starting with a dot).

Type: boolean. Default: `false`. Safe in files.

#### `files/sort`

How the file manager sorts: by name, size (largest first) or date (newest first). Folders always come first.

Type: choice (name, size, date). Default: `:name`. Safe in files.

## Fourfall

Fourfall, falling blocks on one line of braille.

#### `fourfall/blink-piece?`

Whether the falling piece blinks with the cursor, to tell it from what has landed.

Type: boolean. Default: `false`. Safe in files.

#### `fourfall/depth`

How deep the well is, in cells: two rows a cell.

Type: number. Default: `10`. Safe in files.

#### `fourfall/rows-a-level`

Rows to clear for each new level.

Type: number. Default: `10`. Safe in files.

#### `fourfall/speed`

Seconds a piece takes to fall one row at the first level. Each level after is a tenth quicker, down to a tenth of a second.

Type: number. Default: `1.5`. Safe in files.

#### `fourfall/timed?`

Whether pieces fall by themselves. Off, a piece moves only when you move it: dot 4 steps it towards the floor, and it lands when it can step no further.

Type: boolean. Default: `true`. Safe in files.

## Gutenberg

Project Gutenberg's books.

#### `gutenberg/days`

How many days old the catalogue may be before it's fetched again.

Type: number. Default: `30`.

#### `gutenberg/folder`

The folder a book is saved in unless you say otherwise.

Type: string. Default: `"~"`.

#### `gutenberg/languages`

The languages of the books listed, by their codes, separated by spaces: "en fr". Empty for every language.

Type: string. Default: `"en"`.

#### `gutenberg/mirror`

Where the catalogue and the books come from: a mirror of Project Gutenberg that has its cache folder.

Type: string. Default: `"https://gutenberg.pglaf.org"`.

## Interaction

Buffers with an input area: conversations, REPLs, stories.

#### `interaction/history-limit`

How many of the things you've sent are kept in a history.

Type: number. Default: `200`.

#### `interaction/save-history?`

Whether what you send is saved, to be brought back after Dot closes: one history for each mode, in history/ in your Dot folder. Off, it lasts as long as the buffer. An incognito conversation's never is.

Type: boolean. Default: `false`.

## Known

Remembering where you were.

## Mail

Mail.

#### `mail/account`

The account to use, as named in ~/.dot.d/mail/himalaya.toml; none uses the first one there.

Type: string, or nothing. Default: `nil`.

#### `mail/attachments-folder`

Where v in a message saves its attachments.

Type: string. Default: `"~/Downloads"`.

#### `mail/himalaya-program`

The Himalaya program, which reads and changes the mail store: a name (looked for in Dot's build/bin, ~/.dot.d/bin, then your PATH) or a full path.

Type: string. Default: `"himalaya"`.

#### `mail/list-limit`

How many messages the list shows at a time; "more" at the end fetches the next lot.

Type: number. Default: `50`.

#### `mail/neverest-program`

The Neverest program, which syncs the mail store with your server.

Type: string. Default: `"neverest"`.

#### `mail/send-at-once?`

Whether a message you send goes straight away (a sync starts at once) or waits for the next sync: the timed one, or s.

Type: boolean. Default: `true`.

#### `mail/sync-minutes`

How often mail syncs by itself once you've opened it, in minutes; 0 for only when you ask.

Type: number. Default: `10`.

#### `mail/sync-timeout`

The longest a sync may take, in seconds, before it's stopped (to be picked up by the next one).

Type: number. Default: `300`.

## Programs

Programming languages.

#### `language/run-command`

The shell command spc+m r runs for this buffer's file, in its folder: %f is the file, %n its name without the extension. None uses the language's own (python3 %f, sh %f, cargo run, or cc and the program it makes).

Type: string, or nothing. Default: `nil`.

## Prompts

Messages and prompts.

#### `message-timeout`

Seconds a message stays on the line; none keeps it until a key.

Type: number, or nothing. Default: `3`. Safe in files.

#### `show-tips?`

Whether Dot offers tips you didn't ask for: after you run a command by name, which keys it's on, for one. Off, Dot says only what you asked for or need to know.

Type: boolean. Default: `true`. Safe in files.

## Stopwatch

The stopwatch.

#### `stopwatch/refresh-interval`

How often the stopwatch's display changes, in seconds: 1 shows whole seconds, 0.1 tenths, 0.01 hundredths.

Type: number. Default: `1`.

## Tags

Tags tables: where things are defined.

#### `tags/ctags-program`

The program tags/build-file runs: Universal Ctags (sudo apt install universal-ctags), a name on your PATH or a full path.

Type: string. Default: `"ctags"`.

#### `tags/table`

The tags file tags/goto-definition and tags/goto-this-definition use. A buffer's own value (tags/set-local-table) comes before the global one (tags/set-global-table).

Type: string, or nothing. Default: `nil`. Safe in files. Kept when the mode changes.

## Web

The web.

#### `web/program`

Chromium, to read pages with: chromium-headless-shell, or chromium (the whole browser, which a few sites treat better).

Type: string. Default: `"chromium-headless-shell"`.

#### `web/search`

Where plain words are searched for: an address the words go on the end of. With a key for Brave's search service (web/search-key), searches go there instead.

Type: string. Default: `"https://marginalia-search.com/search?query="`.

#### `web/search-country`

The country Brave's results are for, as two letters (AU, GB), or ALL.

Type: string. Default: `"ALL"`.

#### `web/timeout`

Seconds to wait for a page before giving up on it.

Type: number. Default: `30`.

## Wifi

WiFi.

#### `wifi/program`

NetworkManager's program, which Dot sets WiFi up through.

Type: string. Default: `"nmcli"`.

## Writing

Tools for writing.

#### `writing/search-limit`

Files bigger than this many bytes are skipped when searching a folder.

Type: number. Default: `2000000`.

#### `writing/spell-language`

The dictionary the spelling checker uses: en\_AU, en\_GB, en\_US...

Type: string. Default: `"en_AU"`. Safe in files.

#### `writing/spell-program`

The spelling checker: aspell or hunspell, a name on your PATH or a full path.

Type: string. Default: `"aspell"`.

# Modes

## Major modes

### `archive`

A tar archive, looked through like a folder.

Parent: `list`. Files: `.tar` `.tar.bz2` `.tar.gz` `.tar.xz` `.tbz` `.tbz2` `.tgz` `.txz`. Shows its files its own way.

Keys:

- z: `archives/unpack`

### `braille`

Braille and nothing else: the buffer holds braille cells, shows them as they are, and takes what you type as the cells you typed. No translation table has any part in it. Dots 7 and 8 alone are backspace and return, and spc+7 and spc+8 type them; require-chord-for-backspace? on swaps them round.

Parent: `text`. Files: `.brf`. Settings: `:source-format :braille`.

### `c`

C source.

Parent: `program`. Files: `.c` `.h`.

Keys:

- 8: `language/newline`
- alt+m alt+r: `language/run`
- alt+m r: `language/run`
- f3+r: `language/run`
- spc+17: `language/previous-definition`
- spc+236: `language/up`
- spc+48: `language/next-definition`
- spc+8: `language/newline`
- spc+m r: `language/run`

### `claude`

A conversation with Claude: what was said, and what you're typing at the end.

Parent: `interaction`. Loaded when first used, from `claude`.

Keys:

- alt+m a: `claude/attach`
- alt+m alt+a: `claude/attach`
- alt+m alt+c: `claude/conversations`
- alt+m alt+i: `claude/incognito`
- alt+m alt+n: `claude/new`
- alt+m alt+r: `claude/rename-conversation`
- alt+m alt+s: `claude/stop`
- alt+m c: `claude/conversations`
- alt+m i: `claude/incognito`
- alt+m n: `claude/new`
- alt+m r: `claude/rename-conversation`
- alt+m s: `claude/stop`
- f3+a: `claude/attach`
- f3+c: `claude/conversations`
- f3+i: `claude/incognito`
- f3+n: `claude/new`
- f3+r: `claude/rename-conversation`
- f3+s: `claude/stop`
- spc+26: `claude/previous-reply`
- spc+35: `claude/next-reply`
- spc+b t o: `claude/set-table`
- spc+m a: `claude/attach`
- spc+m c: `claude/conversations`
- spc+m i: `claude/incognito`
- spc+m n: `claude/new`
- spc+m r: `claude/rename-conversation`
- spc+m s: `claude/stop`

### `customise`

Customise: groups and settings, one a line; return opens or changes one.

Parent: `list`.

Keys:

- spc+123456: `customise/up`
- spc+i: `customise/describe-setting`

### `document`

A document shown as braille to read.

Parent: `text`. Files: `.docx` `.epub` `.fb2` `.odt` `.pdf` `.rtf`. Shows its files its own way. Settings: `:wrap :lines`.

Keys:

- 8: `document/fold-section`
- c: `document/fold-all`
- f: `document/fold-section`
- g: `document/redisplay`
- l: `document/links`
- o: `document/outline`
- routing: `document/route`
- spc+26: `cursor/previous-heading`
- spc+35: `cursor/next-heading`
- spc+8: `document/fold-section`
- spc+b t o: `document/set-table`
- t: `document/set-table`
- u: `document/up-heading`

### `files`

The file manager: a folder, one entry a line.

Parent: `list`. Shows its files its own way.

Keys:

- 7: `files/up`
- c: `files/copy`
- d: `files/delete`
- g: `files/refresh`
- h: `files/toggle-hidden`
- m: `files/move`
- n: `files/new-folder`
- r: `files/rename`
- s: `files/set-sort`
- spc+7: `files/up`
- u: `files/unmark-all`
- x: `files/mark`
- z: `archives/compress`

### `help`

Help: what help/describe-function, help/describe-command, help/describe-mode and help/describe-setting show. q closes it; dot 7, or a computer keyboard's Escape, puts it to the back, still there.

Parent: `text`.

Keys:

- 7: `buffer/bury`
- escape: `buffer/bury`
- q: `buffer/kill`
- q: `buffer/kill`

### `info`

A node of an info manual.

Parent: `text`. Loaded when first used, from `info`. Settings: `:wrap :lines`.

Keys:

- 7: `info/back`
- 8: `info/follow`
- b: `info/previous-node`
- d: `info/directory`
- f: `info/next-node`
- l: `info/back`
- n: `info/next-reference`
- p: `info/previous-reference`
- spc+26: `cursor/previous-heading`
- spc+35: `cursor/next-heading`
- spc+8: `info/follow`
- t: `info/top`
- u: `info/up`

### `interaction`

A buffer you talk with: what was said above, and what you're typing at the end. The parent of the modes for conversations, REPLs and stories.

Parent: `text`. Settings: `:wrap :lines`.

Keys:

- 8: `interaction/enter`
- alt+m alt+n: `interaction/next-input`
- alt+m alt+p: `interaction/previous-input`
- alt+m down: `interaction/next-input`
- alt+m n: `interaction/next-input`
- alt+m p: `interaction/previous-input`
- alt+m up: `interaction/previous-input`
- f3+n: `interaction/next-input`
- f3+p: `interaction/previous-input`
- spc+8: `interaction/enter`
- spc+m down: `interaction/next-input`
- spc+m n: `interaction/next-input`
- spc+m p: `interaction/previous-input`
- spc+m spc+4: `interaction/next-input`
- spc+m spc+a: `interaction/previous-input`
- spc+m up: `interaction/previous-input`

### `janet`

Janet source code.

Parent: `program`. Files: `.janet` `.jdn`.

Keys:

- spc+17: `janet/previous-definition`
- spc+236: `janet/up-form`
- spc+26: `janet/backward-form`
- spc+35: `janet/forward-form`
- spc+45: `eval/complete-symbol`
- spc+48: `janet/next-definition`
- spc+e: `eval/print-last-form`

### `janet-repl`

A Janet REPL: forms typed at the end are evaluated.

Parents: `janet`, `interaction`.

Keys:

- 8: `interaction/enter`
- alt+m alt+n: `interaction/next-input`
- alt+m alt+p: `interaction/previous-input`
- alt+m down: `interaction/next-input`
- alt+m n: `interaction/next-input`
- alt+m p: `interaction/previous-input`
- alt+m up: `interaction/previous-input`
- f3+n: `interaction/next-input`
- f3+p: `interaction/previous-input`
- spc+8: `interaction/enter`
- spc+e: `interaction/enter`
- spc+m down: `interaction/next-input`
- spc+m n: `interaction/next-input`
- spc+m p: `interaction/previous-input`
- spc+m spc+4: `interaction/next-input`
- spc+m spc+a: `interaction/previous-input`
- spc+m up: `interaction/previous-input`

### `list`

A read-only list, one item a line: menus, file and buffer lists, help. Return acts on the item.

Parent: `text`. Settings: `:wrap :lines`.

Keys:

- 8: `list/activate`
- spc+8: `list/activate`
- spc+e: `list/activate`

### `mail`

A mailbox: one message a line, newest first.

Parent: `list`. Loaded when first used, from `mail`.

Keys:

- 13678: `mail/unmark-all`
- 178: `mail/mark-all`
- 34: `mail/search`
- a: `mail/reply-all`
- b: `mail/mailboxes`
- c: `mail/compose`
- d: `mail/delete`
- f: `mail/forward`
- g: `mail/refresh`
- m: `mail/move`
- r: `mail/reply`
- s: `mail/sync`
- space: `mail/toggle-mark`
- t: `mail/toggle-flag`
- u: `mail/toggle-unread`
- x: `mail/expunge`

### `mail-compose`

A message being written: To, Cc, Subject, a blank line, your words.

Parent: `text`. Files: `.draft`. Loaded when first used, from `mail`.

Keys:

- alt+m a: `mail/attach`
- alt+m alt+a: `mail/attach`
- alt+m alt+s: `mail/send`
- alt+m s: `mail/send`
- f3+a: `mail/attach`
- f3+s: `mail/send`
- spc+m a: `mail/attach`
- spc+m s: `mail/send`

### `mail-message`

A message being read.

Parent: `text`. Loaded when first used, from `mail`.

Keys:

- 7: `mail/close`
- a: `mail/reply-all`
- c: `mail/compose`
- d: `mail/delete`
- f: `mail/forward`
- m: `mail/move`
- n: `mail/next-message`
- p: `mail/previous-message`
- q: `mail/close`
- r: `mail/reply`
- s: `mail/sync`
- spc+7: `mail/close`
- t: `mail/toggle-flag`
- u: `mail/toggle-unread`
- v: `mail/save-attachments`
- x: `mail/expunge`

### `man`

A manual page.

Parent: `text`. Loaded when first used, from `man`. Settings: `:wrap :lines`.

Keys:

- 7: `buffer/backward`
- 8: `man/follow`
- n: `man/next-reference`
- p: `man/previous-reference`
- spc+26: `cursor/previous-heading`
- spc+35: `cursor/next-heading`
- spc+8: `man/follow`

### `markdown`

Markdown, to write. Contracted like text, but every line stays a line of its own, so lists, tables and code keep their shape. view-file shows the finished document.

Parent: `text`. Files: `.markdown` `.md` `.mdown` `.mkd`. Settings: `:wrap :lines`.

Keys:

- spc+26: `cursor/previous-heading`
- spc+35: `cursor/next-heading`

### `program`

Program source. Lines are kept as they are, in computer braille, so every character shows exactly. The parent of the modes for particular languages.

Parent: `text`. Files: `*.mak` `*.mk` `.awk` `.cc` `.cfg` `.clj` `.conf` `.cpp` `.css` `.csv` `.diff` `.editorconfig` `.el` `.fish` `.gitattributes` `.gitignore` `.go` `.hpp` `.htm` `.html` `.inf` `.ini` `.java` `.js` `.json` `.lisp` `.lua` `.patch` `.pl` `.rb` `.scm` `.sed` `.sql` `.tex` `.toml` `.ts` `.tsv` `.xml` `.zsh` `CMakeLists.txt` `Dockerfile` `GNUmakefile` `Makefile` `Makefile.*`. Settings: `:wrap :lines`.

### `python`

Python source.

Parent: `program`. Files: `.py` `.pyw`.

Keys:

- 8: `language/newline`
- alt+m alt+r: `language/run`
- alt+m r: `language/run`
- f3+r: `language/run`
- spc+17: `language/previous-definition`
- spc+236: `language/up`
- spc+48: `language/next-definition`
- spc+8: `language/newline`
- spc+m r: `language/run`

### `rust`

Rust source.

Parent: `program`. Files: `.rs`.

Keys:

- 8: `language/newline`
- alt+m alt+r: `language/run`
- alt+m r: `language/run`
- f3+r: `language/run`
- spc+17: `language/previous-definition`
- spc+236: `language/up`
- spc+48: `language/next-definition`
- spc+8: `language/newline`
- spc+m r: `language/run`

### `sh`

Shell scripts.

Parent: `program`. Files: `.bash` `.sh`.

Keys:

- 8: `language/newline`
- alt+m alt+r: `language/run`
- alt+m r: `language/run`
- f3+r: `language/run`
- spc+17: `language/previous-definition`
- spc+236: `language/up`
- spc+48: `language/next-definition`
- spc+8: `language/newline`
- spc+m r: `language/run`

### `shell-output`

What shell commands printed. Lines are kept, in computer braille.

Parent: `program`.

Keys:

- k: `shell/stop`

### `text`

Print text: prose and notes. Paragraphs reflow.

### `web`

A web page, read as a document.

Parent: `document`. Loaded when first used, from `web`.

Keys:

- 7: `web/back`
- 8: `web/activate`
- alt+m a: `web/address`
- alt+m alt+a: `web/address`
- alt+m alt+d: `web/downloads`
- alt+m alt+f: `web/controls`
- alt+m alt+g: `web/reload`
- alt+m alt+l: `document/links`
- alt+m alt+o: `web/open`
- alt+m alt+s: `web/submit`
- alt+m d: `web/downloads`
- alt+m f: `web/controls`
- alt+m g: `web/reload`
- alt+m l: `document/links`
- alt+m o: `web/open`
- alt+m s: `web/submit`
- d: `web/download`
- f3+a: `web/address`
- f3+d: `web/downloads`
- f3+f: `web/controls`
- f3+g: `web/reload`
- f3+l: `document/links`
- f3+o: `web/open`
- f3+s: `web/submit`
- g: `web/reload`
- m: `web/main`
- n: `web/next-control`
- p: `web/previous-control`
- spc+7: `web/back`
- spc+8: `web/activate`
- spc+f 2347: `web/save-source`
- spc+m a: `web/address`
- spc+m d: `web/downloads`
- spc+m f: `web/controls`
- spc+m g: `web/reload`
- spc+m l: `document/links`
- spc+m o: `web/open`
- spc+m s: `web/submit`

### `web-field`

A field of a web page, several lines long, being filled in.

Parent: `text`. Loaded when first used, from `web`.

Keys:

- alt+m alt+s: `web/put-field`
- alt+m s: `web/put-field`
- f3+s: `web/put-field`
- spc+m s: `web/put-field`

### `yaml`

YAML data.

Parent: `program`. Files: `.yaml` `.yml`.

Keys:

- 8: `language/newline`
- spc+17: `language/previous-definition`
- spc+236: `language/up`
- spc+48: `language/next-definition`
- spc+8: `language/newline`

# Functions, macros and tables

What code can use: in `init.janet`, in an app, or evaluated in a Janet buffer. Each is under the file that defines it, by the name `init.janet` knows it by: bare for the core, otherwise its module's name and a slash. `(use-module "files")` brings a module's names in bare. Mail and Claude load when first used, so their names are there once they have, or after `(use-module "mail")`.

## `dot/apps.janet`

#### `apps/menu`

Function: `(apps/menu)`.

Choose an application to run.

#### `apps/register`

Function: `(apps/register name command &opt docstring)`.

Add an application to the menu, run by command `command`.

#### `apps/registered`

Variable.

Registered applications for the menu (spc+13478): {:name :doc :command}.

## `dot/archives.janet`

#### `archives/compress`

Function: `(archives/compress)`.

Compress or decompress: unpack the packed file under the cursor here, or pack the marked entries (or this one).

#### `archives/kind-of`

Function: `(archives/kind-of name)`.

What kind of packed file a name says it is: :tar (compressed or not), :zip, :single (one compressed file), or nil.

#### `archives/members`

Function: `(archives/members archive)`.

The names of everything in a tar or zip archive, as the archive has them.

#### `archives/open`

Function: `(archives/open)`.

Go into the folder, or open the file, under the cursor.

#### `archives/pack`

Function: `(archives/pack dir names fmt &opt out-name)`.

Pack `names` (files and folders in folder `dir`) in `fmt` (:zip, :gz, :bz2 or :xz) as `out-name`, or a name made from them. Replaces nothing. Returns the path of what was made.

#### `archives/show`

Function: `(archives/show archive)`.

Show what's in a tar archive, to look through like a folder.

#### `archives/unpack`

Function: `(archives/unpack)`.

Unpack the whole archive into the folder it's in.

#### `archives/unpack-into`

Function: `(archives/unpack-into archive dir)`.

Unpack a packed file into folder `dir`, replacing nothing. Returns the path of what appeared: a file or a folder.

## `dot/backgammon.janet`

#### `backgammon/all-plays`

Function: `(backgammon/all-plays pos dice)`.

Every way to play `dice` from `pos`, one for each position it can lead to: {:pos :steps}, steps as apply-step gives them.

#### `backgammon/apply-step`

Function: `(backgammon/apply-step pos from die)`.

A checker moved from `from` by `die`: {:pos the new position :to where it went, 0 for off :hit whether it hit}.

#### `backgammon/best-play`

Function: `(backgammon/best-play pos dice)`.

What the side to move should play with `dice`, by `evaluate`: one of all-plays.

#### `backgammon/describe`

Function: `(backgammon/describe g p)`.

What's on a point, in words, for spc+routing.

#### `backgammon/die-dots`

Table or value.

1 to 6 as the letters a to f.

#### `backgammon/dot-turn`

Function: `(backgammon/dot-turn g &opt dice)`.

Dot rolls and plays, from its own point of view. The roll and what it played, in words.

#### `backgammon/hint`

Function: `(backgammon/hint g)`.

What Dot would play in your place, in words.

#### `backgammon/layout`

Table or value.

What each cell of the board is, left to right.

#### `backgammon/legal-steps`

Function: `(backgammon/legal-steps pos dice &opt memo)`.

The steps \[from die] that can be played now: each must leave as many of the dice playable as can be, and if only one of two dice can be played, the higher where it can.

#### `backgammon/line`

Function: `(backgammon/line g width blink)`.

The game as a display line `width` cells wide, and what each cell's routing key does: \[:point p], p 0 for your off cell and 25 the bar, or nil. Panned by :pan cells where the line doesn't fit.

#### `backgammon/make-game`

Function: `(backgammon/make-game &opt seed)`.

A game, with `seed` for the dice. :opening is who starts, :you or :dot, with :opening-dice, the dice they start with.

#### `backgammon/mirror`

Function: `(backgammon/mirror pos)`.

A position from the other side's point of view.

#### `backgammon/move`

Function: `(backgammon/move g from to)`.

Move your checker from `from` to `to` (0 for off), with one die or more. Whether it could go.

#### `backgammon/new-game`

Function: `(backgammon/new-game)`.

Start a new game of backgammon, leaving any game stopped.

#### `backgammon/pips`

Function: `(backgammon/pips pos)`.

How far each side has to go: \[the side to move, the other].

#### `backgammon/play`

Function: `(backgammon/play)`.

Play backgammon against Dot, the board along the line, your home at the left. Routing keys pick up a checker and put it down, dot 7 takes a move back, dot 8 ends your turn; p the pips, r Dot's last move, h a hint. spc+123456 stops; this carries on a game stopped.

#### `backgammon/point-dots`

Function: `(backgammon/point-dots v)`.

A point's cell: yours down the left from the top, Dot's down the right, a fifth and more spilling into the other column.

#### `backgammon/rules`

Function: `(backgammon/rules)`.

Read how backgammon is played, explained from scratch on Dot's board.

#### `backgammon/start-turn`

Function: `(backgammon/start-turn g dice)`.

Your turn with `dice`.

#### `backgammon/step-ok?`

Function: `(backgammon/step-ok? pos from die)`.

Whether a checker can go from `from` (bar for the bar) by `die`.

#### `backgammon/steps-text`

Function: `(backgammon/steps-text steps numbering)`.

Steps as from/to, an asterisk for a hit. `numbering` gives each point's number as you count them.

#### `backgammon/take-back`

Function: `(backgammon/take-back g)`.

Undo your last move this turn. Whether there was one.

## `dot/bluetooth.janet`

#### `bluetooth/brltty-says`

Variable.

What BRLTTY says it's using now, what it was started with and its configuration, where a display's address may be. A function, so tests can stand in for it.

#### `bluetooth/devices`

Function: `(bluetooth/devices)`.

List Bluetooth devices. Return connects one, pairing first if it's new, or disconnects one connected (a \* marks it); d marks a paired one to be forgotten and x forgets those marked; g looks for devices; o turns Bluetooth off or on. Your braille display is never disconnected.

#### `bluetooth/known-devices`

Function: `(bluetooth/known-devices)`.

The devices BlueZ knows of, connected ones first, then paired ones: \[{:address :name :paired :connected :icon :battery}]. Those that don't say a name are left out unless they're paired.

#### `bluetooth/plain`

Function: `(bluetooth/plain text)`.

bluetoothctl's output without its colours and prompt redrawing.

## `dot/buffer.janet`

#### `buffer/add`

Function: `(buffer/add buf)`.

Add `buf` to the editor and show it.

#### `buffer/backward`

Function: `(buffer/backward)`.

Show the buffer you were looking at before this one; again goes further back.

#### `buffer/bury`

Function: `(buffer/bury &opt buf)`.

Leave a buffer without closing it, this one if none is given: show the one you were looking at before, and put this one at the back of the queue. Returns the buffer now showing, or nil if there is no other.

#### `buffer/cd`

Function: `(buffer/cd)`.

Change the folder this buffer works in: where shell commands run, and where spc+f o and the like start. In the file manager, show that folder.

#### `buffer/completer`

Function: `(buffer/completer)`.

A completer for the buffers by name.

#### `buffer/copy-file-name`

Function: `(buffer/copy-file-name)`.

Put the whole path of this buffer's file (or the folder it shows) in the copy ring, for spc+p.

#### `buffer/create`

Function: `(buffer/create name)`.

Make a new empty buffer.

#### `buffer/current`

Function: `(buffer/current)`.

The buffer that is showing.

#### `buffer/folder`

Function: `(buffer/folder buf)`.

The folder a buffer is about: the one it shows, or its file's, or the one Dot was started in.

#### `buffer/for-file`

Function: `(buffer/for-file file)`.

Show the buffer of `file`, opening the file if no buffer has it, and return the buffer.

#### `buffer/forward`

Function: `(buffer/forward)`.

Show the buffer at the back of the queue: the one spc+23 last left, or the one not looked at for longest.

#### `buffer/info`

Function: `(buffer/info)`.

Say where you are and what the buffer is: its name, position, state, modes, and whatever the modes add (like Emacs's mode line).

#### `buffer/insert-file`

Function: `(buffer/insert-file path)`.

Insert a file's contents at the cursor.

#### `buffer/kill`

Function: `(buffer/kill)`.

Close this buffer.

#### `buffer/manager`

Function: `(buffer/manager)`.

List buffers; return shows one.

#### `buffer/note-viewed`

Function: `(buffer/note-viewed)`.

Keep the record of which buffers were looked at most recently (ed :recent, newest first) up to date with the one showing now.

#### `buffer/notes`

Function: `(buffer/notes)`.

A new, empty notes buffer: print in text mode, or braille in braille mode if translate-notes-buffer? is off.

#### `buffer/open-file`

Function: `(buffer/open-file path)`.

Open a file.

#### `buffer/open-file-at-cursor`

Function: `(buffer/open-file-at-cursor)`.

Open the file named at the cursor, its path from this buffer's folder if it doesn't start / or ~. Written file:line or file:line:column, as compilers, tests and grep give it, it goes to that line. A file already open is shown, not opened again.

#### `buffer/pwd`

Function: `(buffer/pwd)`.

Say the folder this buffer works in: where shell commands run, and where spc+f o and the like start.

#### `buffer/remove`

Function: `(buffer/remove buf)`.

Close a buffer. If it was showing, show the one before it. A buffer's :on-close function, if it has one, runs first.

#### `buffer/rename`

Function: `(buffer/rename)`.

Give this buffer another name. Its file keeps its own.

#### `buffer/revert`

Function: `(buffer/revert)`.

Read this buffer's file again, as it is now, after asking if you've changes that would be lost. The cursor stays where it was, as near as it can.

#### `buffer/save`

Function: `(buffer/save)`.

Save the buffer to its file.

#### `buffer/save-as`

Function: `(buffer/save-as path)`.

Save the buffer to a new file. A buffer with no file, or still named after the file it had, takes the new file's name.

#### `buffer/save-some`

Function: `(buffer/save-some)`.

Save the files with unsaved changes: each, y saves it and n leaves it.

#### `buffer/show`

Function: `(buffer/show buf)`.

Make `buf` the buffer that is showing, and return it. The one that was showing is left as leaving a buffer always is (its place remembered).

#### `buffer/show-text`

Function: `(buffer/show-text name text &opt mode)`.

Show read-only text in a buffer called `name`, replacing any old one.

#### `buffer/switch`

Function: `(buffer/switch buf)`.

Show a buffer by name.

#### `buffer/visit`

Function: `(buffer/visit path)`.

Show a file: as text in a new buffer, or the way its mode's :open says.

#### `buffer/visit-text`

Function: `(buffer/visit-text path)`.

Show a file as text in a new buffer, reporting any folder or file settings that were ignored.

## `dot/cells.janet`

#### `cells/blank?`

Function: `(cells/blank? cp)`.

True for print space or blank braille cell.

#### `cells/braille-cp?`

Function: `(cells/braille-cp? cp)`.

Whether code point `cp` is a Unicode braille pattern.

#### `cells/brf->cell`

Function: `(cells/brf->cell c)`.

Pattern for a BRF character (unknown -> blank).

#### `cells/cell->brf`

Function: `(cells/cell->brf m)`.

BRF character for a pattern (dots 7 and 8 are dropped).

#### `cells/cell->cp`

Function: `(cells/cell->cp m)`.

Unicode braille code point for a pattern.

#### `cells/cp->cell`

Function: `(cells/cp->cell cp)`.

Pattern for a Unicode braille code point, or nil.

#### `cells/dots`

Function: `(cells/dots s)`.

Dot pattern from a string of dot numbers: (dots "145") -> 0x19.

#### `cells/dots-7-8`

Table or value.

Dots 7 and 8 together, as a dot pattern: the cursor and region mark.

#### `cells/dots->string`

Function: `(cells/dots->string m)`.

Dot numbers for a pattern: 0x19 -> "145"; 0 -> "0".

## `dot/charnames.janet`

#### `charnames/available?`

Function: `(charnames/available? &opt dir)`.

Has the system Unicode's list of names (in dir, or the usual places)?

#### `charnames/char-name`

Function: `(charnames/char-name cp &opt dir)`.

Unicode's name for code point cp, in lower case ("latin small letter e with acute"); a control character's old name ("line feed (lf)"); nil if it has none or there's no list (in dir, or the usual places).

#### `charnames/describe`

Function: `(charnames/describe cps i &opt dir)`.

What is at index i of cps (code points, a line): \[start end name], end exclusive, name nil where the system has none. An emoji, however many characters it takes, by its emoji name ("thumbs up: medium skin tone"), the line read from its start, longest first, so the cursor on a skin tone names the whole; anything else by its own name. Nil past the end. dir: where the lists are, nil for the usual places.

## `dot/chess.janet`

#### `chess/attacked?`

Function: `(chess/attacked? pos s by)`.

Whether a piece of colour `by` attacks square `s`.

#### `chess/cell-char`

Function: `(chess/cell-char d)`.

The character a typed cell stands for in a move: a letter, a digit (dot 2 for 1 up to dots 2 3 6 for 8), - or =; nil for any other.

#### `chess/engine-think`

Function: `(chess/engine-think g seconds)`.

Ask the engine for its move in the current position, thinking `seconds`.

#### `chess/find-moves`

Function: `(chess/find-moves pos text)`.

The legal moves `text` could mean, in algebraic notation or from and to squares (e2e4).

#### `chess/from-fen`

Function: `(chess/from-fen fen)`.

A position from FEN, the usual way of writing one down.

#### `chess/line`

Function: `(chess/line g width blink dark)`.

The game as a display line `width` cells wide, and the square each cell's routing key is on (or nil).

#### `chess/make-move`

Function: `(chess/make-move pos m)`.

The position after move `m`.

#### `chess/new-game`

Function: `(chess/new-game)`.

Start a new game of chess, leaving any game stopped.

#### `chess/outcome`

Function: `(chess/outcome g)`.

How the game stands: nil while it goes on, or \[winner why], winner :w, :b or nil for a draw.

#### `chess/perft`

Function: `(chess/perft pos depth)`.

How many move sequences `depth` long there are: for testing the rules.

#### `chess/pgn`

Function: `(chess/pgn g result)`.

The game in PGN, the usual file format for chess games.

#### `chess/pieces-text`

Function: `(chess/pieces-text g)`.

Each side's pieces, king first: K g1, Q d1, R a1 h1 and so on.

#### `chess/play`

Function: `(chess/play)`.

Play chess against an engine, the board along the line a few ranks at a time. Routing keys pick up a piece and put it down, or type a move and press dot 8. spc+p the pieces, spc+m the moves, spc+h a hint, spc+t take back; spc+123456 stops, and this carries on a game stopped.

#### `chess/play-move`

Function: `(chess/play-move g m)`.

Make move `m` in game `g`.

#### `chess/rank-dots`

Table or value.

1 to 8 as lower digits.

#### `chess/replay`

Function: `(chess/replay colour ucis)`.

A game of `colour` with the moves `ucis` made, or nil if one isn't legal.

#### `chess/san`

Function: `(chess/san pos m)`.

Move `m` in algebraic notation: Nf3, exd5, O-O, e8=Q, with + or \#.

#### `chess/save-pgn`

Function: `(chess/save-pgn)`.

Save the game going on, or the one stopped, as a PGN file in the chess folder in Dot's home.

#### `chess/start-engine`

Function: `(chess/start-engine g on-best)`.

Start the engine for `g`; `on-best` is called with the editor and each move it gives, as its UCI text.

#### `chess/take-back`

Function: `(chess/take-back g)`.

Undo moves back to before your last one. Whether there was one.

## `dot/claude.janet`

#### `claude/attach`

Function: `(claude/attach file)`.

Attach a text file to what you send next: it goes to Claude whole, after your words. Attaching the same file again replaces it.

#### `claude/conversation-index`

Function: `(claude/conversation-index)`.

The conversations Dot knows of: id -> {:title :folder :time}.

#### `claude/conversations`

Function: `(claude/conversations)`.

List your conversations with Claude, newest first; return opens one, r names one, d marks one for deletion (a - at the start of its line shows it), x deletes those marked.

#### `claude/incognito`

Function: `(claude/incognito)`.

Start an incognito conversation with Claude, working where claude/new would: Dot keeps no copy of it, and Claude Code's own record of it is erased when you close it, start another, or quit. Claude is told not to remember anything from it.

#### `claude/new`

Function: `(claude/new)`.

Start a new conversation with Claude, working in this buffer's folder (or the claude/folder setting's).

#### `claude/next-reply`

Function: `(claude/next-reply)`.

Move to the start of Claude's next answer.

#### `claude/open`

Function: `(claude/open)`.

Talk with Claude: the conversation that is open, else the last one you had, else a new one.

#### `claude/previous-reply`

Function: `(claude/previous-reply)`.

Move to the start of this answer, or the one before.

#### `claude/rename-conversation`

Function: `(claude/rename-conversation name)`.

Name a conversation, for the list of them: this one, or in that list the one under the cursor. An empty name goes back to what you first said.

#### `claude/resume-conversation`

Function: `(claude/resume-conversation id)`.

Carry on a Claude Code conversation by its id: one begun outside Dot, or brought from the cloud with claude --teleport. What was said before isn't shown, but Claude has it.

#### `claude/set-table`

Function: `(claude/set-table table-name)`.

Show this conversation with another translation table (spc+u first: use it for every document and conversation from now on); empty for the usual one: your output table, else text mode's own.

#### `claude/stop`

Function: `(claude/stop)`.

Stop Claude answering.

## `dot/codebreaker.janet`

#### `codebreaker/clue-cells`

Function: `(codebreaker/clue-cells pegs place elsewhere)`.

The counts clue: a cell for each four letters of the code, the ones in place down the right-hand columns, those elsewhere down the left.

#### `codebreaker/copy-guess`

Function: `(codebreaker/copy-guess g j)`.

Make guess `j` (0 the first) the one being typed.

#### `codebreaker/delete-letter`

Function: `(codebreaker/delete-letter g)`.

Take out the letter before the cursor, or at it at the end of a full guess, and move the cursor back to where it was.

#### `codebreaker/guess`

Function: `(codebreaker/guess g)`.

Make the guess being typed, if it's whole: :won, :lost, :more, or nil if it isn't whole.

#### `codebreaker/guess-cells`

Function: `(codebreaker/guess-cells g old clues)`.

An earlier guess with its clue, as `clues` has them.

#### `codebreaker/letter-dots`

Table or value.

a to h in braille.

#### `codebreaker/line`

Function: `(codebreaker/line g width blink table clues)`.

The game as a display line `width` cells wide, and what each cell's routing key does there: \[:slot i], \[:guess j] or nil. Sets :visible to how many earlier guesses fit, for panning.

#### `codebreaker/marks`

Function: `(codebreaker/marks code guess)`.

Each letter of `guess` as the places clue has it: :place, :elsewhere or nil. A letter that's in the code fewer times than the guess has it is marked elsewhere only that many times, from the left, after the ones in place.

#### `codebreaker/new-game`

Function: `(codebreaker/new-game pegs letters guesses repeats &opt seed)`.

A game of a code `pegs` long from `letters` letters, `guesses` to break it, letters repeating if `repeats`, with `seed` for the code.

#### `codebreaker/pan`

Function: `(codebreaker/pan g dir)`.

Show earlier guesses (`dir` 1) or later ones (-1), a displayful at a time. Whether there were any.

#### `codebreaker/play`

Function: `(codebreaker/play)`.

Play codebreaker: guess a code of letters, a to f unless you change it. Type a guess and press dot 8; each is marked with how close it came. Dot 7 takes a letter out, routing keys move the cursor or copy an earlier guess, spc+123456 stops.

#### `codebreaker/put-letter`

Function: `(codebreaker/put-letter g c)`.

Put letter `c` at the cursor and move on.

#### `codebreaker/score`

Function: `(codebreaker/score code guess)`.

How close `guess` is to `code`: \[letters in place, letters in the code elsewhere].

## `dot/command.janet`

#### `command/abandon`

Function: `(command/abandon)`.

Abandon the current command quietly.

#### `command/arg-readers`

Table or value.

How to read each kind of command argument: kind -> (fn \[prompt]). Add your own kinds here.

#### `command/back-out`

Function: `(command/back-out)`.

Back out one level: pending input, then the mark.

#### `call-command`

Function: `(call-command name & given)`.

Run command `name` as a command, with the given arguments; any not given are read as when the command is run from a key. Returns what the command returns.

#### `called-as-command?`

Function: `(called-as-command?)`.

Whether the command whose body this is was run as a command, from a key, by name or with call-command, rather than called from Janet.

#### `command/complete`

Function: `(command/complete typed)`.

The commands a typed `typed` could mean: the command of that typed, or that used to have it; for the typed of a module, its open command (mail is mail/open); every command starting with it; or, failing those, the command whose typed after its prefix is `typed`, or every command whose typed after its prefix starts with it.

#### `command/completer`

Function: `(command/completer _)`.

Completer: every command's name, and each name after its prefix.

#### `defcommand`

Macro: `(defcommand name docstring & more)`.

Define a command, and a function of the same name: (defcommand name "doc" \[] body...) (defcommand name "doc" \[(line :number "line") (path :file "file")] body...) In a module's own file, the command's name is the module's name, a slash and `name`: in mail.janet, (defcommand expunge ...) defines the command mail/expunge and the function expunge, which other modules call as mail/expunge. `name` itself has no slash: a slash means a module. In init.janet and evaluated code the command is `name`. Arguments are (name kind prompt). Run from a key, by name or with call-command, each argument not given is read with its kind's reader in command/arg-readers (prompting where needed). Called as a function, it takes them in order like any other. A plain symbol is an argument that is nil unless given; those at the end may be left out. Put :repeat before the argument list to have a numeric argument run the command that many times. (called-as-command?) tells the body which way it was run. The body finds the editor, if it needs it, with (editor).

#### `command/define`

Function: `(command/define name entry)`.

Add or replace a command. It notes the file defining it, so that loading one module that loads another can tell their commands apart.

#### `command/defined`

Table or value.

Command name -> {:doc :fn :repeat}

#### `command/drive`

Function: `(command/drive f input)`.

Resume a command fiber with `input` and deal with what comes back.

#### `command/entry`

Function: `(command/entry cmd)`.

The command called `cmd`, its module loaded first if it is one that loads when first used. Nil if there's no such command.

#### `command/execute`

Function: `(command/execute)`.

Run a command by name.

#### `command/mark-call`

Function: `(command/mark-call name)`.

Not for apps: call-command notes that it runs command `name`.

#### `command/name`

Function: `(command/name name)`.

The name command `name` goes by now: itself, unless it's an old name.

#### `command/prefix-here`

Function: `(command/prefix-here)`.

The prefix defcommand and defsetting give what is named here: the dynamic binding :dot/name-prefix if it's set (false for none), else the name of the file being loaded, the name other modules import it under. init.janet and evaluated code get none; a file in apps/ gets its name too.

#### `command/read-arg`

Function: `(command/read-arg kind lbl)`.

Read one command argument of `kind` with its reader in command/arg-readers, prompting with `lbl`.

#### `command/renamed`

Table or value.

Commands' old names: old name -> name. The old names still work wherever a command is named.

#### `command/run-body`

Function: `(command/run-body name f)`.

Not for apps: run a command's body, `f`, with called-as-command? true if call-command ran command `name`.

#### `command/start`

Function: `(command/start thunk)`.

Run `thunk` as a command that may prompt.

#### `command/universal-argument`

Function: `(command/universal-argument)`.

Give the next command a number: 4, or 16 if pressed twice, or type digits (with or without the number sign).

## `dot/commands.janet`

#### `braille-mode`

Function: `(braille-mode)`.

Switch this buffer to braille mode: braille cells in, braille cells out, no translation. For an empty buffer or one already in braille; a print buffer has spc+b t b to make a braille copy.

#### `text-mode`

Function: `(text-mode)`.

Switch this buffer to text mode: print, typed through your input table. An empty buffer that held braille becomes print; one with braille in it keeps its braille (spc+b v shows its print, spc+b t b makes a print copy).

## `dot/config.janet`

#### `config/apps-dir`

Function: `(config/apps-dir)`.

Where your apps are: apps/ in your Dot folder.

#### `config/custom-file`

Function: `(config/custom-file)`.

The file Customise saves to.

#### `config/customise-setting`

Function: `(config/customise-setting name value)`.

Set a setting for every buffer, as Customise does: for this session, and to be saved.

#### `config/customised`

Table or value.

Setting values set through Customise or loaded from custom.janet: name -> value. These are what saving writes.

#### `config/init-file`

Function: `(config/init-file)`.

Your init.janet.

#### `config/load-apps`

Function: `(config/load-apps)`.

Load every .janet file in apps/, in name order. Returns problems.

#### `config/load-custom`

Function: `(config/load-custom)`.

Apply custom.janet's values globally. Returns a list of problems.

#### `config/run-init`

Function: `(config/run-init)`.

Run init.janet, if there is one. Returns problems.

#### `config/save-custom`

Function: `(config/save-custom)`.

Write the customised values to custom.janet. Returns its path.

#### `config/start`

Function: `(config/start)`.

Apply custom.janet, load apps, run init.janet. Returns problems, each a line of text; none of them stops Dot starting.

#### `config/state`

Table or value.

Customise's state: {:unsaved how-many-changes}.

#### `config/waiting`

Table or value.

Values custom.janet has for settings nothing has declared yet: those of apps that load when first used. Each is applied when its setting is declared, and saved again meanwhile.

## `dot/cursor.janet`

#### `cursor/beginning-of-buffer`

Function: `(cursor/beginning-of-buffer)`.

Move to the start of the buffer.

#### `cursor/beginning-of-line`

Function: `(cursor/beginning-of-line)`.

Move to the start of the line: the display line when paragraphs are reflowed, the line of text when lines matter (the wrap setting).

#### `cursor/display-line-move`

Function: `(cursor/display-line-move dir)`.

Move to the start of the next or previous display line. Returns false at either end of the buffer.

#### `cursor/end-of-buffer`

Function: `(cursor/end-of-buffer)`.

Move to the end of the buffer.

#### `cursor/end-of-line`

Function: `(cursor/end-of-line)`.

Move to the end of the line: the display line when paragraphs are reflowed, the line of text when lines matter (the wrap setting).

#### `cursor/next-character`

Function: `(cursor/next-character)`.

Move forward one character.

#### `cursor/next-heading`

Function: `(cursor/next-heading)`.

Move to the next heading.

#### `cursor/next-line`

Function: `(cursor/next-line)`.

Move to the next line: the next display line when paragraphs are reflowed, the next line of text when lines matter (the wrap setting).

#### `cursor/next-paragraph`

Function: `(cursor/next-paragraph)`.

Move to the start of the next paragraph.

#### `cursor/next-word`

Function: `(cursor/next-word)`.

Move to the next word.

#### `cursor/previous-character`

Function: `(cursor/previous-character)`.

Move back one character.

#### `cursor/previous-heading`

Function: `(cursor/previous-heading)`.

Move to this heading, or the one before.

#### `cursor/previous-line`

Function: `(cursor/previous-line)`.

Move to the previous line: the previous display line when paragraphs are reflowed, the previous line of text when lines matter.

#### `cursor/previous-paragraph`

Function: `(cursor/previous-paragraph)`.

Move to the start of this or the previous paragraph.

#### `cursor/previous-word`

Function: `(cursor/previous-word)`.

Move to the previous word.

#### `cursor/to-line`

Function: `(cursor/to-line l)`.

Go to a line: the numeric argument, or ask.

#### `cursor/to-mark`

Function: `(cursor/to-mark)`.

Swap the cursor and the mark.

#### `cursor/to-position`

Function: `(cursor/to-position pos)`.

Go to a character position in the buffer, counting from 1: the numeric argument, or ask.

#### `cursor/to-route`

Function: `(cursor/to-route)`.

Move the cursor to the routed cell.

## `dot/customise.janet`

#### `customise/activate`

Function: `(customise/activate)`.

Open the group, or change the setting, on this line of Customise.

#### `customise/describe-setting`

Function: `(customise/describe-setting)`.

Describe the setting on this line of Customise.

#### `customise/open`

Function: `(customise/open)`.

Browse and change Dot's settings.

#### `customise/save`

Function: `(customise/save)`.

Save Customise's changes for future sessions.

#### `customise/up`

Function: `(customise/up)`.

Go up a group in Customise; from the top, leave it.

## `dot/display.janet`

#### `display/brlapi`

Function: `(display/brlapi &named host auth raw tty)`.

Connect to BRLTTY and take the display. :raw true (default) asks for driver key codes so Dot sees every key; :raw false uses BRLTTY's key table and command codes. :tty nil takes the display at the root (headless BRLTTY). If the connection fails later, :read keeps trying to reconnect and returns {:kind :reconnected} when it does.

#### `display/parse-terminal-tokens`

Function: `(display/parse-terminal-tokens line)`.

Turn one input line into a list of Dot events.

#### `display/terminal`

Function: `(display/terminal &named width)`.

A display for working without one: the line is printed as braille, keys are typed as words (see the top of the file).

#### `display/test`

Function: `(display/test &named width)`.

A display for tests: keeps every frame written in :frames.

## `dot/document.janet`

#### `document/braille`

Function: `(document/braille ctx text)`.

Braille code points for `text` in a rendering context: translated with the document's table, or as it is if it's braille already.

#### `document/define-renderer`

Function: `(document/define-renderer name f)`.

Show pandoc blocks of type `name` ("Para", "Table"...) with (f ctx content).

#### `document/define-style`

Function: `(document/define-style element fields)`.

Change fields of an element's style: (define-style :quote {:indent 4}).

#### `document/emit`

Function: `(document/emit ctx cells meta &opt spans)`.

Add a line: braille code points, with what the line is ({:kind ...}) and the links and notes in it.

#### `document/fold-all`

Function: `(document/fold-all)`.

Fold the whole document: top headings only, then every heading, then everything.

#### `document/fold-section`

Function: `(document/fold-section)`.

Fold or unfold the section the cursor is in: folded, then its sub-headings only, then all of it.

#### `document/gap`

Function: `(document/gap ctx k)`.

Ask for at least `k` blank lines before the next line.

#### `document/inline-cells`

Function: `(document/inline-cells ctx inlines)`.

Braille for pandoc inlines: {:cells code-points :spans \[{:from :to :link or :note}]}.

#### `document/links`

Function: `(document/links)`.

List the document's links; return goes to one.

#### `document/outline`

Function: `(document/outline)`.

List the document's headings; return goes to one.

#### `document/plain-text`

Function: `(document/plain-text x)`.

The words of pandoc inlines or blocks, without formatting.

#### `document/print-at`

Function: `(document/print-at buf l c)`.

The print buffer line `l`'s cell `c` was translated from, as source-at gives it.

#### `document/read`

Function: `(document/read buf path)`.

The tree of a document: pandoc's, or for a PDF (which pandoc can't read) what read-pdf makes of it.

#### `document/redisplay`

Function: `(document/redisplay)`.

Show this document again from its file, as the settings are now: after changing how elements look, or if the file has changed.

#### `document/render`

Function: `(document/render buf tree)`.

Braille for a pandoc document (its JSON, read): {:lines :meta :spans :notes}. Each line is an array of braille code points; :meta says what each line is; :spans are the links and notes, by line and cell.

#### `document/render-blocks`

Variable.

(render-blocks ctx blocks) renders pandoc blocks into the context, each by its renderer.

#### `document/renderers`

Table or value.

How each pandoc block is shown: its type -> (fn \[ctx content]).

#### `document/reveal`

Function: `(document/reveal buf l)`.

Bring document line `l` into view, with the headings it is under.

#### `document/route`

Function: `(document/route)`.

On a link, say where it goes (or go there, inside the document); on a note's number, read the note; elsewhere, move the cursor.

#### `document/set-table`

Function: `(document/set-table table-name)`.

Show this document with another translation table (spc+u first: use it for every document from now on); empty for the usual one.

#### `document/source-at`

Function: `(document/source-at sources c)`.

Of `sources` (a line's translated stretches, as render files them), the print cell `c` was translated from: \[code-points index], the index being the character the cell begins; nil if no stretch has the cell (a blank, a bullet).

#### `document/structure-tree`

Function: `(document/structure-tree text)`.

A document tree from the structure of a tagged PDF, as poppler's pdfinfo -struct-text prints it. Its :characters is how much text the structure holds.

#### `document/style`

Function: `(document/style buf element)`.

The style of `element` for a buffer: Dot's, then the documents settings, then your document-styles.

#### `document/styles`

Table or value.

How each element looks: element -> style. See the top of this file.

#### `document/table-for`

Function: `(document/table-for buf)`.

The table a document buffer is translated with: its document/table setting, else your output table, else text mode's own (with your rules).

#### `document/text-tree`

Function: `(document/text-tree text)`.

A document tree for plain text with no markup, such as pdftotext gives: lines up to a blank line (or a new page) are a paragraph, and a word hyphenated across lines is joined.

#### `document/up-heading`

Function: `(document/up-heading)`.

Move to the heading this section is under.

#### `document/view`

Function: `(document/view path &opt table)`.

Show the document in file `path` (Word, EPUB, HTML, Markdown...) as braille, in a new read-only buffer. A long document appears at once and fills in behind you. `table`, if given, is the table for this showing of it.

#### `document/view-tree`

Function: `(document/view-tree name tree &named source table mode)`.

Show a document as braille, in a new read-only buffer called `name`: `tree` is the document as pandoc's JSON has it (read), or a function of the new buffer that gives it. A long document appears at once and fills in behind you. Options: :source, what it was made from (a file, a web address), so showing the same again replaces it; :table, the table for this showing; :mode, a major mode whose parent is document.

## `dot/editing.janet`

#### `editing/backspace`

Function: `(editing/backspace)`.

Delete the cell being composed, or the character before the cursor.

#### `editing/chord-7`

Function: `(editing/chord-7)`.

Backspace; in a braille buffer where dot 7 alone is backspace (require-chord-for-backspace? off), type dot 7.

#### `editing/chord-8`

Function: `(editing/chord-8)`.

New line; in a braille buffer where dot 8 alone is return (require-chord-for-backspace? off), type dot 8.

#### `editing/close-brackets`

Table or value.

Closing brackets, as code points.

#### `editing/copy`

Function: `(editing/copy)`.

Copy the region to the copy ring.

#### `editing/cut`

Function: `(editing/cut)`.

Cut the region to the copy ring.

#### `editing/cut-line-down`

Function: `(editing/cut-line-down)`.

Cut this line to the copy ring and go to the line after it. Again straight away adds that line to the same cut.

#### `editing/cut-line-up`

Function: `(editing/cut-line-up)`.

Cut this line to the copy ring and go to the line before it. Again straight away adds that line to the same cut.

#### `editing/delete`

Function: `(editing/delete)`.

Delete the character at the cursor.

#### `editing/delete-blank-lines`

Function: `(editing/delete-blank-lines)`.

On a blank line, delete the blank lines around it but one (or that one, if it's alone); on a line with text, delete the blank lines after it.

#### `editing/delete-indentation`

Function: `(editing/delete-indentation)`.

Join this line to the one before, leaving one space where they meet (none after an opening bracket or before a closing one). With a numeric argument, join the next line to this one.

#### `editing/indent-line`

Function: `(editing/indent-line)`.

Indent this line as its mode says it should be.

#### `editing/indent-line-to`

Function: `(editing/indent-line-to buf l col)`.

Make line `l` start in column `col`, keeping the cursor on its text.

#### `editing/insert-date`

Function: `(editing/insert-date)`.

Put today's date at the cursor; with spc+u first, the time too. In a braille buffer it goes in as braille, in your output table.

#### `editing/insert-parentheses`

Function: `(editing/insert-parentheses)`.

Put ( and ) around the cursor, with the cursor between them. With a numeric argument, put them around that many expressions after the cursor (words, where the mode has no expressions). A space is added before or after if they would otherwise run into a word.

#### `editing/join-line`

Function: `(editing/join-line buf l)`.

Join line `l` to the one before it, as editing/delete-indentation does: the line break and the blanks around it become one space - or none at the start or end of a line, after an opening bracket or before a closing one. Leaves the cursor at the join.

#### `editing/line-indentation`

Function: `(editing/line-indentation buf l)`.

The column line `l` should start in: what its mode says, else the same as the nearest line above with text.

#### `editing/move-past-close-and-reindent`

Function: `(editing/move-past-close-and-reindent)`.

Move past the next closing bracket, bringing it up to the text before it if it was on a line of its own, then start a new, indented line.

#### `editing/newline`

Function: `(editing/newline)`.

Start a new line.

#### `editing/open-brackets`

Table or value.

Opening brackets and what closes each, as code points.

#### `editing/paste`

Function: `(editing/paste)`.

Paste the copy ring entry at the pointer. Braille copied from a braille buffer is read as print when pasted into a print buffer, with that buffer's input table; spc+u first pastes the characters as they are.

#### `editing/paste-newer`

Function: `(editing/paste-newer)`.

Move the ring pointer to a newer entry and paste it.

#### `editing/paste-older`

Function: `(editing/paste-older)`.

Move the ring pointer to an older entry and paste it.

#### `editing/read-braille`

Function: `(editing/read-braille buf cps)`.

Code points `cps` with each run of braille read as print with `buf`'s input table. Blanks at a run's ends are kept as spaces, whatever the table does with them; line breaks are kept.

#### `editing/redo`

Function: `(editing/redo)`.

Redo the last change undone.

#### `editing/ring-push`

Function: `(editing/ring-push cps)`.

Put code points `cps` at the front of the copy ring, as copy does.

#### `editing/route-pos`

Function: `(editing/route-pos)`.

The position of the text under the routing key just pressed, or nil.

#### `editing/undo`

Function: `(editing/undo)`.

Undo the last change.

## `dot/editor.janet`

#### `editor/argument`

Function: `(editor/argument)`.

The numeric argument given with spc+u, or nil.

#### `editor/buffers`

Function: `(editor/buffers)`.

The open buffers, in the order spc+b lists them.

#### `editor/commit-composition`

Function: `(editor/commit-composition)`.

Back-translate pending cells with the buffer's input table and insert the result at the cursor.

#### `editor/date-text`

Function: `(editor/date-text &opt time)`.

Today's date as Dot writes it: Sunday 22 November 2026. With `time`, the time after it: Sunday 22 November 2026, 16:31.

#### `editor/display`

Function: `(editor/display)`.

The display the editor writes to.

#### `editor`

Function: `(editor)`.

The editor in force.

#### `editor?`

Function: `(editor? x)`.

Whether `x` is an editor.

#### `error-message`

Function: `(error-message text)`.

Say what went wrong: the display flashes every dot for error-flash seconds, then shows `text` as a message.

#### `editor/exit`

Function: `(editor/exit)`.

Leave Dot. For each file with unsaved changes, y saves it and n leaves it; if any are still unsaved, asks yes or no before leaving.

#### `editor/exit-silently`

Function: `(editor/exit-silently)`.

Leave Dot at once, saving nothing and asking nothing.

#### `editor/handle-event`

Function: `(editor/handle-event ev)`.

Act on one event from the display: run what its key is bound to, type it, or pass it to a prompt.

#### `editor/in-force`

Function: `(editor/in-force)`.

The editor in force, or nil if there's none.

#### `message`

Function: `(message text &opt tables)`.

Flash `text` on the line, and keep it in the message log.

#### `editor/message-text`

Function: `(editor/message-text)`.

The text of the message showing, or nil.

#### `editor/modal`

Function: `(editor/modal)`.

The modal view that has the keys, such as a menu, or nil.

#### `editor/new`

Function: `(editor/new display)`.

A new editor on `display`, with no buffers yet. It is the editor in force from now on.

#### `editor/post`

Function: `(editor/post f)`.

Have `f` called with the editor from the event loop, as an event: for work done in the background (a game's output arriving, say). The display is redrawn after. Without an event loop (in tests), it waits for editor/run-posted.

#### `editor/redraw`

Function: `(editor/redraw)`.

Show the current state on the display.

#### `editor/run`

Function: `(editor/run)`.

Run the event loop until the quit command or end of input.

#### `editor/run-posted`

Function: `(editor/run-posted)`.

Call what was posted without an event loop. Returns how many.

#### `editor/self-insert`

Function: `(editor/self-insert m)`.

Type the cell `m` into the current buffer, as its view takes input.

#### `editor/set-in-force`

Function: `(editor/set-in-force ed)`.

Make `ed` the editor in force. Code seldom needs this: editor/new does it, and with-editor does it for a while.

#### `editor/status-cells`

Function: `(editor/status-cells)`.

The status cells for the current state, or an empty array.

#### `editor/status-fields`

Table or value.

Status cell fields: name -> function of ed returning dot patterns. Each field keeps its width, blank when it has nothing to say.

#### `editor/time-text`

Function: `(editor/time-text &opt at)`.

The time and date as Dot says them, the time first: 16:31, Sunday 22 November 2026. `at` is seconds since 1970 (default: now).

#### `editor/tip`

Function: `(editor/tip text)`.

Offer `text` as a tip, said as a message, if show-tips? is on; else say nothing. For help you didn't ask for: what's said in answer to you goes through message.

#### `editor/type-text`

Function: `(editor/type-text text)`.

Type `text` (print, from a computer keyboard in typing mode) into the current buffer. Into a braille buffer only if you say so: asked, yes puts it in text mode (an empty one becomes print; one holding braille takes what you type forward-translated, word by word); no puts the keyboard in Perkins mode, to type braille. In an input area (a conversation, a game) it goes in as print without asking, and is only shown contracted (formats/render-input): it's sent just as typed.

#### `editor/waiting`

Function: `(editor/waiting)`.

What a command is waiting for, such as an answer to a prompt, or nil if none is.

#### `with-editor`

Macro: `(with-editor ed & body)`.

Run `body` with `ed` as the editor in force, then put back the one that was in force before, even if `body` fails. The one before is noted before `ed` is evaluated, so (with-editor (editor/new d) ...) works too.

## `dot/eval.janet`

#### `eval/backtrace`

Function: `(eval/backtrace)`.

Show where the last Janet error came from: its stack trace.

#### `eval/complete-source?`

Function: `(eval/complete-source? src)`.

Whether Janet source `src` is whole: every bracket and string closed.

#### `eval/complete-symbol`

Function: `(eval/complete-symbol)`.

Complete the Janet name before the cursor; again to cycle. Straight after, spc+48 and spc+17 step forward and back through the candidates.

#### `eval/completer`

Function: `(eval/completer _)`.

Names defined in the evaluation environment, Janet's core included, and the special forms.

#### `eval/env`

Table or value.

Environment for code evaluated from buffers and for init.janet. commands.janet puts everything the core defines within its reach.

#### `eval/evaluate`

Function: `(eval/evaluate src &opt file)`.

Evaluate the forms of Janet source `src` in eval/env, in order: {:value (the last one's) :out (what they printed) :error :trace}. An error is caught and its stack trace kept, except cancelling a prompt, which goes on up. `file`, if given, is the file it's from, for imports relative to it. Evaluated code can prompt too: it runs in the command's fiber.

#### `eval/expose-modules`

Function: `(eval/expose-modules)`.

Give evaluated code and init.janet every public name of every Dot module that is loaded, as module/name: buffer/goto, files/open-folder, mail/account. Run again whenever a module loads.

#### `eval/expression`

Function: `(eval/expression)`.

Type a Janet form, from any buffer, and see its result.

#### `eval/last-form`

Function: `(eval/last-form)`.

Evaluate the Janet form before the cursor and show the result, after anything it printed.

#### `eval/last-form-start`

Function: `(eval/last-form-start src)`.

Byte index where the last complete top-level form in `src` starts, or nil.

#### `eval/next-completion`

Function: `(eval/next-completion)`.

Show the next completion of the name before the cursor.

#### `eval/previous-completion`

Function: `(eval/previous-completion)`.

Show the previous completion of the name before the cursor.

#### `eval/print-last-form`

Function: `(eval/print-last-form)`.

Evaluate the form before the cursor and insert what it printed, then the result.

#### `eval/read-forms`

Function: `(eval/read-forms src)`.

The forms in Janet source `src`, in order; an error if it's not complete or can't be read.

#### `eval/region`

Function: `(eval/region)`.

Evaluate the Janet forms in the region, and show the last one's result.

#### `eval/report`

Function: `(eval/report r)`.

Say how an evaluation went: what it printed, if anything, and its value; or the error, its stack trace kept for janet-backtrace.

#### `eval/special-forms`

Table or value.

Janet's special forms: built into its compiler, so not in any environment.

#### `eval/this-buffer`

Function: `(eval/this-buffer)`.

Evaluate the whole buffer as Janet: a module you're changing, say, so that what it defines takes effect now.

#### `eval/use-module`

Function: `(eval/use-module name &opt prefix)`.

Bring every public name of a Dot module in without its prefix, for init.janet: after (eval/use-module "mail"), mail/account is also account. A module that loads when first used is loaded now. `prefix`, if given, goes before each name instead: (eval/use-module "buffer" "buf/").

## `dot/files.janet`

#### `files/copy`

Function: `(files/copy)`.

Copy the marked entries, or this one, to a folder or a new name.

#### `files/date-text`

Function: `(files/date-text t)`.

When, as briefly as is clear: today 14:02, yesterday 09:15, 3 nov, 3 nov 2025.

#### `files/delete`

Function: `(files/delete)`.

Move the marked entries, or this one, to the trash.

#### `files/dir?`

Function: `(files/dir? p)`.

Whether path `p` is a folder.

#### `files/empty-trash`

Function: `(files/empty-trash)`.

Delete everything in the trash, for good.

#### `files/entry-here`

Function: `(files/entry-here)`.

The entry on the cursor's line in the file manager.

#### `files/list-folder`

Function: `(files/list-folder buf dir &opt on line)`.

Show folder `dir` in `buf`, with the cursor on `on` (a path) if it's there, else on line `line`.

#### `files/mark`

Function: `(files/mark)`.

Mark or unmark the entry under the cursor, and move on.

#### `files/move`

Function: `(files/move)`.

Move the marked entries, or this one, to a folder or a new name.

#### `files/move-path`

Function: `(files/move-path from to)`.

Move a file or folder, copying across filesystems if need be.

#### `files/new-folder`

Function: `(files/new-folder)`.

Make a new folder here.

#### `files/open`

Function: `(files/open)`.

List the files in the current buffer's folder.

#### `files/open-folder`

Function: `(files/open-folder dir)`.

Show the file manager on folder `dir`.

#### `files/refresh`

Function: `(files/refresh)`.

List the folder again.

#### `files/relist`

Function: `(files/relist &opt on)`.

List the folder again, keeping the cursor on entry `on` if given.

#### `files/rename`

Function: `(files/rename)`.

Rename the entry under the cursor.

#### `files/restore-from-trash`

Function: `(files/restore-from-trash)`.

List the trash; return puts an entry back where it was.

#### `files/set-sort`

Function: `(files/set-sort)`.

Sort by name, size or date, in turn.

#### `files/size-text`

Function: `(files/size-text n)`.

A size in bytes, said briefly: 300 bytes, 3 k, 2 m.

#### `files/targets`

Function: `(files/targets)`.

The marked entries, or the one under the cursor.

#### `files/toggle-hidden`

Function: `(files/toggle-hidden)`.

Show or hide hidden files.

#### `files/trash`

Function: `(files/trash path)`.

Move a file or folder to the trash, remembering where it came from.

#### `files/trash-dir`

Function: `(files/trash-dir)`.

Where deleted files go: trash/ in your Dot folder.

#### `files/trash-index`

Function: `(files/trash-index)`.

What's in the trash: name in the trash -> {:path where it was :time}.

#### `files/unmark-all`

Function: `(files/unmark-all)`.

Unmark every entry.

#### `files/untrash`

Function: `(files/untrash name)`.

Put something from the trash back where it was.

#### `files/up`

Function: `(files/up)`.

Go up to the parent folder, the cursor on the one you were in.

#### `files/visit`

Function: `(files/visit)`.

Open the file, or go into the folder, under the cursor.

#### `files/what`

Function: `(files/what es)`.

How to name some entries in a message: the one's name, or how many.

## `dot/formats.janet`

#### `formats/back-translate`

Function: `(formats/back-translate tlist braille)`.

Unicode braille to print with liblouis, cached: {:cps :input-pos (print char -> cell) :output-pos (cell -> print char)}.

#### `formats/braille-canonical?`

Function: `(formats/braille-canonical? buf)`.

Whether the buffer's text is braille (not print shown as braille).

#### `formats/define`

Function: `(formats/define name spec)`.

Define a source format; see the top of the file for what `spec` holds.

#### `formats/format-of`

Function: `(formats/format-of buf)`.

The format table for a buffer.

#### `formats/formats`

Table or value.

Source formats: name -> {:canonical :print\|:braille :views {...} :default-view name :doc}.

#### `formats/input-line?`

Function: `(formats/input-line? buf l)`.

Whether line `l` is in an input area (of a conversation, a story) that is shown its own way: in a braille buffer, or in a contracted view of print whose output table isn't its input table.

#### `formats/render-input`

Function: `(formats/render-input buf text cursor from units)`.

As render-text, for `text` in the input area, input from index `from` of it; `units` splits print into sentences (render/sentence-units).

#### `formats/render-text`

Function: `(formats/render-text buf text &opt cursor)`.

Cells for canonical `text` in the buffer's view: {:cells :input-pos}.

#### `formats/separator`

Function: `(formats/separator buf)`.

What joins the lines of a paragraph when it is reflowed.

#### `formats/translate`

Function: `(formats/translate tlist text &opt cursor modes)`.

Print text to cells with liblouis, cached: {:cells :input-pos :output-pos}.

#### `formats/uncontracted-at`

Function: `(formats/uncontracted-at tlist text cursor)`.

Translate `text`, with the word holding character `cursor` written uncontracted (liblouis's own mode for this gives computer braille). The word is translated again without contractions and spliced in, maps and all.

#### `formats/view-name`

Function: `(formats/view-name buf)`.

The view a buffer is shown in: its :view, if its format has it, else the format's default.

#### `formats/view-of`

Function: `(formats/view-of buf)`.

The buffer's current view of its format.

## `dot/fourfall.janet`

#### `fourfall/drop-down`

Function: `(fourfall/drop-down g rows-a-level)`.

All the way towards the floor, and land.

#### `fourfall/fall`

Function: `(fourfall/fall g rows-a-level)`.

One step towards the floor, or land if it can go no further.

#### `fourfall/interval`

Function: `(fourfall/interval speed level)`.

Seconds between steps at `level`, from `speed` at the first.

#### `fourfall/land`

Function: `(fourfall/land g rows-a-level)`.

Fix the piece where it is, clear what rows it fills, and bring in the next. Sets :over when the piece is above the well or there's no room for the next.

#### `fourfall/line`

Function: `(fourfall/line g width hide-piece table)`.

The game as a display line `width` cells wide.

#### `fourfall/new-game`

Function: `(fourfall/new-game rows &opt seed)`.

A game: `rows` deep, with `seed` for the order of the pieces.

#### `fourfall/piece-cells`

Function: `(fourfall/piece-cells kind)`.

A kind of piece as it comes in, in two cells.

#### `fourfall/pieces`

Table or value.

The seven pieces, each its squares and the size of its box.

#### `fourfall/play`

Function: `(fourfall/play)`.

Play fourfall: pieces come in from the right and slide to the floor at the left of the line. Dots 1 and 3 move a piece up and down, dots 2 and 5 turn it, dot 4 steps it towards the floor and space drops it. Dot 8 pauses, spc+123456 stops.

#### `fourfall/try-move`

Function: `(fourfall/try-move g dx dy)`.

Move the piece `dx` across and `dy` along, if it can go. Whether it did.

#### `fourfall/try-turn`

Function: `(fourfall/try-turn g dir)`.

Turn the piece, nudging it across or up the well if it would otherwise not fit. Whether it turned.

#### `fourfall/turn`

Function: `(fourfall/turn squares size dir)`.

Squares turned a quarter in a box of `size`, one way (`dir` 1) or the other (-1).

#### `fourfall/well-cells`

Function: `(fourfall/well-cells g &opt hide-piece)`.

The well as dot patterns, a cell for each two rows, the floor first; the piece shown unless `hide-piece`.

#### `fourfall/width`

Table or value.

Squares across the well: the dots down a cell.

## `dot/gutenberg.janet`

#### `gutenberg/author-text`

Function: `(gutenberg/author-text authors)`.

Authors as they're spoken of: the dates, and what a name's initials stand for, left out.

#### `gutenberg/convert`

Function: `(gutenberg/convert csv)`.

The lines kept of the catalogue, from its CSV: number, languages, authors and title, and the last two folded, with tabs between. Only texts: some of its works are recordings. Gives way to other things as it goes, if it can.

#### `gutenberg/file-name`

Function: `(gutenberg/file-name title)`.

A name for a book's file: its title, without what a name can't have, cut at a word if it's very long.

#### `gutenberg/find-books`

Function: `(gutenberg/find-books)`.

Find books at Project Gutenberg, by author (a) or title (t); return in the list saves one.

#### `gutenberg/fold`

Function: `(gutenberg/fold text)`.

Text without capitals or accents, for comparing.

#### `gutenberg/refresh`

Function: `(gutenberg/refresh)`.

Fetch Gutenberg's catalogue again now.

#### `gutenberg/search`

Function: `(gutenberg/search by words)`.

Books with every one of `words` in their author or title (`by`), in order of title: \[{:id :authors :title}].

## `dot/help.janet`

#### `help/apropos`

Function: `(help/apropos word)`.

List commands whose name or description contains a word.

#### `help/describe-char`

Function: `(help/describe-char)`.

Say what the character at the cursor is: its Unicode name and code point (in a document shown as braille, of the print the cell under the cursor begins); an emoji by its name, the whole emoji however many characters it takes (a skin tone, a flag's two letters, people joined into a family). Names come from Unicode's own lists, as the system has them (the package unicode-data) or where unicode-data-path says, read only when asked for; without them, the code points alone. Read in your message table like any message.

#### `help/describe-command`

Function: `(help/describe-command cmd)`.

Show what a command does, and its keys, in the help buffer.

#### `help/describe-function`

Function: `(help/describe-function name)`.

Show the documentation of a Janet function, variable or special form.

#### `help/describe-key`

Function: `(help/describe-key)`.

Say what the next key does.

#### `help/describe-mode`

Function: `(help/describe-mode)`.

Describe this buffer's modes, its tables, and the keys its modes add.

#### `help/describe-prefix`

Function: `(help/describe-prefix)`.

List the keys that follow the prefix just pressed. Pressing spc+h after any prefix runs this.

#### `help/describe-setting`

Function: `(help/describe-setting name)`.

Show a setting: its value here, where that comes from, and what it does.

#### `help/janet`

Function: `(help/janet)`.

Show the Janet interaction buffer.

#### `help/janet-reference`

Function: `(help/janet-reference)`.

Read the Janet reference: the language guide from janet-lang.org, then every function, macro and value Janet has, from its own documentation.

#### `help/licence`

Function: `(help/licence)`.

Read Dot's licence, the GNU General Public License.

#### `help/manual`

Function: `(help/manual)`.

Read Dot's manual: its keys, its settings, and each thing it does.

#### `help/messages`

Function: `(help/messages)`.

Show recent messages in a buffer.

#### `help/reference`

Function: `(help/reference)`.

Read Dot's reference: every command, setting, mode and function, from the descriptions in its source.

#### `help/time`

Function: `(help/time)`.

Say the time and the date.

#### `help/where-is`

Function: `(help/where-is cmd)`.

Say which keys run a command.

## `dot/hooks.janet`

#### `hooks/add-hook`

Function: `(hooks/add-hook name f)`.

Run `f` whenever hook `name` runs. Adding the same function twice does nothing.

#### `hooks/hooks`

Table or value.

Hooks: name -> array of functions. See the top of hooks.janet for those Dot runs.

#### `hooks/later`

Macro: `(hooks/later mod & names)`.

Not for apps. Names from module `mod`, one above this module that it can't import (it imports this one, perhaps through others), written here as they are used: (later prompts prompts/y-or-n? message) gives this module prompts/y-or-n? and message, each looked up in the prompts module when it is called. Functions only: a macro, or a table to change, has to come from a module below.

#### `hooks/remove-hook`

Function: `(hooks/remove-hook name f)`.

Take function `f` off hook `name`.

#### `hooks/run-hooks`

Function: `(hooks/run-hooks name & args)`.

Run hook `name`'s functions with `args`, in the order they were added.

#### `hooks/run-hooks-safely`

Function: `(hooks/run-hooks-safely name & args)`.

As run-hooks, but a function that fails doesn't stop the rest, or whatever ran the hook.

#### `hooks/wiring`

Table or value.

Not for apps. Dot's lower modules reach its higher ones through this table, which the higher ones fill in as they load (later, below, does the same for a function by its name): :mode-wanted (fn \[mode]) modes, for text: a file is about to open in `mode`; returns the mode to use :load-module (fn \[name]) modules, for command: load a lazy module :module-for (fn \[command]) modules, for command: the lazy module a command name points to, if any :run-key (fn \[ev]) editor, for prompts: run what a key is bound to :app-env eval, for modules: the environment your modules see :load-file (fn \[file]) eval, for modules: run a file as init.janet is run :module-loaded (fn \[name]) eval, for modules: a module loaded :add-application (fn \[title command]) apps, for modules

## `dot/info.janet`

#### `info/back`

Function: `(info/back)`.

Go back to the node you were reading before.

#### `info/directory`

Function: `(info/directory)`.

Go to the directory of every manual.

#### `info/follow`

Function: `(info/follow)`.

Go where the reference under the cursor leads.

#### `info/manual`

Function: `(info/manual)`.

Read an info manual: its name (coreutils), or a topic in the directory of manuals; nothing for the directory itself.

#### `info/next-node`

Function: `(info/next-node)`.

Go to the next node.

#### `info/next-reference`

Function: `(info/next-reference)`.

Go to the next reference.

#### `info/previous-node`

Function: `(info/previous-node)`.

Go to the previous node.

#### `info/previous-reference`

Function: `(info/previous-reference)`.

Go to the previous reference.

#### `info/top`

Function: `(info/top)`.

Go to this manual's first node.

#### `info/up`

Function: `(info/up)`.

Go up to the node this one is part of.

#### `info/where`

Function: `(info/where)`.

Say which manual and node this is.

## `dot/interaction.janet`

#### `interaction/accept`

Function: `(interaction/accept buf text &opt keep)`.

What was typed has been sent: note it in the history, and clear the input area, or with `keep` leave it as the end of the output and begin a new one on the next line.

#### `interaction/end-of`

Function: `(interaction/end-of buf)`.

The end of the buffer, and of its input area: \[line col].

#### `interaction/enter`

Function: `(interaction/enter)`.

Do what return does here: send what you've typed, unless this is a place with something of its own to do.

#### `interaction/history`

Function: `(interaction/history buf)`.

What was sent from `buf`, oldest first; with save-history? on, what was saved before it too.

#### `interaction/in-input?`

Function: `(interaction/in-input? buf)`.

Whether the cursor is in the input area.

#### `interaction/input`

Function: `(interaction/input buf)`.

What is typed in the input area, as print: braille typed there is read with the input table.

#### `interaction/insert-output`

Function: `(interaction/insert-output buf lines)`.

Put `lines` (arrays of code points) above the line the input area begins on. What you're typing, and where you are, stay as they are. Returns the line they start at.

#### `interaction/next-input`

Function: `(interaction/next-input)`.

Bring back what you sent after this; after the last, what you were typing.

#### `interaction/previous-input`

Function: `(interaction/previous-input)`.

Bring back what you sent before this, to send again or change.

#### `interaction/remember`

Function: `(interaction/remember buf text)`.

Note `text` in the history, unless it's blank or the last thing there.

#### `interaction/send`

Function: `(interaction/send)`.

Send what you've typed.

#### `interaction/set-input`

Function: `(interaction/set-input buf cps)`.

Put `cps` (code points, or a string) in the input area, in place of what's there.

#### `interaction/setup`

Function: `(interaction/setup buf &named send enter empty closed private)`.

Make `buf` an interaction buffer; see the top of interaction.janet.

#### `interaction/state`

Function: `(interaction/state buf)`.

What `buf` keeps as an interaction buffer, or nil.

#### `interaction/write-output`

Function: `(interaction/write-output buf f)`.

Call `f` with the cursor at the end of the output and the buffer open to writing; what it writes is output, and the input area comes after it, with what you were typing.

## `dot/janet.janet`

#### `janet/backward-form`

Function: `(janet/backward-form)`.

Move back to the start of the form before the cursor.

#### `janet/describe-this-function`

Function: `(janet/describe-this-function)`.

Show the documentation of the Janet function, variable or special form named at the cursor, in any buffer, without asking. On a keyword that names a command (:open-file), that command's.

#### `janet/forward-form`

Function: `(janet/forward-form)`.

Move past the next form.

#### `janet/indent-for`

Function: `(janet/indent-for buf l)`.

The column line `l` of Janet source should start in, or nil if it starts inside a string.

#### `janet/next-definition`

Function: `(janet/next-definition)`.

Move to the start of the next top-level form.

#### `janet/previous-definition`

Function: `(janet/previous-definition)`.

Move to the start of this top-level form, or the one before.

#### `janet/scan`

Function: `(janet/scan cps)`.

The forms in a run of code points: an array of {:start :end :depth :list bool}, in order of their starts. :depth is how many lists hold the form; :end is just past it.

#### `janet/up-form`

Function: `(janet/up-form)`.

Move to the start of the form holding the cursor.

#### `janet/where`

Function: `(janet/where buf)`.

Where the cursor is in Janet source, as text for spc+i.

## `dot/json.janet`

#### `json/decode`

Function: `(json/decode text &opt null)`.

Read one JSON value from `text`. null leaves its key out of an object, unless `null` is :null, which keeps it as that keyword.

#### `json/encode`

Function: `(json/encode v)`.

JSON text for `v`.

#### `json/splitter`

Function: `(json/splitter)`.

A function that takes chunks of a stream of JSON values and returns an array of the complete values (as text) the chunks have finished.

## `dot/key.janet`

#### `key/chord`

Function: `(key/chord s)`.

Key for space + dots: (key/chord "14").

#### `key/chord-assembler`

Function: `(key/chord-assembler keymap)`.

Returns a function that takes raw key events {:press bool :group g :number n} and returns a Dot event when the last key of a chord is released, else nil. `keymap` is as keymap-for makes.

#### `key/dot-names`

Table or value.

Letters and contractions for chords, used when describing keys.

#### `key/from-command`

Function: `(key/from-command k)`.

Map a BRLTTY command key (BRLTTY's own key table in charge) to a Dot event. Partial: raw mode is the intended way to run Dot.

#### `key/keyboard-assembler`

Function: `(key/keyboard-assembler &opt mode-of)`.

Returns a function that takes a computer keyboard's key events (keyboard/read-key's {:key :press :repeat}) and returns a Dot event or nil, as the keyboard's mode is (keyboard-mode, or `mode-of`, a function giving it).

#### `key/keyboard-dots`

Table or value.

Perkins mode: the key that is each dot.

#### `key/keyboard-keys`

Table or value.

The keys Dot takes by name in either mode, by the name they get.

#### `key/keyboard-layout`

Table or value.

Typing mode: each key's character, and with Shift (US and Australian).

#### `key/keyboard-mode`

Function: `(key/keyboard-mode)`.

The computer keyboard's mode: :typing or :perkins.

#### `key/keyboard-modifier-order`

Table or value.

How modifiers are written in a key: \[:ctrl :alt :x].

#### `key/keymap-for`

Function: `(key/keymap-for driver model named)`.

The keymap for a display: from BRLTTY's names for its keys (`named`, or nil if it can't say) and Dot's key table for it; else from the table's key numbers; else nil, and BRLTTY's own table must do. Also says how it was made: \[keymap how].

#### `key/keymap-from-names`

Function: `(key/keymap-from-names named &opt renames)`.

A keymap for chord-assembler from BRLTTY's own account of the keys: `named` is \[group number name] for each (number 255: every key in the group). `renames`, a key table's :names, gives keys Dot's names.

#### `key/letter`

Function: `(key/letter s)`.

Key for a typed cell: (key/letter "14").

#### `key/name-for`

Function: `(key/name-for name)`.

Dot's name for a key BRLTTY calls `name`: ThumbPrevious -> :thumb-previous, LeftScrollUp -> :left-scroll-up, F1 -> :f1.

#### `key/of-event`

Function: `(key/of-event ev)`.

The key an event is, as keymaps name it: \[:chord m], \[:dots m], \[:key name], \[:char "a"], \[:alt :x]..., or nil.

#### `key/prefix-help`

Table or value.

The key that, after a prefix, lists what the prefix offers - unless the prefix binds it to something of its own.

#### `key/set-keyboard-mode`

Function: `(key/set-keyboard-mode m)`.

Set the computer keyboard's mode.

#### `key/table-for`

Function: `(key/table-for driver model)`.

Dot's key table for a display, by BRLTTY's driver and model names: "Driver/model" if there is one, else "Driver", else nil.

#### `key/tables`

Table or value.

Dot's key tables, by "Driver/model" or "Driver" as BRLTTY names them. Each may have :names, BRLTTY key name -> Dot key name (a keyword), and :numbers, {:groups {group {number key}} :routing-group g}, for a BRLTTY that can't name the keys.

#### `key/to-text`

Function: `(key/to-text key)`.

Readable name for a key: \[:chord 13] -> "spc+k".

## `dot/keyboard.janet`

#### `keyboard/active-console`

Function: `(keyboard/active-console)`.

The text console showing now (tty1), or nil if Linux won't say.

#### `keyboard/find-keyboard`

Function: `(keyboard/find-keyboard part)`.

The first keyboard whose name has `part` in it, ignoring case, or whose device path does (event9: for two devices of the same name).

#### `keyboard/key-name`

Function: `(keyboard/key-name code)`.

A key code's name, or :code-N for one without.

#### `keyboard/keyboards`

Function: `(keyboard/keyboards)`.

The keyboards Linux has: \[{:path :name}], leaving out BRLTTY's own.

#### `keyboard/open`

Function: `(keyboard/open path &opt grab)`.

The device at `path` as a stream; with `grab`, for Dot alone.

#### `keyboard/own-console`

Function: `(keyboard/own-console)`.

The text console Dot is on (tty3), from its controlling terminal; nil if it isn't on one (over ssh, say).

#### `keyboard/read-key`

Function: `(keyboard/read-key s)`.

The next key event from `s`: {:key :press :repeat :code}; nil when the device has gone.

#### `keyboard/read-keys`

Function: `(keyboard/read-keys s held &opt held-now)`.

The next key events from `s` that came at one moment, as an array of read-key's; nil when the device has gone. A keyboard reports its keys every few milliseconds (16, for some), and Linux gives what changed between two reports in the order of the keys, not of the fingers: so keys let go come first here, or a chord let go just as the next begins would run into it. `held` is a table, empty at first, that this keeps: the codes of the keys down. When Linux says it has lost events (Dot was too long reading them), the keys really down are asked for (`held-now`, a function of the stream; native/evdev-held), and what changed is given as events, so no key stays down for ever.

#### `keyboard/release`

Function: `(keyboard/release s)`.

Give a grabbed device back.

#### `keyboard/source`

Function: `(keyboard/source ch part make-assembler &opt tell)`.

Read every input device of the keyboards named like `part` (as find-keyboard matches: one keyboard can be several devices, and the keys may come through any of them). Their key events go through one assembler, (make-assembler), and each Dot event it makes is given to channel `ch`. A keyboard not there yet, or unplugged, is looked for again every few seconds. `tell` (fn \[text]) hears what goes wrong, once each time. The keyboard is taken for Dot alone only while Dot's console is the one showing: on another, it's let go, so it types there as usual, and Dot ignores its keys. While Dot has it, Alt (or Ctrl and Alt) with F1 to F12 switch consoles, as they would without Dot. Dot not on a text console keeps the keyboard throughout.

#### `keyboard/toggle-mode`

Function: `(keyboard/toggle-mode)`.

Switch a computer keyboard between typing mode, where keys type their characters, and Perkins mode, where f d s j k l a ; are dots 1 to 8 (Caps Lock does this). Switching to typing mode in a braille buffer asks first, as typing there does.

## `dot/keymap.janet`

#### `keymap/at-prompt`

Table or value.

What keys do at a prompt: key -> :cancel, :delete, :accept, :complete, :previous-history or :next-history. Other keys type, step through completions (keymap/completion), pan, or run their usual command. (keymap/bind (key/chord "13") :cancel keymap/at-prompt) changes one.

#### `keymap/bind`

Function: `(keymap/bind key binding &opt keymap)`.

Bind `key` to `binding` in `keymap` (default: the global keymap).

#### `keymap/bind-globally`

Function: `(keymap/bind-globally)`.

Change what a key does everywhere: press the key, then name the command. An empty answer takes the binding away.

#### `keymap/bind-locally`

Function: `(keymap/bind-locally)`.

Change what a key does in this buffer's mode: press the key, then name the command. An empty answer gives the key back what it does everywhere.

#### `keymap/bind-sequence`

Function: `(keymap/bind-sequence keymap ks binding)`.

Bind the key sequence `ks` to `binding` in `keymap` (nil unbinds). Prefix keymaps the keymap only inherits get a table of its own that still inherits the rest, so one new binding hides nothing else.

#### `keymap/binding`

Function: `(keymap/binding ev)`.

What `ev` is bound to in the current state, or nil.

#### `keymap/completion`

Table or value.

Keys while choosing among completions: at a prompt that completes, and in a buffer straight after completing a name. Bind others with (keymap/bind key :eval/next-completion keymap/completion).

#### `keymap/every-binding`

Function: `(keymap/every-binding km &opt prefix)`.

Pairs of \[key-names binding] for a keymap and its prototypes.

#### `keymap/global`

Table or value.

Bindings for every buffer; filled in by commands.janet.

#### `keymap/keys-for`

Function: `(keymap/keys-for command)`.

Readable names of the keys that run `command` in the current buffer.

#### `keymap/letter-of`

Function: `(keymap/letter-of m)`.

The letter typed cell m is (a capital with dots 7 and 8), or nil.

#### `keymap/list-local`

Function: `(keymap/list-local)`.

List the keys that work in this buffer.

#### `keymap/lookup`

Function: `(keymap/lookup km ev)`.

What `ev`'s key is bound to in keymap `km`, or nil.

#### `keymap/major`

Function: `(keymap/major buf)`.

The keymap of `buf`'s major mode.

#### `keymap/menu`

Table or value.

What keys do in a menu: key -> :next, :previous, :accept, :finish (accept, or in a menu of ticks, done) or :cancel. Keys bound to moving by line or panning step through a menu too, whatever they are on this display.

#### `keymap/minor-modes`

Table or value.

Minor mode keymaps by name. A buffer lists its minor modes in :minor-modes; their keymaps are searched before the major mode's.

#### `keymap/modes`

Table or value.

Major mode keymaps by mode. Each inherits from keymap/global.

#### `keymap/prefix`

Function: `(keymap/prefix name & pairs)`.

A prefix keymap called `name`. Pairs are dot strings (typed letters) and bindings, which may be further prefix keymaps: (keymap/prefix "file" "135" :open-file "134" (keymap/prefix ...))

#### `keymap/transient`

Variable.

Keymaps in force only while something is going on: \[active? keymap] pairs, where (active? ed) says whether it is. They come before a buffer's own keys, so their keys are free for anything else the rest of the time.

#### `keymap/typing-copy`

Function: `(keymap/typing-copy v)`.

A binding for typing mode: a prefix keymap copied with typed letters for its cells (and Alt with them, for a lower-case letter); anything else as it is.

## `dot/language.janet`

#### `language/definitions`

Function: `(language/definitions buf)`.

Every definition in `buf`: \[{:line :kind :name :end}], in order.

#### `language/indent-of`

Function: `(language/indent-of text)`.

How far a line of text is indented, in columns: a tab goes to the next multiple of 8.

#### `language/languages`

Table or value.

The languages with modes of their own: mode -> description.

#### `language/newline`

Function: `(language/newline)`.

Start a new line, indented as the language has it.

#### `language/next-definition`

Function: `(language/next-definition)`.

Move to the next definition (in YAML, the next key at this level or above).

#### `language/previous-definition`

Function: `(language/previous-definition)`.

Move to the definition before this one (in YAML, the key).

#### `language/run`

Function: `(language/run)`.

Run this buffer's file, in its folder, its output in \*Async Shell Output\*: by language/run-command, else the language's own way.

#### `language/up`

Function: `(language/up)`.

Move to the line this one is inside: the nearest line above with text that is indented less.

#### `language/yaml-path`

Function: `(language/yaml-path buf l)`.

The path to line `l` in YAML: server.ports\[1].name.

## `dot/list.janet`

#### `list/activate`

Function: `(list/activate)`.

Act on the list item under the cursor.

#### `list/open`

Function: `(list/open name items line-of activate &named braille keys at)`.

Show `items` in a read-only buffer called `name`, replacing any old one. `line-of` makes an item's line; `activate` is called with ed and the item when the reader presses return on it. Options: :braille (fn \[item]) making an item's line as braille cells (code points), to show as it is, in place of `line-of` :keys more keys for this list: key -> (fn \[item index]), as {(key/letter "145") (fn \[item i] ...)} :at the item to start on (its index)

#### `list/remove-item`

Function: `(list/remove-item buf index)`.

Take the item at `index` out of list buffer `buf`, leaving the cursor on the one that follows.

#### `list/set-items`

Function: `(list/set-items buf items line-of key-of)`.

Show other items in list buffer `buf`, keeping the cursor on the item it was on, as `key-of` knows it, if that's still there.

## `dot/mail.janet`

#### `mail/account`

Function: `(mail/account)`.

The account Dot uses: the mail-account setting, else the first \[accounts.NAME] in himalaya.toml.

#### `mail/attach`

Function: `(mail/attach file)`.

Attach a file to the message you're writing.

#### `mail/close`

Function: `(mail/close)`.

Close this message and go back to the mailbox (or, if that has been closed, to the buffer before).

#### `mail/compose`

Function: `(mail/compose)`.

Write a new message.

#### `mail/delete`

Function: `(mail/delete)`.

Mark messages for deletion (x then moves them to the trash) and move on to the next, or, if they all are, unmark them and stay: the marked messages, the region's, or this one. The - at the start of a line shows it.

#### `mail/expunge`

Function: `(mail/expunge)`.

Move the messages marked for deletion to the trash.

#### `mail/forward`

Function: `(mail/forward)`.

Forward this message.

#### `mail/header-line?`

Function: `(mail/header-line? buf l)`.

Whether line `l` of a message is one of its headers: a line before the first blank one. Headers each keep a line of their own, so that it's plain which field you're in, while the words below reflow.

#### `mail/mailbox-list`

Function: `(mail/mailbox-list)`.

The account's mailboxes: \[{:id :name :role}].

#### `mail/mailboxes`

Function: `(mail/mailboxes)`.

Show another mailbox.

#### `mail/mark-all`

Function: `(mail/mark-all)`.

Mark every message shown, the whole list or what a search found.

#### `mail/message-text`

Function: `(mail/message-text msg)`.

A message (as Himalaya gives it) as text to read: its headers, a blank line, its words.

#### `mail/move`

Function: `(mail/move)`.

Move messages to another mailbox: the marked ones, the region's, or this one.

#### `mail/next-message`

Function: `(mail/next-message)`.

Read the next message in the list.

#### `mail/open`

Function: `(mail/open)`.

Read and write mail.

#### `mail/parse-date`

Function: `(mail/parse-date text)`.

The time of an ISO date such as 2026-11-11T21:30:00Z or 2026-11-12T08:30:00+11:00, or nil.

#### `mail/parse-draft`

Function: `(mail/parse-draft text)`.

A draft's text as {:to :cc :bcc :subject :attach :source :body}: header lines up to the first blank line, then the body.

#### `mail/parse-size`

Function: `(mail/parse-size text)`.

Bytes in `text`: a number with k, m or g after it (1k = 1024 bytes), or nil.

#### `mail/previous-message`

Function: `(mail/previous-message)`.

Read the previous message in the list.

#### `mail/read`

Function: `(mail/read)`.

Read the message under the cursor.

#### `mail/refresh`

Function: `(mail/refresh)`.

List the mailbox again, leaving any search.

#### `mail/reply`

Function: `(mail/reply)`.

Reply to the sender of this message.

#### `mail/reply-all`

Function: `(mail/reply-all)`.

Reply to everyone on this message.

#### `mail/save-attachments`

Function: `(mail/save-attachments)`.

Save this message's attachments.

#### `mail/search`

Function: `(mail/search)`.

Find messages in this mailbox: it asks what to search by (from, to, cc, bcc, subject, body, all text, before, after, date, minimum size, maximum size, size; spc+45 completes) until the answer is empty, and for each what to look for. The messages found meet them all.

#### `mail/search-criteria`

Table or value.

What a search can ask about: \[name kind field]. Text goes to Himalaya's query; :all looks in the subject, the body and every address; dates are a day (2026-12-10, 10/12/2026); sizes, which Dot checks itself, take k, m or g (1k is 1024 bytes).

#### `mail/send`

Function: `(mail/send)`.

Send the message you're writing.

#### `mail/start-sync`

Variable.

(sync) starts a sync with the server in the background.

#### `mail/status`

Table or value.

Where mail stands: :last-sync (a time), :waiting (messages queued to send or changes to pass on), :syncing, :last-error.

#### `mail/sync`

Function: `(mail/sync)`.

Sync mail with the server now.

#### `mail/sync-summary`

Function: `(mail/sync-summary report-line)`.

What a sync's last line of output says, in words.

#### `mail/toggle-flag`

Function: `(mail/toggle-flag)`.

Flag messages, or take their flags off: the marked ones, the region's, or this one.

#### `mail/toggle-mark`

Function: `(mail/toggle-mark)`.

Mark the message under the cursor, or unmark it: commands then act on the marked messages. The + at the start of its line shows it.

#### `mail/toggle-unread`

Function: `(mail/toggle-unread)`.

Mark messages unread, or read: the marked ones, the region's, or this one.

#### `mail/unmark-all`

Function: `(mail/unmark-all)`.

Unmark every message.

## `dot/man.janet`

#### `man/follow`

Function: `(man/follow)`.

Show the page named under the cursor (ls(1)).

#### `man/next-reference`

Function: `(man/next-reference)`.

Go to the next reference to another page.

#### `man/page`

Function: `(man/page)`.

Show a manual page: a name (ls), or a section then a name (3 printf). spc+45 completes the name.

#### `man/previous-reference`

Function: `(man/previous-reference)`.

Go to the previous reference to another page.

## `dot/manuals.janet`

#### `manuals/heading-syntax`

Table or value.

The syntax both modes have: spc+35 and spc+26 go to the next and previous heading.

#### `manuals/move-ref`

Function: `(manuals/move-ref buf refs-of dir)`.

Go to the next (dir 1) or previous reference.

#### `manuals/move-to-line`

Function: `(manuals/move-to-line buf dir keep? none)`.

Go to the next (dir 1) or previous line after this one for which (keep? l) is true, or say `none`.

#### `manuals/ref-at`

Function: `(manuals/ref-at refs-of buf)`.

The reference on line `l` under column `c`, else the first on the line.

#### `manuals/refs-in`

Function: `(manuals/refs-in grammar text)`.

Each reference `grammar` finds in `text`: \[from to target].

#### `manuals/show-page`

Function: `(manuals/show-page name mode text fields)`.

Show `text` in the read-only buffer `name` in `mode`, replacing what it had, and give it `fields`.

#### `manuals/word-here`

Function: `(manuals/word-here buf)`.

The name under the cursor: letters, digits and \_ . : + -, with a (section) after it if there is one.

## `dot/modes.janet`

#### `modes/auto`

Table or value.

Which major mode a file opens in, by its name: glob -> mode. See auto-modes in text.janet; this is the same table.

#### `modes/autoloads`

Table or value.

Modes whose module loads when first used: mode -> module.

#### `modes/control-key`

Function: `(modes/control-key dots)`.

The one-press key for what's after spc+m: F3 held with the letter's dots (the eMotion's Control key is F3).

#### `modes/define`

Function: `(modes/define name docstring &named parent files interpreters content title bindings settings info open tables syntax mode-keys)`.

Define a major mode; see the top of modes.janet.

#### `modes/define-minor`

Function: `(modes/define-minor name docstring &named title bindings settings info)`.

Define a minor mode; see the top of modes.janet.

#### `modes/defined`

Table or value.

Major modes: name -> description table.

#### `defminor`

Macro: `(defminor name docstring & opts)`.

(defminor name "doc" :title ".." :bindings {...} :settings {...} :info f)

#### `defmode`

Macro: `(defmode name docstring & opts)`.

(defmode name "doc" :parent :text :files \[...] :title ".." :bindings {...} :settings {...} :info f)

#### `modes/ensure`

Function: `(modes/ensure name)`.

Load the module that defines major mode `name`, if it isn't loaded.

#### `modes/info`

Function: `(modes/info buf)`.

What the buffer's modes say about where you are: the major mode's :info (or its nearest ancestor's), then each minor mode's.

#### `modes/line`

Function: `(modes/line buf)`.

A line about the buffer, like Emacs's mode line: name, position, state, modes, and what the modes add.

#### `modes/minor`

Table or value.

Minor modes: name -> description table.

#### `modes/minor-on?`

Function: `(modes/minor-on? buf name)`.

Whether minor mode `name` is on in `buf`.

#### `modes/prefix-key`

Table or value.

The key kept for a mode's own commands, as Emacs keeps C-c: spc+m. Nothing global is bound to it. A mode puts its commands after it with defmode's :mode-keys, and spc+m spc+h lists them.

#### `modes/run-hooks`

Function: `(modes/run-hooks buf)`.

Run the hooks for `buf`'s major mode and its ancestors, oldest first.

#### `modes/set-major`

Function: `(modes/set-major buf name)`.

Put `buf` in major mode `name`: clear its own settings (all but permanent ones) and minor modes, then run the mode hooks.

#### `modes/set-minor`

Function: `(modes/set-minor buf name on)`.

Switch minor mode `name` on or off in `buf`, running its hook.

#### `modes/syntaxes`

Table or value.

Structure functions by major mode: mode -> table, from defmode's :syntax (see above).

#### `modes/title-of`

Function: `(modes/title-of m)`.

A major mode's name as spc+i says it.

#### `modes/typed-prefix-key`

Table or value.

The same from a computer keyboard in typing mode: Alt+m.

## `dot/modules.janet`

#### `modules/autoload`

Function: `(modules/autoload name &named commands modes applications)`.

Have module `name` load when first used: when one of `commands` (name -> description) is run, or a file opens in one of `modes` (mode -> file name patterns, as defmode's :files). `applications` (menu name -> command) go in the application menu.

#### `modules/autoloads`

Table or value.

Modules that load when first used: name -> true once loaded.

#### `modules/index`

Function: `(modules/index)`.

Find the lazy modules and make what they provide known: commands to complete, describe and bind; file names for their modes; menu entries. Reads a module only if its file has changed since last time. Returns problems, each a line of text.

#### `modules/lazy`

Function: `(modules/lazy)`.

The modules that load when first used: \[{:name :file}], Dot's own first, then yours in ~/.dot.d/autoload.

#### `modules/load`

Function: `(modules/load name)`.

Load an autoloaded module now, if it hasn't been.

#### `modules/load-all`

Function: `(modules/load-all)`.

Load every module that would load when first used. Returns problems.

## `dot/native.janet`

#### `native/brlapi-open`

Function: `(native/brlapi-open &opt host auth)`.

Connect to BRLTTY at `host` (nil for the usual one), with `auth` if given (a BrlAPI auth string, keyfile:path, say). Refused for want of the right key, and with neither `auth` nor $BRLAPI\_AUTH set, each of BRLTTY's usual key files is tried in turn.

#### `native/cells->braille`

Function: `(native/cells->braille cells)`.

Dot patterns as a string of Unicode braille.

#### `native/engine`

Table or value.

janet-braille's Dot interface (braille/compat), or nil if it isn't installed.

#### `native/janet-table-dirs`

Function: `(native/janet-table-dirs)`.

Where janet-braille tables are looked for by name: Dot's own tables folder, then the tables installed with janet-braille.

#### `native/janet-table?`

Function: `(native/janet-table? name)`.

True if a table name is a janet-braille table (one file ending .janet).

#### `native/louis-back-translate`

Function: `(native/louis-back-translate tables braille &opt cursor modes)`.

Braille to print with `tables` (liblouis, or janet-braille for a .janet table): {:text :input-pos :output-pos :cursor}.

#### `native/louis-check-table`

Function: `(native/louis-check-table tables)`.

Whether `tables` can be loaded; an error says why not.

#### `native/louis-compile-string`

Function: `(native/louis-compile-string tables rule)`.

Add a liblouis rule to `tables` for this session.

#### `native/louis-free`

Function: `(native/louis-free)`.

Forget every table loaded, so they are read afresh.

#### `native/louis-list-tables`

Function: `(native/louis-list-tables)`.

liblouis's tables, then the janet-braille tables found by name.

#### `native/louis-messages`

Function: `(native/louis-messages)`.

liblouis's messages since last asked: why a table failed.

#### `native/louis-translate`

Function: `(native/louis-translate tables text &opt cursor modes typeforms)`.

Translate text to braille. `typeforms`, for liblouis tables only, gives each code point's emphasis: 1 italic, 2 underline, 4 bold, 0x1000 no contractions.

#### `native/resolve-janet-table`

Function: `(native/resolve-janet-table name)`.

The path of a janet-braille table named `name`: as given if that exists, else found in janet-table-dirs.

## `dot/paths.janet`

#### `paths/absolute`

Function: `(paths/absolute p)`.

A path as an absolute one: ~ expanded, the current folder put before a relative one, and . and .. worked out.

#### `paths/at-cursor`

Function: `(paths/at-cursor buf)`.

The file name under or just before the cursor in `buf`, or nil: the run of characters around it that aren't blanks, quotes or brackets, less any punctuation ending it.

#### `paths/completer`

Function: `(paths/completer text)`.

Paths that extend `text`; folders end in /. A leading ~ is kept.

#### `paths/doc-file`

Function: `(paths/doc-file name)`.

Where Dot's document `name` is: in doc/ beside its source, in its repository or where make install puts it. Nil if it isn't there.

#### `paths/dot-home`

Function: `(paths/dot-home)`.

Where your Dot files are: $DOT\_HOME, else ~/.dot.d.

#### `paths/dot-root`

Table or value.

The folder Dot itself is in.

#### `paths/expand-home`

Function: `(paths/expand-home p)`.

Turn a leading ~ into the home folder.

#### `paths/extension`

Function: `(paths/extension p)`.

A file name's extension, in lower case and without the dot: docx for Notes.DOCX; the empty string if it has none.

#### `paths/folder-of`

Function: `(paths/folder-of p)`.

The folder a path is in, without a trailing slash: /a/b for /a/b/c, / for /a, . for a bare name.

#### `paths/janet-command`

Function: `(paths/janet-command script & args)`.

The command line that runs Janet `script` with `args` as a program of its own: the dot command's --janet when Dot runs as that, else janet.

#### `paths/place-named`

Function: `(paths/place-named folder text)`.

\[path line col] for text naming a file, maybe with :line and :column after it as compilers, tests and grep write them (dot/tags.janet:12:5); line and col count from 0 and may be nil. A path not starting / or ~ is from `folder`. Nil if no such file.

#### `paths/short-home`

Function: `(paths/short-home p)`.

A path with the home folder written ~.

#### `paths/stem`

Function: `(paths/stem p)`.

A path without its file name's extension: /a/notes for /a/notes.txt.

#### `paths/typed`

Function: `(paths/typed text)`.

The path meant by what was typed after a folder already there: a second start (// or /~/) begins again from the root or the home folder, so the folder needn't be deleted first.

## `dot/places.janet`

#### `places/add-bookmark`

Function: `(places/add-bookmark)`.

Bookmark this place in the file.

#### `places/bookmarks`

Function: `(places/bookmarks)`.

List this file's bookmarks; return goes to one, d removes it.

#### `places/file`

Function: `(places/file)`.

The file remembered places are kept in.

#### `places/key-for`

Function: `(places/key-for buf)`.

What a buffer's place is filed under: the path of its file, or of the document it shows. Nil for buffers that aren't a file.

#### `places/known`

Function: `(places/known)`.

Every remembered place: path -> @{:line :col :total :time :bookmarks}.

#### `places/recent-files`

Function: `(places/recent-files)`.

List the files you've had open lately, newest first, with how far through each you were; return opens one where you left it.

#### `places/remember`

Function: `(places/remember buf)`.

Note where the cursor is in `buf`, if it shows a file.

## `dot/position.janet`

#### `position/column`

Function: `(position/column)`.

Say which column the cursor is in, and how long the line is.

#### `position/line`

Function: `(position/line)`.

Say which line the cursor is on, and how many there are.

#### `position/percent`

Function: `(position/percent)`.

Say how far into the buffer the cursor is, in characters: into the narrowed part, if it's narrowed.

#### `position/whole-percent`

Function: `(position/whole-percent)`.

Say how far into the buffer the cursor is, in characters, counting the whole of it, whatever it's narrowed to.

## `dot/program.janet`

#### `program/result`

Function: `(program/result args &opt input)`.

Run a program to its end and return {:status :out :err}, whatever its status. `input`, if given, is put on its standard input, which other users can't see as they can its arguments. It waits without holding anything else up when called in a fiber of its own (ev/spawn).

#### `program/run`

Function: `(program/run args needed-for)`.

Run a program (args: its name, then its arguments) and return what it printed; an error if it failed. `needed-for` finishes the message when the program isn't there: "to view documents".

#### `program/spawn`

Function: `(program/spawn args &named in out err dir env)`.

Start a program (args: its name, then its arguments) without waiting for it, and return the process, as os/spawn does. It never shares Dot's own input: unless :in says otherwise it has nothing to read (a program that waits for input it will never get hangs). :out and :err are pipes unless given (:err :out sends errors down the same pipe). :dir is the folder to start it in; :env, extra environment (name -> value). If it's still running when Dot quits, it's stopped then.

#### `program/stop`

Function: `(program/stop proc)`.

Stop a process and everything it started: a shell command is often a shell with the real work running under it.

#### `program/stop-all`

Function: `(program/stop-all &opt grace)`.

End every program Dot started that is still running: close each one's input, which is all most need, wait up to `grace` seconds (1) for them to go, then send what's left and everything it started SIGTERM (program/stop) and, half a second on, SIGKILL.

#### `program/track`

Function: `(program/track proc)`.

Keep `proc`, as os/spawn returns it, to be stopped when Dot quits. Returns it.

#### `program/which`

Function: `(program/which name)`.

Where program `name` is: a path as given, else Dot's build/bin, ~/.dot.d/bin, then each folder on PATH. Nil if nowhere.

## `dot/prompts.janet`

#### `prompts/cancel?`

Function: `(prompts/cancel? ev)`.

Whether `ev` is the key that cancels, as keymap/at-prompt has it.

#### `prompts/choose`

Function: `(prompts/choose lbl choices &named initial at keys)`.

Ask for one of `choices` with a menu: values shown as their words, or {:text :value :selectable} tables. The first line is `lbl`. Starts on :initial (a value) if given, or on line :at (0 is the first choice, selectable or not). :keys gives the menu keys of its own, key -> value: pressing one chooses that value at once, as {(key/letter "234") :skip}; typed letters then don't jump to lines. Returns the chosen value.

#### `prompts/choose-many`

Function: `(prompts/choose-many lbl choices &named chosen)`.

Ask for some of `choices` with a menu: dot 8 ticks or unticks a line, spc+8 or spc+e finishes. `chosen` are those ticked to start with. Returns the ticked values in the order of `choices`.

#### `prompts/common-prefix`

Function: `(prompts/common-prefix strs)`.

The longest string every one of `strs` starts with.

#### `prompts/completions`

Function: `(prompts/completions completer text)`.

Sorted candidates from `completer` that extend `text`.

#### `prompts/label-text`

Function: `(prompts/label-text lbl)`.

A prompt's label as shown: ending in a colon, unless it's a question.

#### `prompts/make-completion`

Function: `(prompts/make-completion completer)`.

Completion state for a prompt or a buffer: call the result with the current text; it returns the new text, or nil if nothing completes. Call (reset) on it via :reset when the reader types anything else.

#### `prompts/read-cells`

Function: `(prompts/read-cells lbl &opt tables completer initial history)`.

Read cells typed after a print label until return. Dot 7 deletes, spc+123456 cancels, and with a `completer`, spc+45 completes (`tables` translates between the cells and the completer's text). `initial` is text to start from; `history`, an array of earlier answers (oldest first), which spc+1 and spc+4 step back and forward through. With a completer, spc+48 and spc+17 step through the completions. The keys that pan show the earlier part of a line longer than the display. Returns the cells.

#### `prompts/read-field`

Function: `(prompts/read-field lbl &named tables completer initial history)`.

An edit field: `lbl` (end it with a colon) and an answer typed after it, back-translated with :tables (default: the prompt table). Options: :initial, text to start from; :completer, for spc+45; :history, a name (keyword) whose earlier answers spc+1 and spc+4 step through.

#### `prompts/read-key`

Function: `(prompts/read-key render)`.

Wait for the next key event, showing `render` (a function of \[width blink] returning dots) meanwhile.

#### `prompts/read-key-sequence`

Function: `(prompts/read-key-sequence top lbl)`.

Read a key from the display, following prefix keymaps from `top` until a press that isn't a prefix. Returns \[keys names]: the keys as keymaps hold them, and their names ("spc+f x").

#### `prompts/read-number`

Function: `(prompts/read-number lbl)`.

A number: the numeric argument if one was given, else typed at a prompt (UEB with the number sign, or computer braille).

#### `prompts/read-path`

Function: `(prompts/read-path lbl &opt completer)`.

Read a file path, starting from the current buffer's folder and completing with spc+45; ~ means the home folder.

#### `prompts/read-string`

Function: `(prompts/read-string lbl &opt tables completer)`.

Read braille at a prompt and back-translate it with `tables` (default: the prompt table). With a `completer`, spc+45 completes.

#### `prompts/show-text`

Function: `(prompts/show-text text width &opt segment)`.

A print string as a display line, in the table for messages: for what a command shows while it waits for a key.

#### `prompts/y-or-n?`

Function: `(prompts/y-or-n? question)`.

Ask a question answered with a single y or n (typed or with space). The question shows from its start, broken at words; the keys that pan show the rest of a long one.

#### `prompts/yes-or-no?`

Function: `(prompts/yes-or-no? question)`.

Ask a question answered with the whole word yes or no, then return.

## `dot/regexp.janet`

#### `regexp/find-last-match`

Function: `(regexp/find-last-match re cps before)`.

The last match in `cps` starting before `before`, or nil.

#### `regexp/find-match`

Function: `(regexp/find-match re cps &opt from limit)`.

The first match in `cps` starting at `from` or later and ending by `limit` (default: the whole line): {:start :end :caps}, or nil.

#### `regexp/literal`

Function: `(regexp/literal text)`.

A plain string as something the functions here can search for.

#### `regexp/literal-template`

Function: `(regexp/literal-template text)`.

A replacement that is just this text.

#### `regexp/regexp`

Function: `(regexp/regexp pattern)`.

Compile a pattern (a string): {:re :groups}. An error says what's wrong.

#### `regexp/replace-in-line`

Function: `(regexp/replace-in-line re parts cps &opt lo hi)`.

Replace every match of `re` in `cps` between columns `lo` and `hi` (default: all of it): {:from :to :text :count}, the span from the first match to the end of the last and what goes there; nil if none matched. An empty match straight after another match doesn't count.

#### `regexp/template`

Function: `(regexp/template re text)`.

A replacement for regexp `re`: code points and \[group] references. \0 to \9 are groups, \n and \t as usual, \\ a backslash.

## `dot/region.janet`

#### `region/narrow`

Function: `(region/narrow)`.

Show only the region, until widen: every command then works within it, and saving still writes the whole. Narrowed already, narrow further.

#### `region/set-mark`

Function: `(region/set-mark)`.

Set the mark at the cursor. If there was a mark already, pressing again straight away swaps the cursor and that mark instead: the region is as it was, with the cursor at its other end. Each further press swaps them back and forth.

#### `region/set-mark-at-route`

Function: `(region/set-mark-at-route)`.

Set the mark at the routed cell.

#### `region/whole-buffer`

Function: `(region/whole-buffer)`.

Make the whole buffer the region: the cursor at its start, the mark at its end.

#### `region/widen`

Function: `(region/widen)`.

Show the whole buffer again, after narrow-to-region.

## `dot/render.janet`

#### `render/block-of`

Function: `(render/block-of buf l)`.

The block holding line `l`: \[first last] line numbers. A buffer's :line-alone? (fn \[buf l]), if it has one, keeps lines it says so out of any paragraph even when paragraphs reflow (a message's headers).

#### `render/display-line-ends`

Function: `(render/display-line-ends buf pos width)`.

Where the display line showing `pos` starts and ends: \[start end]. The end of one that wraps is the space it breaks at (or its last character, broken within a word); of the last of a block, the end of its text.

#### `render/fill`

Function: `(render/fill cells positions width &opt marks split)`.

Display lines of at most `width` cells, as \[cells positions] pairs, from `cells` and their `positions`. A line breaks after a blank cell where it can, or at a mark (`marks`, true where a word begins with no blank before it, in braille that runs words together). There the run of joined words is split in two, and `split` (fn \[i]) -> nil or {:start :end :left :right} says what it becomes: the run is cells start to end, and its words before i and from i are written again as the end and the start of a line, {:cells :positions} each. So the end of a display line ends a sequence, as the end of a line does: G3M's IS there is spelled out, not joined (influence is ⠔⠋⠇⠥⠰⠑ \| ⠊⠎⠀⠏⠓...). Each line is filled as far as it goes; a long word with nowhere to break is cut at the width.

#### `render/indent-number`

Function: `(render/indent-number buf l)`.

How far line `l` is indented, in columns (a tab to the next multiple of 8), when indent-display shows it as a number there; else nil.

#### `render/layout-block`

Function: `(render/layout-block buf [a z] width &opt cursor)`.

Display lines for block \[a z], wrapped to `width`: an array of {:cells @\[...] :positions @\[\[line col] per cell] :start pos}. `cursor`, a position in the block, is passed on to the view.

#### `render/locate`

Function: `(render/locate buf pos width &opt cursor)`.

Where position `pos` is shown: {:block \[a z] :lines display-lines :k index :cell cell}. Pass `cursor` to render the block for the cursor.

#### `render/next-display-line`

Function: `(render/next-display-line buf pos width)`.

Start of the display line after the one showing `pos`, or nil.

#### `render/previous-display-line`

Function: `(render/previous-display-line buf pos width)`.

Start of the display line before the one showing `pos`, or nil.

#### `render/render-buffer`

Function: `(render/render-buffer buf width blink-on &opt mark-on)`.

Render the display line holding the cursor into `width` cells. `blink-on` shows the cursor; `mark-on` shows the mark in :mark style (it may blink at its own rate, or be steady). Returns {:dots buffer :positions @\[pos per cell] :width width}; :positions is how routing keys find the text under a cell (nil over pending input).

#### `render/render-text`

Function: `(render/render-text text width &opt tlist segment)`.

Translate a print string for display (messages, prompts): the segment-th display segment of it, broken at words (the first if not given).

#### `render/route->pos`

Function: `(render/route->pos frame cell)`.

The position under display cell `cell` of a frame from render-buffer: past the text, where the text ends. nil over pending input.

#### `render/segment-for`

Function: `(render/segment-for segs c width)`.

The segment that shows cell `c`. A cursor just past a full last segment gets an empty segment of its own.

#### `render/segments`

Function: `(render/segments cells width &opt breaks)`.

Break `n` cells into display segments of at most `width`, breaking after a blank cell when possible. `breaks`, if given, marks other cells a segment may start at (breaks i is true): where a new word begins with no blank before it. Returns an array of \[start end].

#### `render/sentence-units`

Function: `(render/sentence-units cps)`.

Code point ranges \[start end] splitting print `text` after each sentence: a lower-case letter, \[.!?], perhaps closing quotes or brackets, spaces, then a capital (or an opening quote or bracket and a capital). Each range keeps the spaces after it.

#### `render/text-segments`

Function: `(render/text-segments text width &opt tlist)`.

The display segments of a print string: \[start end] cell ranges, broken at words, `width` cells at most.

#### `render/wrap-mode`

Function: `(render/wrap-mode buf)`.

The buffer's wrapping: :lines or :reflow.

## `dot/repl.janet`

#### `repl/eval-buffer`

Function: `(repl/eval-buffer)`.

Evaluate this buffer's Janet in the REPL, where what it printed and its value are kept; its value is said here too.

#### `repl/eval-region`

Function: `(repl/eval-region)`.

Evaluate the region's Janet in the REPL, where what it printed and its value are kept; its value is said here too.

#### `repl/show`

Function: `(repl/show)`.

Show the Janet REPL, starting it if need be.

## `dot/search.janet`

#### `search/incremental`

Function: `(search/incremental)`.

Search forward incrementally.

#### `search/incremental-backward`

Function: `(search/incremental-backward)`.

Search backward incrementally.

#### `search/regexp-backward`

Function: `(search/regexp-backward pattern)`.

Go to the start of the previous match of a regexp, typed in computer braille. Nothing typed uses the last one again.

#### `search/regexp-forward`

Function: `(search/regexp-forward pattern)`.

Go to the start of the next match of a regexp, typed in computer braille. Nothing typed uses the last one again.

#### `search/replace`

Function: `(search/replace from to)`.

Replace every occurrence of a plain string in the buffer (spc+u first: in the region). It is one change to undo.

#### `search/replace-regexp`

Function: `(search/replace-regexp pattern to)`.

Replace every match of a regexp in the buffer (spc+u first: in the region), both typed in computer braille. In the replacement, \0 is the match and \1 to \9 its groups. It is one change to undo.

## `dot/settings.janet`

#### `settings/all-settings`

Table or value.

Declared settings: name -> {:default :doc :check :safe}.

#### `settings/change`

Function: `(settings/change name value)`.

Change a setting for this buffer, or for every buffer if a numeric argument (spc+u) was given. Typed, the value is Janet data, e.g. :expand, 5, \[:modified :time]. Returns the value.

#### `settings/check-value`

Function: `(settings/check-value name value)`.

Error unless `value` is acceptable for setting `name`.

#### `settings/choices-of`

Function: `(settings/choices-of s)`.

The choices of a :choice or :set setting.

#### `settings/current`

Function: `(settings/current name)`.

A setting's value for the current buffer.

#### `fourfall/width`

Table or value.

A :choice with at most this many choices cycles; more get a menu.

#### `defgroup`

Macro: `(defgroup name docstring & opts)`.

(defgroup name "doc" :parent :dot)

#### `settings/define-group`

Function: `(settings/define-group name docstring &named parent)`.

Declare a settings group for Customise; :parent is the group it is in.

#### `settings/define-setting`

Function: `(settings/define-setting name dflt docstring &named type choices nullable check group safe permanent)`.

Declare a setting. Options: :type (see Types; :data if not given), :choices, :nullable, :check, :group (:dot if not given), :safe, true if folder and file settings may set it, and :permanent, true if a buffer's own value survives a change of major mode.

#### `defsetting`

Macro: `(defsetting name dflt docstring & opts)`.

(defsetting name default "doc" :type :choice :choices \[...] :group g :safe true) In a module's own file the setting's name is the module's name, a slash and `name`, as a command's is: in mail.janet, (defsetting account ...) declares mail/account. Dot's own settings, declared here in settings.janet, have no prefix, nor do those declared in init.janet or evaluated code. `name` itself has no slash.

#### `settings/glob-match?`

Function: `(settings/glob-match? pattern name)`.

True if file name `name` matches glob `pattern`, ignoring case: \* any run of characters, ? any one. A pattern starting with a dot and with no wildcards is a suffix (".janet" is "\*.janet").

#### `settings/glob-weight`

Function: `(settings/glob-weight pattern)`.

How specific a glob is: its characters other than wildcards.

#### `settings/global`

Table or value.

Global values, over the declared defaults.

#### `settings/group-members`

Function: `(settings/group-members g)`.

The groups and settings directly in group `g`, each sorted by name: \[subgroups settings].

#### `settings/groups`

Table or value.

Groups: name -> {:doc :parent}.

#### `settings/kill-all-locals`

Function: `(settings/kill-all-locals buf)`.

Drop all of `buf`'s own values except permanent ones, as a change of major mode does.

#### `settings/kill-local`

Function: `(settings/kill-local buf name)`.

Drop `buf`'s own value, so it inherits again.

#### `settings/list`

Function: `(settings/list)`.

List every setting with its value here; return describes one.

#### `settings/load-file-settings`

Function: `(settings/load-file-settings buf path text)`.

Read the settings that apply to a buffer visiting `path` from its sidecar or header and its folders. Sets :file-settings, :folder-settings and maybe :mode on `buf`: the file's own :mode, else the nearest folder's :file-modes mapping for the file's name, else the mode it already has. `text` is the file's contents (for the header). Returns a list of problems, if any.

#### `settings/minor-mode-settings`

Table or value.

Values by minor mode: mode -> table.

#### `settings/mode-chain`

Function: `(settings/mode-chain mode)`.

A major mode and its ancestors, the mode itself first. A mode with several parents has them in order, and an ancestor they share comes after all of them.

#### `settings/mode-parents`

Table or value.

Each major mode's parent, if it has one (see modes.janet): a mode inherits its parent's settings and keys.

#### `settings/mode-settings`

Table or value.

Values by major mode: mode -> table.

#### `settings/reload-file-settings`

Function: `(settings/reload-file-settings)`.

Read this buffer's folder and file settings again.

#### `settings/renamed-settings`

Table or value.

Settings that had other names: old -> new. An old name is read as the new wherever a setting is named (custom.janet, which is saved again with the new; a file's or folder's settings; init.janet). Interactive fiction's are now the dot-intfiction app's.

#### `settings/set-for-mode`

Function: `(settings/set-for-mode mode name value)`.

Set a value for every buffer in major mode `mode`.

#### `settings/set-global`

Function: `(settings/set-global name value &opt declare)`.

Set a setting for every buffer that has no nearer value. With a truthy `declare` (:declare), a setting nothing has declared yet is given the value when it is declared, as an app's is when the app first loads. Its name isn't checked, and a value it can't take is dropped then.

#### `settings/set-local`

Function: `(settings/set-local buf name value)`.

Give `buf` its own value of a setting.

#### `settings/setting`

Function: `(settings/setting buf name)`.

The value of setting `name` for `buf` (buf may be nil for global).

#### `settings/setting-mode`

Function: `(settings/setting-mode buf name)`.

The major mode whose value of `name` is `buf`'s: its own mode or one it inherits from; nil if the value comes from anywhere else.

#### `settings/setting-name`

Function: `(settings/setting-name name)`.

A setting's name now: `name` itself, or what it was renamed to.

#### `settings/setting-source`

Function: `(settings/setting-source buf name)`.

Where the value of `name` for `buf` comes from, as text.

#### `settings/type-ok?`

Function: `(settings/type-ok? s value)`.

True if `value` suits setting description `s`.

#### `settings/unset-local`

Function: `(settings/unset-local name)`.

Drop this buffer's own value of a setting, so it inherits again.

#### `settings/value-text`

Function: `(settings/value-text value)`.

A setting value as Customise shows it: on, off, none, plain words.

## `dot/shell.janet`

#### `shell/async-command`

Function: `(shell/async-command)`.

Run a shell command in the background. Its output goes to \*Async Shell Output\*; a message says when it's done.

#### `shell/command`

Function: `(shell/command)`.

Run a shell command and wait for it. Its output is shown: one line as a message, more in \*Shell Output\*. With a numeric argument, the output is inserted at the cursor.

#### `shell/console`

Table or value.

How consoles are found and changed: the file naming the one showing, and the program that changes it.

#### `shell/current-console`

Function: `(shell/current-console)`.

The number of the console showing, or nil where there are none.

#### `buffer/folder`

Function.

The folder a buffer's shell commands run in.

#### `shell/goto-console`

Function: `(shell/goto-console k)`.

Show a Linux console by number.

#### `shell/next-console`

Function: `(shell/next-console)`.

Show the next Linux console.

#### `shell/previous-console`

Function: `(shell/previous-console)`.

Show the previous Linux console.

#### `shell/run-and-wait`

Function: `(shell/run-and-wait command dir)`.

Run a shell command in `dir` and wait: {:out :status}. From the event loop, spc+123456 stops it (an error, as cancelling is).

#### `shell/show-async-output`

Function: `(shell/show-async-output)`.

Show \*Async Shell Output\*, if there is one.

#### `shell/start-async`

Function: `(shell/start-async command dir)`.

Run a shell command in the background, its output going to \*Async Shell Output\*. Returns the process.

#### `shell/stop`

Function: `(shell/stop)`.

Stop the background commands still running.

#### `shell/switch-console`

Function: `(shell/switch-console k)`.

Show console `k`.

#### `shell/tidy`

Function: `(shell/tidy text)`.

Output without colour codes and carriage returns.

## `dot/stopwatch.janet`

#### `stopwatch/start`

Function: `(stopwatch/start)`.

Get the stopwatch ready: any key starts it (spc+123456 instead cancels), and any key then stops it, saying the time to a thousandth of a second and putting it in the copy ring.

#### `stopwatch/time-text`

Function: `(stopwatch/time-text t places)`.

Seconds `t` as m:ss, or h:mm:ss past an hour, with `places` decimal places of the seconds.

## `dot/tables.janet`

#### `tables/add-rule`

Function: `(tables/add-rule mode dir rule)`.

Add a liblouis rule to a mode's pending rules. Returns \[true nil] or \[false message]; a rejected rule is not kept.

#### `tables/base-tables`

Table or value.

Each mode's own tables: mode -> {:in :out :isearch}, from defmode's :tables. A mode without them uses its nearest ancestor's; text mode's are the last resort.

#### `tables/completer`

Function: `(tables/completer text)`.

liblouis table names, your merged tables, or paths.

#### `tables/discard-rules`

Function: `(tables/discard-rules mode dir)`.

Drop pending rules.

#### `tables/folder`

Function: `(tables/folder)`.

Where your own tables are: tables/ in your Dot folder.

#### `tables/folders`

Function: `(tables/folders)`.

Folders liblouis finds tables in: $LOUIS\_TABLEPATH, then the folder of its installed tables.

#### `tables/merge-rules`

Function: `(tables/merge-rules mode dir)`.

Fold a mode's saved rules into a standalone copy of its base table (includes inlined), make that the mode's base, and empty the saved rules. The new table is tables/\<mode>-\<dir>.ctb and can be forked again.

#### `tables/merged-file`

Function: `(tables/merged-file mode dir)`.

The table file holding a mode's saved rules for a direction.

#### `tables/reload`

Function: `(tables/reload)`.

Make liblouis reload every table from file.

#### `tables/resolve`

Function: `(tables/resolve name &opt from)`.

Path of table `name`, looked for beside `from` (a table that includes it), then in liblouis's folders.

#### `tables/save-rules`

Function: `(tables/save-rules mode dir)`.

Move pending rules into the saved file. Newer rules go first, so they win over older ones for the same string.

#### `tables/saved-rules`

Function: `(tables/saved-rules mode dir)`.

A mode's saved rules for a direction, a line each.

#### `tables/state`

Table or value.

Bumped whenever tables reload, so caches can tell.

#### `tables/table-list`

Function: `(tables/table-list mode dir)`.

The table list for a mode and direction (:in :out :isearch). A janet-braille table (a .janet file) is used alone: its rules are Janet, written in the table file itself.

## `dot/tags.janet`

#### `tags/build-file`

Function: `(tags/build-file p)`.

Make a tags table, a file named tags, of the definitions in a file or folder. For a folder it asks whether to take in the folders inside; the table goes in that folder and covers just what was read. For a file, only that file's definitions are replaced: in the table in use if the file is in its folder or one inside it, else in a table in the file's own folder. It becomes the global table if there isn't one yet.

#### `tags/ctags-lines`

Function: `(tags/ctags-lines prog base names deep)`.

The tags lines ctags writes for `names` (files, relative to `base`), or with `deep` for everything under `base` but hidden folders and build. Kinds by name (function, macro ...), each line's number too.

#### `tags/go-back`

Function: `(tags/go-back)`.

Go back to where you were before the last tags/goto-definition or tags/goto-this-definition; again, to where you were before that.

#### `tags/goto-definition`

Function: `(tags/goto-definition)`.

Ask for a name, completing from the tags table, and go to where it is defined. If it's defined in several places, a menu asks which.

#### `tags/goto-this-definition`

Function: `(tags/goto-this-definition)`.

Go to where the name at the cursor is defined, as the tags table says. A Janet name with a module prefix, buffer/goto, finds goto if buffer/goto itself isn't there, and a keyword, :open-file, finds the command open-file.

#### `tags/name-at`

Function: `(tags/name-at buf)`.

The name under or just before the cursor in `buf`, or nil.

#### `tags/read-tags`

Function: `(tags/read-tags file)`.

Tags file `file` as a table: name -> array of places.

#### `tags/set-global-table`

Function: `(tags/set-global-table p)`.

Choose the tags table every buffer uses unless it has its own: a tags file, or a folder with one.

#### `tags/set-local-table`

Function: `(tags/set-local-table p)`.

Choose the tags table this buffer uses: a tags file, or a folder with one. Other buffers keep the global one.

#### `tags/write-tags`

Function: `(tags/write-tags prog out files deep keep-others)`.

Write the tags ctags (`prog`) finds into the tags file `out`: for `files`, or with `deep` everything under out's folder. With `keep-others`, what it already says about other files stays. Returns \[definitions files], how many of each were written.

## `dot/text.janet`

#### `text/auto-mode`

Function: `(text/auto-mode name)`.

The mode auto-modes gives a file called `name`, or nil.

#### `modes/auto`

Table or value.

Which major mode a file opens in, by its name: glob -> mode. ".janet" is short for "\*.janet"; "Makefile" is a whole name; `\*` and `?` work as usual. The most specific matching glob wins. defmode's :files fills it in, autoload's :modes too, and init.janet may simply put more: (put auto-modes ".log" :list).

#### `text/blank-line?`

Function: `(text/blank-line? buf l)`.

Whether line `l` is empty or only spaces.

#### `text/braille-text?`

Function: `(text/braille-text? s)`.

True if every character other than spaces and newlines is a braille pattern (and there is at least one).

#### `text/char-backward`

Function: `(text/char-backward buf)`.

Move the cursor back a character, to the line before at the start of one.

#### `text/char-forward`

Function: `(text/char-forward buf)`.

Move the cursor on a character, to the next line at the end of one.

#### `text/clamp-point`

Function: `(text/clamp-point buf)`.

Keep the cursor inside the buffer.

#### `text/content-modes`

Variable.

Modes for files whose content says what they are: \[test mode] pairs, filled in by defmode's :content. A test is a string the file starts with (after spaces, ignoring case) or a function of the text.

#### `text/delete-backward`

Function: `(text/delete-backward buf)`.

Delete one code point before the cursor (joining lines at column 0).

#### `text/delete-forward`

Function: `(text/delete-forward buf)`.

Delete one code point after the cursor (joining lines at the end).

#### `text/delete-range`

Function: `(text/delete-range buf a b)`.

Delete between two positions; returns the deleted code points and leaves the cursor at the start of the range.

#### `text/forget-undo`

Function: `(text/forget-undo buf)`.

Drop the buffer's undo history and count it unmodified: for buffers whose text comes from elsewhere (a story, a program's output).

#### `text/goto`

Function: `(text/goto buf [l c])`.

Put the cursor at \[line col], kept within the text.

#### `text/goto-whole`

Function: `(text/goto-whole buf [l c])`.

Go to \[line col] counted among all the lines, revealing it if it is out of sight.

#### `text/insert`

Function: `(text/insert buf cps)`.

Insert code points at the cursor; 10 (newline) splits the line.

#### `text/insert-string`

Function: `(text/insert-string buf s)`.

Insert the string `s` at the cursor.

#### `text/interpreter-modes`

Variable.

Modes for files whose first line is \#! naming an interpreter: \[interpreter mode] pairs, filled in by defmode's :interpreters.

#### `text/line-at`

Function: `(text/line-at buf i)`.

Line `i`: an array of code points.

#### `text/line-backward`

Function: `(text/line-backward buf)`.

Move the cursor up a line.

#### `text/line-count`

Function: `(text/line-count buf)`.

How many lines the buffer has.

#### `text/line-forward`

Function: `(text/line-forward buf)`.

Move the cursor down a line.

#### `text/line-length`

Function: `(text/line-length buf i)`.

How many characters line `i` has.

#### `text/line-string`

Function: `(text/line-string buf i)`.

Line `i` as a string.

#### `text/load-file`

Function: `(text/load-file path)`.

Read a file into a new buffer. .brf files and files of Unicode braille become braille buffers in braille mode; .janet files open in Janet mode; anything else is print text. Folder and file settings are read too; any problems with them are in the buffer's :settings-problems.

#### `text/make`

Function: `(text/make &named name format mode text file read-only)`.

Make a buffer. :format, if given, sets its source format (:text, :braille); :mode is its major mode (see modes.janet), :text if not given.

#### `text/mode-for-file`

Function: `(text/mode-for-file path &opt text)`.

The major mode a file opens in, from what it says about itself: a \#! line (the mode for its interpreter, or program mode), then content a mode recognises, then its name; :text otherwise. (Its own dot: line and folder settings, which come first, are read with its settings.)

#### `text/narrow`

Function: `(text/narrow buf a b)`.

Show only the text between positions `a` and `b`; narrowed already, narrow further.

#### `text/narrowed?`

Function: `(text/narrowed? buf)`.

Whether the buffer shows only part of itself (narrow).

#### `text/offset-of`

Function: `(text/offset-of buf [l c] &opt whole)`.

How many characters come before position \[l c] (a newline counts one); with `whole`, counted in the whole buffer if it's narrowed.

#### `text/ordered`

Function: `(text/ordered a b)`.

Two positions, the earlier first.

#### `text/paragraph-backward`

Function: `(text/paragraph-backward buf)`.

Move to the start of this paragraph, or of the previous one if already there.

#### `text/paragraph-forward`

Function: `(text/paragraph-forward buf)`.

Move to the start of the next paragraph (lines separated by blank lines), or the end of the buffer.

#### `text/point`

Function: `(text/point buf)`.

The cursor's position: \[line col].

#### `text/pos<`

Function: `(text/pos< [l1 c1] [l2 c2])`.

Whether position \[l1 c1] comes before \[l2 c2].

#### `text/redo`

Function: `(text/redo buf)`.

Redo the last undone group; false if there is none.

#### `text/save-file`

Function: `(text/save-file buf &opt path)`.

Write the buffer to its file (or `path`). Braille buffers saved as .brf become braille ASCII; others are written as UTF-8.

#### `text/search-backward`

Function: `(text/search-backward buf needle from)`.

Find code points `needle` starting before `from`; returns \[line col] or nil. Matching as in search-forward.

#### `text/search-forward`

Function: `(text/search-forward buf needle from)`.

Find code points `needle` at or after `from`; returns \[line col] or nil. Print text is matched case-insensitively for ASCII.

#### `text/size`

Function: `(text/size buf &opt whole)`.

How many characters the buffer has; with `whole`, the whole of it if it's narrowed.

#### `text/slice-range`

Function: `(text/slice-range buf a b)`.

Code points between two positions, newlines as 10.

#### `text/source-format`

Function: `(text/source-format buf)`.

The buffer's source format: :text, :braille...

#### `text/table-for`

Function: `(text/table-for buf dir)`.

The table list a buffer uses for :in, :out or :isearch: its setting, else the mode's own (with user rules). A setting for a mode doesn't reach the modes under it that come with tables of their own, or are under one that does: a table for text isn't one for code.

#### `text/text`

Function: `(text/text buf)`.

The buffer as a string (Unicode braille for braille buffers): what shows, so only the narrowed part if it is narrowed.

#### `text/undo`

Function: `(text/undo buf)`.

Undo the last change group; false if there is none.

#### `text/undo-boundary`

Function: `(text/undo-boundary buf)`.

End the current undo step: what is done next is undone separately.

#### `text/whole-line`

Function: `(text/whole-line buf &opt l)`.

Which line, of all of them, buffer line `l` (default: the cursor's) is.

#### `text/whole-lines`

Function: `(text/whole-lines buf)`.

Every line of what the buffer shows: its own lines, unless it is showing only some of them (a folded document).

#### `text/whole-text`

Function: `(text/whole-text buf)`.

The whole buffer as a string, whatever it is narrowed to: what saving writes.

#### `text/widen`

Function: `(text/widen buf)`.

Show the whole buffer again. Changes made while narrowed join the undo history from before.

#### `text/word-backward`

Function: `(text/word-backward buf)`.

Move the cursor to the start of this word, or the one before.

#### `text/word-forward`

Function: `(text/word-forward buf)`.

Move the cursor to the start of the next word.

## `dot/translation.janet`

#### `translation/add-rule`

Function: `(translation/add-rule output rule)`.

Add a liblouis rule to this mode's output or input table. It takes effect at once and is kept until saved or discarded.

#### `translation/discard-rules`

Function: `(translation/discard-rules)`.

Drop this mode's rules added since the last save.

#### `translation/merge-rules`

Function: `(translation/merge-rules)`.

Fold this mode's saved rules into a table of its own that includes the base table.

#### `translation/reload-tables`

Function: `(translation/reload-tables)`.

Read every braille table again from its file, so changes to a table take effect without restarting Dot.

#### `translation/save-rules`

Function: `(translation/save-rules)`.

Keep this mode's added rules for later sessions.

#### `translation/set-input-table`

Function: `(translation/set-input-table table-name)`.

Set this buffer's input table (spc+u first: every buffer's); empty for the mode's own.

#### `translation/set-isearch-table`

Function: `(translation/set-isearch-table table-name)`.

Set this buffer's search table (spc+u first: every buffer's); empty for the mode's own.

#### `translation/set-message-table`

Function: `(translation/set-message-table table-name)`.

Set the table used for messages.

#### `translation/set-output-table`

Function: `(translation/set-output-table table-name)`.

Set this buffer's output table (spc+u first: every buffer's); empty for the mode's own.

#### `translation/translate-buffer`

Function: `(translation/translate-buffer)`.

Make a braille copy of a print buffer, or a print copy of a braille buffer, using this buffer's tables.

## `dot/unhandled.janet`

#### `unhandled/cluster-end`

Function: `(unhandled/cluster-end cps i)`.

Where the character starting at index i of cps ends, as a reader takes it: an emoji with its skin tone or selector, people joined by U+200D, a flag's two letters or its tag characters. Exclusive.

#### `unhandled/compact`

Function: `(unhandled/compact cps)`.

The compact form of code points cps, as cells: each ⢥ and then its value in three bytes, a cell each (byte \| U+2800, a zero byte blank).

#### `unhandled/fill`

Function: `(unhandled/fill r cps mode &opt cursor)`.

liblouis's result r for cps (the text's code points), translated with dot-undefined.uti in the list: each character it had no braille for (a full cell from a character above U+007F, not itself braille), with the rest of its emoji or flag, written as mode says (:mark, :omit, :compact) where it stood. :dots, :braille and the position maps rewritten, :cursor moved with them (cursor, the code point it was asked for). r as it is if there is none.

#### `unhandled/invisible?`

Function: `(unhandled/invisible? cp)`.

Does cp only change the character before it, or have nothing of its own to show: a selector, a skin tone, a joiner, a zero-width space or no-break, a soft hyphen? A table may leave these out on purpose.

## `dot/view.janet`

#### `view/pan-backward`

Function: `(view/pan-backward)`.

Show the previous display line.

#### `view/pan-forward`

Function: `(view/pan-forward)`.

Show the next display line.

#### `view/switch`

Function: `(view/switch)`.

Show this buffer the other way: its braille, or its print in computer braille. Print derived from braille can be read and searched but not typed into.

#### `view/toggle-region-style`

Function: `(view/toggle-region-style)`.

Show the region as a block of dots 7-8, or only the mark's cell (spc+u first: for every buffer).

#### `view/toggle-route-style`

Function: `(view/toggle-route-style)`.

Switch between parking on a contraction and expanding the word under the cursor (spc+u first: for every buffer).

#### `view/toggle-status-cells`

Function: `(view/toggle-status-cells)`.

Show or hide the status cells, everywhere. Which ones is the status-fields setting.

#### `view/toggle-wrap`

Function: `(view/toggle-wrap)`.

Reflow paragraphs to fill the display, or keep every line of text on lines of its own (spc+u first: for every buffer).

## `dot/web.janet`

#### `web/activate`

Function: `(web/activate)`.

Follow the link, or use the field or button, at the cursor; elsewhere, fold or unfold the section.

#### `web/address`

Function: `(web/address)`.

Say this page's address.

#### `web/ax->document`

Function: `(web/ax->document nodes)`.

A document, as pandoc's JSON has it, from Chromium's accessibility tree (its nodes, a list). With it: :controls, the page's controls by the address they have in the document, and :live, what its alerts and status lines say.

#### `web/back`

Function: `(web/back)`.

Back to the page before this one.

#### `web/call`

Function: `(web/call method params &opt session secret)`.

Send Chromium a command and wait for its answer (in a fiber of its own: it waits). With `secret`, what's sent isn't logged.

#### `web/controls`

Function: `(web/controls)`.

List the page's fields and buttons; return goes to one.

#### `web/download`

Function: `(web/download)`.

Download what the link at the cursor leads to, to a file: you're asked where, the name it has offered. It comes in the background, with any cookies the page has for it (as if you'd followed it signed in).

#### `web/downloads`

Function: `(web/downloads)`.

List the downloads under way: each file, how much of it has come and of how much, and the percentage, kept up to date as you read. Return says where one is going.

#### `web/main`

Function: `(web/main)`.

Move to the page's main content.

#### `web/next-control`

Function: `(web/next-control)`.

Move to the page's next field or button.

#### `web/open`

Function: `(web/open text)`.

Open a web address, or search for words.

#### `web/open-page`

Function: `(web/open-page text)`.

Open `text` (an address, or words to search for) in a new page.

#### `web/previous-control`

Function: `(web/previous-control)`.

Move to the field or button before this.

#### `web/put-field`

Function: `(web/put-field)`.

Put this in the page's field, and go back to the page.

#### `web/reload`

Function: `(web/reload)`.

Fetch this page again.

#### `web/save-source`

Function: `(web/save-source)`.

Save the page's source, its HTML as it stands now (with what its scripts have added), to a file. spc+f s saves what you read, the braille.

#### `web/search`

Function: `(web/search text)`.

Search the web.

#### `web/search-key`

Function: `(web/search-key)`.

Put in your key for Brave's search service, so that searches go there; with nothing put in, forget it. It's kept in ~/.dot.d/web/brave-key, which only you can read.

#### `web/submit`

Function: `(web/submit)`.

Press Enter in the field at the cursor, which sends most forms.

## `dot/wifi.janet`

#### `wifi/networks`

Function: `(wifi/networks)`.

List WiFi networks. Return joins one, or leaves the one joined (a \* marks it); d marks a saved one to be forgotten and x forgets those marked; g looks again; h joins one that hides its name; o turns WiFi off or on.

#### `wifi/networks-in-range`

Function: `(wifi/networks-in-range fresh)`.

The networks in range, the joined one first, then by strength, then those saved but not in range: \[{:ssid :signal :security :joined :uuid}]. With `fresh`, NetworkManager looks again first.

#### `wifi/split-fields`

Function: `(wifi/split-fields line)`.

The fields of a line of nmcli's terse output: colons between, and a backslash before a colon or backslash within one.

## `dot/writing.janet`

#### `writing/check-spelling`

Function: `(writing/check-spelling)`.

Check spelling from the cursor to the end of the buffer. At each word the checker doesn't know you are shown it where it stands, with the suggestions on the lines after: return on one replaces the word. From any line, s skips it, the full cell skips it everywhere, a adds it to your dictionary and n asks for a correction.

#### `writing/count-text`

Function: `(writing/count-text cps)`.

Words, characters and lines in code points: {:words :characters :lines}. A word is a run of anything but spaces (blank cells, in braille).

#### `writing/count-words`

Function: `(writing/count-words)`.

Count the words, characters and lines in the region, or in the whole buffer if there is no mark.

#### `writing/export`

Function: `(writing/export)`.

Export this buffer to another format: the name you give decides which (.docx Word, .odt OpenDocument, .html, .epub, .rtf...).

#### `writing/export-to`

Function: `(writing/export-to buf path)`.

Write buffer `buf` to `path` in the format its name ends in.

#### `writing/learn`

Function: `(writing/learn sp word)`.

Add a word to your own dictionary, for good.

#### `writing/misspellings`

Function: `(writing/misspellings sp line)`.

The words in `line` the checker doesn't know, in order: \[{:word :suggestions}].

#### `writing/search-files`

Function: `(writing/search-files text)`.

Find text in the files of this buffer's folder and the folders inside it; return on a line opens the file there.

#### `writing/search-folder`

Function: `(writing/search-folder dir text &opt limit)`.

Lines containing `text` (case ignored) in the files under `dir`: \[{:path :line :text}]. Hidden files, binary files and very big ones are skipped.

#### `writing/start-speller`

Function: `(writing/start-speller buf)`.

Start the spelling checker for a buffer's settings. Returns a table to pass to misspellings, learn and stop-speller.

#### `writing/stop-speller`

Function: `(writing/stop-speller sp)`.

Stop a spelling program started by start-speller.

## `native/dotnative.c`

#### `native/brlapi-close`

Function: `(native/brlapi-close h)`.

Close the connection.

#### `native/brlapi-device`

Function: `(native/brlapi-device h)`.

How the connected display is reached, as BRLTTY names it (bluetooth:address=..., usb:...). Nil if BRLTTY can't say.

#### `native/brlapi-driver-keys`

Function: `(native/brlapi-driver-keys h)`.

The keys the display's driver defines, as \[group number name] with BRLTTY's name for each; a whole group (routing keys) has number 255. Nil if BRLTTY can't say.

#### `native/brlapi-enter-tty`

Function: `(native/brlapi-enter-tty h &opt tty raw?)`.

Take the display.

#### `native/brlapi-fd`

Function: `(native/brlapi-fd h)`.

Connection file descriptor.

#### `native/brlapi-info`

Function: `(native/brlapi-info h)`.

Driver, model and display size.

#### `native/brlapi-leave-tty`

Function: `(native/brlapi-leave-tty h)`.

Release the display.

#### `native/brlapi-read-key`

Function: `(native/brlapi-read-key h &opt timeout-ms)`.

Read one key event.

#### `native/brlapi-write-dots`

Function: `(native/brlapi-write-dots h dots)`.

Show dot patterns.

#### `native/evdev-grab`

Function: `(native/evdev-grab stream on?)`.

Take an input device for this process alone, or give it back.

#### `native/evdev-held`

Function: `(native/evdev-held stream)`.

The codes of the keys an input device has down now.

#### `native/louis-version`

Function: `(native/louis-version)`.

liblouis version string.

#### `native/regexp-compile`

Function: `(native/regexp-compile pattern &opt literal?)`.

Compile a regular expression (PCRE2, over code points; literal? for plain text).

#### `native/regexp-groups`

Function: `(native/regexp-groups re)`.

How many groups the pattern has.

#### `native/regexp-match`

Function: `(native/regexp-match re cps from limit anchored?)`.

The first match in code points cps starting at from or later (at from, if anchored?) and ending by limit: \[start end g1-start g1-end ...], or nil.

#### `native/utf8-decode`

Function: `(native/utf8-decode s)`.

Decode UTF-8 bytes into an array of code points.

#### `native/utf8-encode`

Function: `(native/utf8-encode cps)`.

Encode code points as a UTF-8 string.

#### `native/utf8-length`

Function: `(native/utf8-length s)`.

Number of code points in a UTF-8 string.

#### `native/vt-activate`

Function: `(native/vt-activate n)`.

Switch to text console n, from Dot's own console.

# Not yet described

Names code can reach that have no description in the source yet.

- `backgammon/bar (dot/backgammon.janet)`
- `backgammon/evaluate (dot/backgammon.janet)`
- `backgammon/point-name (dot/backgammon.janet)`
- `backgammon/start-position (dot/backgammon.janet)`
- `backgammon/your-steps (dot/backgammon.janet)`
- `buffer/unsaved (dot/buffer.janet)`
- `chess/colour-of (dot/chess.janet)`
- `chess/describe-square (dot/chess.janet)`
- `chess/file-of (dot/chess.janet)`
- `chess/in-check? (dot/chess.janet)`
- `chess/kind-of (dot/chess.janet)`
- `chess/king-square (dot/chess.janet)`
- `chess/legal-moves (dot/chess.janet)`
- `chess/make-game (dot/chess.janet)`
- `chess/moves-text (dot/chess.janet)`
- `chess/position (dot/chess.janet)`
- `chess/rank-of (dot/chess.janet)`
- `chess/ranks-per-view (dot/chess.janet)`
- `chess/sq (dot/chess.janet)`
- `chess/square-name (dot/chess.janet)`
- `chess/square-of (dot/chess.janet)`
- `chess/start-position (dot/chess.janet)`
- `chess/stop-engine (dot/chess.janet)`
- `chess/uci-of (dot/chess.janet)`
- `chess/view-count (dot/chess.janet)`
- `codebreaker/letter-text (dot/codebreaker.janet)`
- `codebreaker/move-cursor (dot/codebreaker.janet)`
- `editing/region (dot/editing.janet)`
- `editing/syntax-fn (dot/editing.janet)`
- `keymap/binding-name (dot/keymap.janet)`
- `keymap/run-binding (dot/keymap.janet)`
- `language/c-lang (dot/language.janet)`
- `language/python-lang (dot/language.janet)`
- `language/rust-lang (dot/language.janet)`
- `language/sh-lang (dot/language.janet)`
- `language/yaml-lang (dot/language.janet)`
- `manuals/byte->char (dot/manuals.janet)`
- `manuals/line-text (dot/manuals.janet)`
- `settings/show-value (dot/settings.janet)`
- `translation/read-table (dot/translation.janet)`
