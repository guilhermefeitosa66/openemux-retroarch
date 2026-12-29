#!/bin/sh
# OpenEmux patches -- checks that our macOS RetroArch binary fits libretro's
# RetroArch_Metal.app: the same architectures, and per architecture the same
# linked libraries and frameworks (every @rpath/@executable_path one is in the
# app), so it needs nothing the app does not carry.
#
#   sh pkg/openemux/check-macos-binary.sh <our RetroArch binary> <upstream RetroArch.app>
set -eu
OURS="$1"
APP="$2"
UPSTREAM="$APP/Contents/MacOS/RetroArch"
fail=0

echo "== architectures (upstream vs ours)"
lipo -archs "$UPSTREAM" | tr ' ' '\n' | sort > /tmp/upstream.archs
lipo -archs "$OURS" | tr ' ' '\n' | sort > /tmp/ours.archs
cat /tmp/ours.archs
if ! diff -u /tmp/upstream.archs /tmp/ours.archs; then
  echo "!! our binary is not built for the same architectures"
  fail=1
fi

libs() { otool -arch "$1" -L "$2" | tail -n +2 | sed 's/^[[:space:]]*//; s/ (compatibility.*//' | sort -u; }

for arch in $(cat /tmp/upstream.archs); do
  echo "== linked libraries, $arch (upstream vs ours)"
  libs "$arch" "$UPSTREAM" > "/tmp/upstream.$arch.libs"
  libs "$arch" "$OURS" > "/tmp/ours.$arch.libs"
  if ! diff -u "/tmp/upstream.$arch.libs" "/tmp/ours.$arch.libs"; then
    echo "!! our $arch slice links a different set of libraries than upstream's"
    fail=1
  fi
  echo "== minimum macOS, $arch (upstream / ours)"
  for f in "$UPSTREAM" "$OURS"; do
    otool -arch "$arch" -l "$f" | awk '/LC_BUILD_VERSION|LC_VERSION_MIN_MACOSX/{p=1} p&&/minos|version/{print; p=0}'
  done
done

echo "== every bundled library is in the app"
for lib in $(cat /tmp/ours.*.libs | sort -u); do
  case "$lib" in
    @rpath/*|@executable_path/*|@loader_path/*)
      name="${lib#*/}"
      found="$(find "$APP/Contents" -path "*${name}" | head -1)"
      if [ -n "$found" ]; then echo "ok: $lib"; else echo "!! $lib is not in the app"; fail=1; fi ;;
    /System/*|/usr/lib/*) ;;
    *) echo "!! $lib is neither a system library nor bundled"; fail=1 ;;
  esac
done

if [ "$fail" -ne 0 ]; then
  echo "!! check failed"
  exit 1
fi
echo "== all checks passed"
