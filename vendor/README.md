# vendor - other people's code that Dot is built with

These are copies, kept as they came, under their own licences (both
MIT; see each folder's LICENSE). The dot command (launcher/dot.c, `make
build/dot`) compiles them in or carries them, so that Dot needs no
Janet installed and has all its Janet dependencies in the one program.

- `janet/` - Janet 1.43.0 (commit 538f2579): `janet.c`, the single-file
  source from Janet's `build/c`, with `janet.h` and `janetconf.h`.
- `spork/` - from spork 1.3.0 (commit c55a6f2): the modules Dot uses,
  and those they use in turn. `json.c` and `rawterm.c` are compiled
  into the dot command; `path.janet`, `sh.janet`, `argparse.janet` and
  `netrepl.janet` (with `getline.janet`, `msg.janet`, `ev-utils.janet`
  and `generators.janet`, which it uses) are carried in it as text,
  made into a C header by `launcher/embed.awk`, and compiled when first
  imported. A spork module added here is carried too.

To move to a newer Janet, copy those three files from a release's
build, then run the tests both ways: `make test`, and with the dot
command, `DOT_ROOT=$PWD build/dot --janet test/run.janet`.
