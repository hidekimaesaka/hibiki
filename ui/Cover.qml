import QtQuick
Rectangle {
    id: cover
    property string url: ""
    property string glyph: "albums"
    property bool thumb: false
    property int seed: 0
    radius: 7; color: ["#292e30","#373539","#35423c","#3d3732","#35394a"][Math.abs(seed)%5]
    Glyph {anchors.centerIn: parent; name: cover.glyph; size: Math.max(16,cover.width*.38); ink:"#818b86";visible: art.status!==Image.Ready}
    Image {
        id: art; anchors.fill:parent
        source: cover.url+(cover.url && cover.thumb?".thumb.jpg":"")
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: cover.thumb?360:1400
        clip:true
    }
}
