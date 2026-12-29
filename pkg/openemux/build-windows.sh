#!/bin/sh
# OpenEmux patches -- build recipe for the Windows x86_64 retroarch.exe
# OpenEmux ships. Part of the corresponding source of every release asset
# named RetroArch-Win64-openemux.7z (GPLv3 section 6), together with this tree.
#
# Runs inside libretro's own MXE cross-compilation image, the one upstream's
# Windows-x64-MXE.yml uses (GCC 10, x86_64-w64-mingw32.shared: Qt5, FFmpeg,
# SDL2 and the rest as DLLs). libretro's buildbot exe for 1.22.2 was built the
# same way, so ours imports the same DLLs and drops into upstream's
# RetroArch.7z tree in place of its retroarch.exe; nothing else of the tree
# changes.
#
#   docker run --rm --user root -v "$PWD:/src" -w /src \
#     reallibretroretroarch/libretro-build-mxe-win64-cross:gcc10 \
#     sh pkg/openemux/build-windows.sh
#
# (libretro's Docker Hub mirror of
# git.libretro.com:5050/libretro-infrastructure/libretro-build-mxe-win64-cross:gcc10;
# the workflow pins its digest.)
#
# Writes build/openemux/retroarch.exe (stripped).
set -eu

HOST=x86_64-w64-mingw32.shared
export MOC=/usr/lib/mxe/usr/$HOST/qt5/bin/moc

./configure --host=$HOST
make -j"$(getconf _NPROCESSORS_ONLN)"
$HOST-strip retroarch.exe

mkdir -p build/openemux
cp retroarch.exe build/openemux/retroarch.exe
# The checkout is the caller's: hand the files back to its owner.
chown -R "$(stat -c %u:%g .)" build
