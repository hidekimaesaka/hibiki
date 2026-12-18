import QtQuick
import QtQuick.Controls
TextField {
    color: "#f1f2ef"; placeholderTextColor: "#929995"
    font.pixelSize: 14
    leftPadding: 13; rightPadding: 13
    implicitHeight: 42
    selectionColor: "#637664"
    background: Rectangle {radius:9; color:"#161819";border.color: parent.activeFocus?app.accent:"#343837"}
}
