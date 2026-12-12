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
  // Several devices may be given, comma separated (a two-slot USB reader shows
  // up as two disks, e.g. /dev/sda,/dev/sdb). Empty slots (size 0) are ignored.
  readonly property var devices: {
    var list = configuredDevice.split(",").map(function(d) { return d.trim() })
    var ok = list.length > 0 && list.every(function(d) { return /^\/dev\/[A-Za-z0-9]+$/.test(d) })
    return (ok ? list : [defaultDevice]).map(function(d) { return d.substring(5) })
  }
  // The disk that currently holds a card (first non-empty one).
  property string diskName: ""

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

  // All block devices are listed (-r raw, -n no header) and filtered in
  // parse(), so a missing device is never an error. Fields are NAME, PKNAME,
  // SIZE, TYPE, MOUNTPOINT, LABEL; empty fields stay in place, and spaces in
  // MOUNTPOINT/LABEL are escaped as \x20 and decoded below.
  Process {
    id: probe
    command: ["lsblk", "-rn", "-b", "-o", "NAME,PKNAME,SIZE,TYPE,MOUNTPOINT,LABEL"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.parse(text)
    }
  }

  Process {
    id: action
    onRunningChanged: if (!running) { root.busy = false; probe.running = true }
  }

  function decodeEscapes(s) {
    return s.replace(/\\x([0-9a-fA-F]{2})/g, function(_, h) { return String.fromCharCode(parseInt(h, 16)) })
  }

  function parse(text) {
    var rows = String(text).split("\n").filter(function(l) { return l.length > 0 }).map(function(l) { return l.split(" ") })
    // A reader slot with no card reports a size of 0; that is not a card.
    var disk = ""
    for (var i = 0; i < rows.length && disk === ""; i++) {
      if (rows[i][3] === "disk" && devices.indexOf(rows[i][0]) >= 0 && Number(rows[i][2]) > 0) disk = rows[i][0]
    }
    var found = []
    var names = []
    var name = ""
    for (var k = 0; k < rows.length && disk !== ""; k++) {
      var f = rows[k]
      var isPart = f[3] === "part" && f[1] === disk
      // A card with no partition table carries its filesystem on the disk.
      var isBare = f[0] === disk && f[4]
      if (!isPart && !isBare) continue
      names.push(f[0])
      if (f[4]) found.push(decodeEscapes(f[4]))
      if (f[5] && name === "") name = decodeEscapes(f[5])
    }
    diskName = disk
    present = disk !== ""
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
      "else case \"$disk\" in mmcblk*) udisksctl power-off -b \"/dev/$disk\" >/dev/null 2>&1;; esac; sync; " +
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
