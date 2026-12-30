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
   number of the release tag (`1.22.2-openemux.3` today)
   (`openemux_version.h`, `retroarch.c`), so these builds are never mistaken for stock ones.
4. **CI.** Upstream's GitHub workflows are removed from this branch (they build every platform
   libretro supports); this repository's own build workflows replace them.
5. **The fullscreen toggle keeps the game's video running** (2026-12-30). Upstream toggles
   fullscreen by tearing every driver down and building them again (`CMD_EVENT_REINIT`). That
   destroys a hardware-rendered core's graphics context, and some cores come back from the
   `context_reset` on their defaults instead of their options: Dolphin drops from the chosen
   internal resolution to the console's own. With windowed fullscreen on
   (`video_windowed_fullscreen`) and a video driver that is not threaded, the toggle now resizes
   the window the video driver already draws in, and the driver sees an ordinary resize: no
   reinit, no context reset. On X11 (`x`, `vk_x`, `egl_x` contexts) through
   `_NET_WM_STATE_FULLSCREEN`, or by moving and resizing the window when there is no window
   manager; on Windows (`d3d10`, `d3d11`, `d3d12`, `gl`, `glcore`, `vulkan`) by switching the
   window to a borderless one over the monitor and back; on macOS (`cocoagl`, `cocoavk`) through
   the same `setVideoMode` the video driver uses. Leaving fullscreen restores the window as it
   was or, for a game started in fullscreen, at the size RetroArch works out for a window (now
   worked out in that case too). Exclusive fullscreen, a threaded video driver, Wayland and any
   other context still toggle as upstream does. Files: `retroarch.c`, `gfx/video_driver.c`,
   `gfx/video_driver.h`, `gfx/common/x11_common.c`, `gfx/common/x11_common.h`,
   `gfx/common/win32_common.c`, `gfx/common/win32_common.h`, `ui/drivers/ui_cocoa.m`.
6. **`SAVE_STATE_SLOT <n>`** (2026-12-30), the network command that saves a state into a named
   slot, backported from upstream (libretro/RetroArch pull request 19025, commit `5ff3a197a5`,
   which also lets `GET_CONFIG_PARAM` answer `menu_active` and `cheevos_enable`). 1.22.2 has only
   `LOAD_STATE_SLOT`. Files: `command.c`, `command.h`.

7. **`SET_CORE_OPTION <key> <value>`** (2026-12-30), the network command that sets an option of
   the running core to one of the values it declares, as the Quick Menu would: the core sees it
   through `RETRO_ENVIRONMENT_GET_VARIABLE_UPDATE`, without a restart. The value is everything
   after the first space (DeSmuME's `top only`). An unknown key or value changes nothing and is
   logged. The same command OpenEmux's Android build of RetroArch has. Files: `command.c`,
   `command.h`.
8. **Next screen layout**, a hotkey (2026-12-30): `input_screen_layout_next` (and its `_btn`/`_axis`),
   "Next Screen Layout" in the menu, the network command `SCREEN_LAYOUT_NEXT`, and an overlay
   button's action `screen_layout_next`. It steps through the layouts the config key
   `openemux_screen_layouts` lists, `key=value;key=value|key=value|...`, one per `|`: the first
   whose every option has its value now is the current one, and the next one's options are set
   as `SET_CORE_OPTION` would (the first, after the last or when none is current). Empty, it does
   nothing. OpenEmux's in-game bar and its controls use it to change the DS and 3DS screen layout
   while the game runs. The new bind is the last of the list, so every other bind keeps its index.
   Files: `input/input_defines.h`, `config.def.keybinds.h`, `configuration.c`, `configuration.h`,
   `msg_hash.h`, `intl/msg_hash_us.h`, `runloop.c`, `command.c`, `command.h`.
9. **The overlay page survives a reload** (2026-12-30). An overlay reloaded by a video reinit
   (DeSmuME asks for one when a layout changes its geometry) opens on the page that was shown, by
   name, instead of its first one, so the in-game bar keeps its state. Ported from OpenEmux's
   Android build of RetroArch. File: `input/input_driver.c`.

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
