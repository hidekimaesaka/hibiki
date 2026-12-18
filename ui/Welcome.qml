import QtQuick
import QtQuick.Layouts
ColumnLayout {
    spacing:22
    Rectangle {
        Layout.fillWidth:true; Layout.fillHeight:true; Layout.minimumHeight:280
        radius:20;clip:true
        gradient:Gradient {
            orientation: Gradient.Horizontal
            GradientStop {position:0;color:"#212622"}
            GradientStop {position:.58;color:"#262c25"}
            GradientStop {position:1;color:"#393c2c"}
        }
        Image {
            anchors.right:parent.right;anchors.rightMargin:parent.width*.015
            anchors.verticalCenter:parent.verticalCenter
            width:parent.width*.51;height:parent.height*.98;fillMode:Image.PreserveAspectFit;source:"sleeve.svg"
            sourceSize.width:1000
        }
        Column {
            x:parent.width*.048; width:parent.width*.49
            anchors.verticalCenter:parent.verticalCenter
            spacing:parent.height<360?14:22
            Txt {text:"BIBLIOTECA LOCAL";font.letterSpacing:2;strong:true;px:11;color:app.accent}
            Txt {text:"Sua biblioteca\ncomeça aqui.";px:Math.min(48,parent.width*.099);font.letterSpacing:-1.6;strong:true;lineHeight:1.02}
            Txt {
                text:"Adicione suas músicas e organize seus álbuns e playlists em um só lugar."
                wrapMode:Text.WordWrap;width:Math.min(parent.width*.95,370);color:"#bec4bc";px:15;lineHeight:1.35
            }
            Row {
                spacing:9
                Btn {text:"Adicionar pasta";glyph:"folders";primary:true;onClicked:app.pickFolder()}
                Btn {text:parent.parent.width<335?"Arquivos":"Escolher arquivos";fill:"#373e36";onClicked:app.pickFiles()}
            }
        }
    }
    Txt {text:"Acesso rápido";strong:true;px:19}
    RowLayout {
        Layout.fillWidth:true;spacing:14
        Repeater {
            model:[["list","Criar playlist","Nome e capa personalizados"],["importFile","Importar M3U8","Playlists do seu computador"],["gear","Saída de áudio","Dispositivos e qualidade"]]
            delegate: Rectangle {
                Layout.fillWidth:true; Layout.preferredWidth:1;Layout.preferredHeight:112
                color:pointer.containsMouse?"#252a28":"#1c1f20"; radius:14
                border.color:pointer.containsMouse?"#495448":"#2c3030"
                Glyph {x:18;y:16;name:modelData[0];ink:app.accent;size:22}
                Glyph {anchors.right:parent.right;anchors.rightMargin:15;y:18;name:"forward";ink:"#878f8a";size:16}
                Txt {x:18;y:51;text:modelData[1];strong:true;px:15}
                Txt {x:18;y:77;width:parent.width-30;text:modelData[2];color:app.muted;px:12}
                MouseArea {
                    id:pointer;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                    onClicked:index===0?app.editList({}):index===1?app.pickM3u():app.settings()
                }
            }
        }
    }
}
