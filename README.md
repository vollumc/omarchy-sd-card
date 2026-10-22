# SD Card

A bar widget for the Omarchy shell that shows an eject button while a card is
in your built-in SD card reader.

## What it does

- **Hidden** until a card is present. The reader is checked every 3 seconds.
- **Left click** unmounts every partition on the card, then powers the device
  off and notifies "Safe to remove". If something is still using the card, you
  get a notification and the card stays mounted.
- **Right click** opens the card in your file manager.
- If the card is in but not mounted, left click mounts it instead.
- The icon uses the bar's foreground colour, and the theme's urgent colour
  while the card is mounted.

## Requirements

- Omarchy with the Quickshell `omarchy-shell`
- `udisks2` (`udisksctl`), `util-linux` (`lsblk`), `libnotify` (`notify-send`)
  and `xdg-utils` (`xdg-open`)

## Install

```bash
omarchy plugin add https://github.com/vollumc/omarchy-sd-card.git --enable --yes
```

Plugins run as unsandboxed code inside `omarchy-shell`. Drop `--enable --yes`
to review the source before enabling it, then run
`omarchy plugin enable vollumc.sd-card`.

It lands in the right section of the bar. Move it with:

```bash
omarchy bar move vollumc.sd-card --section center
```

## Settings

Set per bar entry in `~/.config/omarchy/shell.json`, or through Omarchy's
plugin settings UI.

| Key | Type | Default | What it does |
|---|---|---|---|
| `device` | string | `/dev/mmcblk0` | Whole-disk device of the reader |

The default fits most laptops with a built-in reader. Run `lsblk` with a card
inserted to find yours; a USB reader is usually `/dev/sda` or similar. Only a
plain `/dev/<name>` is accepted. Anything else falls back to the default.

```jsonc
{
  "id": "vollumc.sd-card",
  "device": "/dev/sda"
}
```

## License

MIT. See [LICENSE](LICENSE).
