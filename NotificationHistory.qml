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
  readonly property var panelColors: Commons.Color.popups
  readonly property var cardColors: Commons.Color.notifications
  readonly property var typography: Style.font
  readonly property string panelFont: "Liberation Sans"
  readonly property var spacing: Style.spacing
  readonly property var notifications: History.recentRows(live, history, clearedThrough, now, dismissed)

  function close() {
    popupOpen = false
    expandedGroup = ""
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

  NotificationPanel {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(382))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(10)

      Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: Style.space(30)
        height: Style.space(3)
        radius: height / 2
        color: Util.alpha(root.panelColors.text, 0.30)
      }

      RowLayout {
        width: parent.width
        spacing: root.spacing.sm

        Text {
          Layout.fillWidth: true
          textFormat: Text.PlainText
          text: strings.t("title")
          color: root.panelColors.text
          font.family: root.panelFont
          font.pixelSize: Style.space(17)
          font.bold: true
          elide: Text.ElideRight
        }

        Button {
          text: strings.t("clearAll")
          fontFamily: root.panelFont
          foreground: root.panelColors.text
          visible: root.notifications.length > 0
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
        font.family: root.panelFont
        font.pixelSize: root.typography.body
      }

      Text {
        width: parent.width
        visible: root.notifications.length === 0
        textFormat: Text.PlainText
        text: strings.t("empty")
        color: root.panelColors.text
        opacity: 0.75
        wrapMode: Text.Wrap
        font.family: root.panelFont
        font.pixelSize: root.typography.body
      }

      ListView {
        id: list
        width: parent.width
        height: Math.min(contentHeight, Style.space(465),
                         Math.max(0, popup.availableCardHeight - popup.verticalContentInset - list.y))
        visible: root.notifications.length > 0
        model: History.groupRows(root.notifications)
        clip: true
        spacing: Style.space(9)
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
          readonly property bool grouped: modelData.rows.length > 1
          readonly property real headerHeight: Style.space(31) * reveal
          property var measuredHeights: ({})
          readonly property real countHeight: grouped ? Style.space(23) : 0
          property real reveal: expanded ? 1 : 0
          readonly property var collapsedLayout: layoutFor(false)
          readonly property var expandedLayout: layoutFor(true)
          width: Math.max(0, list.width - Style.space(8))
          height: headerHeight + interpolate(collapsedLayout.height, expandedLayout.height)

          function layoutFor(open) {
            const sizes = measuredHeights
            return NotificationLayout.compute(modelData.rows, {
              expanded: open,
              gap: Style.space(8),
              peek: Style.space(12),
              inset: Style.space(7),
              heightOf: key => (sizes[key] || Style.space(76))
                + (!open && key === deck.modelData.rows[0].key ? deck.countHeight : 0),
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

          function expand() {
            if (grouped) root.expandedGroup = modelData.key
          }

          Item {
            width: deck.width
            height: deck.headerHeight
            opacity: deck.reveal
            visible: height > 0
            enabled: deck.expanded
            clip: true

            RowLayout {
              width: parent.width
              height: Style.space(28)
              spacing: Style.space(6)

              Text {
                Layout.fillWidth: true
                Layout.leftMargin: Style.space(8)
                textFormat: Text.PlainText
                text: deck.modelData.rows[0]?.app ?? ""
                color: root.panelColors.text
                font.family: root.panelFont
                font.pixelSize: root.typography.body
                font.bold: true
                elide: Text.ElideRight
              }

              Button {
                fontFamily: root.panelFont
                text: strings.t("showLess")
                foreground: root.panelColors.text
                horizontalPadding: Style.space(8)
                verticalPadding: Style.space(3)
                onClicked: root.expandedGroup = ""
              }
            }
          }

          Behavior on reveal {
            NumberAnimation {
              duration: Style.duration(deck.expanded ? 250 : 200)
              easing.type: Easing.Bezier
              easing.bezierCurve: Style.easeOut
            }
          }

          Repeater {
            model: deck.modelData.rows
            BorderSurface {
              id: card
              required property int index
              required property var modelData
              readonly property var notification: modelData
              readonly property bool canExpand: index === 0 && deck.grouped && !deck.expanded
              readonly property real measuredHeight: message.implicitHeight + contentTopInset + contentBottomInset + actions.height
                                                            - (stackCount.visible ? stackCount.implicitHeight + message.spacing : 0)
              readonly property var rest: ({ y: 0, inset: 0, height: measuredHeight, opacity: 0, z: 0 })
              readonly property var shut: deck.collapsedLayout.placements[notification.key] || rest
              readonly property var open: deck.expandedLayout.placements[notification.key] || rest
              property real departing: 0
              x: deck.interpolate(shut.inset, open.inset)
              y: deck.headerHeight + deck.interpolate(shut.y, open.y) - Style.space(24) * departing
              width: Math.max(0, deck.width - 2 * x)
              height: deck.interpolate(shut.height, open.height)
              opacity: deck.interpolate(shut.opacity, open.opacity) * (1 - departing)
              z: shut.z
              enabled: departing === 0 && (index === 0 || deck.expanded)
              clip: true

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
              radius: Style.space(17)
              color: Util.alpha(Util.mix(root.cardColors.background, root.cardColors.text,
                                         expandClick.containsMouse && card.canExpand ? 0.15 : 0.10),
                                card.index === 0 ? 0.82 : 0.70 + 0.12 * deck.reveal)
              borderSpec: Border.flat(Util.alpha(root.cardColors.text, card.index === 0 ? 0.19 : 0.14), 1)

              MouseArea {
                id: expandClick
                anchors.fill: parent
                enabled: card.canExpand
                hoverEnabled: enabled
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: deck.expand()
              }

              Column {
                id: message
                opacity: card.index === 0 ? 1 : deck.reveal
                x: card.contentLeftInset
                y: card.contentTopInset
                width: card.width - card.contentLeftInset - card.contentRightInset
                spacing: Style.space(3)

                RowLayout {
                  width: parent.width
                  spacing: Style.space(7)

                  Rectangle {
                    visible: !!card.notification.app
                    Layout.preferredWidth: Style.space(23)
                    Layout.preferredHeight: Style.space(23)
                    radius: Style.space(7)
                    color: Util.alpha(Commons.Color.accent, 0.22)

                    Text {
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: card.notification.app.slice(0, 1).toLocaleUpperCase()
                      color: root.cardColors.text
                      font.family: root.panelFont
                      font.pixelSize: root.typography.body
                      font.bold: true
                    }
                  }

                  Text {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    text: card.notification.app
                    color: root.cardColors.text
                    opacity: 0.80
                    elide: Text.ElideRight
                    font.family: root.panelFont
                    font.pixelSize: root.typography.body
                    font.bold: true
                  }

                  Button {
                    text: "×"
                    fontFamily: root.panelFont
                    tooltipText: strings.t("dismiss")
                    foreground: root.cardColors.text
                    horizontalPadding: root.spacing.sm
                    verticalPadding: 0
                    onClicked: leave.start()
                  }
                }

                Text {
                  width: parent.width
                  visible: !!text
                  textFormat: Text.PlainText
                  text: card.notification.summary
                  color: root.cardColors.text
                  wrapMode: Text.Wrap
                  maximumLineCount: 2
                  elide: Text.ElideRight
                  font.family: root.panelFont
                  font.pixelSize: root.typography.title
                  font.bold: true
                }

                Text {
                  width: parent.width
                  visible: !!text
                  textFormat: Text.PlainText
                  text: card.notification.body
                  color: root.cardColors.text
                  opacity: 0.85
                  wrapMode: Text.Wrap
                  maximumLineCount: 4
                  elide: Text.ElideRight
                  font.family: root.panelFont
                  font.pixelSize: root.typography.body
                }

                Button {
                  id: stackCount
                  visible: card.canExpand
                  fontFamily: root.panelFont
                  text: strings.t("stackCount").arg(I18n.formatNumber(deck.modelData.rows.length - 1))
                  Accessible.name: strings.tn("more", deck.modelData.rows.length - 1)
                                          .arg(I18n.formatNumber(deck.modelData.rows.length - 1))
                  foreground: Commons.Color.accent
                  horizontalPadding: Style.space(5)
                  verticalPadding: root.spacing.xxs
                  onClicked: deck.expand()
                }
              }

              RowLayout {
                id: actions
                x: card.borderLeft
                y: message.y + message.implicitHeight + card.bottomPadding
                width: card.width - card.borderLeft - card.borderRight
                height: card.notification.actions.length > 0 ? root.spacing.controlHeight : 0
                visible: height > 0
                spacing: 0
                opacity: card.index === 0 ? 1 : deck.reveal

                Repeater {
                  model: card.notification.actions
                  Button {
                    id: screenshotButton
                    fontFamily: root.panelFont
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    text: strings.t(modelData.kind === "open" ? "open" : "edit")
                    foreground: root.cardColors.text
                    onClicked: root.runScreenshotAction(modelData)

                    Rectangle {
                      anchors.left: screenshotButton.left
                      height: screenshotButton.height
                      width: 1
                      color: Util.alpha(root.cardColors.text, 0.22)
                      visible: screenshotButton.index > 0
                    }
                  }
                }
              }

              Rectangle {
                x: actions.x
                y: actions.y
                width: actions.width
                height: 1
                color: Util.alpha(root.cardColors.text, 0.22)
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
