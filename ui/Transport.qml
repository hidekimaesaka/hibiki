import QtQuick
import QtQuick.Layouts

Rectangle {
    color:"#050505"
    property var song:player.current
    property bool direct:player.output.startsWith("raw:")
    property real lastVolume:0.7
    Rectangle {height:1;width:parent.width;color:"#e5e5e5"}
    Item {
        anchors.fill:parent;anchors.leftMargin:app.mini?16:app.width*.026;anchors.rightMargin:anchors.leftMargin
        ColumnLayout {
            anchors.left:parent.left;anchors.right:controls.left;anchors.rightMargin:12;anchors.verticalCenter:parent.verticalCenter;spacing:6
            RowLayout {
                Layout.fillWidth:true;spacing:5
                Txt {Layout.fillWidth:true;text:song.title||"Nada tocando";px:app.mini?15:17;visible:true}
                Btn {visible:!!song.id && !app.mini;glyph:"favorites";solid:!!song.favorite;tip:"Favoritar";onClicked:lib.favorite(song.id)}
                Btn {visible:!!song.id && !app.mini;glyph:"expand";tip:"Ver capa em tela cheia";onClicked:app.toggleFull()}
            }
            Txt {Layout.fillWidth:true;text:song.id?app.quality(song):"";visible:!!text;color:app.muted;px:app.mini?12:16}
            Btn {visible:!app.mini;glyph:"signal";size:17;tip:"Caminho do sinal";text:"Sinal";px:12;ink:app.muted;implicitHeight:26;onClicked:dialogs.signalInfo()}
        }
        ColumnLayout {
            id:controls
            anchors.verticalCenter:parent.verticalCenter
            width:app.mini?200:Math.min(app.width*.56,810)
            x:app.mini?parent.width-width-44:(parent.width-width)/2
            spacing:app.mini?3:8
            RowLayout {
                Layout.alignment:Qt.AlignHCenter;spacing:app.mini?7:Math.min(30,app.width*.022)
                Btn {visible:!app.mini;glyph:"shuffle";size:25;ink:player.shuffle?app.accent:app.muted;tip:"Aleatório";onClicked:player.cycle(true)}
                Btn {glyph:"prev";solid:true;size:app.mini?18:25;tip:"Anterior";onClicked:player.step(-1)}
                Btn {
                    glyph:player.playing?"pause":"play";solid:true;size:app.mini?20:28;rounding:40;outlined:true
                    Layout.preferredHeight:app.mini?42:58;Layout.preferredWidth:Layout.preferredHeight
                    tip:player.playing?"Pausar":"Reproduzir";onClicked:player.toggle()
                }
                Btn {glyph:"next";solid:true;size:app.mini?18:25;tip:"Próxima";onClicked:player.step(1)}
                Btn {visible:!app.mini;glyph:"repeat";size:25;ink:player.repeat>0?app.accent:app.muted;tip:["Repetir","Repetir fila","Repetir faixa"][player.repeat];onClicked:player.cycle(false)
                    Txt {visible:player.repeat===2;px:10;text:"1";color:app.accent;anchors.right:parent.right}
                }
            }
            RowLayout {
                Layout.fillWidth:true;spacing:15
                Txt {text:app.duration(seek.pressed?seek.value:player.position);px:app.mini?11:16}
                Bar {id:seek;Layout.fillWidth:true;Layout.minimumWidth:50;Layout.preferredHeight:20;from:0;to:song.duration||1;value:Math.min(to,player.position);enabled:!!song.id;onPressedChanged:if(!pressed)player.seek(value)}
                Txt {text:app.duration(song.duration);px:app.mini?11:16}
            }
        }
        ColumnLayout {
            anchors.left:controls.right;anchors.leftMargin:12;anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;spacing:6
            RowLayout {
                Layout.fillWidth:true;spacing:7
                Item {Layout.fillWidth:true;visible:!app.mini}
                Btn {visible:!app.mini;glyph:player.volume>0 || direct?"volume":"mute";size:24;tip:direct?"Volume fixo na saída direta":"Silenciar";enabled:!direct;onClicked:{if(player.volume>0){lastVolume=player.volume;player.volume=0}else player.volume=lastVolume}}
                Bar {visible:!app.mini;enabled:!direct;Layout.preferredWidth:Math.min(155,app.width*.10);value:direct?1:player.volume;onMoved:player.volume=value}
                Btn {visible:app.mini;glyph:"mini";tip:"Restaurar janela";onClicked:app.toggleMini()}
            }
            RowLayout {
                Layout.fillWidth:true;visible:!app.mini;spacing:1
                Item {Layout.fillWidth:true}
                Btn {glyph:"queue";tip:"Fila de reprodução";active:app.isQueue;onClicked:{if(app.full)app.toggleFull();app.go("queue")}}
                Btn {glyph:"mini";tip:"Miniplayer";onClicked:app.toggleMini()}
                Btn {glyph:"expand";tip:"Tela cheia";onClicked:app.toggleFull()}
            }
        }
    }
}
