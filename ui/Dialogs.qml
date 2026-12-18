import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
Item {
    id: host
    property string mode:""
    property var record:({})
    property string cover:""
    property int chosen:-2
    property var roots:[]
    property bool editing:box.opened
    property bool list:mode==="list"
    property bool meta:mode==="song" || mode==="album"
    property var song:player.current
    property var pathInfo:player.signalPath
    function show(m,r) {mode=m;record=r||{};box.open()}
    function settings(){player.rescanDevices();roots=lib.folders();show("settings")}
    function edit(m,r){
        record=r
        mode=m
        titleField.text=m==="album"?r.album||"":r.title||""
        artist.text=(m==="album"?r.albumArtist:r.artist)||""
        genre.text=r.genre||""
        year.text=r.year?String(r.year):""
        section.text=r.section||""
        description.text=r.description||""
        collection.checked=!!r.collection
        cover=r.cover||""
        box.open();titleField.forceActiveFocus()
    }
    function addTo(i){chosen=i;show("add")}
    function deleteList(){show("delete",app.playlist)}
    function exportList(){exporter.open()}
    function details(r){show("details",r)}
    function signalInfo(){show("signal")}
    function save(){
        var r={id:record.id||0,title:titleField.text.trim(),artist:artist.text.trim(),genre:genre.text,year:Number(year.text)||0,
               description:description.text,cover:cover,collection:collection.checked?1:0,section:section.text.trim()}
        if(!r.title)return
        if(list) {
            var id=lib.saveList(r)
            if(chosen!==-2)lib.add(id,chosen)
            app.go("list",id)
        } else lib.edit(record.id,r,mode==="album")
        box.close()
    }
    FileDialog {id:picture;title:"Selecionar capa";nameFilters:["Imagem (*.jpg *.jpeg *.png *.webp)","Todos (*)"]
        acceptLabel:"Selecionar";rejectLabel:"Cancelar"
        onAccepted:{var saved=lib.saveArt(selectedFile);if(saved)host.cover=saved}}
    FileDialog {id:exporter;title:"Exportar playlist";fileMode:FileDialog.SaveFile;defaultSuffix:"m3u8"
        acceptLabel:"Salvar";rejectLabel:"Cancelar"
        nameFilters:["Playlist (*.m3u8)"];onAccepted:lib.exportList(Number(app.key),selectedFile)}
    Popup {
        id:box;parent:Overlay.overlay;anchors.centerIn:parent
        width:490;height:Math.min(panel.implicitHeight+topPadding+bottomPadding,app.height-40)
        modal:true;focus:true;padding:24
        background:Rectangle {color:"#101010";radius:0;border.color:"#555555"}
        Overlay.modal:Rectangle {color:"#99000000"}
        onClosed:host.chosen=-2
        contentItem:ScrollView {
            id:scroll
            clip:true;contentWidth:availableWidth;contentHeight:panel.implicitHeight
            ScrollBar.horizontal.policy:ScrollBar.AlwaysOff
            ColumnLayout {
            id:panel;width:scroll.availableWidth
            spacing:14
            RowLayout {
                Layout.fillWidth:true
                Txt {Layout.fillWidth:true;strong:true;px:21
                    text:({list:host.record.id?"Editar playlist":"Criar playlist",album:"Editar álbum",song:"Editar faixa",add:"Adicionar à playlist",
                        settings:"Configurações",details:"Detalhes do arquivo",signal:"Caminho do sinal",delete:"Excluir playlist",direct:"Ativar saída direta"})[host.mode]||""}
                Btn {glyph:"close";tip:"Fechar";onClicked:box.close()}
            }
            ColumnLayout {
                visible:host.list || host.meta;Layout.fillWidth:true;spacing:11
                RowLayout {
                    visible:host.mode!=="song";spacing:18
                    Cover {Layout.preferredWidth:84;Layout.preferredHeight:84;url:host.cover;glyph:"queue"}
                    Btn {text:"Escolher capa";glyph:"importFile";fill:"#222222";onClicked:picture.open()}
                    Btn {visible:!!host.cover;text:"Remover";onClicked:host.cover=""}
                }
                Field {id:titleField;Layout.fillWidth:true;placeholderText:"Nome";maximumLength:512}
                Field {id:description;Layout.fillWidth:true;visible:host.mode!=="song";placeholderText:"Descrição (opcional)"}
                Field {id:section;Layout.fillWidth:true;visible:host.list;placeholderText:"Pasta de playlists (opcional)"}
                CheckBox {id:collection;visible:host.list;text:"Usar como coleção virtual"}
                Field {id:artist;Layout.fillWidth:true;visible:host.meta;placeholderText:"Artista"}
                RowLayout {
                    visible:host.meta
                    Field {id:genre;Layout.fillWidth:true;placeholderText:"Gênero"}
                    Field {id:year;Layout.preferredWidth:100;placeholderText:"Ano";validator:IntValidator{bottom:0;top:9999}}
                }
                Txt {text:"As alterações ficam apenas na biblioteca do Hibiki.";px:12;color:app.muted}
                Btn {Layout.fillWidth:true;primary:true;text:"Salvar";enabled:!!titleField.text.trim();onClicked:host.save()}
            }
            ColumnLayout {
                visible:host.mode==="add";Layout.fillWidth:true
                ListView {
                    Layout.fillWidth:true;Layout.preferredHeight:Math.min(285,count*44);clip:true;model:lib.lists
                    delegate:Btn {width:ListView.view.width;leading:true;text:modelData.title;glyph:modelData.collection?"folders":"queue"
                        onClicked:{lib.add(modelData.id,host.chosen);box.close()}}
                    ScrollBar.vertical:ScrollBar{}
                }
                Btn {Layout.fillWidth:true;primary:true;text:"Criar playlist";glyph:"plus";onClicked:host.edit("list",{})}
            }
            ColumnLayout {
                visible:host.mode==="settings";Layout.fillWidth:true;spacing:14
                RowLayout {
                    Layout.fillWidth:true
                    Txt {text:"Tamanho da fonte";px:24;strong:true;Layout.fillWidth:true}
                    Txt {text:app.fontScale+"%";px:24;strong:true}
                    Btn {text:"Restaurar";tip:"Voltar ao tamanho padrão (50%)";onClicked:app.fontScale=50}
                }
                RowLayout {
                    Layout.fillWidth:true;spacing:12
                    Btn {text:"A−";px:27;tip:"Diminuir fonte";outlined:true;enabled:app.fontScale>40;onClicked:app.adjustFontScale(-5)}
                    Bar {
                        Layout.fillWidth:true;from:40;to:100;stepSize:5;snapMode:Slider.SnapAlways
                        value:app.fontScale;onMoved:app.fontScale=Math.round(value)
                        Accessible.name:"Tamanho da fonte"
                    }
                    Btn {text:"A+";px:27;tip:"Aumentar fonte";outlined:true;enabled:app.fontScale<100;onClicked:app.adjustFontScale(5)}
                }
                Rectangle {
                    Layout.fillWidth:true;Layout.preferredHeight:Math.max(42,previewText.implicitHeight+20)
                    border.color:"#555555";color:"#080808"
                    Txt {id:previewText;anchors.centerIn:parent;text:"Prévia da fonte";px:30}
                }
                Txt {text:"Cor de destaque";strong:true}
                Row {
                    spacing:14
                    Repeater {
                        model:app.tintSet
                        Rectangle {width:30;height:30;radius:15;color:modelData
                            Glyph {anchors.centerIn:parent;visible:app.accent==parent.color;ink:"#111111";name:"check"}
                            MouseArea {anchors.fill:parent;onClicked:app.accent=modelData}
                        }
                    }
                }
                Txt {text:"Dispositivo de saída";strong:true;Layout.topMargin:10}
                ListView {
                    Layout.fillWidth:true;Layout.preferredHeight:Math.min(152,count*43);clip:true;model:player.outputs
                    delegate:Btn {
                        width:ListView.view.width;text:modelData.name;tip:text;active:player.output===modelData.id
                        glyph:active?"check":"volume";leading:true
                        onClicked:{
                            if(modelData.id.startsWith("raw:")) host.show("direct",modelData)
                            else player.setOutput(modelData.id)
                        }
                    }
                    ScrollBar.vertical:ScrollBar{}
                }
                Txt {Layout.fillWidth:true;wrapMode:Text.WordWrap;color:app.muted;px:13;text:"A saída compartilhada usa o mixer do sistema. O modo direto requer um dispositivo compatível e controle de volume externo."}
                Btn {Layout.fillWidth:true;glyph:"signal";text:"Ver caminho do sinal";fill:"#222222";onClicked:host.signalInfo()}
                Txt {text:"Pastas monitoradas";strong:true;visible:host.roots.length>0}
                ListView {
                    Layout.fillWidth:true;Layout.preferredHeight:Math.min(74,count*37);clip:true;model:host.roots
                    visible:count>0
                    delegate:RowLayout {
                        width:ListView.view.width
                        Txt {text:modelData;Layout.fillWidth:true;px:12;elide:Text.ElideMiddle}
                        Btn {text:"Parar de monitorar";px:12;enabled:!lib.busy;implicitHeight:34
                            onClicked:{lib.stopWatching(modelData);host.roots=lib.folders()}}
                    }
                    ScrollBar.vertical:ScrollBar{}
                }
            }
            ColumnLayout {
                visible:host.mode==="delete" || host.mode==="direct";Layout.fillWidth:true;spacing:20
                Txt {Layout.fillWidth:true;wrapMode:Text.WordWrap;lineHeight:1.4
                    text:host.mode==="delete"?"Excluir “"+(host.record.title||"")+"”? As músicas serão mantidas no disco e na biblioteca.":
                         "O áudio será enviado em volume digital máximo e poderá bloquear outros aplicativos. Reduza o volume no amplificador ou DAC antes de tocar. A reprodução ficará pausada."}
                Btn {Layout.fillWidth:true;primary:true;text:host.mode==="delete"?"Excluir playlist":"Ativar saída direta"
                    onClicked:{
                        if(host.mode==="delete"){lib.removeList(host.record.id);app.stack=[];app.go("home",undefined,"",true)}
                        else player.setOutput(host.record.id)
                        box.close()
                    }}
            }
            ColumnLayout {
                visible:host.mode==="details" || host.mode==="signal";Layout.fillWidth:true;spacing:12
                property var r:host.mode==="details"?host.record:host.song
                Txt {Layout.fillWidth:true;text:parent.r.title||"Nenhuma faixa selecionada";strong:true;px:18}
                Txt {Layout.fillWidth:true;text:app.quality(parent.r);color:app.accent}
                Txt {Layout.fillWidth:true;visible:!!parent.r.channels;text:(parent.r.channels||0)+" canais   ·   "+(parent.r.bitrate||0)+" kb/s   ·   "+app.duration(parent.r.duration)}
                Txt {Layout.fillWidth:true;visible:host.mode==="details";wrapMode:Text.WrapAnywhere;text:parent.r.path||"";color:app.muted}
                ColumnLayout {
                    visible:host.mode==="signal";Layout.fillWidth:true;spacing:12
                    Rectangle {Layout.fillWidth:true;height:1;color:"#444444"}
                    Txt {text:host.pathInfo.backend||"Inicie a reprodução para verificar a saída.";strong:true}
                    Txt {Layout.fillWidth:true;text:host.pathInfo.name||"";wrapMode:Text.WrapAnywhere;color:app.muted}
                    Txt {visible:!!host.pathInfo.rate;text:app.quality({codec:"PCM",bits:host.pathInfo.bits,rate:host.pathInfo.rate})}
                    Txt {Layout.fillWidth:true;wrapMode:Text.WordWrap;visible:!!host.pathInfo.rate
                        text:(host.pathInfo.resampled?"Com reamostragem":"Taxa de amostragem original")+" · "+
                             (player.output.startsWith("raw:")?"volume fixo":"volume "+Math.round(player.volume*100)+"%")}
                    Txt {Layout.fillWidth:true;wrapMode:Text.WordWrap;visible:!!host.pathInfo.rate;color:host.pathInfo.exact?app.accent:app.muted
                        text:host.pathInfo.exact?"PCM inteiro preservado até a saída do app.":"Reprodução bit-perfect não confirmada."}
                    Btn {Layout.fillWidth:true;glyph:"gear";text:"Configurar saída";fill:"#222222";onClicked:host.settings()}
                }
            }
        }
        }
    }
}
