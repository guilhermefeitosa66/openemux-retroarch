# RetroArch with OpenEmux patches

This repository is [RetroArch](https://github.com/libretro/RetroArch) **1.22.2** with a small,
frontend-only patch set from the [OpenEmux](https://github.com/guilhermefeitosa66/OpenEmux)
project. It exists because OpenEmux ships its own RetroArch build with every desktop package, and
GPLv3 requires the exact source of those binaries to be public. Nothing here touches cores.

It is RetroArch, under RetroArch's own licence (GPL-3.0-or-later, see `COPYING`). It is not an
official libretro build: report problems with it to OpenEmux, not to libretro.

## Branches and tags

- `openemux-1.22` (default): upstream tag `v1.22.2` plus the commits below.
- `v1.22.2-openemux.<n>`: the exact source of each set of binaries OpenEmux ships, attached to the
  release of the same name.
- `master`: upstream's, untouched.

## Changes against v1.22.2

All by the OpenEmux project, 2026-12-29. Every modified file says so in its header.

1. **Viewport bottom reserve.** RetroArch can keep a share of the window's height clear at the
   bottom of the picture, for an overlay control bar. The picture is fitted into the rows above
   it, for any aspect ratio, and the pointer/touch mapping, resize and fullscreen follow, since
   they all read the same computed viewport. A custom viewport is left alone.
   - Config key `video_viewport_reserve_bottom` (share of the height, `0.0`-`0.5`, default `0`).
   - Network command `VIEWPORT_RESERVE <share>`; `-1` goes back to the config value.
   - Overlay key `overlayN_viewport_reserve_bottom = <share>`, applied whenever that page becomes
     active and reset when the overlay is disabled.
   - Files: `gfx/video_driver.c`, `gfx/video_driver.h`, `configuration.c`, `configuration.h`,
     `command.c`, `command.h`, `input/input_driver.c`, `input/input_overlay.h`,
     `tasks/task_overlay.c`.
2. **Overlay key buffer.** `task_overlay_deferred_load()` built the per-page keys in a 32-byte
   buffer, which silently truncated any key of 32 characters or more. It is 64 bytes now
   (`tasks/task_overlay.c`).
3. **Version string.** `retroarch --version` and the log say `1.22.2-openemux.<n>`, the
   number of the release tag (`1.22.2-openemux.2` today)
   (`openemux_version.h`, `retroarch.c`), so these builds are never mistaken for stock ones.
4. **CI.** Upstream's GitHub workflows are removed from this branch (they build every platform
   libretro supports); this repository's own build workflows replace them.
5. **The fullscreen toggle keeps a hardware core's context** (2026-12-30). Toggling fullscreen
   rebuilds every driver, and a hardware-rendered core that does not ask for its context to be
   cached (`cache_context`) had it destroyed and created again, with a `context_reset`. Some cores
   come back from that on their defaults instead of their options: Dolphin drops from the chosen
   internal resolution to the console's own. For the toggle, the context is now kept, exactly as
   for a core that asks: `video_driver_reinit` sets `VIDEO_FLAG_CACHE_CONTEXT` while
   `VIDEO_FLAG_IS_SWITCHING_DISPLAY_MODE` is set, for a hardware core, on a context driver that
   keeps and acknowledges it (GLX `x`, `wgl`, `gl_sdl`, `cocoagl`, and the Vulkan ones). The core
   then gets no `context_destroy`/`context_reset` and keeps running as it was. The GLX driver kept its
   contexts but lost them with the driver data the reinit frees, so it created new ones anyway: it
   now hands them to the next init. The macOS GL context driver learnt to keep its contexts at all
   (it always released them). Any other context driver behaves as upstream. Files:
   `gfx/video_driver.c`, `gfx/drivers_context/x_ctx.c`, `gfx/drivers_context/cocoa_gl_ctx.m`.
6. **`SAVE_STATE_SLOT <n>`** (2026-12-30), the network command that saves a state into a named
   slot, backported from upstream (libretro/RetroArch pull request 19025, commit `5ff3a197a5`,
   which also lets `GET_CONFIG_PARAM` answer `menu_active` and `cheevos_enable`). 1.22.2 has only
   `LOAD_STATE_SLOT`. Files: `command.c`, `command.h`.

## Building

The build recipes for the binaries OpenEmux ships live in this repository's workflows, one per
platform, and are the corresponding source of each release asset together with this tree.

- **Linux x86_64** (`retroarch-linux-x86_64`): `.github/workflows/openemux-linux.yml` builds the
  tag in `ubuntu:16.04` with `pkg/openemux/build-linux.sh`, the same base as libretro's buildbot
  AppImage, sets `RUNPATH` to `$ORIGIN/../lib`, and checks it against libretro's own 1.22.2 build
  with `pkg/openemux/check-linux.sh` (same `--features`, libraries, glibc floor and `RUNPATH`).
  OpenEmux drops it into that upstream AppImage's unwrapped tree in place of `usr/bin/retroarch`;
  the 56 bundled libraries are libretro's, unchanged. To build it yourself:
  `docker run --rm -v "$PWD:/src" -w /src ubuntu:16.04 sh pkg/openemux/build-linux.sh`.
- **Windows x86_64** (`RetroArch-Win64-openemux.7z`): `.github/workflows/openemux-windows.yml`
  cross-builds the tag's `retroarch.exe` with `pkg/openemux/build-windows.sh` in libretro's own
  MXE image (`libretro-build-mxe-win64-cross:gcc10`, the toolchain upstream's
  `Windows-x64-MXE.yml` and the buildbot exe use: GCC 10.2, Qt5, FFmpeg and SDL2 as DLLs), checks
  it against libretro's own 1.22.2 exe (`pkg/openemux/check-windows-imports.sh`: the same imported
  DLLs, all in the tree; `pkg/openemux/check-windows.sh`, on Windows: the same `--features` and
  the OpenEmux version marker), and repacks libretro's 1.22.2 `RetroArch.7z` tree with it in place
  of `retroarch.exe`. Every other file of the archive is libretro's, unchanged. To build it
  yourself:
  `docker run --rm --user root -v "$PWD:/src" -w /src reallibretroretroarch/libretro-build-mxe-win64-cross:gcc10 sh pkg/openemux/build-windows.sh`.
