#!/bin/sh
# OpenEmux patches -- build recipe for the macOS RetroArch binary OpenEmux
# ships. Part of the corresponding source of every release asset named
# RetroArch-macOS-openemux.dmg (GPLv3 section 6), together with this tree.
#
# Upstream's own recipe (MacOS.yml on the v1.22.2 tag: the RetroArch scheme of
# pkg/apple/RetroArch.xcworkspace, Release, GitHubCI.xcconfig), built as one
# universal binary (arm64 and x86_64) like libretro's RetroArch_Metal.app.
# The binary is dropped into that app in place of its Contents/MacOS/RetroArch;
# every framework and resource of the app stays libretro's.
#
#   sh pkg/openemux/build-macos.sh
#
# Needs libretro's prebuilt Apple dependencies (github.com/libretro/retroarch-apple-deps,
# at the commit the workflow pins) in /usr/local/share/retroarch-apple-deps,
# where pkg/apple/BaseConfig.xcconfig includes them from, as on libretro's
# buildbot: without them the build quietly drops FFmpeg, SDL2 and the rest.
#
# Writes build/openemux/RetroArch (the universal Mach-O executable).
set -eu

DEPS=/usr/local/share/retroarch-apple-deps
test -f "$DEPS/deps.xcconfig" || { echo "!! no $DEPS/deps.xcconfig: install libretro's Apple dependencies first" >&2; exit 1; }

xcodebuild -version
xcodebuild \
  -workspace pkg/apple/RetroArch.xcworkspace \
  -scheme RetroArch \
  -config Release \
  -xcconfig pkg/apple/GitHubCI.xcconfig \
  -derivedDataPath build/xcode \
  ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO \
  > build-macos.log 2>&1 || { tail -200 build-macos.log; exit 1; }
tail -5 build-macos.log

APP=build/xcode/Build/Products/Release/RetroArch.app
ls "$APP/Contents" "$APP/Contents/MacOS"
mkdir -p build/openemux
cp "$APP/Contents/MacOS/RetroArch" build/openemux/RetroArch
lipo -info build/openemux/RetroArch
