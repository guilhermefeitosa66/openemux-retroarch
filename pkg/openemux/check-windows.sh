#!/bin/sh
# OpenEmux patches -- runs upstream's and our retroarch.exe on Windows and
# compares them: the same --features, and our --version carrying the OpenEmux
# marker. Run from Git Bash on a Windows runner.
#
#   sh pkg/openemux/check-windows.sh <upstream tree> <our tree>
#
# Both trees are complete RetroArch-Win64 directories: ours is the repacked
# release asset, unpacked, so this is what OpenEmux ships. stdout is
# redirected to a file, which RetroArch (a GUI-subsystem exe) writes to as is
# instead of opening a console of its own.
set -eu
UPSTREAM="$1"
OURS="$2"
fail=0

run() { "$1/retroarch.exe" "$2" > "$3" 2>&1 || true; tr -d '\r' < "$3" > "$3.lf"; }

echo "== version"
run "$OURS" --version /tmp/ours.version
cat /tmp/ours.version.lf
if grep -Eq '1\.22\.2-openemux\.[0-9]+' /tmp/ours.version.lf; then
  echo "ok: OpenEmux marker"
else
  echo "!! --version does not carry the OpenEmux marker"
  fail=1
fi

echo "== features (upstream vs ours)"
run "$UPSTREAM" --features /tmp/upstream.features
run "$OURS" --features /tmp/ours.features
if [ ! -s /tmp/upstream.features.lf ]; then
  echo "!! upstream's --features printed nothing"
  fail=1
elif ! diff -u /tmp/upstream.features.lf /tmp/ours.features.lf; then
  echo "!! --features differs from upstream's"
  fail=1
else
  cat /tmp/ours.features.lf
fi

if [ "$fail" -ne 0 ]; then
  echo "!! check failed"
  exit 1
fi
echo "== all checks passed"
