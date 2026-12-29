# Makefile - building the native shim, installing Dot, and writing its
# references
#
# This file is part of Dot.
#
# Dot is free software; you are free to copy and/or modify it under the
# terms of the GNU General Public License (GPL) as published by the Free
# Software Foundation - version 3 or, at your option, any later version.
#
# Dot is distributed in the hope that it will be useful, but without any
# warranty; without even the implied warranty of merchantability or
# fitness for a particular purpose. See the file COPYING for further
# details.

# Dot - build the native shim.
#
# Override DEPS or the pkg-config names if your libraries live elsewhere,
# e.g. on macOS with Homebrew:  make DEPS=/opt/homebrew

# Where Janet, BRLTTY's BrlAPI, liblouis and PCRE2 are, for building.
DEPS ?= /usr/local
CC ?= cc
CFLAGS ?= -O2 -g -Wall -Wextra -std=c99 -fPIC
JANET_CFLAGS ?= -I$(DEPS)/include/janet -I$(DEPS)/include
LIBS ?= -L$(DEPS)/lib -lbrlapi -llouis -lpcre2-32

UNAME := $(shell uname -s)
ifeq ($(UNAME),Darwin)
  SHARED = -bundle -undefined dynamic_lookup
else
  SHARED = -shared
  # Look in DEPS/lib before the system's libraries, so a distribution
  # libbrlapi pulled in by some other package (QEMU's, say) doesn't
  # shadow the BRLTTY that is running, with its own key file.
  RPATH ?= -Wl,-rpath,$(DEPS)/lib
endif

all: build/dotnative.so build/dot

build/dotnative.so: native/dotnative.c
	mkdir -p build
	$(CC) $(CFLAGS) $(JANET_CFLAGS) $(SHARED) -o $@ $< $(LIBS) $(RPATH)

# The dot command: Janet (vendor/janet, a release's single-file source),
# Dot's native module and spork's JSON and rawterm compiled into one
# program, with the spork modules written in Janet carried as text, so
# that Dot needs no Janet installed. Each module's entry gets a name of
# its own. Janet libraries on the system are looked for in
# DEPS/lib/janet, or $JANET_PATH.
LAUNCHER_CFLAGS ?= -O2 -std=c99 -Wall -fPIC
JANET_LIBS ?= -lm -lpthread -ldl
VENDOR_JANET = -Ivendor/janet

build/launcher/janet.o: vendor/janet/janet.c vendor/janet/janet.h vendor/janet/janetconf.h
	mkdir -p build/launcher
	$(CC) $(LAUNCHER_CFLAGS) $(VENDOR_JANET) -c -o $@ $<

build/launcher/dotnative.o: native/dotnative.c vendor/janet/janet.h
	mkdir -p build/launcher
	$(CC) $(LAUNCHER_CFLAGS) $(VENDOR_JANET) -I$(DEPS)/include -DJANET_ENTRY_NAME=dotnative_entry -c -o $@ $<

build/launcher/json.o: vendor/spork/json.c vendor/janet/janet.h
	mkdir -p build/launcher
	$(CC) $(LAUNCHER_CFLAGS) $(VENDOR_JANET) -DJANET_ENTRY_NAME=spork_json_entry -c -o $@ $<

build/launcher/rawterm.o: vendor/spork/rawterm.c vendor/janet/janet.h
	mkdir -p build/launcher
	$(CC) $(LAUNCHER_CFLAGS) -D_DEFAULT_SOURCE $(VENDOR_JANET) -DJANET_ENTRY_NAME=spork_rawterm_entry -c -o $@ $<

