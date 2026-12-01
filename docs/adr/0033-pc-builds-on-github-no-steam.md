# 0033. PC builds on GitHub Releases; no Steam

- **Status:** Accepted
- **Date:** 2026-12-01
- **Supersedes:** [0011](0011-desktop-platforms-windows-linux-macos.md)

## Context

[0011](0011-desktop-platforms-windows-linux-macos.md) planned the PC versions
(Windows, Linux/SteamOS and macOS) on Steam. Swan Race is free, with no paid
items ([0012](0012-no-paid-items.md)): the Steam Direct fee (about R$ 500 per
game) would only be a cost, with nothing to pay it back. The Windows and Linux
builds already come out of every commit on `main` and are published, with
their licenses, on GitHub Releases.

## Decision

- **No Steam.** The PC versions are published on **GitHub Releases** (linked
  from the site): **Windows** (x64 and x86) and **Linux** (x64, a native build
  that also runs on the Steam Deck in desktop mode).
- **Android:** in testing; waiting for the Google Play release.
- **iOS and macOS:** waiting for the organization account at Apple.
- Phones remain the main focus. No web version.

## Consequences

- No Steamworks: the Steam parts of [0007](0007-platform-services-layer.md)
  (GodotSteam, Steam leaderboards and store) and of
  [0013](0013-cloud-save-through-platform-accounts.md) (Steam Cloud) no longer
  apply. On PC the save stays local.
- The controller and "no keyboard needed" requirements stay: they matter for
  every PC player and for the Steam Deck in desktop mode.
- Windows builds are still unsigned (SmartScreen warning), explained in the
  `LEIA-ME.txt` that ships with them.
- If a store for PC is ever worth it again, a new ADR replaces this one.
