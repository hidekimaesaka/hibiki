import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

RowLayout {
    id:view
    spacing:Math.max(30,width*.052)
    property bool listPage:app.page==="list"
    property bool albumPage:app.page==="album"
    property bool detailPage:listPage || albumPage
    property bool canMove:(listPage && !search.text && !app.filter && !app.order) || app.isQueue
    property var info:listPage?app.playlist:app.first
    property int chosen:-1
    property int draggingTo:-1
    property var chosenRow:({})
    function scrollToStart(){cards.positionViewAtBeginning();rows.positionViewAtBeginning()}
    function openCard(r) {
        var p=({albums:"album",home:"album",artists:"artist",folders:"folder",years:"year",genres:"genre"})[app.page]
        app.go(p,r.ref,String(r.title||"Sem informação"))
    }
    Cover {
        visible:view.detailPage
        Layout.preferredWidth:Math.min(view.width*.445,view.height-22)
        Layout.preferredHeight:Layout.preferredWidth
        Layout.alignment:Qt.AlignVCenter
        url:view.info.cover||"";glyph:view.listPage?"queue":"albums"
        MouseArea {anchors.fill:parent;enabled:view.listPage||!!view.info.id;cursorShape:Qt.PointingHandCursor;onClicked:dialogs.edit(view.listPage?"list":"album",view.info)}
    }
    ColumnLayout {
        id:content
        Layout.fillWidth:true;Layout.fillHeight:!view.detailPage;Layout.alignment:Qt.AlignVCenter
        Layout.maximumHeight:view.detailPage?view.height-20:Infinity
        spacing:view.detailPage?18:20
        RowLayout {
            Layout.fillWidth:true;spacing:10
            ColumnLayout {
                Layout.fillWidth:true;spacing:7
                Txt {
                    Layout.fillWidth:true
                    px:view.detailPage?Math.min(91,Math.max(38,content.width*.145)):38
                    font.letterSpacing:(view.detailPage?-1.6:-.5)*app.fontScale/100
                    text:view.listPage?app.playlist.title||"":view.albumPage?view.info.album||app.heading:app.page==="home"?"Biblioteca":app.names[app.page]||app.heading
                    wrapMode:Text.WordWrap;maximumLineCount:2
                }
                RowLayout {
                    Layout.fillWidth:true;spacing:8
                    Txt {
                        Layout.fillWidth:true;px:view.detailPage?Math.min(28,content.width*.046):14;color:view.albumPage?"#e9e9e9":app.muted
                        text:view.albumPage?(view.info.albumArtist||"Artista desconhecido"):
                            app.model.count+" "+(app.page==="home"||app.page==="albums"?(app.model.count===1?"álbum":"álbuns"):
                            app.grid?(app.model.count===1?"item":"itens"):(app.model.count===1?"faixa":"faixas"))+
                            (app.page==="home"?"  ·  "+lib.total+" músicas":"")
                    }
                    Btn {visible:view.detailPage && app.model.count>0;glyph:"play";solid:true;tip:"Reproduzir";onClicked:player.play(0)}
                    Btn {visible:view.detailPage;glyph:"list";tip:"Adicionar à playlist";enabled:tracks.count>0;onClicked:dialogs.addTo(-1)}
                    Btn {visible:view.detailPage;glyph:"edit";tip:"Editar";enabled:view.listPage||!!view.info.id;onClicked:dialogs.edit(view.listPage?"list":"album",view.info)}
                }
                Txt {Layout.fillWidth:true;visible:view.detailPage && !!text;text:view.info.description||"";color:app.muted;px:14;wrapMode:Text.WordWrap;maximumLineCount:2}
            }
            Btn {visible:!view.detailPage && !app.grid && app.model.count>0;glyph:"play";solid:true;text:"Reproduzir";outlined:true;onClicked:app.isQueue?player.select(0):player.play(0)}
            Btn {visible:!view.detailPage && !app.grid && !app.isQueue;enabled:tracks.count>0;glyph:"list";tip:"Adicionar seleção à playlist";onClicked:dialogs.addTo(-1)}
            Btn {
                visible:!app.isQueue;glyph:"more";tip:"Opções";onClicked:options.open()
                Menu {
                    id:options;x:parent.width-width;y:parent.height;width:245
                    MenuItem {text:"Adicionar tudo à fila";enabled:!app.grid && tracks.count>0;onTriggered:player.append(-1)}
                    MenuItem {text:"Duplicar playlist";enabled:view.listPage;onTriggered:lib.duplicate(Number(app.key))}
                    MenuItem {text:"Exportar M3U8";enabled:view.listPage;onTriggered:dialogs.exportList()}
                    MenuItem {text:"Excluir playlist";enabled:view.listPage;onTriggered:dialogs.deleteList()}
                    MenuSeparator{}
                    Menu {
                        title:"Qualidade"
                        MenuItem {text:"Todas";checkable:true;checked:app.filter==="";onTriggered:{app.filter="";app.reload()}}
                        MenuItem {text:"Sem perdas";checkable:true;checked:app.filter==="lossless";onTriggered:{app.filter="lossless";app.reload()}}
                        MenuItem {text:"Hi-Res";checkable:true;checked:app.filter==="hi";onTriggered:{app.filter="hi";app.reload()}}
                        MenuItem {text:"Com perdas";checkable:true;checked:app.filter==="compressed";onTriggered:{app.filter="compressed";app.reload()}}
                    }
                    Menu {
                        title:"Ordenar"
                        MenuItem {text:"Ordem padrão";checkable:true;checked:app.order==="";onTriggered:{app.order="";app.reload()}}
                        MenuItem {text:"Nome";checkable:true;checked:app.order==="name";onTriggered:{app.order="name";app.reload()}}
                        MenuItem {text:"Recentes";checkable:true;checked:app.order==="new";onTriggered:{app.order="new";app.reload()}}
                    }
                    MenuSeparator{}
                    MenuItem {text:"Gêneros";onTriggered:app.go("genres")}
                    MenuItem {text:"Anos";onTriggered:app.go("years")}
                    MenuItem {text:"Pastas";onTriggered:app.go("folders")}
                    MenuItem {text:"Possíveis duplicatas";onTriggered:app.go("duplicates")}
                    MenuItem {text:"Arquivos ausentes";onTriggered:app.go("missing")}
                }
            }
        }
        RowLayout {
            visible:!view.detailPage && !app.isQueue;Layout.fillWidth:true;spacing:8
            Repeater {
                model:[["","Todas"],["lossless","Sem perdas"],["hi","Hi-Res"],["compressed","Com perdas"]]
                Btn {text:modelData[1];active:app.filter===modelData[0];px:14;ink:app.muted;outlined:active
                    implicitHeight:32;onClicked:{app.filter=modelData[0];app.reload()}}
            }
            Item {Layout.fillWidth:true}
            Btn {glyph:"songs";text:"Músicas";tip:"Ver todas as músicas";visible:app.grid;onClicked:app.go("songs")}
            Btn {glyph:"plus";text:"Importar";onClicked:app.pickFolder()}
        }
        GridView {
            id:cards
            Layout.fillWidth:true;Layout.fillHeight:true;visible:app.grid && tracks.count>0
            model:app.grid?tracks:null;clip:true;cellWidth:width/Math.max(2,Math.floor(width/232));cellHeight:cellWidth+55
            ScrollBar.vertical:ScrollBar{}
            delegate:Item {
                width:cards.cellWidth;height:cards.cellHeight
                Cover {id:cover;y:3;width:parent.width-20;height:width;thumb:true;url:itemData.cover||"";glyph:app.page==="home"?"albums":app.page}
                Txt {y:cover.height+15;text:String(itemData.title||"Sem informação");width:cover.width;px:19}
                Txt {y:cover.height+39;text:(itemData.artist?itemData.artist+"  ·  ":"")+itemData.amount+" faixas";width:cover.width;color:app.muted;px:13}
                Rectangle {anchors.fill:cover;color:"#22ffffff";visible:over.containsMouse}
                MouseArea {id:over;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor;onClicked:view.openCard(itemData)}
            }
        }
        ListView {
            id:rows
            property real trackHeight:view.detailPage?Math.max(43,Math.min(58,view.height*.10)):64
            Layout.fillWidth:true;Layout.fillHeight:!view.detailPage
            Layout.preferredHeight:view.detailPage?Math.min(count*trackHeight+1,Math.max(110,view.height*.58)):100
            Layout.maximumHeight:view.detailPage?Math.max(110,view.height*.58):Infinity
            clip:true;visible:!app.grid && app.model.count>0
            model:app.grid?null:app.model;spacing:0
            header:Rectangle {width:rows.width;height:1;color:"#c0c0c0"}
            ScrollBar.vertical:ScrollBar{}
            delegate:Rectangle {
                id:row
                width:rows.width;height:rows.trackHeight
                property bool current:app.isQueue?index===player.index:player.current.id===itemData.id
                property int targetIndex:index
                color:dragHandle.pressed?"#242424":hover.hovered?"#191919":current?"#131313":"transparent"
                HoverHandler {id:hover}
                TapHandler {onDoubleTapped:app.isQueue?player.select(index):player.play(index)}
                Rectangle {anchors.bottom:parent.bottom;width:parent.width;height:1;color:view.detailPage?"#8d8d8d":"#383838"}
                RowLayout {
                    anchors.fill:parent;anchors.bottomMargin:1;anchors.leftMargin:3;anchors.rightMargin:6;spacing:10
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
                    Btn {
                        Layout.preferredWidth:view.detailPage?40:34;size:17;solid:true;px:view.detailPage?19:14
                        glyph:!view.detailPage || hover.hovered || row.current?(row.current && player.playing?"pause":"play"):""
                        text:glyph?"":String(itemData.number||index+1).padStart(2,"0")
                        ink:row.current?app.accent:"#e3e3e3"
                        tip:row.current&&player.playing?"Pausar":"Reproduzir"
                        onClicked:row.current?player.toggle():app.isQueue?player.select(index):player.play(index)
                    }
                    Cover {visible:!view.detailPage;Layout.preferredWidth:44;Layout.preferredHeight:44;thumb:true;url:itemData.cover||"";glyph:"songs"}
                    ColumnLayout {
                        Layout.fillWidth:true;Layout.preferredWidth:2;spacing:3
                        Txt {Layout.fillWidth:true;text:itemData.title||"Sem título";px:view.detailPage?Math.min(25,Math.max(17,content.width*.039)):17;color:itemData.available===0?app.muted:row.current?app.accent:"#f2f2f2"}
                        Txt {Layout.fillWidth:true;visible:!view.detailPage || itemData.available===0;text:itemData.available?itemData.artist:"Arquivo indisponível";px:12;color:app.muted}
                    }
                    Txt {visible:!view.detailPage && rows.width>760;Layout.fillWidth:true;Layout.preferredWidth:1;text:itemData.album||"";px:13;color:app.muted}
                    Txt {visible:!view.detailPage && rows.width>760;Layout.preferredWidth:162;text:app.quality(itemData);px:12;color:app.muted}
                    Btn {glyph:"favorites";size:16;solid:!!itemData.favorite;opacity:!view.detailPage||hover.hovered||itemData.favorite?1:.22;tip:"Favoritar";onClicked:lib.favorite(itemData.id)}
                    Txt {text:app.duration(itemData.duration);px:view.detailPage?20:14;color:"#eeeeee";horizontalAlignment:Text.AlignRight;Layout.preferredWidth:52}
                    Btn {glyph:"more";size:16;opacity:!view.detailPage||hover.hovered?1:.3;tip:"Opções da faixa";onClicked:{view.chosen=index;view.chosenRow=itemData;trackMenu.popup()}}
                }
                Rectangle {visible:view.canMove && view.draggingTo===index;anchors.bottom:parent.bottom;height:2;width:parent.width;color:app.accent}
            }
            Menu {
                id:trackMenu;width:226
                MenuItem {text:"Adicionar à playlist";enabled:!app.isQueue;onTriggered:dialogs.addTo(view.chosen)}
                MenuItem {text:"Adicionar à fila";enabled:!app.isQueue;onTriggered:player.append(view.chosen)}
                MenuItem {text:"Editar faixa";enabled:!app.isQueue;onTriggered:dialogs.edit("song",view.chosenRow)}
                MenuItem {text:"Detalhes do arquivo";onTriggered:dialogs.details(view.chosenRow)}
                MenuItem {text:app.isQueue?"Remover da fila":"Remover da playlist";enabled:app.isQueue || view.listPage;onTriggered:app.isQueue?player.remove(view.chosen):lib.removeEntry(view.chosenRow.entry)}
            }
        }
        ColumnLayout {
            Layout.fillHeight:!view.detailPage;Layout.fillWidth:true;visible:app.model.count===0
            Item {Layout.fillHeight:true;visible:!view.detailPage}
            Txt {Layout.alignment:Qt.AlignHCenter;px:23;text:search.text || app.filter?"Nenhum resultado":view.listPage?"Playlist vazia":"Nenhuma faixa aqui"}
            Btn {Layout.alignment:Qt.AlignHCenter;Layout.topMargin:10;text:"Ver músicas";glyph:"songs";outlined:true;onClicked:app.go("songs")}
            Item {Layout.fillHeight:true;visible:!view.detailPage}
        }
    }
}
