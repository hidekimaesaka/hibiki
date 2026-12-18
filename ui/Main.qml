import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import QtQml.Models

ApplicationWindow {
    id: app
    visible: true
    width: 1440; height: 900
    minimumWidth: mini?510:940; minimumHeight:mini?transportHeight:660
    title: player.current.title ? player.current.title+" · Hibiki":"Hibiki"
    color: "#050505"
    font.family: "Roboto"
    font.pixelSize: scaledFont(20)
    property int fontScale:lib.fontScale()
    onFontScaleChanged:lib.setFontScale(fontScale)
    function scaledFont(px){return Math.max(11,Math.round(px*fontScale/100))}
    function chrome(px){return Math.round(px*fontScale/100)}
    function adjustFontScale(delta){fontScale=Math.max(40,Math.min(100,fontScale+delta))}
    palette.window: "#111111"; palette.base:"#080808"; palette.text:"#f2f2f2"
    palette.button:"#202020";palette.buttonText:"#eeeeee";palette.windowText:"#eeeeee"
    palette.light:"#292929";palette.midlight:"#363636";palette.mid:"#292929"
    palette.dark:"#080808";palette.shadow:"#000000";palette.alternateBase:"#181818"
    palette.highlight: "#3a3a3a";palette.highlightedText:"#ffffff"
    palette.toolTipBase:"#151515";palette.toolTipText:"#eeeeee"
    property color accent:lib.tint()
    onAccentChanged:lib.setTint(accent.toString())
    property color muted:"#a4a4a4"
    property color hairline:"#555555"
    property int headerHeight:Math.max(44,chrome(Math.max(65,Math.min(82,height*.09))))
    property int transportHeight:mini?Math.max(60,chrome(96)):Math.max(80,chrome(Math.max(112,Math.min(146,height*.15))))
    component ChromeBtn: Btn { proportional:true }
    property bool searchOpen:false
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
    property var names:({home:"Biblioteca",albums:"Álbuns",artists:"Artistas",songs:"Músicas",folders:"Pastas",favorites:"Favoritas",
        history:"Histórico",duplicates:"Possíveis duplicatas",missing:"Arquivos ausentes",queue:"Fila de reprodução",genres:"Gêneros",years:"Anos"})
    property var tintSet:["#ffffff","#ffad76","#bba6ff","#83d6ff","#ffc2cf"]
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
        filter="";order="";search.clear(); searchOpen=false; first={}; reload()
        browser.scrollToStart()
    }
    function previous() {
        if(!stack.length)return
        var item=stack[stack.length-1]
        stack=stack.slice(0,-1)
        go(item.page,item.key,item.title,true)
    }
    function openSearch(){searchOpen=true;search.forceActiveFocus();search.selectAll()}
    function pickFolder(){folder.open()}
    function pickFiles(){files.open()}
    function pickM3u(){m3u.open()}
    function editList(r){dialogs.edit("list",r)}
    function settings(){if(mini)toggleMini();dialogs.settings()}
    function toggleMini(){
        if(full) toggleFull()
        if(!mini){
            original=Qt.rect(x,y,width,height)
            showNormal();mini=true; width=650;height=transportHeight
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
    Component.onCompleted:{
        if(player.current.albumKey) go("album",player.current.albumKey,player.current.album,true)
        else reload()
    }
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
    Shortcut {sequence:"Ctrl+F";onActivated:app.openSearch()}
    Shortcut {sequence:"Ctrl+,";onActivated:app.settings()}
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
    ColumnLayout {
        anchors.fill:parent;anchors.bottomMargin:app.transportHeight;spacing:0
        visible:!app.mini && !app.full
        Item {
            Layout.fillWidth:true;Layout.preferredHeight:app.headerHeight
            RowLayout {
                anchors.fill:parent;anchors.leftMargin:app.chrome(app.width*.038);anchors.rightMargin:app.chrome(app.width*.028);spacing:app.chrome(12)
                Item {
                    Layout.preferredWidth:brand.implicitWidth;Layout.preferredHeight:brand.implicitHeight;Layout.alignment:Qt.AlignVCenter
                    Row {
                        id:brand;spacing:app.chrome(14)
                        Txt {text:"hibiki";px:34;font.letterSpacing:2.5*app.fontScale/100;anchors.verticalCenter:parent.verticalCenter}
                        Txt {text:"響";px:29;anchors.verticalCenter:parent.verticalCenter}
                    }
                    MouseArea {anchors.fill:parent;cursorShape:Qt.PointingHandCursor;onClicked:app.go("home")}
                }
                ChromeBtn {glyph:"back";tip:"Voltar";visible:app.stack.length>0;onClicked:app.previous()}
                Item {Layout.fillWidth:true}
                Repeater {
                    model:[["home","Biblioteca"],["albums","Álbuns"],["artists","Artistas"]]
                    ChromeBtn {
                        text:modelData[1];px:app.width>1100?24:20;rounding:0;ink:"#eeeeee"
                        active:app.page===modelData[0] || (modelData[0]==="albums" && app.page==="album") || (modelData[0]==="artists" && app.page==="artist")
                        onClicked:app.go(modelData[0])
                        Rectangle {anchors.bottom:parent.bottom;anchors.horizontalCenter:parent.horizontalCenter;width:parent.width-app.chrome(30);height:1;color:app.accent;visible:parent.active}
                    }
                }
                ChromeBtn {glyph:"search";size:28;tip:"Pesquisar (Ctrl+F)";rounding:0;onClicked:{if(app.searchOpen){search.clear();app.searchOpen=false}else app.openSearch()}}
                ChromeBtn {
                    glyph:"more";size:22;tip:"Biblioteca e opções";rounding:0;onClicked:libraryMenu.open()
                    Menu {
                        id:libraryMenu;y:parent.height;x:parent.width-width;width:258
                        MenuItem {text:"Músicas";onTriggered:app.go("songs")}
                        MenuItem {text:"Pastas";onTriggered:app.go("folders")}
                        MenuItem {text:"Favoritas";onTriggered:app.go("favorites")}
                        MenuItem {text:"Histórico";onTriggered:app.go("history")}
                        MenuItem {text:"Fila de reprodução";onTriggered:app.go("queue")}
                        Menu {
                            id:playlistMenu;title:"Playlists e coleções"
                            MenuItem {text:"Criar playlist";onTriggered:app.editList({})}
                            MenuSeparator{}
                            Instantiator {
                                model:lib.lists
                                delegate:MenuItem {text:(modelData.section?modelData.section+" / ":"")+modelData.title;onTriggered:app.go("list",modelData.id)}
                                onObjectAdded:function(index,object){playlistMenu.insertItem(index+2,object)}
                                onObjectRemoved:function(index,object){playlistMenu.removeItem(object)}
                            }
                        }
                        MenuSeparator{}
                        MenuItem {text:"Adicionar pasta";onTriggered:app.pickFolder()}
                        MenuItem {text:"Escolher músicas";onTriggered:app.pickFiles()}
                        MenuItem {text:"Importar playlist M3U8";onTriggered:app.pickM3u()}
                        MenuItem {text:"Reler arquivos e capas";onTriggered:lib.scan([],true)}
                        MenuSeparator{}
                        MenuItem {text:"Miniplayer";onTriggered:app.toggleMini()}
                        MenuItem {text:"Tela cheia";onTriggered:app.toggleFull()}
                        MenuItem {text:"Configurações";onTriggered:app.settings()}
                    }
                }
            }
            Rectangle {anchors.bottom:parent.bottom;width:parent.width;height:1;color:"#e5e5e5"}
        }
        RowLayout {
            Layout.fillWidth:true;Layout.leftMargin:app.width*.08;Layout.rightMargin:app.width*.08
            Layout.topMargin:app.searchOpen?14:0;Layout.bottomMargin:app.searchOpen?6:0
            visible:app.searchOpen && !app.isQueue;spacing:8
            Glyph {name:"search";ink:app.muted;size:21}
            Field {
                id:search;Layout.fillWidth:true;placeholderText:"Buscar músicas, artistas ou álbuns"
                onTextChanged:searchTimer.restart()
                onAccepted:focus=false
                Keys.onEscapePressed:{clear();app.searchOpen=false;focus=false}
                Timer {id:searchTimer;interval:220;onTriggered:app.reload()}
            }
            Btn {glyph:"close";tip:"Fechar pesquisa";onClicked:{search.clear();app.searchOpen=false}}
        }
        RowLayout {
            Layout.fillWidth:true;Layout.leftMargin:app.width*.08;Layout.rightMargin:app.width*.08
            Layout.preferredHeight:lib.busy?28:0;visible:lib.busy
            Item {Layout.fillWidth:true}
            Txt {text:"Lendo biblioteca…";color:app.muted;px:12}
        }
        Item {
            Layout.fillWidth:true;Layout.fillHeight:true
            Welcome {anchors.fill:parent;anchors.leftMargin:app.width*.08;anchors.rightMargin:app.width*.08;anchors.topMargin:30;anchors.bottomMargin:30;visible:!lib.total && app.page==="home"}
            Browser {id:browser;anchors.fill:parent;anchors.leftMargin:app.width*.08;anchors.rightMargin:app.width*.08;anchors.topMargin:32;anchors.bottomMargin:32;visible:lib.total>0 || app.page!=="home"}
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
    Transport {anchors.bottom:parent.bottom;width:parent.width;height:app.transportHeight}
    Dialogs {id:dialogs}
    ToolTip {id:snack;timeout:3900;parent:Overlay.overlay;x:(app.width-width)/2;y:app.height-app.transportHeight-42}
    Rectangle {visible:drop.containsDrag;anchors.fill:parent;color:"#cc000000";border.width:3;border.color:app.accent
        Txt {anchors.centerIn:parent;px:30;text:"Solte as músicas ou pastas aqui"}
    }
}
