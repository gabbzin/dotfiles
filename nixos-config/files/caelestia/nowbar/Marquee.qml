// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/bar/ no build).
// Texto que rola sozinho quando não cabe.
pragma ComponentBehavior: Bound

import QtQuick
import qs.components

Item {
    id: marquee

    property alias text: title.text
    property alias font: title.font
    property color color: "white"
    property int limit: 130
    property bool scrolling: true
    readonly property int gap: 32
    readonly property bool overflow: title.implicitWidth > limit

    implicitWidth: Math.min(title.implicitWidth, limit)
    implicitHeight: title.implicitHeight
    clip: true

    Row {
        id: strip

        spacing: marquee.gap

        StyledText {
            id: title

            renderType: scroll.running ? Text.QtRendering : Text.NativeRendering

            color: marquee.color
            onTextChanged: {
                strip.x = 0;
                if (scroll.running)
                    scroll.restart();
            }
        }

        StyledText {
            renderType: scroll.running ? Text.QtRendering : Text.NativeRendering
            visible: marquee.overflow
            text: title.text
            font: title.font
            color: marquee.color
        }
    }

    SequentialAnimation {
        id: scroll

        running: marquee.overflow && marquee.scrolling && marquee.visible
        loops: Animation.Infinite
        onRunningChanged: if (!running) strip.x = 0

        PauseAnimation {
            duration: 2000
        }
        NumberAnimation {
            target: strip
            property: "x"
            from: 0
            to: -(title.implicitWidth + marquee.gap)
            duration: (title.implicitWidth + marquee.gap) * 28
        }
    }
}
