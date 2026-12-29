# Dot
A Braille-only editing, task and hacking environment.

Dot is an environment that provides the features of a Braille note-taker and more, but running on a computer with attached Braille display. Having it running on an actual note-taker, existing or otherwise, is a long-term aspiration. It is still very much alpha, but it appears to keep its core promise already and do its core business quite well.

## Rationale

A Braille User Interface (BUI) is ... well, it's not very much, actually. You read what's on the refreshable Braille display, you do something to the display - like type a bunch of stuff or work the display's other controls, then you read it again to find out what happened.

If this sounds low-level and primitive, it's because it's exactly that. It doesn't get much simpler. Where it becomes a problem is when you're using the display to do something like drive a screen-reader. Mostly, or at least very often, that cycle of look-do-look-do is used to navigate with the system or some custom cursor to something interesting, rather than doing something with it. If there's a cost in terms of time, energy, enthusiasm or attention, we simply absorb it. But the cost is still there. At its worst, it can feel a lot like using an infrared telescope to check your freezer is working, instead of just being allowed to put your hand inside.

What makes matters worse is when Braille note-takers, purpose-built Braille devices, emulate the controls and layout of a vision screen, even when there's no screen there to read! So we have note-takers with buttons, imaginary menu bars, tick-boxes and the like. On one hand it's kind of understandable; screen-reader users are used to how computer applications in Windows and the Mac are laid out, and the customary display controls for interacting with them. On the other, it represents a failure of imagination around the reality of using Braille in such an environment, what workflows would be quicker and easier, and the user's own readiness and ability to learn and engage with a different paradigm.

In 1994, blind programmer and mathematician T. V. Raman began work on a speech subsystem for the Emacs editing environment. All you need to know is that his goal was not merely to make that environment navigable, but truly "speech-enabled". In an interview with Jonathan Mosen in around 1999 (not located but probably retrievable) Raman commented on the amount of effort that goes into making computer applications "pleasant for the eye to see", and observed the lack of a corresponding effort to make computer interfaces "pleasant for the ear to hear".

Dot strives toward the same goal, but from the perspective of a Braille-only interface. Starting from a Braille display with the customary controls, what is a reasonable and meaningful way to give instructions to the device? Where and how does the Braille user intuitively expect the device to respond? Where you get content a single line at a time and, in the main, can't look and do at the same time, the answer is a brutal one. A series of inputs should be enough for a request to do something useful in the real world. The output should be the answer. If the user does any scrolling it should be through objects *in the real world*: files, messages, appointments and so on. Those objects should be presented with the most important information *first*. If reasonable minds differ as to what is most important, the user should be able to tell the device what their expectations are. This is what Dot tries to do.

## How Dot Works

Like its venerable great aunt Emacs, Dot is intensely command-driven. All commands can be run by their long names. Most of them are also accessible through a layered tree of keystrokes or other control events (a bit like layered hotkeys in JAWS, but everywhere). All such key and control bindings can be changed by the user if they don't like them. A family of help commands let you find out what a keystroke does, where the keystroke for a command can be found, and go straight to the help text for a named command. Commands can also be listed according to search terms. All content can be incrementally searched. Files, command names, and other pools of listable things can be completed (like autocorrect on your phone, only under your fingers).

