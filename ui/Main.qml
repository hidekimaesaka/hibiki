import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

ApplicationWindow {
    id: app
    visible: true
    width: 1240; height: 806
    minimumWidth: mini?510:940; minimumHeight:mini?96:660
    title: player.current.title ? player.current.title+" · Hibiki":"Hibiki"
    color: "#141617"
    font.family: Qt.platform.os==="windows"?"Segoe UI":"DejaVu Sans"
    palette.window: "#202324"; palette.base:"#141617";palette.text:"#ecefeb"
    palette.button:"#2d3030";palette.buttonText:"#eeeeee";palette.windowText:"#eeeeee"
    palette.light:"#303435";palette.midlight:"#414645";palette.mid:"#343939"
    palette.dark:"#141617";palette.shadow:"#080909";palette.alternateBase:"#252929"
    palette.highlight: "#46543d";palette.highlightedText:"#ffffff"
    property color accent:lib.tint()
    onAccentChanged:lib.setTint(accent.toString())
    property color muted:"#9da6a2"
    property bool mini:false
    property bool full:false
    property rect original
    property string page:"home"
    property string key:""
    property string heading:""
    property var stack:[]
    property var playlist: lib.lists.find(function(l){return String(l.id)===app.key}) || ({})
    property var first:({})
    property string filter:""
    property string order:""
    property bool grid:["home","albums","artists","folders","genres","years"].indexOf(page)>=0
    property bool isQueue:page==="queue"
    property var model:isQueue?playQueue:tracks
    property var names:({home:"Início",albums:"Álbuns",artists:"Artistas",songs:"Músicas",folders:"Pastas",favorites:"Favoritas",
        history:"Histórico",duplicates:"Possíveis duplicatas",missing:"Arquivos ausentes",queue:"Fila de reprodução",genres:"Gêneros",years:"Anos"})
    property var tintSet:["#bcf582","#ffad76","#bba6ff","#83d6ff","#ffc2cf"]
    function duration(ms) {
        var s=Math.floor((Number(ms)||0)/1000)
        return Math.floor(s/60)+":"+(s%60<10?"0":"")+s%60
    }
    function quality(r) {
        return (r.codec||"")+(r.bits?" · "+r.bits+" bits":"")+(r.rate?" · "+(r.rate/1000).toLocaleString(Qt.locale("pt_BR"),"f",r.rate%1000?1:0)+" kHz":"")
    }
    function notice(message){snack.text=message;snack.open()}
    function reload() { if(!isQueue) lib.browse(page,key,search.text,filter,order) }
    function go(p,k,title,back) {
        if(!back && (p!==page || String(k)!==key)) stack=stack.concat([{page:page,key:key,title:heading}]).slice(-40)
        page=p;key=k===undefined?"":String(k);heading=title||""
        filter="";order="";search.clear(); first={}; reload()
        browser.scrollToStart()
    }
    function previous() {
        if(!stack.length)return
        var item=stack[stack.length-1]
        stack=stack.slice(0,-1)
        go(item.page,item.key,item.title,true)
    }
    function pickFolder(){folder.open()}
    function pickFiles(){files.open()}
    function pickM3u(){m3u.open()}
    function editList(r){dialogs.edit("list",r)}
    function settings(){dialogs.settings()}
    function toggleMini(){
        if(full) toggleFull()
        if(!mini){
            original=Qt.rect(x,y,width,height)
            showNormal();mini=true; width=650;height=96
        } else {
            mini=false;width=original.width;height=original.height;x=original.x;y=original.y
        }
    }
    function toggleFull(){
        if(mini) toggleMini()
        full=!full
        if(full) showFullScreen()
        else showNormal()
    }
    Component.onCompleted:reload()
    Connections {
        target:lib
        function onNotice(message){app.notice(message)}
        function onChanged(){app.reload()}
        function onLoaded(){app.first=tracks.at(0)}
        function onOpenList(id){app.go("list",id)}
    }
    Connections {
        target:player
        function onNotice(message){app.notice(message)}
        function onChanged(){if(app.page==="history")app.reload()}
    }
    Shortcut {sequence:"Space";enabled:!search.activeFocus && !dialogs.editing;onActivated:player.toggle()}
    Shortcut {sequence:"Ctrl+Right";onActivated:player.step(1)}
    Shortcut {sequence:"Ctrl+Left";onActivated:player.step(-1)}
    Shortcut {sequence:"Ctrl+F";onActivated:{search.forceActiveFocus();search.selectAll()}}
    Shortcut {sequence:"Ctrl+O";onActivated:files.open()}
    Shortcut {sequence:"Ctrl+N";onActivated:app.editList({})}
    Shortcut {sequence:"F5";onActivated:lib.scan([],true)}
    Shortcut {sequence:"F11";onActivated:app.toggleFull()}
    Shortcut {sequence:"Escape";enabled:app.full;onActivated:app.toggleFull()}
    FolderDialog {
        id:folder;title:"Adicionar pasta";currentFolder:musicFolder
        acceptLabel:"Selecionar";rejectLabel:"Cancelar"
        onAccepted:lib.scan([selectedFolder],false)
    }
    FileDialog {
        id:files;title:"Escolher músicas";fileMode:FileDialog.OpenFiles
        currentFolder:musicFolder;acceptLabel:"Abrir";rejectLabel:"Cancelar"
        nameFilters:["Músicas (*.flac *.mp3 *.wav *.aif *.aiff *.m4a *.alac *.aac *.opus *.ogg *.oga)","Todos (*)"]
        onAccepted:lib.scan(selectedFiles,false)
    }
    FileDialog {id:m3u;title:"Importar playlist";currentFolder:musicFolder;acceptLabel:"Importar";rejectLabel:"Cancelar"
        nameFilters:["Playlist (*.m3u8 *.m3u)"];onAccepted:lib.scan([selectedFile],false)}
    DropArea {
        id:drop;anchors.fill:parent
        onDropped:function(event) { if(event.hasUrls) {lib.scan(event.urls,false);event.acceptProposedAction()} }
    }
    RowLayout {
        anchors.fill:parent; anchors.bottomMargin:96; spacing:0
        visible:!app.mini && !app.full
        Rectangle {
            Layout.preferredWidth:app.width>1100?224:194; Layout.fillHeight:true
            color:"#101213"
            ColumnLayout {
                anchors.fill:parent;anchors.margins:14;spacing:4
                Row {
                    Layout.leftMargin:12;Layout.topMargin:10;Layout.bottomMargin:24;spacing:11
                    Image {source:"logo.svg";width:33;height:33;sourceSize.width:80}
                    Txt {text:"Hibiki";px:24;font.bold:true;font.letterSpacing:-1; height:33}
                }
                Repeater {
                    model:["home","albums","artists","songs","folders","favorites","history"]
                    Btn {Layout.fillWidth:true;leading:true;glyph:modelData;text:app.names[modelData];ink:"#adb5b2";active:app.page===modelData;onClicked:app.go(modelData)}
                }
                Rectangle {Layout.fillWidth:true;Layout.topMargin:12;Layout.bottomMargin:6;Layout.preferredHeight:1;color:"#282b2b"}
                RowLayout {
                    Layout.fillWidth:true;Layout.leftMargin:14
                    Txt {text:"PLAYLISTS";font.letterSpacing:1.6;strong:true;px:11;color:app.muted;Layout.fillWidth:true}
                    Btn {glyph:"plus";tip:"Criar playlist ou coleção";onClicked:app.editList({})}
                }
                ListView {
                    Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:4
                    model:lib.lists
                    delegate:Column {
                        width:ListView.view.width; spacing:3
                        Txt {text:modelData.section||"";width:parent.width-14;x:14;height:26;visible:!!text && (index===0 || lib.lists[index-1].section!==text);strong:true;px:12;color:app.muted}
                        Btn {
                            width:parent.width;leading:true;glyph:modelData.collection?"folders":"queue";text:modelData.title
                            tip:modelData.title;active:app.page==="list"&&String(modelData.id)===app.key
                            onClicked:app.go("list",modelData.id)
                        }
                    }
                    Txt {visible:!lib.lists.length;text:"Nenhuma playlist";px:13;color:"#78817c";x:14;y:8}
                    ScrollBar.vertical:ScrollBar{}
                }
                Btn {Layout.fillWidth:true;glyph:"gear";ink:"#b1b7b4";text:"Configurações";leading:true;onClicked:app.settings()}
            }
        }
        ColumnLayout {
            Layout.fillWidth:true;Layout.fillHeight:true; Layout.margins:app.width>1100?34:22; Layout.topMargin:22;spacing:23
            RowLayout {
                Layout.fillWidth:true;spacing:12
                Btn {glyph:"back";tip:"Voltar";enabled:app.stack.length>0;onClicked:app.previous()}
                Field {
                    id:search;Layout.preferredWidth:400;Layout.fillWidth:true; Layout.maximumWidth:420
                    placeholderText:"Buscar músicas, artistas ou álbuns";leftPadding:41;rightPadding:36
                    visible:!app.isQueue
                    Glyph {name:"search";x:14;anchors.verticalCenter:parent.verticalCenter;ink:app.muted;size:17}
                    Btn {anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;visible:!!search.text;glyph:"close";size:14;onClicked:search.clear()}
                    onTextChanged:searchTimer.restart()
                    onAccepted:focus=false
                    Keys.onEscapePressed:{clear();focus=false}
                    Timer {id:searchTimer;interval:220;onTriggered:app.reload()}
                }
                Item {Layout.fillWidth:true}
                Txt {visible:lib.busy;text:"Lendo biblioteca…";px:12;color:app.accent}
                Btn {
                    text:"Importar";glyph:"plus";fill:"#26292a";onClicked:importMenu.open()
                    Menu {
                        id:importMenu;y:parent.height+4;x:parent.width-width;width:224
                        MenuItem {text:"Adicionar pasta";onTriggered:app.pickFolder()}
                        MenuItem {text:"Escolher músicas";onTriggered:app.pickFiles()}
                        MenuItem {text:"Importar playlist M3U8";onTriggered:app.pickM3u()}
                        MenuSeparator{}
                        MenuItem {text:"Reler arquivos e capas";onTriggered:lib.scan([],true)}
                    }
                }
            }
            Welcome {Layout.fillWidth:true;Layout.fillHeight:true;visible:!lib.total && app.page==="home"}
            Browser {id:browser;Layout.fillWidth:true;Layout.fillHeight:true;visible:lib.total>0 || app.page!=="home"}
        }
    }
    Column {
        anchors.centerIn:parent;anchors.verticalCenterOffset:-50;spacing:18
        visible:app.full
        Cover {width:Math.min(app.width*.6,app.height*.55);height:width;url:player.current.cover||""}
        Txt {text:player.current.title||"Hibiki";strong:true;px:30;width:parent.width;horizontalAlignment:Text.AlignHCenter}
        Txt {text:player.current.artist||"";color:app.muted;px:20;width:parent.width;horizontalAlignment:Text.AlignHCenter}
        Txt {text:app.quality(player.current);color:app.accent;px:14;width:parent.width;horizontalAlignment:Text.AlignHCenter}
    }
    Transport {anchors.bottom:parent.bottom; width:parent.width;height:96}
    Dialogs {id:dialogs}
    ToolTip {id:snack;timeout:3900;parent:Overlay.overlay;x:(app.width-width)/2;y:app.height-146}
    Rectangle {visible:drop.containsDrag;anchors.fill:parent;color:"#cc101412";border.width:3;border.color:app.accent
        Txt {anchors.centerIn:parent;px:30;text:"Solte as músicas ou pastas aqui"}
    }
}
