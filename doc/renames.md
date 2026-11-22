---
title: Names changed in November 2026
---

Commands and settings outside Dot's core are now named by their module: the module, a slash, a name that doesn't repeat it. If your `init.janet` binds keys to commands or sets settings by the old names, these are the new ones. A `custom.janet` with old setting names is converted by itself.

# Commands

| Was | Is now |
| --- | --- |
| `add-bookmark` | `places/add-bookmark` |
| `archive-open` | `archives/open` |
| `archive-unpack` | `archives/unpack` |
| `async-shell-command` | `shell/async-command` |
| `bookmarks` | `places/bookmarks` |
| `check-spelling` | `writing/check-spelling` |
| `count-words` | `writing/count-words` |
| `customise` | `customise/open` |
| `customise-activate` | `customise/activate` |
| `customise-describe` | `customise/describe` |
| `customise-save` | `customise/save` |
| `customise-up` | `customise/up` |
| `document-links` | `document/links` |
| `document-outline` | `document/outline` |
| `document-route` | `document/route` |
| `empty-trash` | `files/empty-trash` |
| `export-file` | `writing/export` |
| `file-compress` | `archives/compress` |
| `file-copy` | `files/copy` |
| `file-delete` | `files/delete` |
| `file-hidden` | `files/toggle-hidden` |
| `file-manager` | `files/open` |
| `file-mark` | `files/mark` |
| `file-move` | `files/move` |
| `file-new-folder` | `files/new-folder` |
| `file-open` | `files/visit` |
| `file-refresh` | `files/refresh` |
| `file-rename` | `files/rename` |
| `file-sort` | `files/set-sort` |
| `file-unmark-all` | `files/unmark-all` |
| `fold-document` | `document/fold-all` |
| `fold-section` | `document/fold-section` |
| `games` | `fiction/stories` |
| `goto-console` | `shell/goto-console` |
| `last-reply` | `fiction/last-reply` |
| `mail` | `mail/open` |
| `mail-attach` | `mail/attach` |
| `mail-compose` | `mail/compose` |
| `mail-delete` | `mail/delete` |
| `mail-forward` | `mail/forward` |
| `mail-mailboxes` | `mail/mailboxes` |
| `mail-move` | `mail/move` |
| `mail-next` | `mail/next` |
| `mail-open` | `mail/read` |
| `mail-previous` | `mail/previous` |
| `mail-refresh` | `mail/refresh` |
| `mail-reply` | `mail/reply` |
| `mail-reply-all` | `mail/reply-all` |
| `mail-save-attachments` | `mail/save-attachments` |
| `mail-search` | `mail/search` |
| `mail-send` | `mail/send` |
| `mail-sync` | `mail/sync` |
| `mail-toggle-flag` | `mail/toggle-flag` |
| `mail-toggle-unread` | `mail/toggle-unread` |
| `md-mode` | `markdown-mode` |
| `next-console` | `shell/next-console` |
| `next-definition` | `janet/next-definition` |
| `next-reply` | `fiction/next-reply` |
| `play-story` | `fiction/play` |
| `previous-console` | `shell/previous-console` |
| `previous-definition` | `janet/previous-definition` |
| `previous-reply` | `fiction/previous-reply` |
| `prog-mode` | `program-mode` |
| `recent-files` | `places/recent-files` |
| `redisplay-document` | `document/redisplay` |
| `restart-story` | `fiction/restart` |
| `restore-from-trash` | `files/restore-from-trash` |
| `search-files` | `writing/search-files` |
| `send-key` | `fiction/send-key` |
| `set-document-table` | `document/set-table` |
| `shell-command` | `shell/command` |
| `stop-shell-commands` | `shell/stop` |
| `story-next-line` | `fiction/next-line` |
| `story-previous-line` | `fiction/previous-line` |
| `story-return` | `fiction/return` |
| `story-route` | `fiction/route` |
| `story-windows` | `fiction/windows` |
| `switch-to-async-shell-output` | `shell/show-async-output` |
| `up-form` | `janet/up-form` |
| `up-heading` | `document/up-heading` |
| `view-file` | `document/view` |
| `next-heading`, `md-next-heading` | `next-heading` (works in documents and Markdown) |
| `previous-heading`, `md-previous-heading` | `previous-heading` |

# Settings

| Was | Is now |
| --- | --- |
| `compress-format` | `archives/format` |
| `document-emphasis` | `document/emphasis` |
| `document-pandoc` | `pandoc-program` |
| `document-paragraphs` | `document/paragraphs` |
| `document-pdftotext` | `document/pdftotext-program` |
| `document-run-in-headings` | `document/run-in-headings` |
| `document-styles` | `document/styles` |
| `document-table` | `document/table` |
| `document-tables` | `document/tables` |
| `fiction-folder` | `fiction/folder` |
| `fiction-interpreters` | `fiction/interpreters` |
| `fiction-show-windows` | `fiction/show-windows` |
| `fiction-width` | `fiction/width` |
| `file-fields` | `files/fields` |
| `file-hidden` | `files/hidden` |
| `file-sort` | `files/sort` |
| `mail-account` | `mail/account` |
| `mail-attachments-folder` | `mail/attachments-folder` |
| `mail-himalaya` | `mail/himalaya-program` |
| `mail-list-size` | `mail/list-limit` |
| `mail-neverest` | `mail/neverest-program` |
| `mail-sync-minutes` | `mail/sync-minutes` |
| `mail-sync-timeout` | `mail/sync-timeout` |
| `places-kept` | `places/limit` |
| `remember-places` | `places/remember` |
| `search-file-limit` | `writing/search-limit` |
| `spell-language` | `writing/spell-language` |
| `spell-program` | `writing/spell-program` |

# Modes

| Was | Is now |
| --- | --- |
| `md` | `markdown` |
| `prog` | `program` |

# Functions

| Was | Is now |
| --- | --- |
| `doc/defstyle, document/defstyle` | `document/define-style` |
| `document/defrenderer` | `document/define-renderer` |
| `buffer/new-buffer` | `buffer/new` |
| `document/document-table` | `document/table-for` |
| `document/read-document` | `document/read` |
| `places/places` | `places/known` |
| `places/places-file` | `places/file` |
| `places/place-key` | `places/key-for` |
| `keys/key-tables` | `keys/tables` |
| `keys/key-table` | `keys/table-for` |
| `keys/key-name` | `keys/name-for` |
| `tables/config-dir` | `tables/dot-folder` |
| `tables/table-dir` | `tables/folder` |
| `tables/table-dirs` | `tables/folders` |
| `tables/resolve-table` | `tables/resolve` |
| `archives/archive-kind` | `archives/kind-of` |
| `archives/open-archive` | `archives/open` |
| `config/dot-dir` | `config/folder` |
| `display/brlapi-display` | `display/brlapi` |
| `display/terminal-display` | `display/terminal` |
| `display/test-display` | `display/test` |
| `formats/define-format` | `formats/define` |
| `register-command` | `define-command` |
| `declare-setting` | `define-setting` |
| `declare-group` | `define-group` |
| `registry` | `all-settings` |
| `janet-mode/...` | `janet/...` |
| `expose` | `removed; every module is exposed by its name` |
