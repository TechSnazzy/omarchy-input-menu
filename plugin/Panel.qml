import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Ui
import qs.Commons

// Mouse & Touchpad bar widget: a mouse glyph in the bar that opens a popup of
// toggles and segmented speed controls. Every control shells out to
// `omarchy-input-tweak`, which applies the change live and persists it into
// ~/.config/hypr/input.lua. State is read back from `omarchy-input-tweak json`.
Panel {
  id: root
  moduleName: "sean.input-tweaks"
  ipcTarget: "sean.input-tweaks"

  // key -> current value (all strings), from `omarchy-input-tweak json`.
  property var values: ({})
  property bool touchpadPresent: false
  property bool busy: false

  readonly property color fg: bar ? bar.foreground : Color.foreground
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  function refresh() { stateProc.running = true }

  function run(args) {
    if (root.busy) return
    root.busy = true
    actionProc.command = ["omarchy-input-tweak"].concat(args)
    actionProc.running = true
  }

  function isOn(key) { return String(root.values[key]) === "true" }
  function toggleKey(key) { root.run(["toggle", key]) }
  function setKey(key, val) { root.run(["set", key, String(val)]) }

  // Which preset (array of numeric strings) matches the live value, or "".
  function preset(key, opts) {
    var cur = parseFloat(root.values[key])
    if (isNaN(cur)) return ""
    for (var i = 0; i < opts.length; i++)
      if (Math.abs(parseFloat(opts[i]) - cur) < 0.001) return opts[i]
    return ""
  }

  Component.onCompleted: refresh()

  // Refresh while open so external changes (menu, CLI) show up.
  Timer {
    interval: 4000
    running: root.opened
    repeat: true
    onTriggered: root.refresh()
  }

  Process {
    id: stateProc
    command: ["omarchy-input-tweak", "json"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var obj = JSON.parse(String(text || "{}"))
          root.touchpadPresent = obj.touchpad_present === true
          root.values = obj.values || {}
        } catch (e) {
          // keep the previous snapshot on a parse failure
        }
      }
    }
  }

  Process {
    id: actionProc
    stdout: StdioCollector { waitForEnd: true }
    onRunningChanged: {
      if (running) return
      root.busy = false
      root.refresh()
    }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰍽"
    tooltipText: "Mouse & Touchpad"
    onPressed: function(b) { root.toggle() }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(360))
    // No height cap — grow to fit the content, clamped to the screen by
    // fittedContentHeight; the ScrollView only engages on a very short display.
    contentHeight: panel.fittedContentHeight(column.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      ScrollView {
        id: scroller
        anchors.fill: parent
        clip: true
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        ScrollBar.vertical.policy: column.implicitHeight > height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff

        Column {
          id: column
          width: scroller.availableWidth
          spacing: Style.space(11)

          // ---------- Hero ----------
          Row {
            width: parent.width
            spacing: Style.space(14)

            Text {
              textFormat: Text.PlainText
              text: "󰍽"
              color: root.fg
              font.family: root.fontFamily
              font.pixelSize: Style.font.display
              anchors.verticalCenter: parent.verticalCenter
            }

            Column {
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(2)

              Text {
                textFormat: Text.PlainText
                text: "Mouse & Touchpad"
                color: root.fg
                font.family: root.fontFamily
                font.pixelSize: Style.font.title
                font.bold: true
              }
              Text {
                textFormat: Text.PlainText
                text: root.busy ? "APPLYING…" : "INPUT DEVICES"
                color: Qt.darker(root.fg, 1.4)
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
                font.bold: true
                font.letterSpacing: 1.2
              }
            }
          }

          // ---------- Mouse ----------
          PanelSeparator { foreground: root.fg }
          PanelSectionHeader { text: "MOUSE"; foreground: root.fg; fontFamily: root.fontFamily }

          Toggle {
            width: parent.width
            label: "Natural scroll"
            foreground: root.fg
            accent: Color.accent
            checked: root.isOn("mouse.natural-scroll")
            onClicked: root.toggleKey("mouse.natural-scroll")
          }

          Column {
            width: parent.width
            spacing: Style.space(6)
            PanelSectionHeader { text: "ACCELERATION"; foreground: root.fg; fontFamily: root.fontFamily }
            ButtonGroup {
              focusable: false
              foreground: root.fg
              background: root.bar.background
              accent: Color.accent
              fontFamily: root.fontFamily
              options: [
                { value: "adaptive", label: "Adaptive" },
                { value: "flat", label: "Flat" }
              ]
              value: root.values["mouse.accel-profile"] || "adaptive"
              onChanged: function(v) { root.setKey("mouse.accel-profile", v) }
            }
          }

          Column {
            width: parent.width
            spacing: Style.space(6)
            PanelSectionHeader { text: "WHEEL SCROLL SPEED"; foreground: root.fg; fontFamily: root.fontFamily }
            ButtonGroup {
              focusable: false
              foreground: root.fg
              background: root.bar.background
              accent: Color.accent
              fontFamily: root.fontFamily
              options: [
                { value: "0.5", label: "Slow" },
                { value: "0.8", label: "Medium" },
                { value: "1.2", label: "Fast" }
              ]
              value: root.preset("mouse.scroll-factor", ["0.5", "0.8", "1.2"])
              onChanged: function(v) { root.setKey("mouse.scroll-factor", v) }
            }
          }

          Column {
            width: parent.width
            spacing: Style.space(6)
            PanelSectionHeader { text: "POINTER SPEED"; foreground: root.fg; fontFamily: root.fontFamily }
            ButtonGroup {
              focusable: false
              foreground: root.fg
              background: root.bar.background
              accent: Color.accent
              fontFamily: root.fontFamily
              options: [
                { value: "-0.5", label: "Slow" },
                { value: "0", label: "Normal" },
                { value: "0.4", label: "Fast" }
              ]
              value: root.preset("mouse.sensitivity", ["-0.5", "0", "0.4"])
              onChanged: function(v) { root.setKey("mouse.sensitivity", v) }
            }
          }

          // ---------- Touchpad ----------
          PanelSeparator { foreground: root.fg; visible: root.touchpadPresent }
          PanelSectionHeader {
            text: "TOUCHPAD"
            foreground: root.fg
            fontFamily: root.fontFamily
            visible: root.touchpadPresent
          }

          Column {
            width: parent.width
            spacing: Style.space(11)
            visible: root.touchpadPresent

            Toggle {
              width: parent.width
              label: "Natural scroll"
              foreground: root.fg
              accent: Color.accent
              checked: root.isOn("touchpad.natural-scroll")
              onClicked: root.toggleKey("touchpad.natural-scroll")
            }
            Toggle {
              width: parent.width
              label: "Tap to click"
              foreground: root.fg
              accent: Color.accent
              checked: root.isOn("touchpad.tap-to-click")
              onClicked: root.toggleKey("touchpad.tap-to-click")
            }
            Toggle {
              width: parent.width
              label: "Two-finger right click"
              foreground: root.fg
              accent: Color.accent
              checked: root.isOn("touchpad.clickfinger")
              onClicked: root.toggleKey("touchpad.clickfinger")
            }
            Toggle {
              width: parent.width
              label: "Disable while typing"
              foreground: root.fg
              accent: Color.accent
              checked: root.isOn("touchpad.disable-while-typing")
              onClicked: root.toggleKey("touchpad.disable-while-typing")
            }

            Column {
              width: parent.width
              spacing: Style.space(6)
              PanelSectionHeader { text: "SCROLL SPEED"; foreground: root.fg; fontFamily: root.fontFamily }
              ButtonGroup {
                focusable: false
                foreground: root.fg
                background: root.bar.background
                accent: Color.accent
                fontFamily: root.fontFamily
                options: [
                  { value: "0.4", label: "Slow" },
                  { value: "0.6", label: "Medium" },
                  { value: "1.0", label: "Fast" }
                ]
                value: root.preset("touchpad.scroll-factor", ["0.4", "0.6", "1.0"])
                onChanged: function(v) { root.setKey("touchpad.scroll-factor", v) }
              }
            }
          }

          // ---------- Reset ----------
          PanelSeparator { foreground: root.fg }
          Button {
            text: "Reset to defaults"
            bordered: true
            foreground: root.fg
            accent: Color.accent
            fontFamily: root.fontFamily
            onClicked: root.run(["reset", "--all"])
          }
        }
      }
    }
  }
}
