# Changelog

All notable changes to Swan Race. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [1.0.3] - not yet tagged

### Changed

- Swiss Alps: past the ski slope, the snow beside the road gives way to grass in patches, and the
  pines along the road have ice on their tips. (#41)

## [1.0.2] - 2026-11-28

Released as build 101.

### Added

- The home screen shows the name of the map running behind the menu.

### Changed

- The map behind the home menu now changes every 20 s (it was 15 s).

### Fixed

- The drone behind the home menu no longer gets buried in the scenery on hilly maps, such as the
  Andes and the Great Wall of China, where the racers could not be seen. (#40)
- The screen no longer freezes for up to 0.8 s when the map behind the menu changes: the next map
  is put together a few pieces per frame while the current one shows.

## [1.0.1] - 2026-11-28

### Added

- The race behind the home menu now runs on a random map and moves to another one every 15 s
  (it was always the Desert Island). The next map is built in the background, so the menu does
  not freeze. (#37)
- Phone menus: an X button closes Settings, the about tab and the character selector. (#32, #35)
- Linux x64 and Windows x86 (32-bit) export presets. (#29)
- iOS export preset, Xcode project only: signing is still to be set up. (#29)

### Changed

- My characters on phones: wider panel, smaller swan and taller option rows, so long values read
  in full. Dragging over the rows scrolls the list instead of changing values. (#31)
- About tab on phones: the panel stays between the tab bar and the footer, and its text shrinks to
  fit without scrolling. Back now returns to the race tab. (#32)

### Fixed

- Crash when closing the game from the home menu or from a race. (#37)
- Phone menus: the about panel no longer covers the tabs, the parental gate's Cancel button is no
  longer cut off, and Settings has a gap before the scroll bar. (#32, #33, #34)
- Android: each build now gets its own `versionCode` (it stayed at 1, which the Play Store rejects
  on new uploads). (#28)

### Build and CI

- Android production export (signed AAB) with app icons and the name "Swan Race". (#28)
- Every push to `main` builds Windows, Linux and Android on a self-hosted Mac mini and copies the
  packages, with checksums, to the deploy share. (#29)
- Deploy share organised as one folder per platform and per build. (#30)
- The build mounts the deploy share again when its session has gone stale. (#36)

[1.0.3]: https://github.com/schlupfwerk/schlupfwerk_swanrace/compare/v1.0.2...main
[1.0.2]: https://github.com/schlupfwerk/schlupfwerk_swanrace/compare/v1.0.1...v1.0.2
[1.0.1]: https://github.com/schlupfwerk/schlupfwerk_swanrace/compare/v1.0.0...v1.0.1
