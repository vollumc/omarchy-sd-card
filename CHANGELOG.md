# Changelog

All notable changes to this plugin are documented here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and the project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).
The version in `manifest.json` is the source of truth and matches the git tag
for each release.

## [Unreleased]

## [1.1.1] — 2026-12-11

### Fixed
- Ejecting a card in a USB reader no longer powers off the whole reader, which
  made it vanish until replugged (and took other slots with it). USB disks are
  now unmounted and synced only; power-off is kept for built-in `mmcblk` slots.

## [1.1.0] — 2026-12-11

### Added
- `device` can list several disks, comma separated (e.g. `/dev/sda,/dev/sdb`),
  for multi-slot USB card readers that show one disk per slot.

### Changed
- Empty reader slots (size 0) are no longer treated as a card.
- The card's disk is now found on each poll instead of being fixed.

## [1.0.0] — 2026-10-21

First public release.

### Added

- **Bar widget** that appears only while a card is in the SD reader, checked
  every 3 seconds.
- **Left click** unmounts every partition on the card, powers the device off
  and notifies "Safe to remove". If something is still using the card, it
  notifies and leaves the card mounted. If the card is not mounted, left click
  mounts it instead.
- **Right click** opens the first mounted partition in the file manager.
- **`device` setting** for the reader's whole-disk device, default
  `/dev/mmcblk0`. Only a plain `/dev/<name>` is accepted; anything else falls
  back to the default.
- Device and partition names are passed to the eject and mount scripts as
  arguments, never spliced into the command text.

[Unreleased]: https://github.com/vollumc/omarchy-sd-card/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/vollumc/omarchy-sd-card/releases/tag/v1.0.0
