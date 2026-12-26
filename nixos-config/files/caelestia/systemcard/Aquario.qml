// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/systemcard/ no build).
// Layout Aquário: a altura da água é a memória livre e o ritmo das bolhas segue o humor (a CPU).
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Caelestia.Config
import qs.components
import qs.services

CardLayout {
    id: root

    property real radius: Tokens.rounding.extraLarge

    // Relógios da onda, das bolhas e do nado. Um só motor, que para com o card.
    property real waveClock: 0
    property real bubbleClock: 0
    property real swimClock: 0

    implicitWidth: 640
    implicitHeight: tank.height + below.implicitHeight + 50

    FrameAnimation {
        running: root.running && root.visible
        onTriggered: {
            root.waveClock = (root.waveClock + frameTime / 7) % 1;
            root.bubbleClock += frameTime * (root.mood === "assustado" ? 3.1 : 1);
            root.swimClock += frameTime / (root.mood === "assustado" ? 1.4 : 6);
        }
    }

    ClipRect {
        id: tank

        width: parent.width
        height: 290
        topLeftRadius: root.radius
        topRightRadius: root.radius
        color: "#A60D1628"

        Rectangle {
            id: water

            anchors.bottom: parent.bottom
            width: parent.width
            height: parent.height * Math.max(0, Math.min(1, 1 - root.memory))
            gradient: Gradient {
                GradientStop { position: 0; color: "#5F98C6" }
                GradientStop { position: 0.48; color: "#33559B" }
                GradientStop { position: 1; color: "#223A72" }
            }

            Behavior on height {
                NumberAnimation {
                    duration: 1200
                    easing.type: Easing.OutCubic
                }
            }

            // Duas voltas da mesma onda: ao andar uma largura inteira, o começo encaixa no fim.
            Shape {
                x: -root.waveClock * root.width
                y: -13
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: -1
                    fillColor: "#5F98C6"
                    PathSvg { path: "M0 7Q80 -5 160 7T320 7T480 7T640 7T800 7T960 7T1120 7T1280 7V16H0Z" }
                }
            }

            Repeater {
                // x em fração da largura, tamanho, segundos até a superfície e adiantamento.
                model: [[0.52, 9, 5, 0.2], [0.47, 14, 6.5, 0.6], [0.59, 7, 4.4, 0.45], [0.09, 8, 5.6, 0.55], [0.66, 11, 6, 0.07]]

                Rectangle {
                    required property var modelData
                    required property int index
                    readonly property real step: (root.bubbleClock / modelData[2] + modelData[3]) % 1

                    visible: root.mood !== "dormindo" || index < 2
                    x: root.width * modelData[0]
                    y: (water.height + height) * (1 - step) - height / 2
                    width: modelData[1]
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.width: 1.5
                    border.color: "#9CFFFFFF"
                    opacity: Math.min(0.85, step / 0.08, (1 - step) / 0.08)
                }
            }
        }

        Axolote {
            readonly property real drift: (1 - Math.cos(root.swimClock * 2 * Math.PI)) / 2

            x: 34 + 10 * drift
            y: parent.height - height - 14 - 9 * drift
            width: 228
            height: 181
            mood: root.mood
            gif: root.gif
            running: root.running

            MouseArea {
                anchors.fill: parent
                onClicked: root.petClicked()
            }
        }

        // Textos sobre a água, com sombra para ler em qualquer altura.
        Item {
            anchors.fill: parent
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: "#0D1628"
                shadowBlur: 0.5
                shadowVerticalOffset: 1
            }

            TitleBlock {
                anchors.right: parent.right
                anchors.rightMargin: 30
                y: 72
                card: root.card
                onWater: true
            }

            Column {
                anchors.right: parent.right
                anchors.rightMargin: 30
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 18
                spacing: 3

                Reading {
                    text: `CPU em ${root.percent(root.cpu)}`
                }

                Reading {
                    text: `${root.percent(1 - root.memory)} de memória livre`
                }
            }
        }
    }

    Column {
        id: below

        anchors.top: tank.bottom
        anchors.topMargin: 24
        x: 28
        width: parent.width - 56
        spacing: 22

        IconSections {
            width: parent.width
            card: root.card
        }

        Footer {
            width: parent.width
            card: root.card
        }
    }

    component Reading: StyledText {
        anchors.right: parent.right
        color: "white"
        font: Tokens.font.label.builders.small.weight(Font.Medium).build()
    }
}
