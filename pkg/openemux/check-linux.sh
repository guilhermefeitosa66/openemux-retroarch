#!/bin/sh
# OpenEmux patches -- checks the Linux binary against upstream's own build
# before it is published: same features, same libraries, same glibc floor,
# same RUNPATH, and the OpenEmux version marker.
#
#   sh pkg/openemux/check-linux.sh <our retroarch> <upstream squashfs-root>
#
# <upstream squashfs-root> is libretro's stable/1.22.2 Linux AppImage,
# unwrapped (--appimage-extract). Our binary is run from inside a copy of that
# tree, the way OpenEmux ships it, so it loads upstream's bundled libraries.
set -eu
OURS="$1"
UPSTREAM="$2"
TREE="$(mktemp -d)"
trap 'rm -rf "$TREE"' EXIT
cp -a "$UPSTREAM/." "$TREE/"
cp "$OURS" "$TREE/usr/bin/retroarch"
chmod 0755 "$TREE/usr/bin/retroarch"

fail=0
needed() { readelf -d "$1" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p' | sort; }
runpath() { readelf -d "$1" | sed -n 's/.*(RUNPATH).*\[\(.*\)\]/\1/p'; }
glibc_floor() {
  objdump -T "$1" | grep -o 'GLIBC_[0-9.]*' | sed 's/GLIBC_//' | sort -t. -k1,1n -k2,2n -k3,3n | tail -1
}

echo "== version"
VERSION="$("$TREE/usr/bin/retroarch" --version 2>&1 || true)"
echo "$VERSION"
case "$VERSION" in
  *-openemux.*) ;;
  *) echo "FAIL: --version has no -openemux. marker"; fail=1 ;;
esac

echo "== features"
"$UPSTREAM/usr/bin/retroarch" --features > "$TREE/features.upstream" 2>&1 || true
"$TREE/usr/bin/retroarch" --features > "$TREE/features.ours" 2>&1 || true
# A binary that cannot start prints a loader error, and two equal errors
# would compare as equal: the list itself has to be there.
for list in "$TREE/features.upstream" "$TREE/features.ours"; do
  if [ "$(grep -c ': yes' "$list" || true)" -lt 10 ]; then
    echo "FAIL: no feature list in $(basename "$list"):"; cat "$list"; fail=1
  fi
done
if diff -u "$TREE/features.upstream" "$TREE/features.ours"; then
  echo "identical ($(grep -c . "$TREE/features.ours") lines)"
else
  echo "FAIL: --features differ"; fail=1
fi

echo "== NEEDED (libmvec.so.1 may be missing: gcc 9 upstream, gcc 5 here)"
needed "$UPSTREAM/usr/bin/retroarch" | grep -vx 'libmvec.so.1' > "$TREE/needed.upstream"
needed "$OURS" | grep -vx 'libmvec.so.1' > "$TREE/needed.ours"
if diff -u "$TREE/needed.upstream" "$TREE/needed.ours"; then
  echo "identical ($(grep -c . "$TREE/needed.ours") libraries)"
else
  echo "FAIL: NEEDED differs"; fail=1
fi

echo "== RUNPATH"
UP_RUNPATH="$(runpath "$UPSTREAM/usr/bin/retroarch")"
OUR_RUNPATH="$(runpath "$OURS")"
echo "upstream: $UP_RUNPATH   ours: $OUR_RUNPATH"
[ "$UP_RUNPATH" = "$OUR_RUNPATH" ] || { echo "FAIL: RUNPATH differs"; fail=1; }

echo "== glibc floor"
UP_GLIBC="$(glibc_floor "$UPSTREAM/usr/bin/retroarch")"
OUR_GLIBC="$(glibc_floor "$OURS")"
echo "upstream: GLIBC_$UP_GLIBC   ours: GLIBC_$OUR_GLIBC"
HIGHEST="$(printf '%s\n%s\n' "$UP_GLIBC" "$OUR_GLIBC" | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)"
[ "$HIGHEST" = "$UP_GLIBC" ] || { echo "FAIL: ours needs a newer glibc than upstream"; fail=1; }

exit $fail
