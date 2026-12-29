#!/bin/sh
# tools/build-deb.sh - build Dot's Debian package in a clean Debian system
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

# Usage: tools/build-deb.sh [suite]      (from Dot's folder; suite trixie)
#
# Makes a fresh Debian system with mmdebstrap, as an ordinary user (it
# needs user namespaces, and your entries in /etc/subuid and
# /etc/subgid), builds the package there from the files of this folder
# that git knows of or would (what's committed, changed or new, but not
# what's ignored), then installs it in another fresh system and checks
# that Dot starts. Nothing is installed on this machine. The package,
# for this machine's architecture, is left in build/deb.
#
# mmdebstrap is found on PATH, or set MMDEBSTRAP to it. Without sudo, it
# can be unpacked from its package: apt-get download mmdebstrap, then
# dpkg-deb -x mmdebstrap_*.deb dir.

set -e
suite=${1:-trixie}
mm=${MMDEBSTRAP:-mmdebstrap}
here=$(pwd)
out=$here/build/deb
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

[ -f debian/control ] || { echo "build-deb: run this from Dot's folder" >&2; exit 2; }
command -v "$mm" >/dev/null || { echo "build-deb: can't find mmdebstrap (set MMDEBSTRAP)" >&2; exit 2; }

mkdir -p "$work/src/dot" "$work/out" "$out"
git ls-files -co --exclude-standard -z | xargs -0 tar cf - | tar xf - -C "$work/src/dot"

echo "build-deb: building in a fresh $suite system..."
"$mm" --mode=unshare --variant=buildd \
  --include=libbrlapi-dev,liblouis-dev,libpcre2-dev,debhelper,fakeroot \
  --customize-hook='mkdir -p "$1/build"' \
  --customize-hook="copy-in $work/src/dot /build" \
  --customize-hook='chroot "$1" sh -c "cd /build/dot && dpkg-buildpackage -us -uc -b > /build/build.log 2>&1; echo \$? > /build/status"' \
  --customize-hook="copy-out /build $work/out" \
  "$suite" /dev/null > "$work/mmdebstrap.log" 2>&1 \
  || { tail -20 "$work/mmdebstrap.log" >&2; exit 1; }
cp "$work/out/build/build.log" "$out/build.log"
if [ "$(cat "$work/out/build/status")" != 0 ]; then
  tail -30 "$out/build.log" >&2
  echo "build-deb: the build failed; all of it is in build/deb/build.log" >&2
  exit 1
fi
rm -f "$out"/*.deb
cp "$work/out/build/"*.deb "$out/"
deb=$(ls "$out"/dot_*.deb)

echo "build-deb: installing $(basename "$deb") in a fresh $suite system..."
mkdir -p "$work/check"
cp "$deb" "$work/check/dot.deb"
cat > "$work/check/check.janet" <<'J'
(import ./dot/startup)
(import ./dot/display)
(import ./dot/commands :prefix "")
(import ./dot/config)
(import ./dot/modules)
(import ./dot/native)
(editor/new (display/test :width 40))
(modules/index)
(config/start)
(def problems (editor/message-text))
(def cells (get (native/louis-translate "en-ueb-g2.ctb" "the") :braille))
(if (and (empty? (or problems "")) (= cells "⠮") (paths/doc-file "manual.md"))
  (print "DOT-STARTS")
  (print "problems: " problems))
J
"$mm" --mode=unshare --variant=apt \
  --customize-hook='mkdir -p "$1/check"' \
  --customize-hook="copy-in $work/check/dot.deb $work/check/check.janet /check" \
  --customize-hook='chroot "$1" sh -c "apt-get install -y --no-install-recommends /check/dot.deb > /check/out.txt 2>&1; cp /check/check.janet /usr/share/dot/zz-check.janet; cd /tmp; HOME=/root dot --janet /usr/share/dot/zz-check.janet >> /check/out.txt 2>&1; true"' \
  --customize-hook="copy-out /check/out.txt $work/check" \
  "$suite" /dev/null > "$work/mmdebstrap-check.log" 2>&1 \
  || { tail -20 "$work/mmdebstrap-check.log" >&2; exit 1; }
cp "$work/check/out.txt" "$out/check.log"
if grep -q DOT-STARTS "$work/check/out.txt"; then
  echo "build-deb: it installs and Dot starts; the package is $deb"
else
  tail -20 "$work/check/out.txt" >&2
  echo "build-deb: installed, but Dot didn't start cleanly; see build/deb/check.log" >&2
  exit 1
fi
