import QtQuick
import Quickshell
import Quickshell.Io
import qs.Ui

// Eject button for a built-in SD card reader (default /dev/mmcblk0).
//
// Hidden until a card is present. Left click unmounts every partition on the
// card, then powers the device down; if nothing is mounted it mounts them
// instead. Right click opens the first mounted partition in the file manager.
BarWidget {
  id: root
  moduleName: "vollumc.sd-card"

  // The reader's whole-disk device, from the `device` setting. Only a plain
  // /dev/<name> is accepted (mmcblk0, sda, ...); anything else falls back to
  // the default, so a typo in shell.json can never reach a command line.
  readonly property string defaultDevice: "/dev/mmcblk0"
  readonly property string configuredDevice: String(setting("device", defaultDevice))
  readonly property string device: /^\/dev\/[A-Za-z0-9]+$/.test(configuredDevice) ? configuredDevice : defaultDevice
  readonly property string diskName: device.substring(5)

  property bool present: false
  property bool busy: false
  // Mount points of the card's partitions, one per entry.
  property var mounts: []
  // Partition names (e.g. mmcblk0p1, sda1), mounted or not.
  property var parts: []
  property string label: ""

  readonly property bool mounted: mounts.length > 0

  visible: present
  implicitWidth: present ? button.implicitWidth : 0
  implicitHeight: button.implicitHeight

  // Only the card's own partitions are listed: -r raw, -n no header, -l list.
  // Fields are NAME, MOUNTPOINT, LABEL; MOUNTPOINT may contain spaces, so the
  // raw output (which escapes them as \x20) is decoded below.
  Process {
    id: probe
    command: ["lsblk", "-rn", "-o", "NAME,MOUNTPOINT,LABEL", root.device]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.parse(text)
    }
    // A missing device makes lsblk exit non-zero with empty output.
    onExited: function(code) { if (code !== 0) root.parse("") }
  }

  Process {
    id: action
    onRunningChanged: if (!running) { root.busy = false; probe.running = true }
  }

  function decodeEscapes(s) {
    return s.replace(/\\x([0-9a-fA-F]{2})/g, function(_, h) { return String.fromCharCode(parseInt(h, 16)) })
  }

  function parse(text) {
    var lines = String(text).split("\n").filter(function(l) { return l.length > 0 })
    var found = []
    var names = []
    var name = ""
    for (var i = 0; i < lines.length; i++) {
      var f = lines[i].split(" ")
      // The disk itself is listed too; only its partitions matter.
      if (f[0] === diskName) continue
      names.push(f[0])
      if (f[1]) found.push(decodeEscapes(f[1]))
      if (f[2] && name === "") name = decodeEscapes(f[2])
    }
    present = lines.length > 0
    parts = names
    mounts = found
    label = name
  }

  // The script gets the disk name and partition names as arguments, never
  // spliced into the command text.
  function eject() {
    if (busy) return
    busy = true
    action.command = ["sh", "-c",
      "disk=$1; shift; " +
      "for p in \"$@\"; do udisksctl unmount -b \"/dev/$p\" >/dev/null 2>&1; done; " +
      "if grep -qs \"^/dev/$disk\" /proc/mounts; then " +
      "notify-send -u critical 'SD card' 'Could not unmount, something is still using it'; " +
      "else udisksctl power-off -b \"/dev/$disk\" >/dev/null 2>&1; " +
      "notify-send 'SD card' 'Safe to remove'; fi",
      "sh", diskName].concat(parts)
    action.running = true
  }

  function mountAll() {
    if (busy) return
    busy = true
    action.command = ["sh", "-c",
      "for p in \"$@\"; do udisksctl mount -b \"/dev/$p\" >/dev/null 2>&1; done",
      "sh"].concat(parts)
    action.running = true
  }

  function openFolder() {
    if (mounted) Quickshell.execDetached(["xdg-open", mounts[0]])
  }

  Timer {
    interval: 3000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: if (!probe.running && !action.running) probe.running = true
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰟜"
    active: root.mounted && !root.busy
    tooltipText: root.busy ? "Working…"
      : root.mounted ? "Eject " + (root.label || "SD card") + " (right-click to open)"
      : "SD card not mounted (click to mount)"
    onPressed: function(b) {
      if (b === Qt.RightButton) root.openFolder()
      else if (root.mounted) root.eject()
      else root.mountAll()
    }
  }
}
