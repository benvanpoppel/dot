# Dot - build the native shim.
#
# Override PREFIX or the pkg-config names if your libraries live elsewhere,
# e.g. on macOS with Homebrew:  make PREFIX=/opt/homebrew

PREFIX ?= /usr/local
CC ?= cc
CFLAGS ?= -O2 -g -Wall -Wextra -std=c99 -fPIC
JANET_CFLAGS ?= -I$(PREFIX)/include/janet -I$(PREFIX)/include
LIBS ?= -L$(PREFIX)/lib -lbrlapi -llouis

UNAME := $(shell uname -s)
ifeq ($(UNAME),Darwin)
  SHARED = -bundle -undefined dynamic_lookup
else
  SHARED = -shared
endif

build/dotnative.so: native/dotnative.c
	mkdir -p build
	$(CC) $(CFLAGS) $(JANET_CFLAGS) $(SHARED) -o $@ $< $(LIBS)

test: build/dotnative.so
	janet test/test-native.janet
	janet test/run.janet

# The interactive fiction interpreters (glulxe and bocfel, with RemGlk).
interpreters:
	tools/build-interpreters.sh

# The mail programs (Himalaya and Neverest), from source.
mail:
	tools/build-mail.sh

# Install Dot for everyone on the machine:
#
#   $(PREFIX)/bin/dot          the command
#   $(PREFIX)/share/dot        Dot's Janet source
#   $(PREFIX)/lib/dot          the native shim, and under bin/ any
#                              interpreters and mail programs built here
#
# Dot looks for its shim and helper programs in build/ beside its
# source, so share/dot/build is a link to lib/dot.
# DESTDIR, if set, is put in front of it all, for packaging.
BINDIR = $(DESTDIR)$(PREFIX)/bin
SHAREDIR = $(DESTDIR)$(PREFIX)/share/dot
LIBDIR = $(DESTDIR)$(PREFIX)/lib/dot

install: build/dotnative.so
	mkdir -p $(BINDIR) $(SHAREDIR)/dot $(LIBDIR)
	cp dot.janet keylog.janet $(SHAREDIR)/
	mkdir -p $(SHAREDIR)/doc
	cp doc/reference.md doc/manual.md doc/hacking.md $(SHAREDIR)/doc/
	rm -f $(SHAREDIR)/dot/*.janet
	cp dot/*.janet $(SHAREDIR)/dot/
	cp build/dotnative.so $(LIBDIR)/
	if [ -d build/bin ]; then mkdir -p $(LIBDIR)/bin && cp build/bin/* $(LIBDIR)/bin/; fi
	rm -rf $(SHAREDIR)/build
	ln -s ../../lib/dot $(SHAREDIR)/build
	printf '#!/bin/sh\nexec janet "%s/share/dot/dot.janet" "$$@"\n' "$(PREFIX)" > $(BINDIR)/dot
	chmod 755 $(BINDIR)/dot

uninstall:
	rm -f $(BINDIR)/dot
	rm -rf $(SHAREDIR) $(LIBDIR)

# Dot's reference, written out from the descriptions in its source.
reference: build/dotnative.so
	mkdir -p doc
	janet tools/reference.janet > doc/reference.md

clean:
	rm -rf build

.PHONY: test clean interpreters mail install uninstall reference
