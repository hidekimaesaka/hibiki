import QtQuick
import QtQuick.Layouts

RowLayout {
    spacing:Math.max(32,width*.055)
    Item {
        Layout.preferredWidth:Math.min(parent.width*.45,parent.height-20)
        Layout.preferredHeight:Layout.preferredWidth
        Layout.alignment:Qt.AlignVCenter
        Image {
            anchors.fill:parent
            source:"welcome.png"
            fillMode:Image.PreserveAspectCrop
            asynchronous:true
        }
        Rectangle {anchors.fill:parent;color:"transparent";border.color:"#292929"}
    }
    ColumnLayout {
        Layout.fillWidth:true;Layout.alignment:Qt.AlignVCenter;spacing:22
        Txt {Layout.fillWidth:true;text:"Sua biblioteca.";px:Math.min(68,Math.max(40,app.width*.05));font.letterSpacing:-1.8*app.fontScale/100;wrapMode:Text.WordWrap}
        Txt {Layout.fillWidth:true;text:"Adicione suas músicas locais.";px:Math.min(26,app.width*.022);color:app.muted;wrapMode:Text.WordWrap}
        Rectangle {Layout.fillWidth:true;height:1;color:app.hairline;Layout.topMargin:8}
        Btn {Layout.fillWidth:true;leading:true;glyph:"folders";text:"Adicionar pasta";px:21;rounding:0;implicitHeight:48;onClicked:app.pickFolder()}
        Rectangle {Layout.fillWidth:true;height:1;color:app.hairline}
        Btn {Layout.fillWidth:true;leading:true;glyph:"importFile";text:"Escolher arquivos";px:21;rounding:0;implicitHeight:48;onClicked:app.pickFiles()}
        Rectangle {Layout.fillWidth:true;height:1;color:app.hairline}
        Btn {Layout.fillWidth:true;leading:true;glyph:"queue";text:"Importar playlist";px:19;rounding:0;implicitHeight:44;onClicked:app.pickM3u()}
        Rectangle {Layout.fillWidth:true;height:1;color:app.hairline}
    }
}
