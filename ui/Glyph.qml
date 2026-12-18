import QtQuick
Image {
    id: icon
    property string name: ""
    property color ink: "#eaecea"
    property int size: 19
    width: size; height: size
    sourceSize.width: width*2; sourceSize.height: height*2
    property var shapes: ({
      home:"M3 10L12 3L21 10V21H15V14H9V21H3Z",
      albums:"M4 3H20Q21 3 21 4V20Q21 21 20 21H4Q3 21 3 20V4Q3 3 4 3ZM18 12A6 6 0 1 0 6 12A6 6 0 1 0 18 12M12 11V13",
      artists:"M16 7A4 4 0 1 0 8 7A4 4 0 1 0 16 7M4 21V19C4 12 20 12 20 19V21Z",
      songs:"M8 17V6L20 3V15M8 10L20 7M8 18A3 2.6 0 1 0 2 18A3 2.6 0 1 0 8 18M20 15A3 2.6 0 1 0 14 15A3 2.6 0 1 0 20 15",
      folders:"M3 5H10L12 8H21V20H3ZM3 11H21",
      favorites:"M12 21L4 13C-2 6 6 0 12 7C18 0 26 6 20 13Z",
      history:"M3 4V10H9M3 10A9 9 0 1 1 5 18M12 7V12L16 14",
      plus:"M12 4V20M4 12H20", close:"M5 5L19 19M5 19L19 5",
      importFile:"M12 2V15M7 10L12 15L17 10M3 14V20H21V14",
      gear:"M4 6H13M17 6H21M3 17H7M12 17H21M17 6A2.5 2.5 0 1 0 12 6A2.5 2.5 0 1 0 17 6M12 17A2.5 2.5 0 1 0 7 17A2.5 2.5 0 1 0 12 17",
      search:"M17 10A7 7 0 1 0 3 10A7 7 0 1 0 17 10M15 15L21 21",
      back:"M14 5L7 12L14 19",forward:"M10 5L17 12L10 19",up:"M5 15L12 8L19 15",down:"M5 9L12 16L19 9",
      play:"M7 4V20L20 12Z",pause:"M7 5H9V19H7ZM15 5H17V19H15Z",
      prev:"M6 5V19M19 5V19L8 12Z",next:"M18 5V19M5 5V19L16 12Z",
      shuffle:"M3 6H6C12 6 12 18 18 18H21M18 15L21 18L18 21M3 18H6Q8 18 10 15M14 9Q16 6 18 6H21M18 3L21 6L18 9",
      repeat:"M4 12V9Q4 6 7 6H20L17 3M20 6L17 9M20 12V15Q20 18 17 18H4L7 21M4 18L7 15",
      queue:"M3 6H21M3 12H15M3 18H12M17 15L21 18L17 21Z",
      volume:"M3 9H7L12 5V19L7 15H3ZM16 8Q20 12 16 16M19 5Q25 12 19 19",
      mute:"M3 9H7L12 5V19L7 15H3ZM16 9L22 15M16 15L22 9",
      more:"M5 12h.5M12 12h.5M19 12h.5",
      mini:"M3 4H21V20H3ZM11 11H18V17H11Z",
      signal:"M3 10V14M7.5 6V18M12 3V21M16.5 7V17M21 10V14",
      expand:"M4 9V4H9M15 4H20V9M4 15V20H9M15 20H20V15",
      edit:"M4 16L17 3L21 7L8 20H4ZM14 6L18 10",grip:"M8 5H8.3M8 12H8.3M8 19H8.3M15 5H15.3M15 12H15.3M15 19H15.3",
      list:"M3 5H21M3 11H21M3 17H11M18 14V22M14 18H22",check:"M4 12L10 18L20 6",
      missing:"M12 3L22 21H2ZM12 10V14M12 17V17.3",duplicates:"M4 4H16V16H4ZM9 20H20V8"
    })
    property bool solid: false
    source: !name ? "" : "data:image/svg+xml,"+encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="'+(solid?ink:"none")+'" stroke="'+ink+'" stroke-width="'+(name==="more"||name==="grip"?3:1.8)+'" stroke-linejoin="round" stroke-linecap="round" d="'+(shapes[name]||shapes.songs)+'"/></svg>')
}
