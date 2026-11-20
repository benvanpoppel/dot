---
title: Dot reference
---

Everything here is written out by `make reference` from the descriptions in Dot's source, so it describes the Dot it was made from. Read it in Dot with `view-file`: c folds it to its sections, return opens the one you are on, o lists every entry, and search in that list finds a name.

# Commands

Run any command by name with spc+123456. Keys are the ones Dot binds itself; a mode's keys work in buffers of that mode.

## `activate-item`

Act on the list item under the cursor.

Keys: 8, spc+8, spc+e in List mode.

## `add-bookmark`

Bookmark this place in the file.

Keys: spc+j a.

## `add-translation-rule`

Add a liblouis rule to this mode's output or input table. It takes effect at once and is kept until saved or discarded.

Keys: spc+b t a.

Asks for: output (y or n), rule (code).

## `application-menu`

Choose an application to run.

Keys: spc+m.

## `apropos`

List commands whose name or description contains a word.

Keys: spc+h a.

Asks for: word (string).

## `archive-mode`

Switch this buffer to Archive mode: A tar archive, looked through like a folder.

## `archive-open`

Go into the folder, or open the file, under the cursor.

## `archive-unpack`

Unpack the whole archive into the folder it's in.

Keys: z in Archive mode.

## `async-shell-command`

Run a shell command in the background. Its output goes to \*Async Shell Output\*; a message says when it's done.

Keys: spc+and.

## `backspace`

Delete the cell being composed, or the character before the cursor.

Keys: 7, spc+7.

A number given first with spc+u repeats it.

## `backward-form`

Move back to the start of the form before the cursor.

Keys: spc+26 in Janet mode.

A number given first with spc+u repeats it.

## `beginning-of-buffer`

Move to the start of the buffer.

Keys: spc+l.

## `bind-key-globally`

Change what a key does everywhere: press the key, then name the command. An empty answer takes the binding away.

## `bind-key-locally`

Change what a key does in this buffer's mode: press the key, then name the command. An empty answer gives the key back what it does everywhere.

## `bookmarks`

List this file's bookmarks; return goes to one, d removes it.

Keys: spc+j b.

## `braille-mode`

Switch this buffer to braille mode: braille cells in, braille cells out, no translation. For an empty buffer or one already in braille; a print buffer has spc+b t b to make a braille copy.

## `buffer-info`

Say where you are and what the buffer is: its name, position, state, modes, and whatever the modes add (like Emacs's mode line).

Keys: spc+i.

## `buffer-manager`

List buffers; return shows one.

Keys: spc+f m b.

## `bury-buffer`

Leave this buffer without closing it, and go back to the one you were looking at before.

Keys: q, spc+f q.

## `cancel`

Back out one level: pending input, then the mark.

Keys: spc+z.

## `check-spelling`

Check spelling from the cursor to the end of the buffer. At each word the checker doesn't know: choose a suggestion, skip it, skip it everywhere, add it to your dictionary, or type a correction.

Keys: spc+16.

## `complete-symbol`

Complete the Janet name before the cursor; again to cycle. Straight after, spc+5 and spc+2 step forward and back through the candidates.

Keys: spc+45 in Janet mode.

## `copy`

Copy the region to the copy ring.

Keys: spc+c.

## `count-words`

Count the words, characters and lines in the region, or in the whole buffer if there is no mark.

Keys: spc+f w.

## `create-buffer`

Make a new empty buffer.

Keys: spc+f c.

Asks for: name (string).

## `customise`

Browse and change Dot's settings.

## `customise-activate`

Open the group, or change the setting, on this line of Customise.

## `customise-describe`

Describe the setting on this line of Customise.

Keys: spc+i in customise (minor mode).

## `customise-save`

Save Customise's changes for future sessions.

## `customise-up`

Go up a group in Customise; from the top, leave it.

Keys: spc+z in customise (minor mode).

## `cut`

Cut the region to the copy ring.

Keys: spc+x.

## `delete`

Delete the character at the cursor.

Keys: spc+d.

A number given first with spc+u repeats it.

## `delete-indentation`

Join this line to the one before, leaving one space where they meet (none after an opening bracket or before a closing one). With a numeric argument, join the next line to this one.

Keys: spc+357.

## `describe-command`

Say what a command does.

Keys: spc+h c.

Asks for: cmd (command).

## `describe-function`

Show the documentation of a Janet function or variable.

Keys: spc+h f.

Asks for: name (symbol).

## `describe-key`

Say what the next key does.

Keys: spc+h k.

## `describe-mode`

Describe this buffer's modes, its tables, and the keys its modes add.

Keys: spc+h m.

## `describe-prefix-bindings`

List the keys that follow the prefix just pressed. Pressing spc+h after any prefix runs this.

## `describe-setting`

Show a setting: its value here, where that comes from, and what it does.

Keys: spc+h v.

Asks for: name (setting).

## `discard-translation-rules`

Drop this mode's rules added since the last save.

Keys: spc+b t d.

## `document-links`

List the document's links; return goes to one.

Keys: l in Document mode.

## `document-mode`

Switch this buffer to Document mode: A document shown as braille to read.

## `document-outline`

List the document's headings; return goes to one.

Keys: o in Document mode.

## `document-route`

On a link, say where it goes (or go there, inside the document); on a note's number, read the note; elsewhere, move the cursor.

Keys: routing in Document mode.

## `dot-reference`

Read Dot's reference: every command, setting, mode and function, from the descriptions in its source.

## `empty-trash`

Delete everything in the trash, for good.

## `end-of-buffer`

Move to the end of the buffer.

Keys: spc+456.

## `eval-last-form`

Evaluate the Janet form before the cursor and show the result.

Keys: spc+2356.

## `eval-print-last-form`

Evaluate the form before the cursor and insert the result.

Keys: spc+23568; spc+e in Janet mode.

## `execute-command`

Run a command by name.

Keys: spc+123456.

## `export-file`

Export this buffer to another format: the name you give decides which (.docx Word, .odt OpenDocument, .html, .epub, .rtf...).

Keys: spc+f e.

## `fiction-mode`

Switch this buffer to Story mode: Interactive fiction: a story, and your commands at the end.

## `file-compress`

Compress or decompress: unpack the packed file under the cursor here, or pack the marked entries (or this one).

Keys: z in Files mode.

## `file-copy`

Copy the marked entries, or this one, to a folder or a new name.

Keys: c in Files mode.

## `file-delete`

Move the marked entries, or this one, to the trash.

Keys: d in Files mode.

## `file-hidden`

Show or hide hidden files.

Keys: h in Files mode.

## `file-manager`

List the files in the current buffer's folder.

Keys: spc+f m f.

## `file-mark`

Mark or unmark the entry under the cursor, and move on.

Keys: x in Files mode.

## `file-move`

Move the marked entries, or this one, to a folder or a new name.

Keys: m in Files mode.

## `file-new-folder`

Make a new folder here.

Keys: n in Files mode.

## `file-open`

Open the file, or go into the folder, under the cursor.

## `file-refresh`

List the folder again.

Keys: g in Files mode.

## `file-rename`

Rename the entry under the cursor.

Keys: r in Files mode.

## `file-sort`

Sort by name, size or date, in turn.

Keys: s in Files mode.

## `file-unmark-all`

Unmark every entry.

Keys: u in Files mode.

## `files-mode`

Switch this buffer to Files mode: The file manager: a folder, one entry a line.

## `fold-document`

Fold the whole document: top headings only, then every heading, then everything.

Keys: c in Document mode.

## `fold-section`

Fold or unfold the section the cursor is in: folded, then its sub-headings only, then all of it.

Keys: 8, f, spc+8 in Document mode.

## `forward-form`

Move past the next form.

Keys: spc+35 in Janet mode.

A number given first with spc+u repeats it.

## `games`

List your stories; return plays one.

## `goto-console`

Show a Linux console by number.

Asks for: k (number).

## `indent-line`

Indent this line as its mode says it should be.

## `insert-file`

Insert a file's contents at the cursor.

Keys: spc+f i.

Asks for: path (file).

## `insert-parentheses`

Put ( and ) around the cursor, with the cursor between them. With a numeric argument, put them around that many expressions after the cursor (words, where the mode has no expressions). A space is added before or after if they would otherwise run into a word.

Keys: spc+12356.

## `isearch`

Search forward incrementally.

Keys: spc+s.

## `janet`

Show the Janet interaction buffer.

## `janet-mode`

Switch this buffer to Janet mode: Janet source code.

## `jump-to-line`

Go to a line: the numeric argument, or ask.

Keys: spc+j l.

Asks for: l (number).

## `jump-to-mark`

Swap the cursor and the mark.

Keys: spc+j m.

## `jump-to-position`

Go to a character position in the buffer, counting from 1: the numeric argument, or ask.

Keys: spc+j p.

Asks for: pos (number).

## `kill-buffer`

Close this buffer.

Keys: spc+f k.

## `kill-local-setting`

Drop this buffer's own value of a setting, so it inherits again.

Asks for: name (setting).

## `last-reply`

Move to the start of the story's last reply.

Keys: spc+t in Story mode.

## `list-local-key-bindings`

List the keys that work in this buffer.

Keys: spc+h b.

## `list-mode`

Switch this buffer to List mode: A read-only list, one item a line: menus, file and buffer lists, help. Return acts on the item.

## `list-settings`

List every setting with its value here; return describes one.

## `mail`

Read and write mail.

Keys: spc+f m m.

## `mail-attach`

Attach a file to the message you're writing.

Keys: spc+345 in Writing mail mode.

Asks for: file (file).

## `mail-compose`

Write a new message.

Keys: c in Mail mode; c in Message mode.

## `mail-compose-mode`

Switch this buffer to Writing mail mode: A message being written: To, Cc, Subject, a blank line, your words.

## `mail-delete`

Move this message to the trash.

Keys: d in Mail mode; d in Message mode.

## `mail-forward`

Forward this message.

Keys: f in Mail mode; f in Message mode.

## `mail-mailboxes`

Show another mailbox.

Keys: b in Mail mode.

## `mail-message-mode`

Switch this buffer to Message mode: A message being read.

## `mail-mode`

Switch this buffer to Mail mode: A mailbox: one message a line, newest first.

## `mail-move`

Move this message to another mailbox.

Keys: m in Mail mode; m in Message mode.

## `mail-next`

Read the next message in the list.

Keys: n in Message mode.

## `mail-open`

Read the message under the cursor.

## `mail-previous`

Read the previous message in the list.

Keys: p in Message mode.

## `mail-refresh`

List the mailbox again, leaving any search.

Keys: g in Mail mode.

## `mail-reply`

Reply to the sender of this message.

Keys: r in Mail mode; r in Message mode.

## `mail-reply-all`

Reply to everyone on this message.

Keys: a in Mail mode; a in Message mode.

## `mail-save-attachments`

Save this message's attachments.

Keys: v in Message mode.

## `mail-search`

Find messages in this mailbox by words in them, their subject or their people.

Keys: 34 in Mail mode.

Asks for: words (string).

## `mail-send`

Send the message you're writing.

Keys: spc+t in Writing mail mode.

## `mail-sync`

Sync mail with the server now.

Keys: s in Mail mode; s in Message mode.

## `mail-toggle-flag`

Flag this message, or take its flag off.

Keys: t in Mail mode; t in Message mode.

## `mail-toggle-unread`

Mark this message unread, or read.

Keys: u in Mail mode; u in Message mode.

## `md-mode`

Switch this buffer to Markdown mode: Markdown, to write. Contracted like text, but every line stays a line of its own, so lists, tables and code keep their shape. view-file shows the finished document.

## `md-next-heading`

Move to the next Markdown heading.

Keys: spc+35 in Markdown mode.

A number given first with spc+u repeats it.

## `md-previous-heading`

Move to this heading, or the one before.

Keys: spc+26 in Markdown mode.

A number given first with spc+u repeats it.

## `merge-translation-rules`

Fold this mode's saved rules into a table of its own that includes the base table.

Keys: spc+b t j.

## `move-past-close-and-reindent`

Move past the next closing bracket, bringing it up to the text before it if it was on a line of its own, then start a new, indented line.

Keys: spc+23456.

## `newline`

Start a new line.

Keys: 8, spc+8, spc+e.

A number given first with spc+u repeats it.

## `next-buffer`

Show the buffer at the back of the queue: the one spc+23 last left, or the one not looked at for longest.

Keys: spc+56.

A number given first with spc+u repeats it.

## `next-character`

Move forward one character.

Keys: spc+6.

A number given first with spc+u repeats it.

## `next-console`

Show the next Linux console.

Keys: spc+12368.

## `next-definition`

Move to the start of the next top-level form.

Keys: spc+46 in Janet mode.

A number given first with spc+u repeats it.

## `next-heading`

Move to the next heading on show.

Keys: spc+35 in Document mode.

A number given first with spc+u repeats it.

## `next-line`

Move to the next line: the next display line when paragraphs are reflowed, the next line of text when lines matter (the wrap setting).

Keys: spc+4, thumb-right.

A number given first with spc+u repeats it.

## `next-paragraph`

Move to the start of the next paragraph.

Keys: spc+46.

A number given first with spc+u repeats it.

## `next-reply`

Move to the start of the next reply.

Keys: spc+35 in Story mode.

A number given first with spc+u repeats it.

## `next-word`

Move to the next word. Straight after completing a name, show the next completion instead.

Keys: spc+5.

A number given first with spc+u repeats it.

## `open-file`

Open a file.

Keys: spc+f o.

Asks for: path (file).

## `pan-backward`

Show the previous display line.

Keys: thumb-previous.

A number given first with spc+u repeats it.

## `pan-forward`

Show the next display line.

Keys: thumb-next.

A number given first with spc+u repeats it.

## `paste`

Paste the copy ring entry at the pointer.

Keys: spc+p.

## `paste-newer`

Move the ring pointer to a newer entry and paste it.

Keys: spc+12348.

## `paste-older`

Move the ring pointer to an older entry and paste it.

Keys: spc+12347.

## `play-story`

Play an interactive fiction story.

Asks for: path (file).

## `previous-buffer`

Show the buffer you were looking at before this one; again goes further back.

Keys: spc+23.

A number given first with spc+u repeats it.

## `previous-character`

Move back one character.

Keys: spc+3.

A number given first with spc+u repeats it.

## `previous-console`

Show the previous Linux console.

Keys: spc+12367.

## `previous-definition`

Move to the start of this top-level form, or the one before.

Keys: spc+k in Janet mode.

A number given first with spc+u repeats it.

## `previous-heading`

Move to this heading, or the one on show before.

Keys: spc+26 in Document mode.

A number given first with spc+u repeats it.

## `previous-line`

Move to the previous line: the previous display line when paragraphs are reflowed, the previous line of text when lines matter.

Keys: spc+a, thumb-left.

A number given first with spc+u repeats it.

## `previous-paragraph`

Move to the start of this or the previous paragraph.

Keys: spc+k.

A number given first with spc+u repeats it.

## `previous-reply`

Move to the start of this reply, or the one before.

Keys: spc+26 in Story mode.

A number given first with spc+u repeats it.

## `previous-word`

Move to the previous word. Straight after completing a name, show the previous completion instead.

Keys: spc+2.

A number given first with spc+u repeats it.

## `prog-mode`

Switch this buffer to Program mode: Program source. Lines are kept as they are, in computer braille, so every character shows exactly. The parent of the modes for particular languages.

## `quit`

Leave Dot, asking first if files are unsaved.

Keys: spc+q.

## `recent-files`

List the files you've had open lately, newest first, with how far through each you were; return opens one where you left it.

Keys: spc+f r.

## `redisplay-document`

Show this document again from its file, as the settings are now: after changing how elements look, or if the file has changed.

Keys: g in Document mode.

## `redo`

Redo the last change undone.

Keys: spc+23467.

A number given first with spc+u repeats it.

## `reload-file-settings`

Read this buffer's folder and file settings again.

## `restart-story`

Start this story again from the beginning.

## `restore-from-trash`

List the trash; return puts an entry back where it was.

## `reverse-isearch`

Search backward incrementally.

Keys: spc+r.

## `route-cursor`

Move the cursor to the routed cell.

Keys: routing.

## `save`

Save the buffer to its file.

Keys: spc+f s.

## `save-as`

Save the buffer to a new file.

Keys: spc+f a.

Asks for: path (file).

## `save-translation-rules`

Keep this mode's added rules for later sessions.

Keys: spc+b t r.

## `search-files`

Find text in the files of this buffer's folder and the folders inside it; return on a line opens the file there.

Keys: spc+f g.

Asks for: text (string).

## `send-key`

Send the story a key you can't type: up, down, escape...

Keys: spc+n in Story mode.

## `set-document-table`

Show this document with another translation table (spc+u first: use it for every document from now on); empty for the usual one.

Keys: spc+b t o, t in Document mode.

Asks for: table-name (table).

## `set-input-table`

Set this buffer's input table (spc+u first: every buffer's); empty for the mode's own.

