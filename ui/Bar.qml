import QtQuick
import QtQuick.Controls
Slider {
    id:s
    property real controlScale:1
    height:24
    hoverEnabled:true
    leftPadding:0;rightPadding:0
    background: Rectangle {
        x:s.leftPadding; y:s.height/2-1; width:s.availableWidth; height:2; color:"#777777"
        Rectangle {width:parent.width*s.visualPosition;height:2;color:app.accent}
    }
    handle: Rectangle {
        visible:s.enabled
        width:Math.max(8,12*s.controlScale);height:width;radius:width/2;color:app.accent
        x:s.leftPadding+s.visualPosition*(s.availableWidth-width);y:(s.height-height)/2
    }
}