Also like Emacs, Dot is extensible and customisable. It is itself written in the [Janet programming language](https://janet-lang.org). Changes can range from a simple command to do something the user wants, right up to complete application programs, or add-ons for existing programs outside the Dot environment. All of this can occur from within, while Dot is running.

For non-programmers, Dot has a rich customisation system so that settings can be browsed, changed, applied and remembered for future sessions.

The hope is that, as free software, Dot's trove of functions and complete applications will be added to over time, and that those additions reflect what its community needs and wants. Aside from editing and word-processing functions, Dot already boasts a fledgling mail client, a Claude Code interface, a Project Gutenberg e-book interface, a stopwatch, the beginnings of a front end to the Chromium web browser, and four games made for one line of braille: FourFall (falling blocks), Codebreaker, backgammon, and chess against an engine.

While its interface is currently hard-wired to be in English, Dot natively uses the liblouis Braille-translation engine, and an experimental Braille-translation library written in Janet. Dot is about choice, so Braille tables may freely be edited and added to. Braille can be translated differently according to context, and separately set for input and output.

Dot's flexibility does of course also mean that, if you choose to dig deep, Dot will not try to save you from yourself. You broke it, you put it back together! If you don't choose that path, however, Dot should still just work. The things you want to do in Dot should just work. That's why I already love using it, anyway. My hope is that it will become more than just a hackers' playground, and become the place you choose to come and hang out in, just to do things without getting tired of doing them. If you write a document, read a book, play a game, or answer some emails, all without having to be conscious of having to wrestle with something, then Dot has fulfilled its mission. If it doesn't, and it's not easy to change so that it does, I want to hear about it!

## Disclosure

I am a lawyer with a family and ADHD. I do like to code, but between starting things and finishing them lurks a fraught and dizzying gulf. So these days I delegate the coding to AI, then I make sure I understand it and that it works. While in the view of some this might place my hacker cred firmly in the gutter, I'm disinclined to apologise since without it, the horizon would likely be as close as Dot ever got. I may have written the brief rather than wielded the screwdriver, but I am proud of how Dot has turned out so far. If you like it too, I'd love your help!

## How You Can Help

You can help by:
- Testing Dot and getting it working with as many Braille displays as possible;
- Finding bugs, inefficiencies and aesthetic rudeness in the code;
- Finessing the rawer aspects of the interface - anywhere where you want to zig but it zags;
- Implementing missing features and writing applications and front ends for things you want it to do.

## What You Will Need

You will need a Braille display (at this stage, one with an integrated Perkins keyboard) and a computer to connect it to. Dot has been tested on a Raspberry Pi 5 running Linux, with both a Humanware Brailliant BI40X and a HIMS Braille eMotion. Expanding that franchise is one of Dot's many priorities. If another display works, you should be able to drive Dot with chorded commands (space with Braille dots) in the short term, until you bind its other controls to something useful.

## Building

Most of Dot doesn't need to be built as such. You'll need a C compiler to build the dot command, which has Janet itself compiled into it along with the code that interfaces Janet with liblouis, BRLAPI and PCRE2. Janet's source comes with Dot, in `vendor/`, so you don't need Janet installed to build or run Dot.

You will also need the following installed/built on your system:
- Janet, JPM (the Janet Package Manager) and Spork (Janet's other repository of goodies), only if you want to run Dot's tests or work on Dot from its source folder.
- BRLTTY - contains drivers for a large number of Braille displays. In particular Dot uses the BRLAPI library to take control of the display, talk to it, and send text to it. If building from source, you'll already have it. If not, make sure you have the development headers for BRLAPI installed from whatever package on your system has them.
- Liblouis - the increasingly ubiquitous Braille translation library.
- PCRE2 - the regular expression library Dot searches and replaces with (`sudo apt install libpcre2-dev` for building Dot; its 32-bit library, libpcre2-32, is what Dot uses).
- Optionally, the janet-braille translation engine written to work with Dot itself. At the moment, mainly useful to people who want to read and write in Grade 3 Modern (G3M) English Braille. (github.com/benvanpoppel/janet-braille). This is installed as a system-wide Janet library so do `sudo jpm install` in the repo directory after cloning.
- Pandoc - this provides all the file conversion utilities so documents can be viewed in a WYSIWYG fashion, not just as source.
- Unicode's character data, for the names `describe-char` (spc+h ⠡) gives characters and emoji (`sudo apt install unicode-data`; Dot finds it in `/usr/share/unicode`, or set `unicode-data-path`). Without it, `describe-char` gives code points only.
- Himalaya and Neverest, if you want to use Dot's email client. These can be fetched and built with `make mail`, provided you have Rust and Cargo installed on your system. They seem to be somewhat version-sensitive, so the above is the recommended way to install them at the moment.
- chromium-headless-shell, if you want to read web pages in Dot (`sudo apt install chromium-headless-shell`).
- curl and gzip, for fetching books from Project Gutenberg; most systems already have them.
- Stockfish, or another chess engine that speaks UCI, if you want to play chess (`sudo apt install stockfish`).
- Universal Ctags, for `build-tags-file` to make tags tables, for going to definitions (`sudo apt install universal-ctags`).
- Claude Code, if you wish to run Claude sessions from inside Dot. There is no make command for this as it requires some manual setup at this stage before it can be got working.

```
make            # builds the dot command, with Janet and Dot's native module in it, and build/dotnative.so for the tests
make test       # runs the tests (janet test/run.janet 07 runs one file); these need Janet and spork installed (jpm deps)
sudo make install    # installs for everyone, under /usr/local
```

## Installing

`sudo make install` installs Dot for everyone on the machine: the `dot` command in `/usr/local/bin`, Dot itself in `/usr/local/share/dot` and `/usr/local/lib/dot`. To install it for yourself alone, with no sudo, use `make install PREFIX=$HOME/.local` instead, which puts the command in `~/.local/bin`. `make uninstall`, with the same PREFIX, takes it away again.

Your own files (settings, `init.janet`, tables, apps, conversations, games) are kept in your Dot folder, `~/.dot.d`, and installing never touches them.

If you installed an earlier Dot, which put itself in `~/.dot.d`, `make uninstall-old` takes that copy away, leaving your own files where they are.

Dot is built against BRLTTY, liblouis and PCRE2 in `/usr/local`. If yours are elsewhere, say where with DEPS, for example `make DEPS=/usr`.

Ensure your user belongs to the brlapi group, to enable Dot to grab the display away from BRLTTY on whatever console you are logged in on. Alternatives are to add your username to the auth API parameter in brltty.conf or, possibly, simply to chown the brlapi.key file so it belongs to you. The first is the most seamless solution. The BRLTTY and BRLAPI documentation have more details.

Entering `dot` should then start Dot (with `~/.local/bin` on your PATH, if you installed it there). You can of course include any number of filenames on the command line.

### A Debian package

`make deb` builds a Debian package of Dot, for Debian, Ubuntu or Raspberry Pi OS on the same kind of machine as yours. It needs no sudo: mmdebstrap makes a fresh Debian system to build it in, then another to install it in and check that Dot starts, and nothing is installed on your own machine. The package is left in `build/deb`; `sudo apt install ./build/deb/dot_0.1.0_arm64.deb` (with your version and machine) installs it, along with Debian's own BrlAPI, liblouis and PCRE2. It works with Debian's BRLTTY, or with one you built yourself. `tools/build-deb.sh` says more, including how to get mmdebstrap without sudo.

## Other Displays

Everything Dot needs is on the Braille keyboard: every command has a
chord or a name, and Spc+2 and Spc+5 pan. So any display with a Braille
keyboard that BRLTTY drives should work, at least well enough for you to bind more of the display's controls to do something useful and comfortable.

## Running Without a Display

```
janet dot.janet --display terminal
```

The line is printed as Unicode Braille whenever it changes. Type lines of
space-separated tokens: `d145` (dots 1-4-5), `_` (space), `c14` (space +
dots 1-4), `r5` (routing key 5), `sr5` (space + routing key 5),
`k:thumb-left`, Unicode Braille like `⠓⠊`, or `t:hello` (print text typed
through computer Braille).

## Braille Translation

`~/.dot.d/tables` holds any user translation tables for liblouis or, if it is installed, the janet-braille engine. This directory is searched before the system ones.

## Quick Start

The following key commands should be enough to get you exploring. Many of these will be familiar to Emacs users:
- Spc+x: execute a named command;
- Spc+h k: describe what a control or key-sequence does;
- Spc+h w: report any key bindings for the named command;
- Spc+h c: describe a named command;
- Spc+h f: describe a Janet function;
- Spc+h d d: view the Dot manual;
- Spc+h d j: view the collated Janet language reference;
- Spc+h d l: view Dot's licence.

## Documentation

A hacking guide, the Dot user manual and the complete reference of Dot's API, such as it is, are all under `/usr/local/share/dot/doc` (or `~/.local/share/dot/doc`), and Spc+h d opens them. Most of these are largely auto-generated and are in desperate need of human love. Watch this space.

## Applications

The following are things I've been playing with and seem to work. They need to be got into a fit state for public consumption. Links and additions will appear below shortly:
- [dot-intfiction](https://github.com/benvanpoppel/dot-intfiction) - front end to a number of Glk-enabled interactive fiction interpreters from the Gargoyle package. `make terps` and `make install` retrieve and build everything and move it into your `~/.dot.d` directory.
- [dot-inform](https://github.com/benvanpoppel/dot-inform) - partial IDE for Graham Nelson's Inform 7 interactive fiction authoring language. `make inform` and `make install` fetch and build Inform and place everything under your `~/.dot.d` directory.
- benvanpoppel/dot-bdsm - the Braille Drum Sequencer Module, a simple 8-track MIDI trigger sequencer that uses Braille cells as data.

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
