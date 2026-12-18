import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
ColumnLayout {
    id: view
    spacing:17
    property bool listPage:app.page==="list"
    property bool albumPage:app.page==="album"
    property bool canMove:(listPage && !search.text && !app.filter && !app.order) || app.isQueue
    property var info:listPage?app.playlist:app.first
    property int chosen:-1
    property int draggingTo:-1
    property var chosenRow:({})
    function scrollToStart(){cards.positionViewAtBeginning(); rows.positionViewAtBeginning()}
    function openCard(r) {
        var p=({albums:"album",home:"album",artists:"artist",folders:"folder",years:"year",genres:"genre"})[app.page]
        app.go(p,r.ref,String(r.title||"Sem informação"))
    }
    RowLayout {
        Layout.fillWidth:true;spacing:17
        Cover {
            visible:view.listPage || view.albumPage
            Layout.preferredWidth:105; Layout.preferredHeight:105;url:view.info.cover||""
            glyph:view.listPage?"queue":"albums"
            MouseArea {anchors.fill:parent;onClicked:dialogs.edit(view.listPage?"list":"album",view.info)}
        }
        ColumnLayout {
            Layout.fillWidth:true;spacing:5
            Txt {visible:view.listPage || view.albumPage;px:11;strong:true;font.letterSpacing:1.4;color:app.accent
                text:view.albumPage?"ÁLBUM":app.playlist.collection?"COLEÇÃO":"PLAYLIST"}
            Txt {Layout.fillWidth:true;px:29;strong:true;font.letterSpacing:-.8
                text:view.listPage?app.playlist.title||"":view.albumPage?view.info.album||app.heading:app.page==="home"?"Adicionados recentemente":app.names[app.page]||app.heading}
            Txt {Layout.fillWidth:true;color:app.muted;px:13
                text:(view.albumPage?(view.info.albumArtist||"")+(view.info.year?"  ·  "+view.info.year:"")+"  ·  ":"")+app.model.count+
                    (app.grid?" itens":" faixas")+(app.page==="home"?"  ·  "+lib.total+" músicas na biblioteca":"")}
            Txt {Layout.fillWidth:true;visible:(view.albumPage || view.listPage) && !!text;text:view.info.description||"";color:app.muted;px:13}
        }
        Btn {visible:!app.grid && app.model.count>0;glyph:"play";solid:true;text:app.width>1050?"Reproduzir":"";primary:true;onClicked:app.isQueue?player.select(0):player.play(0)}
        Btn {visible:!app.grid && !app.isQueue;enabled:tracks.count>0;glyph:"list";tip:"Adicionar seleção à playlist";fill:"#26292a";onClicked:dialogs.addTo(-1)}
        Btn {visible:view.listPage || view.albumPage;glyph:"edit";tip:"Editar";onClicked:dialogs.edit(view.listPage?"list":"album",view.info)}
        Btn {
            visible:!app.isQueue;glyph:"more";tip:"Opções";onClicked:options.open()
            Menu {
                id:options;x:parent.width-width;y:parent.height;width:232
                MenuItem {text:"Adicionar tudo à fila";enabled:!app.grid && tracks.count;onTriggered:player.append(-1)}
                MenuItem {text:"Duplicar playlist";enabled:view.listPage;onTriggered:lib.duplicate(Number(app.key))}
                MenuItem {text:"Exportar M3U8";enabled:view.listPage;onTriggered:dialogs.exportList()}
                MenuItem {text:"Excluir playlist";enabled:view.listPage;onTriggered:dialogs.deleteList()}
                MenuSeparator{}
                MenuItem {text:"Possíveis duplicatas";onTriggered:app.go("duplicates")}
                MenuItem {text:"Arquivos ausentes";onTriggered:app.go("missing")}
            }
        }
    }
    RowLayout {
        visible:!app.isQueue;Layout.fillWidth:true;spacing:6
        Repeater {
            model:[["","Todas"],["lossless","Sem perdas"],["hi","Hi-Res"],["compressed","Com perdas"]]
            Btn {
                text:modelData[1];active:app.filter===modelData[0];px:12;rounding:16;implicitHeight:32
                ink:app.muted;fill:"#1e2122"
                onClicked:{app.filter=modelData[0];app.reload()}
            }
        }
        Item {Layout.fillWidth:true}
        Btn {
            glyph:"albums";text:app.width>1020?"Explorar":"";px:12;tip:"Explorar biblioteca";onClicked:explore.open()
            Menu {
                id:explore;y:parent.height;x:parent.width-width
                MenuItem {text:"Gêneros";onTriggered:app.go("genres")}
                MenuItem {text:"Anos";onTriggered:app.go("years")}
                MenuItem {text:"Pastas";onTriggered:app.go("folders")}
            }
        }
        Btn {
            glyph:"down";text:app.order==="name"?"Nome":app.order==="new"?"Recentes":"Ordem padrão";px:12
            onClicked:sorting.open()
            Menu {
                id:sorting;y:parent.height;x:parent.width-width
                MenuItem {text:"Ordem padrão";onTriggered:{app.order="";app.reload()}}
                MenuItem {text:"Nome";onTriggered:{app.order="name";app.reload()}}
                MenuItem {text:"Recentes";onTriggered:{app.order="new";app.reload()}}
            }
        }
    }
    GridView {
        id: cards
        Layout.fillWidth:true;Layout.fillHeight:true;visible:app.grid && tracks.count>0
        model:app.grid?tracks:null;clip:true;cellWidth:width/Math.max(1,Math.floor(width/178)); cellHeight:cellWidth+55
        ScrollBar.vertical:ScrollBar{}
        delegate: Item {
            width:cards.cellWidth;height:cards.cellHeight
            Cover {
                id:cover; y:3;width:parent.width-18;height:width;thumb:true;seed:index
                url:itemData.cover||"";glyph:app.page==="home"?"albums":app.page
                Rectangle {anchors.fill:parent;visible:over.containsMouse;color:"#24000000";radius:7}
            }
            Txt {y:cover.height+15;text:String(itemData.title||"Sem informação");width:cover.width;strong:true;px:14}
            Txt {y:cover.height+37;text:(itemData.artist?itemData.artist+"  ·  ":"")+itemData.amount+" faixas";width:cover.width;color:app.muted;px:12}
            MouseArea {id:over;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor;onClicked:view.openCard(itemData)}
        }
    }
    ListView {
        id:rows
        Layout.fillWidth:true;Layout.fillHeight:true;clip:true;visible:!app.grid && app.model.count>0
        model:app.grid?null:app.model;spacing:3
        ScrollBar.vertical:ScrollBar{}
        delegate:Rectangle {
            id:row
            width:rows.width-10;height:62;radius:9
            property bool current:app.isQueue?index===player.index:player.current.id===itemData.id
            property int targetIndex:index
            color:dragHandle.pressed?"#3a4236":hover.hovered?"#25292a":current?"#222922":"transparent"
            HoverHandler {id:hover}
            TapHandler {onDoubleTapped:app.isQueue?player.select(index):player.play(index)}
            RowLayout {
                anchors.fill:parent;anchors.leftMargin:8;anchors.rightMargin:7; spacing:8
                Item {
                    visible:view.canMove;Layout.preferredWidth:20;Layout.fillHeight:true
                    Glyph {name:"grip";size:16;ink:app.muted;anchors.centerIn:parent}
                    MouseArea {
                        id:dragHandle;anchors.fill:parent;cursorShape:Qt.SizeVerCursor;preventStealing:true
                        onPositionChanged:function(mouse){
                            if(!pressed)return
                            var y=mapToItem(rows.contentItem,mouse.x,mouse.y).y
                            var j=rows.indexAt(40,y)
                            if(j>=0){row.targetIndex=j;view.draggingTo=j}
                        }
                        onPressed:row.targetIndex=index
                        onCanceled:view.draggingTo=-1
                        onReleased:{
                            view.draggingTo=-1
                            if(app.isQueue)player.move(index,row.targetIndex)
                            else lib.move(index,row.targetIndex)
                        }
                    }
                }
                Btn {glyph:row.current && player.playing?"pause":"play";solid:true;size:15;ink:row.current?app.accent:app.muted
                    onClicked:row.current?player.toggle():app.isQueue?player.select(index):player.play(index)}
                Cover {Layout.preferredWidth:44;Layout.preferredHeight:44;thumb:true;url:itemData.cover||"";glyph:"songs"}
                ColumnLayout {
                    Layout.fillWidth:true;Layout.preferredWidth:2;spacing:4
                    Txt {Layout.fillWidth:true;text:(view.albumPage && itemData.number? (itemData.disc>1?itemData.disc+".":"")+itemData.number+"   ":"")+itemData.title;strong:true;color:row.current?app.accent:"#eceeed"}
                    Txt {Layout.fillWidth:true;text:itemData.available?itemData.artist:"Arquivo indisponível";px:12;color:itemData.available?app.muted:"#f7a680"}
                }
                Txt {visible:rows.width>810 && !view.albumPage;Layout.fillWidth:true;Layout.preferredWidth:1;text:itemData.album||"";px:12;color:app.muted}
                Txt {Layout.preferredWidth:168;text:app.quality(itemData);px:11;color:app.muted}
                Btn {glyph:"favorites";size:17;solid:!!itemData.favorite;ink:itemData.favorite?app.accent:app.muted;tip:"Favoritar";onClicked:lib.favorite(itemData.id)}
                Txt {text:app.duration(itemData.duration);px:12;color:app.muted}
                Btn {glyph:"more";tip:"Opções da faixa";onClicked:{view.chosen=index;view.chosenRow=itemData;trackMenu.popup()}}
            }
            Rectangle {visible:view.canMove && view.draggingTo===index;anchors.bottom:parent.bottom;height:2;width:parent.width;color:app.accent}
        }
        Menu {
            id:trackMenu;width:226
            MenuItem {text:"Adicionar à playlist";enabled:!app.isQueue;onTriggered:dialogs.addTo(view.chosen)}
            MenuItem {text:"Adicionar à fila";enabled:!app.isQueue;onTriggered:player.append(view.chosen)}
            MenuItem {text:"Editar faixa";onTriggered:dialogs.edit("song",view.chosenRow)}
            MenuItem {text:"Detalhes do arquivo";onTriggered:dialogs.details(view.chosenRow)}
            MenuItem {text:app.isQueue?"Remover da fila":"Remover da playlist";enabled:app.isQueue || view.listPage
                onTriggered:app.isQueue?player.remove(view.chosen):lib.removeEntry(view.chosenRow.entry)}
        }
    }
    ColumnLayout {
        Layout.fillHeight:true;Layout.fillWidth:true;visible:app.model.count===0
        Item {Layout.fillHeight:true}
        Glyph {Layout.alignment:Qt.AlignHCenter;name:"songs";size:45;ink:app.muted}
        Txt {Layout.alignment:Qt.AlignHCenter;Layout.topMargin:12;px:19;strong:true;text:search.text || app.filter?"Nenhum resultado":view.listPage?"Playlist vazia":"Nenhuma faixa aqui"}
        Txt {Layout.alignment:Qt.AlignHCenter;color:app.muted;text:view.listPage?"Use o menu de uma música ou álbum para adicionar faixas.":"Explore a biblioteca ou adicione músicas do computador."}
        Btn {Layout.alignment:Qt.AlignHCenter;Layout.topMargin:12;text:"Ver músicas";glyph:"songs";fill:"#303434";onClicked:app.go("songs")}
        Item {Layout.fillHeight:true}
    }
}