Keys: spc+b t i.

Asks for: table-name (table).

## `set-isearch-table`

Set this buffer's search table (spc+u first: every buffer's); empty for the mode's own.

Keys: spc+b t s.

Asks for: table-name (table).

## `set-mark`

Set the mark at the cursor.

Keys: spc+36.

## `set-mark-at-route`

Set the mark at the routed cell.

Keys: spc+routing.

## `set-message-table`

Set the table used for messages.

Keys: spc+b t m.

Asks for: table-name (table).

## `set-output-table`

Set this buffer's output table (spc+u first: every buffer's); empty for the mode's own.

Keys: spc+b t o.

Asks for: table-name (table).

## `set-setting`

Set a setting for this buffer (spc+u first: for every buffer). The value is typed as Janet data, e.g. :expand, 5, \[:modified :time].

Asks for: name (setting), value (data).

## `shell-command`

Run a shell command and wait for it. Its output is shown: one line as a message, more in \*Shell Output\*. With a numeric argument, the output is inserted at the cursor.

Keys: spc+146.

## `shell-output-mode`

Switch this buffer to Shell mode: What shell commands printed. Lines are kept, in computer braille.

## `stop-shell-commands`

Stop the background commands still running.

Keys: k in Shell mode.

## `story-next-line`

On the command line, the command after; elsewhere, the next line.

Keys: spc+4 in Story mode.

A number given first with spc+u repeats it.

## `story-previous-line`

On the command line, the command before; elsewhere, the line before.

Keys: spc+a in Story mode.

A number given first with spc+u repeats it.

## `story-return`

Send the command you've typed, or return when the story wants a key.

Keys: 8, spc+8 in Story mode.

## `story-route`

Follow the link under the routing key, or move the cursor there.

Keys: routing in Story mode.

## `story-windows`

Show what's in the story's other windows: quotations, boxes, menus.

Keys: spc+w in Story mode.

## `switch-to-async-shell-output`

Show \*Async Shell Output\*, if there is one.

Keys: spc+123467.

## `switch-to-buffer`

Show a buffer by name.

Keys: spc+f b.

Asks for: buf (buffer).

## `text-mode`

Switch this buffer to Text mode: Print text: prose and notes. Paragraphs reflow.

## `toggle-dots78`

Toggle dots 7 and 8 between editing keys and dots (spc+u first: for every buffer).

Keys: spc+b d.

## `toggle-region-style`

Show the region as a block of dots 7-8, or only the mark's cell (spc+u first: for every buffer).

Keys: spc+b m.

## `toggle-route-style`

Switch between parking on a contraction and expanding the word under the cursor (spc+u first: for every buffer).

Keys: spc+25, spc+b r.

## `toggle-status-cells`

Show or hide the status cells, everywhere. Which ones is the status-fields setting.

Keys: spc+b s.

## `toggle-view`

Show this buffer the other way: its braille, or its print in computer braille. Print derived from braille can be read and searched but not typed into.

Keys: spc+b v.

## `toggle-wrap`

Reflow paragraphs to fill the display, or keep every line of text on lines of its own (spc+u first: for every buffer).

Keys: spc+b w.

## `translate-buffer`

Make a braille copy of a print buffer, or a print copy of a braille buffer, using this buffer's tables.

Keys: spc+b t b.

## `undo`

Undo the last change.

Keys: spc+the.

A number given first with spc+u repeats it.

## `universal-argument`

Give the next command a number: 4, or 16 if pressed twice, or type digits (with or without the number sign).

Keys: spc+u.

## `up-form`

Move to the start of the form holding the cursor.

Keys: spc+236 in Janet mode.

A number given first with spc+u repeats it.

## `up-heading`

Move to the heading this section is under.

Keys: u in Document mode.

A number given first with spc+u repeats it.

## `view-file`

Show a document (Word, EPUB, HTML, Markdown...) as braille to read.

Asks for: path (file).

## `view-messages`

Show recent messages in a buffer.

## `where-is`

Say which keys run a command.

Keys: spc+h w.

Asks for: cmd (command).

# Settings

Change them in Customise, or from code with `(set-global :name value)`. Those marked safe may also be set in a file's `dot:` line or a folder's `.dot`.

