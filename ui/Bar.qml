import QtQuick
import QtQuick.Controls
Slider {
    id:s
    height:24
    hoverEnabled:true
    leftPadding:0;rightPadding:0
    background: Rectangle {
        x:s.leftPadding; y:s.height/2-2; width:s.availableWidth; height:4; radius:2; color:"#414545"
        Rectangle {width:parent.width*s.visualPosition;height:4;radius:2;color:s.hovered?app.accent:"#e3e8e4"}
    }
    handle: Rectangle {
        visible:s.pressed || s.hovered
        width:10;height:10;radius:5;color:app.accent
        x:s.leftPadding+s.visualPosition*(s.availableWidth-width);y:(s.height-height)/2
    }
}
