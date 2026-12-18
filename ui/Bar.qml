import QtQuick
import QtQuick.Controls
Slider {
    id:s
    height:24
    hoverEnabled:true
    leftPadding:0;rightPadding:0
    background: Rectangle {
        x:s.leftPadding; y:s.height/2-1; width:s.availableWidth; height:2; color:"#777777"
        Rectangle {width:parent.width*s.visualPosition;height:2;color:app.accent}
    }
    handle: Rectangle {
        visible:s.enabled
        width:12;height:12;radius:6;color:app.accent
        x:s.leftPadding+s.visualPosition*(s.availableWidth-width);y:(s.height-height)/2
    }
}
