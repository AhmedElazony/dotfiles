import QtQuick
import QtQuick.Controls.Basic
import Quickshell

Item {
    id: root
    required property QsMenuHandle handle
    required property var theme
    readonly property color accent: theme.accentPrimary
    readonly property color tint: Qt.alpha(accent, 0.20)

    function show(x) {
        if (!handle || host.visible) return
        const bar = host.anchor.window.contentItem
        const point = root.mapToItem(bar, x, 0)
        host.anchor.rect = Qt.rect(point.x - host.implicitWidth, bar.height, 1, 1)
        host.panel = menuFactory.createObject(host.contentItem, { source: handle, topLevel: true })
        host.visible = true
        host.panel.open()
    }

    PopupWindow {
        id: host
        property Menu panel: null
        anchor.window: root.QsWindow.window
        anchor.gravity: Edges.Bottom | Edges.Right
        grabFocus: true
        color: "transparent"
        implicitWidth: 310
        implicitHeight: panel?.height ?? 1
        onVisibleChanged: {
            if (!visible && panel) {
                const closing = panel
                panel = null
                closing.dismiss()
                closing.destroy()
            }
        }
    }

    Component {
        id: menuFactory
        Menu {
            id: panel
            required property QsMenuHandle source
            property bool topLevel: false
            popupType: topLevel ? Popup.Item : Popup.Window
            onClosed: if (topLevel) host.visible = false
            padding: 5
            width: host.implicitWidth
            height: Math.min(implicitHeight, root.Screen.height * 0.85)
            palette.windowText: root.theme.textPrimary
            palette.disabled.windowText: root.theme.textSecondary
            background: Rectangle {
                implicitHeight: 32
                color: root.theme.bgSurface
                border.color: Qt.tint(color, Qt.alpha(root.accent, 0.45))
                radius: 10
            }

            component RowItem: MenuItem {
                id: row
                hoverEnabled: true
                icon.width: 16
                icon.height: 16
                icon.color: root.theme.textPrimary
                font.pixelSize: 13
                font.family: "SF Pro Display"
                horizontalPadding: 10
                background: Rectangle {
                    implicitHeight: 30
                    radius: 6
                    color: row.enabled && (row.highlighted || row.hovered || row.down) ? root.tint : "transparent"
                }
            }
            delegate: RowItem {}

            QsMenuOpener {
                id: opener
                menu: panel.visible ? panel.source : null
            }
            Component {
                id: actionFactory
                RowItem {
                    required property QsMenuEntry entry
                    text: entry?.text ?? ""
                    enabled: entry?.enabled ?? false
                    icon.source: entry?.icon ?? ""
                    checkable: !!entry && entry.buttonType !== QsMenuButtonType.None
                    checked: !!entry && entry.checkState !== Qt.Unchecked
                    indicator: Text {
                        x: parent.leftPadding
                        anchors.verticalCenter: parent.verticalCenter
                        width: 16
                        color: root.accent
                        visible: parent.checkable && parent.checked
                        text: parent.entry?.buttonType === QsMenuButtonType.RadioButton ? "●"
                            : parent.entry?.checkState === Qt.PartiallyChecked ? "−" : "✓"
                    }
                    onTriggered: entry.triggered()
                }
            }
            Component {
                id: separatorFactory
                MenuSeparator {
                    padding: 4
                    contentItem: Rectangle { implicitHeight: 1; color: root.tint }
                }
            }

            // Qt creates the arrow and handles keyboard navigation for inserted submenus.
            Instantiator {
                model: opener.children
                delegate: QtObject {
                    required property QsMenuEntry modelData
                    property bool submenu: false
                }
                onObjectAdded: (index, obj) => {
                    const entry = obj.modelData
                    if (entry.isSeparator) {
                        panel.insertItem(index, separatorFactory.createObject(null))
                    } else if (entry.hasChildren) {
                        obj.submenu = true
                        panel.insertMenu(index, menuFactory.createObject(panel, {
                            source: entry, title: Qt.binding(() => entry?.text ?? ""),
                            enabled: Qt.binding(() => entry?.enabled ?? false)
                        }))
                    } else {
                        panel.insertItem(index, actionFactory.createObject(null, { entry }))
                    }
                }
                onObjectRemoved: (index, obj) => {
                    if (obj.submenu) panel.removeMenu(panel.menuAt(index))
                    else panel.removeItem(panel.itemAt(index))
                }
            }
        }
    }
}
