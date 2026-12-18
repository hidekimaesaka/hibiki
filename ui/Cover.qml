import QtQuick
Rectangle {
    id: cover
    property string url: ""
    property string glyph: "albums"
    property bool thumb: false
    property int seed: 0
    radius: 0; color: "#171717"
    Glyph {anchors.centerIn: parent; name: cover.glyph; size: Math.max(16,cover.width*.38); ink:"#5c5c5c";visible: art.status!==Image.Ready}
    Image {
        id: art; anchors.fill:parent
        source: cover.url+(cover.url && cover.thumb?".thumb.jpg":"")
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: cover.thumb?360:1400
        clip:true
    }
}
