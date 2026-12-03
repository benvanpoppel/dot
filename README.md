# Dot
A Braille-only editing, task and hacking environment.

Dot is still very much alpha, but it appears to keep its core promise already and do its core business quite well.

Dot has a distinctly Emacs-like flavour, in the sense of having a layered command-driven interface with buffers as the primary object the user cares about, and of being extensible programmatically. The aim is that the casual user can be just that however, and blithely unconcerned with history. Dot's choices should make intuitive sense to that user as much as possible and, where they don't, the reasons *must* make sense.

Dot's raison d'être is to unburden Braille-users by providing an environment that is direct and immediate. It should not require "navigation" in the screen-reader sense. The user does not select, they command. When they do, the result should be where they expect to find it. Even dedicated Braille note-takers commonly defy this principle, and opt to treat emulating a gui-style application structure on a 40-character line of Braille as some kind of gold standard. This just ensures that navigation fatigue follows that user wherever they go. Their effort still gets split between getting to and from where they want to be, and doing the thing they went there for.

Dot should just work. The things you want to do in Dot should just work. That's why I already love using it, anyway.

Dot is largely written in the Janet language (excepting some c code to coordinate Braille translation and communication with the display). Coding has generally been delegated to an AI agent, without which the horizon would be as close as Dot ever got, so I'm disinclined to apologise.

Buffers are either canonical Braille buffers, where no translation to or from print occurs, or print buffers, where print and Braille content is kept synchronised. The environment self-documents, using a suite of commands to find out what things do, where they are, and where you are. Janet, like Lisp, is homoiconic, so forms in a buffer can be arbitrarily evaluated, allowing modification from within by the initiated.

## What You Need
You will need a Braille display (at this stage, one with an integrated Perkins keyboard) and a computer to connect it to. Dot has been tested on a Raspberry Pi 5 with a Humanware Brailliant BI40X. Expanding that franchise is one of Dot's many priorities. If another display works, you should be able to drive Dot with chorded commands (space with Braille dots) in the short term, until you bind its other controls to something useful.

## Building

You will need the following installed/built on your system:
- Janet - a lightweight, Lisp-like programming language.
- JPM - the Janet Package Manager. This can be built from the Janet source repository or got separately.
- BRLTTY - contains drivers for a large number of Braille displays. In particular Dot uses the BRLAPI library to take control of the display, talk to it, and send text to it. If building from source, you'll already have it. If not, make sure you have the development headers for BRLAPI installed from whatever package on your system has them.
- Liblouis - the increasingly ubiquitous Braille translation library.
- Optionally, the janet-braille translation engine written to work with Dot itself.  At the moment, mainly useful people who want to read and write in Grade 3 Modern (G3M) English Braille.
- Pandoc - this provides all the file conversion utilities so documents can be viewed in a WYSIWYG fashion, not just as source.
- Himalaya and Neverest, if you want to use Dot's email client. These can be fetched and built with `make mail`, provided you have Rust and Cargo installed on your system.
- chromium-headless-shell, if you want to read web pages in Dot (`sudo apt install chromium-headless-shell`).
- curl and gzip, for fetching books from Project Gutenberg; most systems already have them.
- Claude Code, if you wish to run Claude sessions from inside Dot. There is no make command for this as it requires some manual setup at this stage before it can be got working.

```
jpm deps        # installs spork, Janet's library of extras (may need sudo)
make            # builds the C-to-Janet shim for BRLAPI, Liblouis and UTF8 handling into build/dotnative.so
make test       # runs the tests (janet test/run.janet 07 runs one file)
make install    # installs per user off the directory ~/.dot.d
```

## Installing

`make install`, with no sudo, puts Dot in your Dot folder, `~/.dot.d`.

Ensure your user belongs to the brlapi group, to enable Dot to grab the display away from BRLTTY on whatever console you are logged in on. Alternatives are to add your username to the auth API parameter in brltty.conf or, possibly, simply to chown the brlapi.key file so it belongs to you. The first is the most seamless solution.

Add ~/.dot.d/bin to your PATH and entering `dot` should start dot. You can of course include any number of filenames on the command line. The BRLTTY and BRLAPI documentation have more details.

## Other displays

Everything Dot needs is on the braille keyboard: every command has a
chord or a name, and spc+2 and spc+5 pan. So any display with a braille
keyboard that BRLTTY drives should work, at least well enough for you to bind more of the display's controls to do something useful and comfortable.

## Running without a display

```
janet dot.janet --display terminal
```

The line is printed as Unicode braille whenever it changes. Type lines of
space-separated tokens: `d145` (dots 1-4-5), `_` (space), `c14` (space +
dots 1-4), `r5` (routing key 5), `sr5` (space + routing key 5),
`k:thumb-left`, Unicode braille like `⠓⠊`, or `t:hello` (print text typed
through computer braille).

## Braille Translation
~/.dot.d/tables includes any user translation tables for Liblouis or, if it is installed, the janet-braille engine. This directory is searched before the system ones.

## Documentation
The following key commands should be enough to get you exploring. Many of these will be familiar to Emacs users:
- Spc+x: execute a named command;
- Spc+h k: describe what a control or key-sequence does;
- Spc+h w: report any key bindings for the named command;
- Spc+h c: describe a named command;
- Spc+h f: describe a Janet function;
- Spc+h d d: view the Dot manual;
- Spc+h d j: view the collated Janet language reference;
- Spc+h d l: view Dot's licence.

A hacking guide, the Dot user manual and the complete reference of Dot's API, such as it is, are all under `~/.dot.d/doc`. Most of these are largely auto-generated and are in desperate need of human love. Watch this space. In the meantime, I hope Dot becomes playground, sanctuary and productive workhorse for you, whatever you choose to do with it!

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