## Braille

Braille input and reading.

#### `dots78-keys`

Whether dots 7 and 8 alone are backspace and return (on) or type dots (off). auto means on in print buffers, off in braille buffers.

Type: choice (auto, true, false). Default: `:auto`. Safe in files.

#### `route-style`

Routing into contracted braille: park puts the cursor on the first print letter of the contraction; expand shows the word under the cursor uncontracted.

Type: choice (park, expand). Default: `:park`. Safe in files.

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

## Display

How things show on the line.

#### `mark-blink`

In mark region style: none keeps the mark steady; a number blinks it every that many half-second ticks.

Type: number, or nothing. Default: `nil`. Safe in files.

#### `region-style`

How the region shows: block puts dots 7-8 on every cell of it, mark only on the mark's cell.

Type: choice (block, mark). Default: `:block`. Safe in files.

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

#### `document-emphasis`

Whether italics, bold and underlining are shown with braille indicators.

Type: boolean. Default: `true`. Safe in files.

#### `document-pandoc`

The pandoc program: a name on your PATH, or a full path.

Type: string. Default: `"pandoc"`.

#### `document-paragraphs`

How paragraphs are told apart: a blank line between them, two blank cells at the start of each, or nothing.

Type: choice (blank-line, indent, plain). Default: `:blank-line`. Safe in files.

#### `document-pdftotext`

The pdftotext program (part of poppler), for PDFs: a name on your PATH, or a full path.

Type: string. Default: `"pdftotext"`.

#### `document-run-in-headings`

Headings of this level and deeper run into their text instead of standing on a line of their own. 7 means none do.

Type: number. Default: `4`. Safe in files.

#### `document-styles`

Your changes to how elements look: {element {field value}}, e.g. {:heading-1 {:prefix "⠿⠀"} :quote {:indent 4}}. See document.janet.

Type: data. Default: `{}`. Safe in files.

#### `document-table`

Table for translating documents; none uses your output table, or failing that text mode's (with your rules). A .janet table works, but without emphasis indicators for now.

Type: table, or nothing. Default: `nil`. Safe in files.

#### `document-tables`

How tables read: rows puts a row on a line, its cells separated; cells puts each cell on a line after its column's heading.

Type: choice (rows, cells). Default: `:rows`. Safe in files.

## Fiction

Interactive fiction.

#### `fiction-folder`

Where the games menu looks for stories (and the folders inside it).

Type: string. Default: `"~/.dot.d/games"`.

#### `fiction-interpreters`

The interpreters for each kind of story, built with RemGlk: a program name (looked for in Dot's build/bin, ~/.dot.d/bin, then your PATH) or a full path.

Type: data. Default: `{:zcode "bocfel" :glulx "glulxe"}`.

#### `fiction-show-windows`

Whether text in the story's other windows (quotations, boxes) is shown as a message when it appears: changes, or never (spc+w shows it).

Type: choice (changes, never). Default: `:changes`. Safe in files.

#### `fiction-width`

How wide the story thinks its screen is, in characters. It matters for status lines and anything the story lays out itself.

Type: number. Default: `80`.

## Files

The file manager.

#### `compress-format`

What z in the file manager packs into: zip, or gz, bz2 or xz (a .tar of that kind for a folder or several entries).

Type: choice (zip, gz, bz2, xz). Default: `:zip`. Safe in files.

#### `file-fields`

What each line shows after the name: size, date changed.

Type: set (size, date). Default: `(:size :date)`. Safe in files.

#### `file-hidden`

Whether the file manager shows hidden files (names starting with a dot).

Type: boolean. Default: `false`. Safe in files.

#### `file-sort`

How the file manager sorts: by name, size (largest first) or date (newest first). Folders always come first.

Type: choice (name, size, date). Default: `:name`. Safe in files.

## Mail

Mail.

#### `mail-account`

The account to use, as named in ~/.dot.d/mail/himalaya.toml; none uses the first one there.

Type: string, or nothing. Default: `nil`.

#### `mail-attachments-folder`

Where v in a message saves its attachments.

Type: string. Default: `"~/Downloads"`.

#### `mail-himalaya`

The Himalaya program, which reads and changes the mail store: a name (looked for in Dot's build/bin, ~/.dot.d/bin, then your PATH) or a full path.

Type: string. Default: `"himalaya"`.

#### `mail-list-size`

How many messages the list shows at a time; "more" at the end fetches the next lot.

Type: number. Default: `50`.

#### `mail-neverest`

The Neverest program, which syncs the mail store with your server.

Type: string. Default: `"neverest"`.

#### `mail-sync-minutes`

How often mail syncs by itself once you've opened it, in minutes; 0 for only when you ask.

Type: number. Default: `10`.

#### `mail-sync-timeout`

The longest a sync may take, in seconds, before it's stopped (to be picked up by the next one).

Type: number. Default: `300`.

## Places

Remembering where you were.

#### `places-kept`

How many files' places are kept; the oldest are forgotten first (never ones with bookmarks).

Type: number. Default: `300`.

#### `remember-places`

Whether Dot remembers where you were in each file and goes back there.

Type: boolean. Default: `true`.

## Prompts

Messages and prompts.

#### `message-timeout`

Seconds a message stays on the line; none keeps it until a key.

Type: number, or nothing. Default: `3`. Safe in files.

## Writing

Tools for writing.

#### `search-file-limit`

Files bigger than this many bytes are skipped when searching a folder.

Type: number. Default: `2000000`.

#### `spell-language`

The dictionary the spelling checker uses: en\_AU, en\_GB, en\_US...

Type: string. Default: `"en_AU"`. Safe in files.

#### `spell-program`

The spelling checker: aspell or hunspell, a name on your PATH or a full path.

Type: string. Default: `"aspell"`.

# Modes

## Major modes

### `archive`

A tar archive, looked through like a folder.

Parent: `list`. Files: `.tar` `.tar.bz2` `.tar.gz` `.tar.xz` `.tbz` `.tbz2` `.tgz` `.txz`. Shows its files its own way.

Keys:

- z: `archive-unpack`

### `braille`

Braille and nothing else: the buffer holds braille cells, shows them as they are, and takes what you type as the cells you typed. No translation table has any part in it. Dots 7 and 8 are typed like any other dot; spc+7 and spc+8 delete and start a line.

Parent: `text`. Files: `.brf`. Settings: `:source-format :braille`.

### `document`

A document shown as braille to read.

Parent: `text`. Files: `.docx` `.epub` `.fb2` `.odt` `.pdf` `.rtf`. Shows its files its own way. Settings: `:wrap :lines`.

Keys:

- 8: `fold-section`
- c: `fold-document`
- f: `fold-section`
- g: `redisplay-document`
- l: `document-links`
- o: `document-outline`
- routing: `document-route`
- spc+26: `previous-heading`
- spc+35: `next-heading`
- spc+8: `fold-section`
- spc+b t o: `set-document-table`
- t: `set-document-table`
- u: `up-heading`

### `fiction`

Interactive fiction: a story, and your commands at the end.

Parent: `text`. Files: `.blb` `.blorb` `.gblorb` `.glb` `.ulx` `.z1` `.z2` `.z3` `.z4` `.z5` `.z6` `.z7` `.z8` `.zblorb` `.zlb`. Shows its files its own way. Loaded when first used, from `fiction`. Settings: `:wrap :lines`.

Keys:

- 8: `story-return`
- routing: `story-route`
- spc+26: `previous-reply`
- spc+35: `next-reply`
- spc+4: `story-next-line`
- spc+8: `story-return`
- spc+a: `story-previous-line`
- spc+n: `send-key`
- spc+t: `last-reply`
- spc+w: `story-windows`

### `files`

The file manager: a folder, one entry a line.

Parent: `list`.

Keys:

- c: `file-copy`
- d: `file-delete`
- g: `file-refresh`
- h: `file-hidden`
- m: `file-move`
- n: `file-new-folder`
- r: `file-rename`
- s: `file-sort`
- u: `file-unmark-all`
- x: `file-mark`
- z: `file-compress`

### `janet`

Janet source code.

Parent: `prog`. Files: `.janet` `.jdn`.

Keys:

- spc+236: `up-form`
- spc+26: `backward-form`
- spc+35: `forward-form`
- spc+45: `complete-symbol`
- spc+46: `next-definition`
- spc+e: `eval-print-last-form`
- spc+k: `previous-definition`

### `list`

A read-only list, one item a line: menus, file and buffer lists, help. Return acts on the item.

Parent: `text`. Settings: `:wrap :lines`.

Keys:

- 8: `activate-item`
- spc+8: `activate-item`
- spc+e: `activate-item`

### `mail`

A mailbox: one message a line, newest first.

Parent: `list`.

Keys:

- 34: `mail-search`
- a: `mail-reply-all`
- b: `mail-mailboxes`
- c: `mail-compose`
- d: `mail-delete`
- f: `mail-forward`
- g: `mail-refresh`
- m: `mail-move`
- r: `mail-reply`
- s: `mail-sync`
- t: `mail-toggle-flag`
- u: `mail-toggle-unread`

### `mail-compose`

A message being written: To, Cc, Subject, a blank line, your words.

Parent: `text`. Files: `.draft`. Loaded when first used, from `mail`.

Keys:

- spc+345: `mail-attach`
- spc+t: `mail-send`

### `mail-message`

A message being read.

Parent: `text`.

Keys:

- a: `mail-reply-all`
- c: `mail-compose`
- d: `mail-delete`
- f: `mail-forward`
- m: `mail-move`
- n: `mail-next`
- p: `mail-previous`
- r: `mail-reply`
- s: `mail-sync`
- t: `mail-toggle-flag`
- u: `mail-toggle-unread`
- v: `mail-save-attachments`

### `md`

Markdown, to write. Contracted like text, but every line stays a line of its own, so lists, tables and code keep their shape. view-file shows the finished document.

Parent: `text`. Files: `.markdown` `.md` `.mdown` `.mkd`. Settings: `:wrap :lines`.

Keys:

- spc+26: `md-previous-heading`
- spc+35: `md-next-heading`

### `prog`

Program source. Lines are kept as they are, in computer braille, so every character shows exactly. The parent of the modes for particular languages.

Parent: `text`. Files: `*.mak` `*.mk` `.awk` `.bash` `.c` `.cc` `.cfg` `.clj` `.conf` `.cpp` `.css` `.csv` `.diff` `.editorconfig` `.el` `.fish` `.gitattributes` `.gitignore` `.go` `.h` `.hpp` `.htm` `.html` `.inf` `.ini` `.java` `.js` `.json` `.lisp` `.lua` `.patch` `.pl` `.py` `.rb` `.rs` `.scm` `.sed` `.sh` `.sql` `.tex` `.toml` `.ts` `.tsv` `.xml` `.yaml` `.yml` `.zsh` `CMakeLists.txt` `Dockerfile` `GNUmakefile` `Makefile` `Makefile.*`. Settings: `:input-table "en-us-comp8-ext.utb"`, `:isearch-table "en-us-comp8-ext.utb"`, `:output-table "en-us-comp8-ext.utb"`, `:wrap :lines`.

### `shell-output`

What shell commands printed. Lines are kept, in computer braille.

Parent: `prog`.

Keys:

- k: `stop-shell-commands`

### `text`

Print text: prose and notes. Paragraphs reflow.

# Functions, macros and tables

What code can use: in `init.janet`, in an app, or evaluated in a Janet buffer. Each is under the file that defines it, by the name `init.janet` knows it by. A name marked *import* isn't in that environment: its file has to be imported first.

## `dot/archives.janet`

#### `archive-kind`

Function: `(archive-kind name)`. *Import* its file to use it.

What kind of packed file a name says it is: :tar (compressed or not), :zip, :single (one compressed file), or nil.

#### `members`

Function: `(members archive)`. *Import* its file to use it.

The names of everything in a tar or zip archive, as the archive has them.

#### `open-archive`

Function: `(open-archive ed archive)`. *Import* its file to use it.

Show what's in a tar archive, to look through like a folder.

#### `pack`

Function: `(pack dir names fmt &opt out-name)`. *Import* its file to use it.

Pack `names` (files and folders in folder `dir`) in `fmt` (:zip, :gz, :bz2 or :xz) as `out-name`, or a name made from them. Replaces nothing. Returns the path of what was made.

#### `unpack`

Function: `(unpack archive dir)`. *Import* its file to use it.

Unpack a packed file into folder `dir`, replacing nothing. Returns the path of what appeared: a file or a folder.

## `dot/buffer.janet`

#### `b/auto-mode`

Function: `(b/auto-mode name)`.

The mode auto-modes gives a file called `name`, or nil.

#### `auto-modes`

Table or value.

Which major mode a file opens in, by its name: glob -> mode. ".janet" is short for "\*.janet"; "Makefile" is a whole name; `\*` and `?` work as usual. The most specific matching glob wins. defmode's :files fills it in, autoload's :modes too, and init.janet may simply put more: (put auto-modes ".log" :list).

#### `b/braille-text?`

Function: `(b/braille-text? s)`.

True if every character other than spaces and newlines is a braille pattern (and there is at least one).

#### `b/clamp-point`

Function: `(b/clamp-point buf)`.

Keep the cursor inside the buffer.

#### `b/content-modes`

Variable.

Modes for files whose content says what they are: \[test mode] pairs, filled in by defmode's :content. A test is a string the file starts with (after spaces, ignoring case) or a function of the text.

#### `b/delete-backward`

Function: `(b/delete-backward buf)`.

Delete one code point before the cursor (joining lines at column 0).

#### `b/delete-forward`

Function: `(b/delete-forward buf)`.

Delete one code point after the cursor (joining lines at the end).

#### `b/delete-range`

Function: `(b/delete-range buf a b)`.

Delete between two positions; returns the deleted code points and leaves the cursor at the start of the range.

#### `b/insert`

Function: `(b/insert buf cps)`.

Insert code points at the cursor; 10 (newline) splits the line.

#### `b/interpreter-modes`

Variable.

Modes for files whose first line is \#! naming an interpreter: \[interpreter mode] pairs, filled in by defmode's :interpreters.

#### `b/load-file`

Function: `(b/load-file path)`.

Read a file into a new buffer. .brf files and files of Unicode braille become braille buffers in braille mode; .janet files open in Janet mode; anything else is print text. Folder and file settings are read too; any problems with them are in the buffer's :settings-problems.

#### `b/mode-for-file`

Function: `(b/mode-for-file path &opt text)`.

The major mode a file opens in, from what it says about itself: a \#! line (the mode for its interpreter, or program mode), then content a mode recognises, then its name; :text otherwise. (Its own dot: line and folder settings, which come first, are read with its settings.)

#### `b/mode-hooks`

Table or value.

Set by the modes module. :wanted (fn \[mode]) hears that a file is about to open in `mode`, and returns the mode to use.

#### `b/new-buffer`

Function: `(b/new-buffer &named name format mode text file read-only)`.

Make a buffer. :format, if given, sets its source format (:text, :braille); :mode is its major mode (see modes.janet), :text if not given.

#### `b/paragraph-backward`

Function: `(b/paragraph-backward buf)`.

Move to the start of this paragraph, or of the previous one if already there.

#### `b/paragraph-forward`

Function: `(b/paragraph-forward buf)`.

Move to the start of the next paragraph (lines separated by blank lines), or the end of the buffer.

#### `b/redo`

Function: `(b/redo buf)`.

Redo the last undone group; false if there is none.

#### `b/save-file`

Function: `(b/save-file buf &opt path)`.

Write the buffer to its file (or `path`). Braille buffers saved as .brf become braille ASCII; others are written as UTF-8.

#### `b/search-backward`

Function: `(b/search-backward buf needle from)`.

Find code points `needle` starting before `from`; returns \[line col] or nil. Matching as in search-forward.

#### `b/search-forward`

Function: `(b/search-forward buf needle from)`.

Find code points `needle` at or after `from`; returns \[line col] or nil. Print text is matched case-insensitively for ASCII.

#### `b/slice-range`

Function: `(b/slice-range buf a b)`.

Code points between two positions, newlines as 10.

#### `b/table-for`

Function: `(b/table-for buf dir)`.

The table list a buffer uses for :in, :out or :isearch: its setting, else the mode's own (with user rules).

#### `b/text`

Function: `(b/text buf)`.

The whole buffer as a string (Unicode braille for braille buffers).

#### `b/undo`

Function: `(b/undo buf)`.

Undo the last change group; false if there is none.

## `dot/cells.janet`

#### `cells/blank?`

Function: `(cells/blank? cp)`.

True for print space or blank braille cell.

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

#### `cells/dots->string`

Function: `(cells/dots->string m)`.

Dot numbers for a pattern: 0x19 -> "145"; 0 -> "0".

## `dot/commands.janet`

#### `applications`

Variable.

Registered applications for the menu (spc+m): {:name :doc :command}.

#### `bind-sequence`

Function: `(bind-sequence keymap ks binding)`.

Bind the key sequence `ks` to `binding` in `keymap` (nil unbinds). Prefix keymaps the keymap only inherits get a table of its own that still inherits the rest, so one new binding hides nothing else.

#### `buffer-folder`

Function: `(buffer-folder buf)`.

The folder a buffer is about: the one it shows, or its file's, or the one Dot was started in.

#### `change-setting`

Function: `(change-setting ed name value)`.

Set a setting from a command: for this buffer, or for every buffer if a numeric argument (spc+u) was given. Returns the value.

#### `dot-root`

Table or value.

The folder Dot itself is in.

#### `eval-env`

Table or value.

Environment for code evaluated from buffers.

#### `expose`

Function: `(expose prefix env names)`.

Make names from a module's environment available to evaluated code and init.janet, as prefix/name: (expose "doc" (curenv) \['defstyle]).

