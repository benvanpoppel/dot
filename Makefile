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
	janet test/test-core.janet

# The interactive fiction interpreters (glulxe and bocfel, with RemGlk).
interpreters:
	tools/build-interpreters.sh

# The mail programs (Himalaya and Neverest), from source.
mail:
	tools/build-mail.sh

clean:
	rm -rf build

.PHONY: test clean interpreters mail
