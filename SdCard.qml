import QtQuick
import Quickshell
import Quickshell.Io
import qs.Ui

// Eject button for the built-in SD reader (/dev/mmcblk0).
//
// Hidden until a card is present. Left click unmounts every partition on the
// card, then powers the device down; if nothing is mounted it mounts them
// instead. Right click opens the first mounted partition in the file manager.
BarWidget {
  id: root
  moduleName: "vollumc.sd-card"

  readonly property string device: "/dev/mmcblk0"

  property bool present: false
  property bool busy: false
  // Mount points of the card's partitions, one per entry.
  property var mounts: []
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
    var name = ""
    for (var i = 0; i < lines.length; i++) {
      var f = lines[i].split(" ")
      // First line is the disk itself; partitions follow.
      if (f[0] !== "mmcblk0" && f[1]) found.push(decodeEscapes(f[1]))
      if (f[0] !== "mmcblk0" && f[2] && name === "") name = decodeEscapes(f[2])
    }
    present = lines.length > 0
    mounts = found
    label = name
  }

  function eject() {
    if (busy) return
    busy = true
    action.command = ["sh", "-c",
      "for p in /dev/mmcblk0p*; do udisksctl unmount -b \"$p\" >/dev/null 2>&1; done; " +
      "if grep -qs '^/dev/mmcblk0' /proc/mounts; then " +
      "notify-send -u critical 'SD card' 'Could not unmount, something is still using it'; " +
      "else udisksctl power-off -b /dev/mmcblk0 >/dev/null 2>&1; " +
      "notify-send 'SD card' 'Safe to remove'; fi"]
    action.running = true
  }

  function mountAll() {
    if (busy) return
    busy = true
    action.command = ["sh", "-c",
      "for p in /dev/mmcblk0p*; do udisksctl mount -b \"$p\" >/dev/null 2>&1; done"]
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