#### `file-completer`

Function: `(file-completer text)`.

Paths that extend `text`; folders end in /. A leading ~ is kept.

#### `find-program`

Function: `(find-program name)`.

Where program `name` is: a path as given, else Dot's build/bin, ~/.dot.d/bin, then each folder on PATH. Nil if nowhere.

#### `indent-line-to`

Function: `(indent-line-to buf l col)`.

Make line `l` start in column `col`, keeping the cursor on its text.

#### `isearch-start`

Function: `(isearch-start ed dir)`.

Start an incremental search, :forward or :backward.

#### `join-line`

Function: `(join-line buf l)`.

Join line `l` to the one before it, as delete-indentation does: the line break and the blanks around it become one space - or none at the start or end of a line, after an opening bracket or before a closing one. Leaves the cursor at the join.

#### `keys-for`

Function: `(keys-for ed command)`.

Readable names of the keys that run `command` in the current buffer.

#### `last-form-start`

Function: `(last-form-start src)`.

Byte index where the last complete top-level form in `src` starts, or nil.

#### `line-indentation`

Function: `(line-indentation buf l)`.

The column line `l` should start in: what its mode says, else the same as the nearest line above with text.

#### `list-buffer`

Function: `(list-buffer ed name items line-of activate)`.

Show `items` in a read-only buffer called `name`, replacing any old one. `line-of` makes an item's line; `activate` is called with ed and the item when the reader presses return on it.

#### `mode-syntax`

Table or value.

Structure functions by major mode: mode -> table (see above).

#### `openers`

Table or value.

Named ways of opening a file other than as text, for reopening it the same way later: name -> (fn \[ed path]). The document viewer is "view".

#### `path-typed`

Function: `(path-typed text)`.

