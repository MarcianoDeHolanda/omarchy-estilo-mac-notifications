pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "History.js" as History
import "NotificationLayout.js" as NotificationLayout

BarWidget {
  id: root
  moduleName: "notta.estilo-mac-notifications"
  implicitWidth: root.vertical ? root.barSize : button.implicitWidth
  implicitHeight: root.vertical ? button.implicitHeight : root.barSize

  readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/omarchy/notifications"
  property bool popupOpen: false
  property var live: []
  property var history: []
  property double clearedThrough: 0
  property var dismissed: ({})
  property string expandedGroup: ""
  property double now: Date.now() / 1000
  property bool actionFailed: false
  readonly property var notifications: History.recentRows(live, history, clearedThrough, now, dismissed)

  function close() {
    popupOpen = false
    expandedGroup = ""
  }

  function hoverStack(group, hovered) {
    if (hovered) {
      collapseStack.stop()
      expandedGroup = group
    } else if (expandedGroup === group) {
      collapseStack.restart()
    }
  }

  Timer {
    id: collapseStack
    interval: 120
    onTriggered: root.expandedGroup = ""
  }

  function clearAll() {
    clearedThrough = Date.now() / 1000
    expandedGroup = ""
    dismissed = ({})
    saveDismissals()
    Util.execArgv(["omarchy-shell", "notifications", "dismissAll"])
  }

  function dismissOne(notification) {
    const next = Object.assign({}, dismissed)
    for (const key of notification.aliases) next[key] = notification.timestamp
    dismissed = next
    saveDismissals()
  }

  function saveDismissals() {
    const saved = History.readDismissals(clearedFile.text(), Date.now() / 1000)
    const state = History.readDismissals(JSON.stringify({
      clearedThrough: Math.max(clearedThrough, saved.clearedThrough),
      dismissed: Object.assign({}, saved.dismissed, dismissed)
    }), Date.now() / 1000)
    dismissed = state.dismissed
    clearedThrough = state.clearedThrough
    clearedFile.setText(JSON.stringify(state) + "\n")
  }

  function runScreenshotAction(action) {
    if (screenshotAction.running) return
    actionFailed = false
    const script = decodeURIComponent(Qt.resolvedUrl("screenshot-action.py").toString().replace(/^file:\/\//, ""))
    screenshotAction.command = ["/usr/bin/python3", script, action.kind, action.path, action.token]
    screenshotAction.running = true
  }

  Process {
    id: screenshotAction
    onExited: function(code) {
      if (code === 0) root.close()
      else root.actionFailed = true
    }
  }

  FileView {
    path: root.stateDir + "/live.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.live = History.readRows(text())
    onLoadFailed: root.live = []
  }

  FileView {
    path: root.stateDir + "/history.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.history = History.readRows(text())
    onLoadFailed: root.history = []
  }

  FileView {
    id: clearedFile
    path: root.stateDir + "/bar-cleared-through"
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      const saved = History.readDismissals(text(), Date.now() / 1000)
      root.clearedThrough = Math.max(root.clearedThrough, saved.clearedThrough)
      root.dismissed = Object.assign({}, root.dismissed, saved.dismissed)
    }
  }

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰂚"
    tooltipText: strings.t("tooltip")
    active: root.popupOpen
    onPressed: function(mouseButton) {
      if (mouseButton !== Qt.LeftButton) return
      root.now = Date.now() / 1000
      root.actionFailed = false
      if (root.popupOpen) root.close()
      else root.popupOpen = true
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(360))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.spacing.md

      RowLayout {
        width: parent.width
        spacing: Style.spacing.sm

        Text {
          Layout.fillWidth: true
          textFormat: Text.PlainText
          text: strings.t("title")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
          font.bold: true
          elide: Text.ElideRight
        }

        Button {
          text: strings.t("clearAll")
          foreground: Commons.Color.popups.text
          bordered: true
          onClicked: root.clearAll()
        }
      }

      Text {
        width: parent.width
        visible: root.actionFailed
        textFormat: Text.PlainText
        text: strings.t("actionFailed")
        color: Commons.Color.urgent
        wrapMode: Text.Wrap
        font.family: Style.font.family
        font.pixelSize: Style.font.body
      }

      Text {
        width: parent.width
        visible: root.notifications.length === 0
        textFormat: Text.PlainText
        text: strings.t("empty")
        color: Commons.Color.popups.text
        opacity: 0.75
        wrapMode: Text.Wrap
        font.family: Style.font.family
        font.pixelSize: Style.font.body
      }

      ListView {
        id: list
        width: parent.width
        height: Math.min(contentHeight, Style.space(360),
                         Math.max(0, popup.availableCardHeight - popup.verticalContentInset - list.y))
        visible: root.notifications.length > 0
        model: History.groupRows(root.notifications)
        clip: true
        spacing: Style.spacing.lg
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar {}

        displaced: Transition {
          NumberAnimation {
            properties: "y"
            duration: Style.duration(200)
            easing.type: Easing.Bezier
            easing.bezierCurve: Style.easeOut
          }
        }

        delegate: Item {
          id: deck
          required property var modelData
          readonly property bool expanded: root.expandedGroup === modelData.key && modelData.rows.length > 1
          property var measuredHeights: ({})
          property real reveal: expanded ? 1 : 0
          readonly property var collapsedLayout: layoutFor(false)
          readonly property var expandedLayout: layoutFor(true)
          width: list.width - Style.spacing.md
          height: interpolate(collapsedLayout.height, expandedLayout.height)

          function layoutFor(open) {
            const sizes = measuredHeights
            return NotificationLayout.compute(modelData.rows, {
              expanded: open,
              gap: Style.space(6),
              heightOf: key => sizes[key] || Style.space(76),
              widthOf: () => width
            })
          }

          function setMeasuredHeight(key, measured) {
            if (measured <= 0 || measuredHeights[key] === measured) return
            const next = Object.assign({}, measuredHeights)
            next[key] = measured
            measuredHeights = next
          }

          function interpolate(from, to) { return from + (to - from) * reveal }

          Behavior on reveal {
            NumberAnimation {
              duration: Style.duration(deck.expanded ? 250 : 200)
              easing.type: Easing.Bezier
              easing.bezierCurve: Style.easeOut
            }
          }

          HoverHandler {
            enabled: deck.modelData.rows.length > 1
            onHoveredChanged: root.hoverStack(deck.modelData.key, hovered)
          }

          Repeater {
            model: deck.modelData.rows
            BorderSurface {
              id: card
              required property int index
              required property var modelData
              readonly property var notification: modelData
              readonly property real measuredHeight: message.implicitHeight + contentTopInset + contentBottomInset + actions.height
              readonly property var rest: ({ y: 0, height: measuredHeight, scale: 1, opacity: 0, z: 0 })
              readonly property var shut: deck.collapsedLayout.placements[notification.key] || rest
              readonly property var open: deck.expandedLayout.placements[notification.key] || rest
              property real departing: 0
              y: deck.interpolate(shut.y, open.y) - Style.space(24) * departing
              width: deck.width
              height: deck.interpolate(shut.height, open.height)
              scale: deck.interpolate(shut.scale, open.scale)
              opacity: deck.interpolate(shut.opacity, open.opacity) * (1 - departing)
              z: shut.z
              enabled: departing === 0 && (index === 0 || deck.expanded)
              clip: true
              transformOrigin: Item.TopRight

              Component.onCompleted: deck.setMeasuredHeight(notification.key, measuredHeight)
              onMeasuredHeightChanged: deck.setMeasuredHeight(notification.key, measuredHeight)

              NumberAnimation {
                id: leave
                target: card
                property: "departing"
                to: 1
                duration: Style.duration(200)
                easing.type: Easing.Bezier
                easing.bezierCurve: Style.easeOut
                onFinished: root.dismissOne(card.notification)
              }
              padding: Style.space(12)
              radius: Style.cornerRadius
              // The panel already provides the translucent background behind the list.
              color: Util.alpha(Commons.Color.notifications.background, 0.18)
              borderSpec: Border.surfaceSpec("notifications", "border",
                                             Commons.Color.notifications.border, Math.max(1, Style.space(2)))

              Column {
                id: message
                opacity: card.index === 0 ? 1 : deck.reveal
                x: card.contentLeftInset
                y: card.contentTopInset
                width: card.width - card.contentLeftInset - card.contentRightInset
                spacing: Style.space(3)

                RowLayout {
                  width: parent.width
                  spacing: Style.spacing.sm

                  Text {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    text: card.notification.summary
                    color: Commons.Color.notifications.text
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.family: "Liberation Sans"
                    font.pixelSize: Style.font.title
                    font.bold: true
                  }

                  Button {
                    Layout.alignment: Qt.AlignTop
                    text: "×"
                    tooltipText: strings.t("dismiss")
                    foreground: Commons.Color.notifications.text
                    horizontalPadding: Style.spacing.sm
                    verticalPadding: 0
                    onClicked: leave.start()
                  }
                }

                Text {
                  width: parent.width
                  visible: text.length > 0
                  textFormat: Text.PlainText
                  text: card.notification.body
                  color: Commons.Color.notifications.text
                  opacity: 0.85
                  wrapMode: Text.Wrap
                  maximumLineCount: 4
                  elide: Text.ElideRight
                  font.family: "Liberation Sans"
                  font.pixelSize: Style.font.title
                }

                Text {
                  width: parent.width
                  visible: text.length > 0
                  textFormat: Text.PlainText
                  text: card.notification.app
                  color: Commons.Color.notifications.text
                  opacity: 0.7
                  elide: Text.ElideRight
                  font.family: "Liberation Sans"
                  font.pixelSize: Style.font.body
                }

                Button {
                  visible: card.index === 0 && deck.modelData.rows.length > 1
                  text: deck.expanded ? strings.t("collapse")
                    : strings.tn("more", deck.modelData.rows.length - 1).arg(I18n.formatNumber(deck.modelData.rows.length - 1))
                  foreground: Commons.Color.notifications.text
                  verticalPadding: Style.spacing.xxs
                  onClicked: root.expandedGroup = deck.expanded ? "" : deck.modelData.key
                }
              }

              RowLayout {
                id: actions
                x: card.borderLeft
                y: message.y + message.implicitHeight + card.bottomPadding
                width: card.width - card.borderLeft - card.borderRight
                height: card.notification.actions.length > 0 ? Style.spacing.controlHeight : 0
                visible: height > 0
                spacing: 0
                opacity: card.index === 0 ? 1 : deck.reveal

                Repeater {
                  model: card.notification.actions
                  Button {
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    text: strings.t(modelData.kind === "open" ? "open" : "edit")
                    foreground: Commons.Color.notifications.text
                    onClicked: root.runScreenshotAction(modelData)

                    Rectangle {
                      anchors.left: parent.left
                      height: parent.height
                      width: 1
                      color: Util.alpha(Commons.Color.notifications.text, 0.22)
                      visible: parent.index > 0
                    }
                  }
                }
              }

              Rectangle {
                x: actions.x
                y: actions.y
                width: actions.width
                height: 1
                color: Util.alpha(Commons.Color.notifications.text, 0.22)
                visible: actions.visible
                opacity: actions.opacity
              }
            }
          }
        }
      }
    }
  }
}
