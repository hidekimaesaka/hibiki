import QtQuick
Text {
    property int px: 14
    property bool strong: false
    font.pixelSize: app.scaledFont(px)
    font.weight: strong ? Font.DemiBold : Font.Normal
    color: "#f1f2ef"
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
    textFormat: Text.PlainText
}