The path meant by what was typed after a folder already there: a second start (// or /~/) begins again from the root or the home folder, so the folder needn't be deleted first.

#### `read-key-sequence`

Function: `(read-key-sequence ed top lbl)`.

Read a key from the display, following prefix keymaps from `top` until a press that isn't a prefix. Returns \[keys names]: the keys as keymaps hold them, and their names ("spc+f x").

#### `register-application`

Function: `(register-application name command &opt docstring)`.

Add an application to the menu, run by command `command`.

#### `route-pos`

Function: `(route-pos ed)`.

The position of the text under the routing key just pressed, or nil.

#### `run-program`

Function: `(run-program args needed-for)`.

Run a program (args: its name, then its arguments) and return what it printed; an error if it failed. `needed-for` finishes the message when the program isn't there: "to view documents".

#### `symbol-completer`

Function: `(symbol-completer _)`.

Names defined in the evaluation environment, Janet's core included.

#### `table-completer`

Function: `(table-completer text)`.

liblouis table names, your merged tables, or paths.

#### `text-buffer`

Function: `(text-buffer ed name text &opt mode)`.

Show read-only text in a buffer called `name`, replacing any old one.

#### `visit`

Function: `(visit ed path)`.

Show a file: as text in a new buffer, or the way its mode's :open says.

#### `visit-text`

Function: `(visit-text ed path)`.

Show a file as text in a new buffer, reporting any folder or file settings that were ignored.

## `dot/config.janet`

#### `customise-setting`

Function: `(customise-setting name value)`. *Import* its file to use it.

Set a setting for every buffer, as Customise does: for this session, and to be saved.

#### `customised`

Table or value. *Import* its file to use it.

Setting values set through Customise or loaded from custom.janet: name -> value. These are what saving writes.

#### `dot-dir`

Function: `(dot-dir)`. *Import* its file to use it.

Where your Dot files are: $DOT\_HOME, else ~/.dot.d.

#### `load-apps`

Function: `(load-apps)`. *Import* its file to use it.

Load every .janet file in apps/, in name order. Returns problems.

#### `load-custom`

Function: `(load-custom)`. *Import* its file to use it.

Apply custom.janet's values globally. Returns a list of problems.

#### `run-init`

Function: `(run-init)`. *Import* its file to use it.

Run init.janet, if there is one. Returns problems.

#### `save-custom`

Function: `(save-custom)`. *Import* its file to use it.

Write the customised values to custom.janet. Returns its path.

#### `start`

Function: `(start)`. *Import* its file to use it.

Apply custom.janet, load apps, run init.janet. Returns problems, each a line of text; none of them stops Dot starting.

#### `waiting`

Table or value. *Import* its file to use it.

Values custom.janet has for settings nothing has declared yet: those of apps that load when first used. Each is applied when its setting is declared, and saved again meanwhile.

## `dot/customise.janet`

#### `new-value`

Function: `(new-value ed name)`. *Import* its file to use it.

Ask for setting `name`'s new value in the way its type calls for.

## `dot/display.janet`

#### `brlapi-display`

Function: `(brlapi-display &named host auth raw tty)`. *Import* its file to use it.

Connect to BRLTTY and take the display. :raw true (default) asks for driver key codes so Dot sees every key; :raw false uses BRLTTY's key table and command codes. :tty nil takes the display at the root (headless BRLTTY). If the connection fails later, :read keeps trying to reconnect and returns {:kind :reconnected} when it does.

#### `parse-terminal-tokens`

Function: `(parse-terminal-tokens line)`. *Import* its file to use it.

Turn one input line into a list of Dot events.

## `dot/document.janet`

#### `doc/braille`

Function: `(doc/braille ctx text)`.

Braille code points for `text` in a rendering context: translated with the document's table, or as it is if it's braille already.

#### `doc/defrenderer`

Function: `(doc/defrenderer name f)`.

Show pandoc blocks of type `name` ("Para", "Table"...) with (f ctx content).

#### `doc/defstyle`

Function: `(doc/defstyle element fields)`.

Change fields of an element's style: (defstyle :quote {:indent 4}).

#### `document-table`

Function: `(document-table buf)`. *Import* its file to use it.

The table a document buffer is translated with: its document-table setting, else your output table, else text mode's own (with your rules).

#### `doc/emit`

Function: `(doc/emit ctx cells meta &opt spans)`.

Add a line: braille code points, with what the line is ({:kind ...}) and the links and notes in it.

#### `doc/gap`

Function: `(doc/gap ctx k)`.

Ask for at least `k` blank lines before the next line.

#### `doc/inline-cells`

Function: `(doc/inline-cells ctx inlines)`.

Braille for pandoc inlines: {:cells code-points :spans \[{:from :to :link or :note}]}.

#### `doc/plain-text`

Function: `(doc/plain-text x)`.

The words of pandoc inlines or blocks, without formatting.

#### `read-document`

Function: `(read-document buf path)`. *Import* its file to use it.

The tree of a document: pandoc's, or for a PDF (which pandoc can't read) what read-pdf makes of it.

#### `read-pdf`

Function: `(read-pdf buf path)`. *Import* its file to use it.

The tree of a PDF: from its structure if it's tagged and the tags hold most of its text; otherwise its text as plain paragraphs.

#### `doc/render`

Function: `(doc/render buf tree)`.

Braille for a pandoc document (its JSON, read): {:lines :meta :spans :notes}. Each line is an array of braille code points; :meta says what each line is; :spans are the links and notes, by line and cell.

#### `doc/renderers`

Table or value.

How each pandoc block is shown: its type -> (fn \[ctx content]).

#### `reveal`

Function: `(reveal buf l)`. *Import* its file to use it.

Bring document line `l` into view, with the headings it is under.

#### `structure-tree`

Function: `(structure-tree text)`. *Import* its file to use it.

A document tree from the structure of a tagged PDF, as poppler's pdfinfo -struct-text prints it. Its :characters is how much text the structure holds.

#### `doc/style`

Function: `(doc/style buf element)`.

The style of `element` for a buffer: Dot's, then the documents settings, then your document-styles.

#### `doc/styles`

Table or value.

How each element looks: element -> style. See the top of this file.

#### `text-tree`

Function: `(text-tree text)`. *Import* its file to use it.

A document tree for plain text with no markup, such as pdftotext gives: lines up to a blank line (or a new page) are a paragraph, and a word hyphenated across lines is joined.

#### `doc/view`

Function: `(doc/view ed path &opt table)`.

Show the document in file `path` as braille, in a new read-only buffer. A long document appears at once and fills in behind you. `table`, if given, is the table for this showing of it.

## `dot/editor.janet`

#### `arg-readers`

Table or value.

How to read each kind of command argument: kind -> (fn \[ed prompt]). Add your own kinds here.

#### `bind`

Function: `(bind key binding &opt keymap)`.

Bind `key` to `binding` in `keymap` (default: the global keymap).

#### `bury-buffer`

Function: `(bury-buffer ed buf)`.

Leave a buffer without closing it: show the one you were looking at before, and put this one at the back of the queue. Returns the buffer now showing, or nil if there is no other.

#### `call-command`

Function: `(call-command ed name & given)`.

Run command `name` with the given arguments; any not given are read as when the command is run from a key.

#### `cancelled`

Function: `(cancelled)`.

Abandon the current command quietly.

#### `choose`

Function: `(choose ed lbl choices &named initial)`.

Ask for one of `choices` with a menu: values shown as their words, or {:text :value :selectable} tables. The first line is `lbl`. Starts on :initial (a value) if given. Returns the chosen value.

#### `choose-many`

Function: `(choose-many ed lbl choices &named chosen)`.

Ask for some of `choices` with a menu: dot 8 ticks or unticks a line, spc+8 or spc+e finishes. `chosen` are those ticked to start with. Returns the ticked values in the order of `choices`.

#### `chord`

Function: `(chord s)`.

Key for space + dots: (chord "14").

#### `command-entry`

Function: `(command-entry name)`.

The command called `name`, its module loaded first if it is one that loads when first used. Nil if there's no such command.

#### `commands`

Table or value.

Command name -> {:doc :fn :repeat}

#### `commit-composition`

Function: `(commit-composition ed)`.

Back-translate pending cells with the buffer's input table and insert the result at the cursor.

#### `completions`

Function: `(completions completer text)`.

Sorted candidates from `completer` that extend `text`.

#### `defcommand`

Macro: `(defcommand name docstring & more)`.

Define a command: (defcommand name "doc" \[ed] body...) (defcommand name "doc" \[ed (line :number "line") (path :file "file")] body...) Arguments after `ed` are (name kind prompt). Run from a key or by name, each is read with its kind's reader in arg-readers (prompting where needed); called from code with call-command, given values are used instead. A plain symbol is an argument that is nil unless given. Put :repeat before the argument list to have a numeric argument run the command that many times.

#### `describe-key-name`

Function: `(describe-key-name key)`.

Readable name for a key: \[:chord 13] -> "spc+k".

#### `dot-names`

Table or value.

Letters and contractions for chords, used when describing keys.

#### `ed-setting`

Function: `(ed-setting ed name)`.

A setting's value for the current buffer.

#### `editor`

Variable.

The running editor, for hacking.

#### `global-keymap`

Table or value.

Bindings for every buffer; filled in by commands.janet.

#### `key-binding`

Function: `(key-binding ed ev)`.

What `ev` is bound to in the current state, or nil.

#### `leave-functions`

Variable.

Functions called with (ed buf) when a buffer stops being the one showing, is closed, or Dot quits: for remembering where you were.

#### `letter`

Function: `(letter s)`.

Key for a typed cell: (letter "14").

#### `loaders`

Table or value.

Set by the modes module: :module (fn \[name]) loads an autoloaded module.

#### `make-completion`

Function: `(make-completion completer)`.

Completion state for a prompt or a buffer: call the result with the current text; it returns the new text, or nil if nothing completes. Call (reset) on it via :reset when the reader types anything else.

#### `message`

Function: `(message ed text &opt tables)`.

Flash `text` on the line, and keep it in the message log.

#### `minor-mode-keymaps`

Table or value.

Minor mode keymaps by name. A buffer lists its minor modes in :minor-modes; their keymaps are searched before the major mode's.

#### `mode-keymaps`

Table or value.

Major mode keymaps by mode. Each inherits from global-keymap.

#### `note-viewed`

Function: `(note-viewed ed)`.

Keep the record of which buffers were looked at most recently (ed :recent, newest first) up to date with the one showing now.

#### `post`

Function: `(post ed f)`.

