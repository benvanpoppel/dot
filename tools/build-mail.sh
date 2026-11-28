#!/bin/sh
# tools/build-mail.sh - builds Himalaya and Neverest, the programs Dot's
# mail uses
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

# Build the two programs Dot's mail uses, at the versions Dot was written
# against: Himalaya (reads and changes the local mail store) and Neverest
# (syncs the store with your mail server). They go in build/bin, where Dot
# looks first.
#
#   tools/build-mail.sh
#
# Needs Rust 1.89 or later (https://rustup.rs) and a C compiler. Both are
# built from source because Neverest has no released version yet; expect
# ten minutes or more for each on a small computer.

set -e
cd "$(dirname "$0")/.."
ROOT=$(pwd)
mkdir -p "$ROOT/build/bin"

# Neverest is version 0.x and changes its store and its output between
# commits. Change these together, and run the tests, when moving on.
NEVEREST_REV=04869128ce063d27d2ec85c916fe0b1dd5748523
HIMALAYA_REV=927950e26183c0e53a29f7642cc692d477fca870

echo "Neverest..."
cargo install --locked --git https://github.com/pimalaya/neverest.git --rev "$NEVEREST_REV" \
    --root "$ROOT/build/cargo" neverest
echo "Himalaya..."
cargo install --locked --git https://github.com/pimalaya/himalaya.git --rev "$HIMALAYA_REV" \
    --root "$ROOT/build/cargo" himalaya

cp "$ROOT/build/cargo/bin/neverest" "$ROOT/build/cargo/bin/himalaya" "$ROOT/build/bin/"
echo "Built:"
ls -l "$ROOT/build/bin/neverest" "$ROOT/build/bin/himalaya"
