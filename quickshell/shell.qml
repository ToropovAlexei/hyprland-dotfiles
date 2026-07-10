import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import Quickshell
import "./components"

ShellRoot {

    PanelWindow {
        id: root
        visible: true
        color: "red"

        anchors {
            right: true
            bottom: true
        }

        margins {
            right: 25
            bottom: 0
        }

        Rectangle {
            width: implicitWidth
            height: implicitHeight
            color: "#250000ff"

            Button {
                text: "Exit"
            }
            MaterialSymbol {
                text: "rocket_launch"
            }
        }
    }
}
