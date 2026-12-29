#!/bin/sh
# OpenEmux patches -- checks that our retroarch.exe needs nothing upstream's
# Windows tree does not have: every DLL it imports is one upstream's own
# retroarch.exe imports too, and every non-system one is in the tree.
#
#   sh pkg/openemux/check-windows-imports.sh <our retroarch.exe> <upstream RetroArch-Win64 tree>
#
# Runs on Linux (binutils' objdump reads PE). The features and the version
# marker are checked by running both executables on Windows, see the workflow.
set -eu
OURS="$1"
TREE="$2"

imports() { objdump -p "$1" | sed -n 's/^[[:space:]]*DLL Name: //p' | tr 'A-Z' 'a-z' | sort -u; }

fail=0
imports "$OURS" > /tmp/ours.imports
imports "$TREE/retroarch.exe" > /tmp/upstream.imports

echo "== imported DLLs (ours vs upstream)"
if ! diff -u /tmp/upstream.imports /tmp/ours.imports; then
  echo "!! our retroarch.exe imports a different set of DLLs than upstream's"
  fail=1
fi

echo "== every non-system DLL is in the tree"
lower_tree="$(ls "$TREE" | tr 'A-Z' 'a-z')"
while read -r dll; do
  case "$dll" in
    # Windows' own, or the C runtime every Windows has.
    advapi32.dll|comdlg32.dll|dinput8.dll|dsound.dll|gdi32.dll|hid.dll|imm32.dll|\
    iphlpapi.dll|kernel32.dll|msimg32.dll|msvcrt.dll|ole32.dll|opengl32.dll|\
    setupapi.dll|shell32.dll|user32.dll|winmm.dll|ws2_32.dll|xinput*.dll|\
    d3d*.dll|dxgi.dll|dwmapi.dll|shlwapi.dll|version.dll|oleaut32.dll|uuid.dll)
      continue ;;
  esac
  if ! printf '%s\n' "$lower_tree" | grep -qx "$dll"; then
    echo "!! $dll is imported but not in the tree"
    fail=1
  fi
done < /tmp/ours.imports

echo "== subsystem and machine"
for f in "$TREE/retroarch.exe" "$OURS"; do
  objdump -f "$f" | sed -n 's/^architecture: \([^,]*\).*/\1/p'
  objdump -p "$f" | sed -n 's/^Subsystem[[:space:]]*//p'
done | sort | uniq -c | tee /tmp/shape
if [ "$(wc -l < /tmp/shape)" -ne 2 ]; then
  echo "!! architecture or subsystem differs from upstream's"
  fail=1
fi

if [ "$fail" -ne 0 ]; then
  echo "!! check failed"
  exit 1
fi
echo "== all checks passed"
