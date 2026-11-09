#!/bin/sh
# Fetch and build the interactive fiction interpreters Dot plays stories
# with: glulxe (Glulx) and bocfel (Z-machine), both built with RemGlk so
# they talk JSON instead of drawing windows. The programs go in
# build/bin, where Dot looks first.
#
#   tools/build-interpreters.sh
#
# Needs git, a C compiler and a C++17 compiler (Xcode's command line
# tools on a Mac; build-essential on a Pi).

set -e
cd "$(dirname "$0")/.."
ROOT=$(pwd)
SRC="$ROOT/build/if-src"
BIN="$ROOT/build/bin"
mkdir -p "$SRC" "$BIN"
cd "$SRC"

fetch() {  # fetch <repo> <dir>
    if [ -d "$2" ]; then (cd "$2" && git pull -q --ff-only)
    else git clone -q --depth 1 "https://github.com/$1.git" "$2"; fi
}

echo "RemGlk..."
fetch erkyrath/remglk remglk
(cd remglk && make -s)

echo "glulxe..."
fetch erkyrath/glulxe glulxe
(cd glulxe && make -s GLKINCLUDEDIR=../remglk GLKLIBDIR=../remglk GLKMAKEFILE=Make.remglk)
cp glulxe/glulxe "$BIN/"

echo "bocfel..."
# bocfel lives in Gargoyle's repository; fetch just its folder.
if [ ! -d garglk ]; then
    git clone -q --depth 1 --filter=blob:none --sparse https://github.com/garglk/garglk.git garglk
    (cd garglk && git sparse-checkout set terps/bocfel)
else
    (cd garglk && git pull -q --ff-only)
fi
(cd garglk/terps/bocfel &&
 ${CXX:-c++} -std=c++17 -O2 -w \
    -DZTERP_GLK -DZTERP_GLK_UNIX -DZTERP_GLK_BLORB -DZTERP_OS_UNIX \
    '-DZTERP_STATIC_PATCH_FILE="static-patches.h"' \
    -I../../../remglk *.cpp -L../../../remglk -lremglk -o "$BIN/bocfel")

echo "Built:"
ls -l "$BIN"
