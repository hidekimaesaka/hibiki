import QtQuick
import QtQuick.Controls
Button {
    id: btn
    property string glyph
    property string tip
    property color fill: "transparent"
    property color ink: "#eeeeee"
    property bool active: false
    property bool primary: false
    property bool solid: false
    property bool leading: false
    property int size: 18
    property int px: 14
    property int rounding: 0
    property bool outlined: false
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
             : btn.down?"#292929":btn.hovered?"#1b1b1b":btn.fill
        border.width: btn.visualFocus || btn.outlined ? 1:0; border.color: app.accent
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
                px: btn.px; strong: btn.primary
                color: btn.primary?"#080808":btn.active?app.accent:btn.ink
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
