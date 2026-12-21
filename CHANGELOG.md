# Changelog

All notable changes to Swan Race. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

## [1.2.2] - 2026-12-21

Released as build 121.

Fixes a crash on the podium.

### Fixed

- The game could close on Android while the podium music looped after a race (a native crash in
  the audio mixer, seen in Android Vitals since 1.1.0). The podium music now loops with the same
  safety margin as the rest of the music. (#64)

## [1.2.1] - 2026-12-08

Released as build 118.

More Meshy scenery, a lighter Android bundle, and phones start 1.2 on Ultra low.

### Changed

- New scenery models (Meshy): boulders, cardón cacti, llamas and adobe houses along the Andes road;
  obelisks, columns, camels and a new sphinx in Egypt; new buildings and kiosks in Rio; brick and
  office buildings, newsstands and phone booths in São Paulo; street trees in São Paulo and Paris;
  cherry trees and the pagoda in Tokyo; the Eiffel Tower; the far watchtowers of the Great Wall.
- The backpack, the shoulder bag, sneakers, boots and shoes are new models.
- The German grandstand crowd: rounder people with hair or hats, waving and cheering.
- Android (Play Store): the app bundle is optimized with R8, so its code is about 88% smaller
  (5.0 MB to 0.58 MB of dex) and loads less on startup.
- On phones, the first time version 1.2 opens, graphics go to Ultra low (with OpenGL), as on a new
  install, whatever quality was saved before. The player can raise it again.

### Fixed

- Rivals' name labels no longer pile up on each other or get huge right at the camera.
- A swan passing right at the camera is hidden instead of filling the screen, and trees and props
  right at the camera fade away (except in lite mode).

## [1.2.0] - 2026-12-07

Released as build 113.

A new look for the swan, a horn that talks back and lighter graphics for weak phones.

### Added

- Cel-shaded look: two flat light tones with a crisp edge and a rim light on the swans.
- Home: a Quick race button (random map, swan and rivals, one lap) next to the Custom race.
- Ultra low quality for weak phone GPUs, which also switches to the OpenGL renderer, and a lite
  mode (no outlines, small swan parts hidden far away, half the scenery detail, a smaller crowd).
- Horn variations: one, two or three honks, falling, rising or low, and each swan has its own
  pitch. The closest rival ahead honks back.

### Fixed

- Race results on touch showed "RESULTS_HINT_TOUCH" next to the best lap.
- On phones, the volume and system keys (or a click not marked as a touch) no longer switch the
  game to keyboard controls.

### Changed

- The swan's body, neck, head, beak and wings come from a Meshy model; hats, wigs, glasses and
  lashes are Meshy models too (ADR 0034).
- Outfits are gone (jackets, tank top, hoodie): they did not look good on the swan. Saves that
  had one just lose it.
- Scroll bars are wide and high contrast.
- Phones start on Ultra low graphics (and OpenGL) on the first run and after "Restore defaults";
  players can raise it. Saved choices are kept.

- README and the Windows and Linux LEIA-ME say "USB or Bluetooth controller (gamepad)" instead of
  naming console brands. The in-game button hints are unchanged.

## [1.1.1] - not yet tagged

Sent to Google Play on 2026-12-03 as build 105.

### Stores

- Swan Race is on Google Play: version 1.0.2 (build 101) was approved on 2026-12-03. The README
  links to the store page.

### Build and CI

- GitHub Actions updated to the Node.js 24 versions (`actions/checkout@v5`,
  `actions/upload-artifact@v5`): the Node.js 20 ones are being retired and showed a warning on
  every build.

## [1.1.0] - 2026-12-01

Released as build 104.

Bigger graphics and sound update. It also holds what was planned as 1.0.4, which was never
released.

### Added

- Recorded sound effects (made with Ludo.ai): honk, steps, jump, landing, start lights, scream,
  bubbles, animals, crowd, temple bell, waves and the finish whistle. A sound without a recording
  keeps the synthesized one.
- The graphics quality is picked from the device on the first run (Low, Medium, High or Ultra; phones
  up to Medium). Changing it later is up to the player; "Restore defaults" goes back to it.
- Sidereal Circuit: textured planets (one with rings, an ocean world, moons), a space station, and
  now and then a clumsy homemade wooden rocket flying past the track.
- Google Play Console icon (512 × 512).

### Changed

- New scenery models (ADR 0025): palms, flowering ipê trees and boulders on the Desert Island; pines
  and rocks in the Swiss Alps; stone lanterns in Tokyo. Textured animals: the cow, goats, deer and
  wild boars, and the puppy and kitten in the bags. Same or better frame rate on phones and PC.
- Start and finish gates: the checkered pattern is now geometry, sharp on phones (it was stretched
  and blurry).
- The first map behind the home menu is one that builds quickly on phones, and the drone looks at
  the sky while it loads (the first screen was brown, with no race).
- The character picker ("Race like this") shows the swan on a still, starry sky.
- The 4th tab of the home menu is now called "About us".
- Walls: only running into a wall head-on dazes; brushing it in a curve slides along.
- HUD: the lap and time box stays on screen with long texts ("Finish in 1784 m").

### Fixed

- The horn: with a cat or a dog in the bag, the swan honks and the pet answers (it used to meow or
  bark instead of the honk).
- Swans no longer get stuck on the walls of the German Forest, Paris and Tokyo.
- Sidereal Circuit planets no longer show through the character picker.

### Build and distribution

- Each release on GitHub now has a Linux build too (`.tar.gz`, x64; it also runs on the Steam Deck),
  next to the Windows one, each with its own readme.
- No Steam: the game is free and the Steam fee would only be a cost (ADR 0033). PC versions are on
  GitHub Releases; Android is in testing, waiting for the Google Play release; iPhone, iPad and Mac
  are waiting for the organization account at Apple.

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

[1.2.2]: https://github.com/schlupfwerk/schlupfwerk_swanrace/compare/v1.2.1...v1.2.2
[1.2.1]: https://github.com/schlupfwerk/schlupfwerk_swanrace/compare/v1.2.0...v1.2.1
[1.2.0]: https://github.com/schlupfwerk/schlupfwerk_swanrace/compare/v1.1.0...v1.2.0
[1.1.1]: https://github.com/schlupfwerk/schlupfwerk_swanrace/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/schlupfwerk/schlupfwerk_swanrace/compare/v1.0.2...v1.1.0
[1.0.3]: https://github.com/schlupfwerk/schlupfwerk_swanrace/compare/v1.0.2...main
[1.0.2]: https://github.com/schlupfwerk/schlupfwerk_swanrace/compare/v1.0.1...v1.0.2
[1.0.1]: https://github.com/schlupfwerk/schlupfwerk_swanrace/compare/v1.0.0...v1.0.1