- **macOS, universal** (`RetroArch-macOS-openemux.dmg`): `.github/workflows/openemux-macos.yml`
  builds the tag on `macos-15-intel` with `pkg/openemux/build-macos.sh`, upstream's own Xcode recipe
  (`MacOS.yml` at `v1.22.2`: the `RetroArch` scheme of `pkg/apple/RetroArch.xcworkspace`,
  Release, `GitHubCI.xcconfig`) as one universal binary (`ARCHS="arm64 x86_64"`), with
  libretro's prebuilt Apple dependencies installed where `pkg/apple/BaseConfig.xcconfig` looks
  for them, as on libretro's buildbot: [`libretro/retroarch-apple-deps`](https://github.com/libretro/retroarch-apple-deps)
  at `ed3cd541f006be74171f9e7989275d8f82d18096`, the last commit before 1.22.2 was built (FFmpeg
  with x264, libvpx and Opus; SDL2; mbedTLS; MoltenVK; KSCrash, linked statically; their sources
  are that repository's submodules and their recipes its `build.sh` files). It checks the binary
  against libretro's own 1.22.2 `RetroArch_Metal.app` (`pkg/openemux/check-macos-binary.sh`: the
  same architectures and, per architecture, the same linked libraries and frameworks, all in the
  app), drops it into that app in place of `Contents/MacOS/RetroArch`, and re-signs the app ad
  hoc (`codesign --force --deep -s -`). libretro's entitlements and provisioning profile are left
  out: they claim iCloud for libretro's Apple team, which an ad-hoc signature cannot, and macOS
  would refuse to start the app. Then, on an Apple Silicon and an Intel runner,
  `pkg/openemux/check-macos.sh` runs both apps: the same `--features`, the OpenEmux version
  marker, the same files and a valid signature. Every other file of the app is libretro's,
  unchanged. To build it yourself on a Mac with Xcode: install the dependencies
  (`git clone https://github.com/libretro/retroarch-apple-deps /usr/local/share/retroarch-apple-deps`,
  then check out the commit above there) and run `sh pkg/openemux/build-macos.sh`.
