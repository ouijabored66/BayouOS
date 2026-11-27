import QtQuick 2.0

Rectangle {
    id: root
    color: "#1d2b23"

    function onActivate() {}
    function onLeave() {}

    Image {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -30
        source: "logo.png"
        width: 160
        height: 160
        fillMode: Image.PreserveAspectFit
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 48
        text: "Installing BayouOS..."
        color: "#e8f0e9"
        font.pixelSize: 22
    }
}
