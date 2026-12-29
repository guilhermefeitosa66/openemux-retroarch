#!/bin/sh
# OpenEmux patches -- build recipe for the Linux x86_64 binary OpenEmux ships.
# Part of the corresponding source of every release asset named
# retroarch-linux-x86_64 (GPLv3 section 6), together with this tree.
#
# Runs inside ubuntu:16.04 (xenial), the same base as libretro's own buildbot
# image for the Linux AppImage, so the binary needs the same glibc (2.22) and
# links against the same library versions as the 56 libraries upstream's
# AppImage bundles. The binary is dropped into that upstream tree in place of
# its usr/bin/retroarch; nothing else of the tree changes.
#
#   docker run --rm -v "$PWD:/src" -w /src ubuntu:16.04 sh pkg/openemux/build-linux.sh
#
# Writes build/openemux/retroarch (stripped). RUNPATH is set afterwards on the
# host (patchelf), see the workflow.
set -eu

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends \
  build-essential pkg-config git ca-certificates \
  libasound2-dev libpulse-dev libjack-jackd2-dev libsdl2-dev libudev-dev \
  libx11-dev libxext-dev libxinerama-dev libxrandr-dev libxxf86vm-dev libxi-dev libxss-dev \
  libxkbcommon-dev libwayland-dev wayland-protocols libegl1-mesa-dev libgl1-mesa-dev \
  libgbm-dev libdrm-dev libv4l-dev libfreetype6-dev libfontconfig1-dev zlib1g-dev \
  liblzma-dev libvulkan-dev mesa-common-dev

./configure --disable-qt --disable-ffmpeg --disable-libusb --disable-sixel --enable-xdelta
make -j"$(nproc)"
strip retroarch

mkdir -p build/openemux
cp retroarch build/openemux/retroarch
# The checkout is the caller's: hand the files back to its owner.
chown -R "$(stat -c %u:%g .)" build
