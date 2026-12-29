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

build/dotnative.so: native/dotnative.c
	mkdir -p build
	$(CC) $(CFLAGS) $(JANET_CFLAGS) $(SHARED) -o $@ $< $(LIBS) $(RPATH)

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
#   PREFIX/bin/dot          the command
#   PREFIX/share/dot        Dot's Janet source, its own liblouis tables,
#                           and under doc/ its documents
#   PREFIX/lib/dot          the native shim, and under bin/ any mail
#                           programs built here
#
# Dot looks for its shim and helper programs in build/ beside its
# source, so share/dot/build is a link to lib/dot. Your own files are
# in your Dot folder, ~/.dot.d, and installing never touches them.
# DESTDIR, if set, is put in front of it all, for packaging.
PREFIX ?= /usr/local
BINDIR = $(DESTDIR)$(PREFIX)/bin
SHAREDIR = $(DESTDIR)$(PREFIX)/share/dot
LIBDIR = $(DESTDIR)$(PREFIX)/lib/dot
DOCS = doc/reference.md doc/janet-reference.md doc/manual.md doc/hacking.md doc/backgammon.md COPYING

install: build/dotnative.so
	mkdir -p $(BINDIR) $(SHAREDIR)/dot/tables $(SHAREDIR)/doc $(LIBDIR)
	cp dot.janet keylog.janet $(SHAREDIR)/
	rm -f $(SHAREDIR)/dot/*.janet $(SHAREDIR)/dot/tables/*
	cp dot/*.janet $(SHAREDIR)/dot/
	cp dot/tables/* $(SHAREDIR)/dot/tables/
	cp $(DOCS) $(SHAREDIR)/doc/
	# A Dot that's running has the old one in use: replaced, not written over.
	rm -f $(LIBDIR)/dotnative.so
	cp build/dotnative.so $(LIBDIR)/
	# Only the mail programs make mail builds: the apps install their own.
	for p in neverest himalaya; do if [ -f build/bin/$$p ]; then mkdir -p $(LIBDIR)/bin && cp build/bin/$$p $(LIBDIR)/bin/; fi; done
	rm -rf $(SHAREDIR)/build
	ln -s ../../lib/dot $(SHAREDIR)/build
	printf '#!/bin/sh\nexec janet "%s/share/dot/dot.janet" "$$@"\n' "$(PREFIX)" > $(BINDIR)/dot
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

.PHONY: test clean mail install uninstall uninstall-old reference janet-reference
