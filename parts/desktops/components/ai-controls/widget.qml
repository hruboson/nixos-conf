import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ShellRoot {
	PanelWindow {
        id: root
		WlrLayershell.layer: WlrLayer.Top
		WlrLayershell.namespace: "widget"
        visible: true

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        color: "transparent"

        property bool aiActive: false
        property bool librechatActive: false
        property string statusLabel: "Checking..."
        property color statusColor: "#878787"

        function updateStatusText() {
            if (root.aiActive && root.librechatActive) {
                root.statusLabel = "Running"
                root.statusColor = "#7fa563"
            } else if (root.aiActive || root.librechatActive) {
                root.statusLabel = "Partial"
                root.statusColor = "#e0a363"
            } else {
                root.statusLabel = "Stopped"
                root.statusColor = "#d8647e"
            }
        }

        function refreshStatus() {
            llamaStatus.running = false
            llamaStatus.running = true
            librechatStatus.running = false
            librechatStatus.running = true
        }

        function runAiAction(cmdName) {
            aiRunner.command = [cmdName]
            aiRunner.running = false
            aiRunner.running = true
        }

        IpcHandler {
            target: "ai-widget"
            function toggle(): void {
                root.visible = !root.visible
                if (root.visible) {
                    root.refreshStatus()
                }
            }
        }

        Process {
            id: llamaStatus
            command: ["systemctl", "--user", "is-active", "--quiet", "llama-server.service"]
            running: true
            onExited: (exitCode, exitStatus) => {
                root.aiActive = (exitCode === 0)
                root.updateStatusText()
            }
        }

        Process {
            id: librechatStatus
            command: ["systemctl", "is-active", "--quiet", "librechat.service"]
            running: true
            onExited: (exitCode, exitStatus) => {
                root.librechatActive = (exitCode === 0)
                root.updateStatusText()
            }
        }

        Process {
            id: aiRunner
            command: ["true"]
            running: false
            onExited: (exitCode, exitStatus) => {
                statusRefreshTimer.restart()
            }
        }

        Timer {
            id: statusRefreshTimer
            interval: 400
            repeat: false
            onTriggered: root.refreshStatus()
        }

        Process {
            id: webLauncher
            command: ["xdg-open", "http://ai.local"]
            running: false
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {
                root.visible = false
            }
        }

        Rectangle {
            id: panel
            width: 220
            height: 150

            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.margins: 8

            color: "#141415"
            border.width: 1
            border.color: "#f3be7c"
            radius: 5

            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: "Local AI"
                        color: "#f3be7c"
                        font.bold: true
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        width: 7
                        height: 7
                        radius: 4
                        color: root.statusColor
                    }

                    Text {
                        text: root.statusLabel
                        color: root.statusColor
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: "#252530"
                }

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "AI + LibreChat"
                        color: "#cdcdcd"
                    }

                    Item { Layout.fillWidth: true }

                    Switch {
                        id: aiSwitch
                        checked: root.aiActive && root.librechatActive
                        onClicked: {
                            root.runAiAction(checked ? "AIOn" : "AIOff")
                        }

                        indicator: Rectangle {
                            implicitWidth: 38
                            implicitHeight: 20
                            x: aiSwitch.leftPadding
                            y: parent.height / 2 - height / 2
                            radius: 10
                            color: aiSwitch.checked ? "#1c1c24" : "#252530"
                            border.color: aiSwitch.checked ? "#7fa563" : "#606079"
                            border.width: 1

                            Rectangle {
                                x: aiSwitch.checked ? parent.width - width - 3 : 3
                                y: 3
                                width: 14
                                height: 14
                                radius: 7
                                color: aiSwitch.checked ? "#7fa563" : "#878787"

                                Behavior on x {
                                    NumberAnimation { duration: 120 }
                                }
                            }
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "Web UI"
                        color: "#b4d4cf"
                    }

                    Item { Layout.fillWidth: true }

                    Button {
                        Layout.preferredWidth: 105
                        Layout.preferredHeight: 26
                        text: "ai.local"
                        contentItem: Text {
                            text: parent.text
                            color: "white"
                            font.bold: true
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle {
                            color: "#1c1c24"
                            radius: 4
                            border.width: 1
                            border.color: "#b4d4cf"
                        }
                        onClicked: {
                            webLauncher.running = false
                            webLauncher.running = true
                        }
                    }
                }
            }
        }
    }
}