# The spork modules written in Janet, carried in the program as text.
EMBEDDED = $(wildcard vendor/spork/*.janet)

build/launcher/embedded.h: $(EMBEDDED) launcher/embed.awk
	mkdir -p build/launcher
	awk -f launcher/embed.awk $(EMBEDDED) > $@

build/launcher/dot.o: launcher/dot.c build/launcher/embedded.h vendor/janet/janet.h
	mkdir -p build/launcher
	$(CC) $(LAUNCHER_CFLAGS) $(VENDOR_JANET) -Ibuild/launcher -DDOT_JANET_PATH='"$(DEPS)/lib/janet"' -c -o $@ $<

# -rdynamic lets a native module an app loads find Janet in the program.
build/dot: build/launcher/dot.o build/launcher/janet.o build/launcher/dotnative.o build/launcher/json.o build/launcher/rawterm.o
	$(CC) -rdynamic $(LDFLAGS) -o $@ $^ $(LIBS) $(JANET_LIBS) $(RPATH)

test: build/dotnative.so
	janet test/test-native.janet
	janet test/run.janet

# The mail programs (Himalaya and Neverest), from source.
mail:
	tools/build-mail.sh

# Install Dot, by default for everyone on the machine (sudo make
# install); make install PREFIX=$HOME/.local installs it for you alone,
# with no sudo:
#
#   PREFIX/bin/dot          the command, with Janet, the native module
#                           and the spork modules Dot uses in it
#   PREFIX/share/dot        Dot's Janet source, its own liblouis tables,
#                           and under doc/ its documents
#   PREFIX/lib/dot          under bin/, any mail programs built here
#
# Dot looks for its helper programs in build/ beside its source, so
# share/dot/build is a link to lib/dot. Your own files are
# in your Dot folder, ~/.dot.d, and installing never touches them.
# DESTDIR, if set, is put in front of it all, for packaging.
PREFIX ?= /usr/local
BINDIR = $(DESTDIR)$(PREFIX)/bin
SHAREDIR = $(DESTDIR)$(PREFIX)/share/dot
LIBDIR = $(DESTDIR)$(PREFIX)/lib/dot
DOCS = doc/reference.md doc/janet-reference.md doc/manual.md doc/hacking.md doc/backgammon.md COPYING

install: build/dot
	mkdir -p $(BINDIR) $(SHAREDIR)/dot/tables $(SHAREDIR)/doc $(LIBDIR)
	cp dot.janet keylog.janet $(SHAREDIR)/
	rm -f $(SHAREDIR)/dot/*.janet $(SHAREDIR)/dot/tables/*
	# spork used to be installed here; it's in the dot command now.
	rm -rf $(SHAREDIR)/vendor
	cp dot/*.janet $(SHAREDIR)/dot/
	cp dot/tables/* $(SHAREDIR)/dot/tables/
	cp $(DOCS) $(SHAREDIR)/doc/
	cp vendor/janet/LICENSE $(SHAREDIR)/doc/janet-LICENSE
	cp vendor/spork/LICENSE $(SHAREDIR)/doc/spork-LICENSE
	# The native module is in the dot command now.
	rm -f $(LIBDIR)/dotnative.so
	# Only the mail programs make mail builds: the apps install their own.
	for p in neverest himalaya; do if [ -f build/bin/$$p ]; then mkdir -p $(LIBDIR)/bin && cp build/bin/$$p $(LIBDIR)/bin/; fi; done
	rm -rf $(SHAREDIR)/build
	ln -s ../../lib/dot $(SHAREDIR)/build
	# A Dot that's running has the old one in use: replaced, not written over.
	rm -f $(BINDIR)/dot
	cp build/dot $(BINDIR)/dot
	chmod 755 $(BINDIR)/dot

uninstall:
	rm -f $(BINDIR)/dot
	rm -rf $(SHAREDIR) $(LIBDIR)

# Dot used to install itself in your Dot folder; this takes that copy
# away (bin/dot, janet/, lib/ and the documents in doc/), and nothing of
# yours.
OLD_HOME = $(HOME)/.dot.d
uninstall-old:
	rm -f $(OLD_HOME)/bin/dot $(OLD_HOME)/janet/dot.janet $(OLD_HOME)/janet/keylog.janet $(OLD_HOME)/lib/dotnative.so
	rm -rf $(OLD_HOME)/janet/dot $(OLD_HOME)/janet/build
	cd $(OLD_HOME)/doc 2>/dev/null && rm -f $(notdir $(DOCS)) || true
	rmdir $(OLD_HOME)/janet $(OLD_HOME)/lib $(OLD_HOME)/doc 2>/dev/null || true

# The Debian package, built and tried in clean Debian systems with
# mmdebstrap (no sudo); it's left in build/deb. See tools/build-deb.sh.
deb:
	tools/build-deb.sh

# Dot's reference, written out from the descriptions in its source.
reference: build/dotnative.so
	mkdir -p doc
	janet tools/reference.janet > doc/reference.md

# The Janet reference: the janet-lang.org guide, read with mendoza, then
# Janet's own documentation strings. Fetches both into build/ the first
# time; make janet-reference again updates them.
JANET_SITE = build/janet-lang.org
MENDOZA = build/mendoza
janet-reference:
	if [ -d $(JANET_SITE) ]; then git -C $(JANET_SITE) pull -q --ff-only; else git clone -q --depth 1 https://github.com/janet-lang/janet-lang.org.git $(JANET_SITE); fi
	if [ -d $(MENDOZA) ]; then git -C $(MENDOZA) pull -q --ff-only; else git clone -q --depth 1 https://github.com/bakpakin/mendoza.git $(MENDOZA); fi
	janet tools/janet-reference.janet $(JANET_SITE) $(MENDOZA) > doc/janet-reference.md.new
	mv doc/janet-reference.md.new doc/janet-reference.md

clean:
	rm -rf build

.PHONY: all test clean mail deb install uninstall uninstall-old reference janet-reference