Have `f` called with the editor from the event loop, as an event: for work done in the background (a game's output arriving, say). The display is redrawn after. Without an event loop (in tests), it waits for run-posted.

#### `prefix-help-key`

Table or value.

The key that, after a prefix, lists what the prefix offers - unless the prefix binds it to something of its own.

#### `prefix-keymap`

Function: `(prefix-keymap name & pairs)`.

A prefix keymap called `name`. Pairs are dot strings (typed letters) and bindings, which may be further prefix keymaps: (prefix-keymap "file" "135" :open-file "134" (prefix-keymap ...))

#### `prompt-label`

Function: `(prompt-label lbl)`.

A prompt's label as shown: ending in a colon, unless it's a question.

#### `read-cells`

Function: `(read-cells ed lbl &opt tables completer initial history)`.

Read cells typed after a print label until return. Dot 7 deletes, spc+z cancels, and with a `completer`, spc+45 completes (`tables` translates between the cells and the completer's text). `initial` is text to start from; `history`, an array of earlier answers (oldest first), which spc+1 and spc+4 step back and forward through. With a completer, spc+5 and spc+2 step through the completions. Returns the cells.

#### `read-field`

Function: `(read-field ed lbl &named tables completer initial history)`.

An edit field: `lbl` (end it with a colon) and an answer typed after it, back-translated with :tables (default: the prompt table). Options: :initial, text to start from; :completer, for spc+45; :history, a name (keyword) whose earlier answers spc+1 and spc+4 step through.

#### `read-key`

Function: `(read-key ed render)`.

Wait for the next key event, showing `render` (a function of \[ed width blink] returning dots) meanwhile.

#### `read-number`

Function: `(read-number ed lbl)`.

A number: the numeric argument if one was given, else typed at a prompt (UEB with the number sign, or computer braille).

#### `read-string`

Function: `(read-string ed lbl &opt tables completer)`.

Read braille at a prompt and back-translate it with `tables` (default: the prompt table). With a `completer`, spc+45 completes.

#### `register-command`

Function: `(register-command name entry)`.

Add or replace a command.

#### `remove-buffer`

Function: `(remove-buffer ed buf)`.

Close a buffer. If it was showing, show the one before it. A buffer's :on-close function, if it has one, runs first.

#### `run`

Function: `(run ed)`.

Run the event loop until the quit command or end of input.

#### `run-command`

Function: `(run-command ed name)`.

Run a command by name, reading its arguments. Inside a command, this runs another one.

#### `run-posted`

Function: `(run-posted ed)`.

Call what was posted without an event loop. Returns how many.

#### `say-unbound`

Function: `(say-unbound ed names &opt why)`.

Tell the reader that the key just pressed (the last of `names`, after any prefixes) does nothing.

#### `squash-spaces`

Function: `(squash-spaces s)`.

Collapse runs of spaces and newlines (as in wrapped docstrings).

#### `start-command`

Function: `(start-command ed thunk)`.

Run `thunk` as a command that may prompt.

#### `status-cells`

Function: `(status-cells ed)`.

The status cells for the current state, or an empty array.

#### `status-field-functions`

Table or value.

Status cell fields: name -> function of ed returning dot patterns. Each field keeps its width, blank when it has nothing to say.

#### `y-or-n?`

Function: `(y-or-n? ed question)`.

Ask a question answered with a single y or n (typed or with space).

#### `yes-or-no?`

Function: `(yes-or-no? ed question)`.

Ask a question answered with the whole word yes or no, then return.

## `dot/fiction.janet`

#### `has-autosave?`

Function: `(has-autosave? path)`. *Import* its file to use it.

Whether a story was left part way through.

#### `play`

Function: `(play ed path)`. *Import* its file to use it.

Play the story in file `path`, carrying on where you left it.

#### `reply-starts`

Function: `(reply-starts buf)`. *Import* its file to use it.

Where each reply starts: the first line with text after each command.

#### `status-text`

Function: `(status-text game)`. *Import* its file to use it.

The status line, tidied: runs of spaces become commas.

#### `story-format`

Function: `(story-format path)`. *Import* its file to use it.

What kind of story a file holds: :zcode, :glulx, or nil.

#### `story-id`

Function: `(story-id path)`. *Import* its file to use it.

A story's name for its saves: its file name without the extension.

#### `story-types`

Table or value. *Import* its file to use it.

File name patterns of stories.

## `dot/files.janet`

#### `date-text`

Function: `(date-text t)`. *Import* its file to use it.

When, as briefly as is clear: today 14:02, yesterday 09:15, 3 nov, 3 nov 2025.

#### `list-folder`

Function: `(list-folder buf dir &opt on line)`. *Import* its file to use it.

Show folder `dir` in `buf`, with the cursor on `on` (a path) if it's there, else on line `line`.

#### `move-path`

Function: `(move-path from to)`. *Import* its file to use it.

Move a file or folder, copying across filesystems if need be.

#### `open-folder`

Function: `(open-folder ed dir)`. *Import* its file to use it.

Show the file manager on folder `dir`.

#### `targets`

Function: `(targets ed)`. *Import* its file to use it.

The marked entries, or the one under the cursor.

#### `trash`

Function: `(trash path)`. *Import* its file to use it.

Move a file or folder to the trash, remembering where it came from.

#### `trash-index`

Function: `(trash-index)`. *Import* its file to use it.

What's in the trash: name in the trash -> {:path where it was :time}.

#### `untrash`

Function: `(untrash name)`. *Import* its file to use it.

Put something from the trash back where it was.

## `dot/formats.janet`

#### `f/back-translate`

Function: `(f/back-translate tlist braille)`.

Unicode braille to print with liblouis, cached: {:cps :input-pos (print char -> cell) :output-pos (cell -> print char)}.

#### `f/dots78-keys?`

Function: `(f/dots78-keys? buf)`.

True if dots 7 and 8 alone are backspace and return in `buf`.

#### `f/format-of`

Function: `(f/format-of buf)`.

The format table for a buffer.

#### `f/formats`

Table or value.

Source formats: name -> {:canonical :print\|:braille :views {...} :default-view name :doc}.

#### `f/render-text`

Function: `(f/render-text buf text &opt cursor)`.

Cells for canonical `text` in the buffer's view: {:cells :input-pos}.

#### `f/translate`

Function: `(f/translate tlist text &opt cursor modes)`.

Print text to cells with liblouis, cached: {:cells :input-pos :output-pos}.

#### `f/uncontracted-at`

Function: `(f/uncontracted-at tlist text cursor)`.

Translate `text`, with the word holding character `cursor` written uncontracted (liblouis's own mode for this gives computer braille). The word is translated again without contractions and spliced in, maps and all.

#### `f/view-name`

Function: `(f/view-name buf)`.

The view a buffer is shown in: its :view, if its format has it, else the format's default.

## `dot/janet-mode.janet`

#### `enclosing`

Function: `(enclosing forms off)`. *Import* its file to use it.

The innermost list holding offset `off` (inside its brackets), or nil.

#### `form-backward`

Function: `(form-backward buf off)`. *Import* its file to use it.

Offset of the start of the form before the cursor at its level, or nil.

#### `form-forward`

Function: `(form-forward buf off)`. *Import* its file to use it.

Offset just past the next form at the cursor's level, or nil.

#### `forms-of`

Function: `(forms-of buf)`. *Import* its file to use it.

The buffer's forms, scanned once per change of its text.

#### `indent-for`

Function: `(indent-for buf l)`. *Import* its file to use it.

The column line `l` of Janet source should start in, or nil if it starts inside a string.

#### `offset-of`

Function: `(offset-of buf [l c])`. *Import* its file to use it.

Offset of position \[line col] in the buffer's run.

#### `pos-of`

Function: `(pos-of buf off)`. *Import* its file to use it.

Position \[line col] of an offset in the buffer's run.

#### `scan`

Function: `(scan cps)`. *Import* its file to use it.

The forms in a run of code points: an array of {:start :end :depth :list bool}, in order of their starts. :depth is how many lists hold the form; :end is just past it.

#### `symbol-at`

Function: `(symbol-at buf)`. *Import* its file to use it.

The Janet name under or just before the cursor, or nil.

#### `where`

Function: `(where ed buf)`. *Import* its file to use it.

Where the cursor is in Janet source, as text for spc+i.

## `dot/json.janet`

#### `decode`

Function: `(decode text &opt null)`. *Import* its file to use it.

Read one JSON value from `text`. null leaves its key out of an object, unless `null` is :null, which keeps it as that keyword.

#### `encode`

Function: `(encode v)`. *Import* its file to use it.

JSON text for `v`.

#### `splitter`

Function: `(splitter)`. *Import* its file to use it.

A function that takes chunks of a stream of JSON values and returns an array of the complete values (as text) the chunks have finished.

## `dot/keys.janet`

#### `chord-assembler`

Function: `(chord-assembler keymap)`. *Import* its file to use it.

Returns a function that takes raw key events {:press bool :group g :number n} and returns a Dot event when the last key of a chord is released, else nil. `keymap` is an entry from driver-keymaps.

#### `driver-keymaps`

Table or value. *Import* its file to use it.

Raw key tables by BRLTTY driver name. Add more drivers here.

#### `from-command`

Function: `(from-command k)`. *Import* its file to use it.

Map a BRLTTY command key (BRLTTY's own key table in charge) to a Dot event. Partial: raw mode is the intended way to run Dot.

## `dot/mail.janet`

#### `account`

Function: `(account)`. *Import* its file to use it.

The account Dot uses: the mail-account setting, else the first \[accounts.NAME] in himalaya.toml.

#### `drain`

Function: `(drain)`. *Import* its file to use it.

Apply what was just done to the local store, so it shows at once. Needs no connection. Returns how much is waiting for the next sync.

#### `himalaya`

Function: `(himalaya & args)`. *Import* its file to use it.

Run Himalaya on the account with `args`, and return what it said, as data (it is always asked for JSON).

#### `mailboxes`

Function: `(mailboxes)`. *Import* its file to use it.

The account's mailboxes: \[{:id :name :role}].

#### `message-text`

Function: `(message-text msg)`. *Import* its file to use it.

A message (as Himalaya gives it) as text to read: its headers, a blank line, its words.

#### `parse-date`

Function: `(parse-date text)`. *Import* its file to use it.

The time of an ISO date such as 2026-11-11T21:30:00Z or 2026-11-12T08:30:00+11:00, or nil.

#### `parse-draft`

Function: `(parse-draft text)`. *Import* its file to use it.

A draft's text as {:to :cc :bcc :subject :attach :source :body}: header lines up to the first blank line, then the body.

#### `status`

Table or value. *Import* its file to use it.

Where mail stands: :last-sync (a time), :waiting (messages queued to send or changes to pass on), :syncing, :last-error.

## `dot/modes.janet`

#### `add-hook`

Function: `(add-hook name f)`.

Run `f` whenever hook `name` runs. Adding the same function twice does nothing.

#### `auto-modes`

Table or value.

Which major mode a file opens in, by its name: glob -> mode. See auto-modes in buffer.janet; this is the same table.

#### `autoload`

Function: `(autoload name &named commands modes applications)`.

Have module `name` load when first used: when one of `commands` (name -> description) is run, or a file opens in one of `modes` (mode -> file name patterns, as defmode's :files). `applications` (menu name -> command) go in the application menu.

#### `autoloads`

Table or value.

Modules that load when first used: name -> true once loaded.

#### `define-minor-mode`

Function: `(define-minor-mode name docstring &named title bindings settings info)`.

Define a minor mode; see the top of modes.janet.

#### `define-mode`

Function: `(define-mode name docstring &named parent files interpreters content title bindings settings info open)`.

Define a major mode; see the top of modes.janet.

#### `defminor`

Macro: `(defminor name docstring & opts)`.

(defminor name "doc" :title ".." :bindings {...} :settings {...} :info f)

#### `defmode`

Macro: `(defmode name docstring & opts)`.

(defmode name "doc" :parent :text :files \[...] :title ".." :bindings {...} :settings {...} :info f)

#### `ensure-mode`

Function: `(ensure-mode name)`.

Load the module that defines major mode `name`, if it isn't loaded.

#### `hooks`

Table or value.

Hooks: name -> array of functions. Dot runs these: :\<mode>-mode (ed buf) a buffer entered the mode (or an heir of it) :after-major-mode (ed buf) a buffer changed major mode :\<minor>-mode (ed buf on?) a minor mode was switched on or off :after-visit (ed buf) a file was opened :before-save (ed buf) a buffer is about to be saved :after-save (ed buf) a buffer was saved

#### `load-all-modules`

Function: `(load-all-modules)`.

Load every module that would load when first used. Returns problems.

#### `load-module`

Function: `(load-module name)`.

Load an autoloaded module now, if it hasn't been.

#### `minor-modes`

Table or value.

Minor modes: name -> description table.

#### `mode-autoloads`

Table or value.

Modes whose module loads when first used: mode -> module.

#### `mode-info`

Function: `(mode-info ed buf)`.

What the buffer's modes say about where you are: the major mode's :info (or its nearest ancestor's), then each minor mode's.

#### `mode-line`

Function: `(mode-line ed buf)`.

A line about the buffer, like Emacs's mode line: name, position, state, modes, and what the modes add.

#### `modes`

Table or value.

Major modes: name -> description table.

#### `run-hooks`

Function: `(run-hooks name & args)`.

Run hook `name`'s functions with `args`, in the order they were added.

#### `run-mode-hooks`

Function: `(run-mode-hooks ed buf)`.

Run the hooks for `buf`'s major mode and its ancestors, oldest first.

#### `set-major-mode`

Function: `(set-major-mode ed buf name)`.

Put `buf` in major mode `name`: clear its own settings (all but permanent ones) and minor modes, then run the mode hooks.

#### `set-minor-mode`

Function: `(set-minor-mode ed buf name on)`.

Switch minor mode `name` on or off in `buf`, running its hook.

## `dot/native.janet`

#### `n/engine`

Table or value.

janet-braille's Dot interface (braille/compat), or nil if it isn't installed.

#### `n/janet-table-dirs`

Function: `(n/janet-table-dirs)`.

Where janet-braille tables are looked for by name: Dot's own tables folder, then the tables installed with janet-braille.

#### `n/janet-table?`

Function: `(n/janet-table? name)`.

True if a table name is a janet-braille table (one file ending .janet).

#### `n/louis-list-tables`

Function: `(n/louis-list-tables)`.

liblouis's tables, then the janet-braille tables found by name.

#### `n/louis-translate`

Function: `(n/louis-translate tables text &opt cursor modes typeforms)`.

Translate text to braille. `typeforms`, for liblouis tables only, gives each code point's emphasis: 1 italic, 2 underline, 4 bold, 0x1000 no contractions.

#### `n/resolve-janet-table`

Function: `(n/resolve-janet-table name)`.

The path of a janet-braille table named `name`: as given if that exists, else found in janet-table-dirs.

## `dot/paths.janet`

#### `absolute`

Function: `(absolute p)`.

A path as an absolute one: ~ expanded, the current folder put before a relative one, and . and .. worked out.

#### `expand-home`

Function: `(expand-home p)`.

Turn a leading ~ into the home folder.

#### `extension`

Function: `(extension p)`.

A file name's extension, in lower case and without the dot: docx for Notes.DOCX; the empty string if it has none.

#### `folder-of`

Function: `(folder-of p)`.

The folder a path is in, without a trailing slash: /a/b for /a/b/c, / for /a, . for a bare name.

#### `stem`

Function: `(stem p)`.

A path without its file name's extension: /a/notes for /a/notes.txt.

## `dot/places.janet`

#### `place-key`

Function: `(place-key buf)`. *Import* its file to use it.

What a buffer's place is filed under: the path of its file, or of the document it shows. Nil for buffers that aren't a file.

#### `places`

Function: `(places)`. *Import* its file to use it.

Every remembered place: path -> @{:line :col :total :time :bookmarks}.

#### `remember`

Function: `(remember ed buf)`. *Import* its file to use it.

Note where the cursor is in `buf`, if it shows a file.

## `dot/render.janet`

#### `r/block-of`

Function: `(r/block-of buf l)`.

The block holding line `l`: \[first last] line numbers.

#### `r/layout-block`

Function: `(r/layout-block buf [a z] width &opt cursor)`.

Display lines for block \[a z], wrapped to `width`: an array of {:cells @\[...] :positions @\[\[line col] per cell] :start pos}. `cursor`, a position in the block, is passed on to the view.

#### `r/locate`

Function: `(r/locate buf pos width &opt cursor)`.

Where position `pos` is shown: {:block \[a z] :lines display-lines :k index :cell cell}. Pass `cursor` to render the block for the cursor.

#### `complete-key`

Table or value.

The most lines of text reflowed as one block. A longer paragraph is laid out in chunks of this many lines, counted from its start, so a book without blank lines stays quick to edit.

#### `r/next-display-line`

Function: `(r/next-display-line buf pos width)`.

Start of the display line after the one showing `pos`, or nil.

#### `r/previous-display-line`

Function: `(r/previous-display-line buf pos width)`.

Start of the display line before the one showing `pos`, or nil.

#### `r/render-buffer`

Function: `(r/render-buffer buf width blink-on &opt mark-on)`.

Render the display line holding the cursor into `width` cells. `blink-on` shows the cursor; `mark-on` shows the mark in :mark style (it may blink at its own rate, or be steady). Returns {:dots buffer :positions @\[pos per cell] :width width}; :positions is how routing keys find the text under a cell (nil over pending input).

#### `r/render-text`

Function: `(r/render-text text width &opt tlist segment)`.

Translate a print string for display (messages, prompts): the segment-th display segment of it, broken at words (the first if not given).

#### `r/route->pos`

Function: `(r/route->pos frame cell)`.

The position under display cell `cell` of a frame from render-buffer, or nil (pending input, or past the text).

#### `r/segment-for`

Function: `(r/segment-for segs c width)`.

The segment that shows cell `c`. A cursor just past a full last segment gets an empty segment of its own.

#### `r/segments`

Function: `(r/segments cells width)`.

Break `n` cells into display segments of at most `width`, breaking after a blank cell when possible. Returns an array of \[start end].

#### `r/sentence-units`

Function: `(r/sentence-units cps)`.

Code point ranges \[start end] splitting print `text` after each sentence: a lower-case letter, \[.!?], perhaps closing quotes or brackets, spaces, then a capital (or an opening quote or bracket and a capital). Each range keeps the spaces after it.

#### `r/text-segments`

Function: `(r/text-segments text width &opt tlist)`.

The display segments of a print string: \[start end] cell ranges, broken at words, `width` cells at most.

#### `r/wrap-mode`

Function: `(r/wrap-mode buf)`.

The buffer's wrapping: :lines or :reflow.

## `dot/settings.janet`

#### `check-value`

Function: `(check-value name value)`.

Error unless `value` is acceptable for setting `name`.

#### `choices-of`

Function: `(choices-of s)`.

The choices of a :choice or :set setting.

#### `cycle-limit`

Table or value.

A :choice with at most this many choices cycles; more get a menu.

#### `declare-setting`

Function: `(declare-setting name dflt docstring &named type choices nullable check group safe permanent)`.

Declare a setting. Options: :type (see Types; :data if not given), :choices, :nullable, :check, :group (:dot if not given), :safe, true if folder and file settings may set it, and :permanent, true if a buffer's own value survives a change of major mode.

#### `declared-hooks`

Variable.

Functions called with a setting's name when it is declared.

#### `defgroup`

Macro: `(defgroup name docstring & opts)`.

(defgroup name "doc" :parent :dot)

#### `defsetting`

Macro: `(defsetting name dflt docstring & opts)`.

(defsetting name default "doc" :type :choice :choices \[...] :group g :safe true)

#### `folder-files`

Function: `(folder-files path)`.

The .dot files that apply to `path`, nearest folder first.

#### `glob-match?`

Function: `(glob-match? pattern name)`.

True if file name `name` matches glob `pattern`, ignoring case: \* any run of characters, ? any one. A pattern starting with a dot and with no wildcards is a suffix (".janet" is "\*.janet").

#### `glob-weight`

Function: `(glob-weight pattern)`.

How specific a glob is: its characters other than wildcards.

#### `global`

Table or value.

Global values, over the declared defaults.

#### `group-members`

Function: `(group-members g)`.

The groups and settings directly in group `g`, each sorted by name: \[subgroups settings].

#### `groups`

Table or value.

Groups: name -> {:doc :parent}.

#### `header-settings`

Function: `(header-settings text)`.

The text after "dot:" on one of a file's first three lines, or nil. The comment around it does not matter: "\# dot: {...}", "\<!-- dot: {...} -->" and so on.

#### `kill-all-locals`

Function: `(kill-all-locals buf)`.

Drop all of `buf`'s own values except permanent ones, as a change of major mode does.

#### `kill-local`

Function: `(kill-local buf name)`.

Drop `buf`'s own value, so it inherits again.

#### `load-file-settings`

Function: `(load-file-settings buf path text)`.

Read the settings that apply to a buffer visiting `path` from its sidecar or header and its folders. Sets :file-settings, :folder-settings and maybe :mode on `buf`: the file's own :mode, else the nearest folder's :file-modes mapping for the file's name, else the mode it already has. `text` is the file's contents (for the header). Returns a list of problems, if any.

#### `minor-mode-settings`

Table or value.

Values by minor mode: mode -> table.

#### `mode-chain`

Function: `(mode-chain mode)`.

A major mode and its ancestors, the mode itself first.

#### `mode-parents`

Table or value.

Each major mode's parent, if it has one (see modes.janet): a mode inherits its parent's settings and keys.

#### `mode-settings`

Table or value.

Values by major mode: mode -> table.

#### `registry`

Table or value.

Declared settings: name -> {:default :doc :check :safe}.

#### `set-for-mode`

Function: `(set-for-mode mode name value)`.

Set a value for every buffer in major mode `mode`.

#### `set-local`

Function: `(set-local buf name value)`.

Give `buf` its own value of a setting.

#### `setting`

Function: `(setting buf name)`.

The value of setting `name` for `buf` (buf may be nil for global).

#### `setting-source`

Function: `(setting-source buf name)`.

Where the value of `name` for `buf` comes from, as text.

#### `type-ok?`

Function: `(type-ok? s value)`.

True if `value` suits setting description `s`.

#### `value-text`

Function: `(value-text value)`.

A setting value as Customise shows it: on, off, none, plain words.

## `dot/shell.janet`

#### `console`

Table or value. *Import* its file to use it.

How consoles are found and changed: the file naming the one showing, and the program that changes it.

#### `current-console`

Function: `(current-console)`. *Import* its file to use it.

The number of the console showing, or nil where there are none.

#### `buffer-folder`

Function.

The folder a buffer's shell commands run in.

#### `run-and-wait`

Function: `(run-and-wait ed command dir)`. *Import* its file to use it.

Run a shell command in `dir` and wait: {:out :status}. From the event loop, spc+z stops it (an error, as cancelling is).

#### `start-async`

Function: `(start-async ed command dir)`. *Import* its file to use it.

Run a shell command in the background, its output going to \*Async Shell Output\*. Returns the process.

#### `stop-process`

Function: `(stop-process proc)`. *Import* its file to use it.

Stop a process and everything it started: a shell command is often a shell with the real work running under it.

#### `switch-console`

Function: `(switch-console k)`. *Import* its file to use it.

Show console `k`.

#### `tidy`

Function: `(tidy text)`. *Import* its file to use it.

Output without colour codes and carriage returns.

## `dot/tables.janet`

#### `tables/add-rule`

Function: `(tables/add-rule mode dir rule)`.

Add a liblouis rule to a mode's pending rules. Returns \[true nil] or \[false message]; a rejected rule is not kept.

#### `tables/config-dir`

Function: `(tables/config-dir)`.

Where Dot keeps its files: $DOT\_HOME, else ~/.dot.d.

#### `tables/discard-rules`

Function: `(tables/discard-rules mode dir)`.

Drop pending rules.

#### `tables/flatten-table`

Function: `(tables/flatten-table name &opt from seen)`.

The lines of a table with every include replaced by the included table's lines, recursively, so the result stands alone. A table included twice is copied once.

#### `tables/has-user-rules?`

Function: `(tables/has-user-rules? mode dir)`.

True if a mode has user rule files for a direction.

#### `tables/merge-rules`

Function: `(tables/merge-rules mode dir)`.

Fold a mode's saved rules into a standalone copy of its base table (includes inlined), make that the mode's base, and empty the saved rules. The new table is tables/\<mode>-\<dir>.ctb and can be forked again.

#### `tables/mode-tables`

Table or value.

Base tables by mode. Edit from Dot to change a mode's defaults.

#### `tables/reload`

Function: `(tables/reload)`.

Make liblouis reload every table from file.

#### `tables/resolve-table`

Function: `(tables/resolve-table name &opt from)`.

Path of table `name`, looked for beside `from` (a table that includes it), then in liblouis's folders.

#### `tables/rule-file`

Function: `(tables/rule-file mode dir which)`.

Path of a user rule file. which is :saved or :pending.

#### `tables/save-rules`

Function: `(tables/save-rules mode dir)`.

Move pending rules into the saved file. Newer rules go first, so they win over older ones for the same string.

#### `tables/state`

Table or value.

Bumped whenever tables reload, so caches can tell.

#### `tables/table-dirs`

Function: `(tables/table-dirs)`.

Folders liblouis finds tables in: $LOUIS\_TABLEPATH, then the folder of its installed tables.

#### `tables/table-list`

Function: `(tables/table-list mode dir)`.

The table list for a mode and direction (:in :out :isearch). A janet-braille table (a .janet file) is used alone: its rules are Janet, written in the table file itself.

## `dot/writing.janet`

#### `count-text`

Function: `(count-text cps)`. *Import* its file to use it.

Words, characters and lines in code points: {:words :characters :lines}. A word is a run of anything but spaces (blank cells, in braille).

#### `export`

Function: `(export buf path)`. *Import* its file to use it.

Write buffer `buf` to `path` in the format its name ends in.

#### `learn`

Function: `(learn sp word)`. *Import* its file to use it.

Add a word to your own dictionary, for good.

#### `misspellings`

Function: `(misspellings sp line)`. *Import* its file to use it.

The words in `line` the checker doesn't know, in order: \[{:word :suggestions}].

#### `plain-tree`

Function: `(plain-tree buf)`. *Import* its file to use it.

A pandoc tree for a buffer of plain text.

#### `search-folder`

Function: `(search-folder dir text &opt limit)`. *Import* its file to use it.

Lines containing `text` (case ignored) in the files under `dir`: \[{:path :line :text}]. Hidden files, binary files and very big ones are skipped.

#### `start-speller`

Function: `(start-speller buf)`. *Import* its file to use it.

Start the spelling checker for a buffer's settings. Returns a table to pass to misspellings, learn and stop-speller.

## `native/dotnative.c`

#### `n/brlapi-close`

Function: `(n/brlapi-close h)`.

Close the connection.

#### `n/brlapi-enter-tty`

Function: `(n/brlapi-enter-tty h &opt tty raw?)`.

Take the display.

#### `n/brlapi-fd`

Function: `(n/brlapi-fd h)`.

Connection file descriptor.

#### `n/brlapi-info`

Function: `(n/brlapi-info h)`.

Driver, model and display size.

#### `n/brlapi-leave-tty`

Function: `(n/brlapi-leave-tty h)`.

Release the display.

#### `n/brlapi-open`

Function: `(n/brlapi-open &opt host auth)`.

Connect to BRLTTY.

#### `n/brlapi-read-key`

Function: `(n/brlapi-read-key h &opt timeout-ms)`.

Read one key event.

#### `n/brlapi-write-dots`

Function: `(n/brlapi-write-dots h dots)`.

Show dot patterns.

#### `louis-back-translate`

Function: `(louis-back-translate tables braille &opt cursor modes)`. *Import* its file to use it.

Back-translate Unicode braille to print.

#### `louis-check-table`

Function: `(louis-check-table tables)`. *Import* its file to use it.

True if the table list compiles.

#### `louis-compile-string`

Function: `(louis-compile-string tables rule)`. *Import* its file to use it.

Add a rule to compiled tables in memory.

#### `louis-free`

Function: `(louis-free)`. *Import* its file to use it.

Drop compiled tables so they reload from file.

#### `louis-list-tables`

Function: `(louis-list-tables)`. *Import* its file to use it.

Paths of the tables liblouis knows.

#### `louis-messages`

Function: `(louis-messages)`. *Import* its file to use it.

Return and clear liblouis's warnings and errors.

#### `louis-translate`

Function: `(louis-translate tables text &opt cursor modes)`. *Import* its file to use it.

Translate print to braille with positions.

#### `n/louis-version`

Function: `(n/louis-version)`.

liblouis version string.

#### `n/utf8-decode`

Function: `(n/utf8-decode s)`.

Decode UTF-8 bytes into an array of code points.

#### `n/utf8-encode`

Function: `(n/utf8-encode cps)`.

Encode code points as a UTF-8 string.

#### `n/utf8-length`

Function: `(n/utf8-length s)`.

Number of code points in a UTF-8 string.

# Not yet described

Names code can reach that have no description in the source yet.

- `add-buffer (dot/editor.janet)`
- `apps-dir (dot/config.janet)`
- `async-buffer-name (dot/shell.janet)`
- `b/char-backward (dot/buffer.janet)`
- `b/char-forward (dot/buffer.janet)`
- `b/goto (dot/buffer.janet)`
- `b/insert-string (dot/buffer.janet)`
- `b/line-at (dot/buffer.janet)`
- `b/line-backward (dot/buffer.janet)`
- `b/line-count (dot/buffer.janet)`
- `b/line-forward (dot/buffer.janet)`
- `b/line-length (dot/buffer.janet)`
- `b/line-string (dot/buffer.janet)`
- `b/ordered (dot/buffer.janet)`
- `b/point (dot/buffer.janet)`
- `b/pos< (dot/buffer.janet)`
- `b/source-format (dot/buffer.janet)`
- `b/undo-boundary (dot/buffer.janet)`
- `b/undo-limit (dot/buffer.janet)`
- `b/word-backward (dot/buffer.janet)`
- `b/word-forward (dot/buffer.janet)`
- `buffer-completer (dot/commands.janet)`
- `cancel-key (dot/editor.janet)`
- `cells/braille-cp? (dot/cells.janet)`
- `cells/brf-chars (dot/cells.janet)`
- `cells/dots-7-8 (dot/cells.janet)`
- `command-completer (dot/commands.janet)`
- `common-prefix (dot/editor.janet)`
- `complete-command (dot/commands.janet)`
- `complete-key (dot/editor.janet)`
- `current (dot/editor.janet)`
- `custom-file (dot/config.janet)`
- `declare-group (dot/settings.janet)`
- `dir? (dot/files.janet)`
- `doc/render-blocks (dot/document.janet)`
- `drafts-dir (dot/mail.janet)`
- `entry-here (dot/files.janet)`
- `event-key (dot/editor.janet)`
- `f/braille-canonical? (dot/formats.janet)`
- `f/cache-limit (dot/formats.janet)`
- `f/define-format (dot/formats.janet)`
- `f/separator (dot/formats.janet)`
- `f/view-of (dot/formats.janet)`
- `games-dir (dot/fiction.janet)`
- `handle-event (dot/editor.janet)`
- `humanware-keys (dot/keys.janet)`
- `init-file (dot/config.janet)`
- `lookup-in (dot/editor.janet)`
- `mail-dir (dot/mail.janet)`
- `major-keymap (dot/editor.janet)`
- `message-log-limit (dot/editor.janet)`
- `minor-mode-on? (dot/modes.janet)`
- `mode-title (dot/modes.janet)`
- `n/louis-back-translate (dot/native.janet)`
- `n/louis-check-table (dot/native.janet)`
- `n/louis-compile-string (dot/native.janet)`
- `n/louis-free (dot/native.janet)`
- `n/louis-messages (dot/native.janet)`
- `new-editor (dot/editor.janet)`
- `new-story-buffer (dot/fiction.janet)`
- `output-buffer-name (dot/shell.janet)`
- `places-file (dot/places.janet)`
- `poll-interval (dot/display.janet)`
- `read-arg (dot/editor.janet)`
- `reconnect-interval (dot/display.janet)`
- `redraw (dot/editor.janet)`
- `relist (dot/files.janet)`
- `remove-hook (dot/modes.janet)`
- `run-leave (dot/editor.janet)`
- `save-dir (dot/fiction.janet)`
- `self-insert (dot/editor.janet)`
- `set-global (dot/settings.janet)`
- `size-text (dot/files.janet)`
- `state (dot/config.janet)`
- `stop-speller (dot/writing.janet)`
- `story? (dot/fiction.janet)`
- `sync (dot/mail.janet)`
- `tables/merged-file (dot/tables.janet)`
- `tables/pending-rules (dot/tables.janet)`
- `tables/saved-rules (dot/tables.janet)`
- `tables/table-dir (dot/tables.janet)`
- `terminal-display (dot/display.janet)`
- `test-display (dot/display.janet)`
- `trash-dir (dot/files.janet)`
- `what (dot/files.janet)`
