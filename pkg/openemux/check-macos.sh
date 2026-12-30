#!/bin/sh
# OpenEmux patches -- runs upstream's and our RetroArch.app on a Mac and
# compares them: the same --features, our --version carrying the OpenEmux
# marker, and our app's ad-hoc signature valid. Run on both an Apple Silicon
# and an Intel runner: each runs its own slice of the universal binary.
#
#   sh pkg/openemux/check-macos.sh <upstream RetroArch.app> <our RetroArch.app>
#
# Ours is the release asset, unpacked, so this is what OpenEmux ships.
set -eu
UPSTREAM="$1"
OURS="$2"
fail=0
echo "== running on $(uname -m), macOS $(sw_vers -productVersion)"

# No timeout(1) on macOS: perl's alarm stands in for it.
run() { perl -e 'alarm 60; exec @ARGV' "$1/Contents/MacOS/RetroArch" "$2" > "$3" 2>&1 || true; }

echo "== version"
run "$OURS" --version /tmp/ours.version
cat /tmp/ours.version
if grep -Eq '1\.22\.2-openemux\.[0-9]+' /tmp/ours.version; then
  echo "ok: OpenEmux marker"
else
  echo "!! --version does not carry the OpenEmux marker"
  fail=1
fi

echo "== features (upstream vs ours)"
run "$UPSTREAM" --features /tmp/upstream.features
run "$OURS" --features /tmp/ours.features
if [ ! -s /tmp/upstream.features ]; then
  echo "!! upstream's --features printed nothing"
  fail=1
elif ! diff -u /tmp/upstream.features /tmp/ours.features; then
  echo "!! --features differs from upstream's"
  fail=1
else
  cat /tmp/ours.features
fi

echo "== the same files as upstream's app (signatures aside)"
# libretro's provisioning profile is the one file left out on purpose (the
# workflow's Package step says why).
(cd "$UPSTREAM" && find . \( -type f -o -type l \) | grep -v '/_CodeSignature/' | grep -v '^./Contents/embedded.provisionprofile$' | sort) > /tmp/upstream.files
(cd "$OURS" && find . \( -type f -o -type l \) | grep -v '/_CodeSignature/' | sort) > /tmp/ours.files
if ! diff -u /tmp/upstream.files /tmp/ours.files; then
  echo "!! our app's files differ from upstream's"
  fail=1
else
  echo "ok: $(wc -l < /tmp/ours.files | tr -d ' ') files"
fi

echo "== signature"
if codesign --verify --deep --strict --verbose=2 "$OURS"; then
  codesign -dv "$OURS" 2>&1 | grep -E '^(Signature|Identifier|Format|CodeDirectory)' || true
else
  echo "!! our app's signature does not verify"
  fail=1
fi

if [ "$fail" -ne 0 ]; then
  echo "!! check failed"
  exit 1
fi
echo "== all checks passed"
