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
# Override PREFIX or the pkg-config names if your libraries live elsewhere,
# e.g. on macOS with Homebrew:  make PREFIX=/opt/homebrew

PREFIX ?= /usr/local
CC ?= cc
CFLAGS ?= -O2 -g -Wall -Wextra -std=c99 -fPIC
JANET_CFLAGS ?= -I$(PREFIX)/include/janet -I$(PREFIX)/include
LIBS ?= -L$(PREFIX)/lib -lbrlapi -llouis -lpcre2-32

UNAME := $(shell uname -s)
ifeq ($(UNAME),Darwin)
  SHARED = -bundle -undefined dynamic_lookup
else
  SHARED = -shared
  # Look in PREFIX/lib before the system's libraries, so a distribution
  # libbrlapi pulled in by some other package (QEMU's, say) doesn't
  # shadow the BRLTTY that is running, with its own key file.
  RPATH = -Wl,-rpath,$(PREFIX)/lib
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

# Install Dot for you, in your Dot folder, with no sudo:
#
#   ~/.dot.d/bin/dot           the command (put ~/.dot.d/bin on your PATH),
#                              and any mail programs built here
#   ~/.dot.d/janet             Dot's Janet source, and nothing else
#   ~/.dot.d/doc               Dot's documents and its licence
#   ~/.dot.d/lib               the native shim
#
# Dot looks for its shim in build/ beside its source, so janet/build is
# a link to lib. Installing writes only these, and never your own files
# (init.janet, custom.janet, autoload, tables, claude, games...).
# DOT_HOME sets another Dot folder.
DOT_HOME ?= $(HOME)/.dot.d
OWN_JANET = $(DOT_HOME)/janet
OWN_DOC = $(DOT_HOME)/doc
OWN_LIB = $(DOT_HOME)/lib
OWN_BIN = $(DOT_HOME)/bin
DOCS = doc/reference.md doc/janet-reference.md doc/manual.md doc/hacking.md doc/backgammon.md COPYING

install: build/dotnative.so
	mkdir -p $(OWN_BIN) $(OWN_JANET)/dot $(OWN_DOC) $(OWN_LIB)
	cp dot.janet keylog.janet $(OWN_JANET)/
	cp $(DOCS) $(OWN_DOC)/
	# The documents used to be in janet/doc.
	rm -rf $(OWN_JANET)/doc
	rm -f $(OWN_JANET)/dot/*.janet
	cp dot/*.janet $(OWN_JANET)/dot/
	# Dot's own small liblouis tables (dot-undefined.uti)
	rm -rf $(OWN_JANET)/dot/tables
	mkdir -p $(OWN_JANET)/dot/tables
	cp dot/tables/* $(OWN_JANET)/dot/tables/
	# A Dot that's running has the old one in use: replaced, not written over.
	rm -f $(OWN_LIB)/dotnative.so
	cp build/dotnative.so $(OWN_LIB)/
	# Only the mail programs make mail builds: the apps install their own.
	for p in neverest himalaya; do if [ -f build/bin/$$p ]; then cp build/bin/$$p $(OWN_BIN)/; fi; done
	rm -rf $(OWN_JANET)/build
	ln -s ../lib $(OWN_JANET)/build
	printf '#!/bin/sh\nexec janet "%s/dot.janet" "$$@"\n' "$(OWN_JANET)" > $(OWN_BIN)/dot
	chmod 755 $(OWN_BIN)/dot

# Only what make install put there.
uninstall:
	rm -f $(OWN_BIN)/dot $(OWN_JANET)/dot.janet $(OWN_JANET)/keylog.janet $(OWN_LIB)/dotnative.so
	rm -rf $(OWN_JANET)/dot $(OWN_JANET)/build
	cd $(OWN_DOC) 2>/dev/null && rm -f $(notdir $(DOCS)) || true

# Dot used to install for everyone, under /usr/local; this takes that
# copy away (sudo make uninstall-system), so ~/.dot.d/bin/dot is the one
# you run.
uninstall-system:
	rm -f $(PREFIX)/bin/dot
	rm -rf $(PREFIX)/share/dot $(PREFIX)/lib/dot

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

.PHONY: test clean mail install uninstall uninstall-system reference janet-reference
