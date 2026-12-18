import QtQuick
import QtQuick.Controls
Button {
    id: btn
    property string glyph
    property string tip
    property color fill: "transparent"
    property color ink: "#d9dbd9"
    property bool active: false
    property bool primary: false
    property bool solid: false
    property bool leading: false
    property int size: 18
    property int px: 14
    property int rounding: 9
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    implicitWidth: text ? line.implicitWidth+30 : 34
    implicitHeight: text ? 40 : 34
    ToolTip.visible: tip && hovered
    ToolTip.text: tip
    ToolTip.delay: 550
    Accessible.name: text || tip
    opacity: enabled?1:0.42
    background: Rectangle {
        radius: btn.rounding
        color: btn.primary ? (btn.hovered?Qt.lighter(app.accent,1.12):app.accent)
             : btn.down?"#3b3e3b":btn.active?Qt.rgba(app.accent.r,app.accent.g,app.accent.b,.12)
             : btn.hovered?"#2b2e2e":btn.fill
        border.width: btn.visualFocus ? 1:0; border.color: app.accent
    }
    contentItem: Item {
        Row {
            id: line
            anchors.verticalCenter: parent.verticalCenter
            x: btn.leading ? 9 : (parent.width-width)/2
            spacing: btn.leading ? 13:9
            Glyph {
                visible: !!btn.glyph; name: btn.glyph; ink: label.color; size: btn.size; solid: btn.solid
                anchors.verticalCenter: parent.verticalCenter
            }
            Txt {
                id: label
                text: btn.text; visible: !!text
                width: btn.leading ? Math.max(0,btn.width-58):implicitWidth
                px: btn.px; strong: btn.primary || btn.active
                color: btn.primary?"#131a0f":btn.active?app.accent:btn.ink
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
