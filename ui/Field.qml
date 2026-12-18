import QtQuick
import QtQuick.Controls
TextField {
    color: "#f1f2ef"; placeholderTextColor: "#929292"
    font.pixelSize: app.scaledFont(20)
    leftPadding: 13; rightPadding: 13
    implicitHeight: 42
    selectionColor: "#444444"
    background: Rectangle {radius:0; color:"#101010";border.color: parent.activeFocus?app.accent:"#444444"}
}
