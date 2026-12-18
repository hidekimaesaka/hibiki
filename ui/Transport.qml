import QtQuick
import QtQuick.Layouts
Rectangle {
    color:"#1a1d1e"
    property var song:player.current
    property bool direct:player.output.startsWith("raw:")
    property real lastVolume:0.7
    Rectangle {height:1;width:parent.width;color:"#303334"}
    Item {
        anchors.fill:parent;anchors.leftMargin:app.mini?16:25;anchors.rightMargin:anchors.leftMargin
        RowLayout {
            anchors.left:parent.left;anchors.right:controls.left;anchors.rightMargin:16;anchors.verticalCenter:parent.verticalCenter;spacing:13
            Cover {
                Layout.preferredWidth:54;Layout.preferredHeight:54;url:song.cover||"";thumb:true;glyph:"songs"
                MouseArea {anchors.fill:parent;onClicked:app.toggleFull()}
            }
            ColumnLayout {
                Layout.fillWidth:true;spacing:5
                Txt {Layout.fillWidth:true;text:song.title||"Nada tocando";strong:true;px:14}
                Txt {Layout.fillWidth:true;text:song.artist||"Escolha uma música";color:app.muted;px:12}
            }
            Btn {visible:!!song.id && !app.mini;glyph:"favorites";solid:!!song.favorite;ink:song.favorite?app.accent:app.muted;tip:"Favoritar";onClicked:lib.favorite(song.id)}
        }
        ColumnLayout {
            id:controls
            anchors.verticalCenter:parent.verticalCenter
            width:app.mini?200:Math.min(app.width*.32,530)
            x:app.mini?parent.width-width-50:(parent.width-width)/2
            spacing:4
            RowLayout {
                Layout.alignment:Qt.AlignHCenter;spacing:9
                Btn {visible:!app.mini;glyph:"shuffle";active:player.shuffle;tip:"Aleatório";onClicked:player.cycle(true)}
                Btn {glyph:"prev";solid:true;tip:"Anterior";onClicked:player.step(-1)}
                Btn {
                    glyph:player.playing?"pause":"play";solid:true;size:21;rounding:24
                    primary:true;Layout.preferredHeight:43;Layout.preferredWidth:43;tip:player.playing?"Pausar":"Reproduzir"
                    onClicked:player.toggle()
                }
                Btn {glyph:"next";solid:true;tip:"Próxima";onClicked:player.step(1)}
                Btn {visible:!app.mini;glyph:"repeat";active:player.repeat>0;tip:["Repetir","Repetir fila","Repetir faixa"][player.repeat];onClicked:player.cycle(false)
                    Txt {visible:player.repeat===2;px:10;text:"1";color:app.accent;anchors.right:parent.right}
                }
            }
            RowLayout {
                Layout.fillWidth:true;spacing:10
                Txt {text:app.duration(seek.pressed?seek.value:player.position);px:11;color:app.muted}
                Bar {
                    id:seek;Layout.fillWidth:true;Layout.minimumWidth:60;Layout.preferredWidth:120;Layout.preferredHeight:20
                    from:0;to:song.duration||1;value:Math.min(to,player.position);enabled:!!song.id
                    onPressedChanged:if(!pressed) player.seek(value)
                }
                Txt {text:app.duration(song.duration);px:11;color:app.muted}
            }
        }
        RowLayout {
            anchors.left:controls.right;anchors.leftMargin:8;anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;spacing:3
            Item {Layout.fillWidth:true;visible:!app.mini}
            Btn {visible:!app.mini;glyph:"signal";tip:"Caminho do sinal";ink:song.id?app.accent:app.muted;onClicked:dialogs.signalInfo()}
            Btn {visible:!app.mini;glyph:"queue";tip:"Fila de reprodução";active:app.isQueue;onClicked:{if(app.full)app.toggleFull();app.go("queue")}}
            Btn {visible:!app.mini;glyph:player.volume>0 || direct?"volume":"mute";tip:direct?"Volume fixo na saída direta":"Silenciar";enabled:!direct
                onClicked:{if(player.volume>0){lastVolume=player.volume;player.volume=0}else player.volume=lastVolume}}
            Bar {visible:!app.mini;enabled:!direct;Layout.preferredWidth:app.width<1040?65:95;value:direct?1:player.volume;onMoved:player.volume=value}
            Btn {glyph:"mini";tip:"Miniplayer";onClicked:app.toggleMini()}
            Btn {visible:!app.mini;glyph:"expand";tip:"Tela cheia";onClicked:app.toggleFull()}
        }
    }
}
