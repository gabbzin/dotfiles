// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/systemcard/ no build).
// Layout Vitrine: axolote e medidores num quadro à esquerda, informações à direita.
pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.services

CardLayout {
    id: root

    implicitWidth: 800
    onTick: dt => pet.advance(dt)

    implicitHeight: Math.max(info.implicitHeight, stageColumn.implicitHeight + 40) + 56

    Rectangle {
        id: stage

        x: 28
        y: 28
        width: 270
        height: parent.height - 56
        radius: Tokens.rounding.extraLarge - 8
        gradient: Gradient {
            GradientStop { position: 0; color: "#555277C3" }
            GradientStop { position: 1; color: "#337EBAE4" }
        }

        Column {
            id: stageColumn

            anchors.centerIn: parent
            width: parent.width - 40
            spacing: 26

            Axolote {
                id: pet

                width: parent.width
                height: width * 216 / 272
                mood: root.mood
                gif: root.gif
                running: root.running

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.petClicked()
                }
            }

            Column {
                width: parent.width
                spacing: 11

                Meter {
                    label: "CPU"
                    value: root.cpu
                }

                Meter {
                    label: "Memória"
                    value: root.memory
                }

                Meter {
                    label: "Gráficos"
                    value: root.gpu
                    visible: root.gpu >= 0
                }
            }
        }
    }

    Column {
        id: info

        anchors.left: stage.right
        anchors.leftMargin: 30
        y: 28
        width: parent.width - x - 28
        spacing: 22

        TitleBlock {
            card: root.card
        }

        IconSections {
            width: parent.width
            card: root.card
        }

        Footer {
            width: parent.width
            card: root.card
        }
    }

    component Meter: Item {
        id: meter

        property string label
        property real value

        width: parent.width
        implicitHeight: name.implicitHeight

        StyledText {
            id: name

            text: meter.label
            font: Tokens.font.label.small
        }

        Rectangle {
            x: 80
            width: parent.width - 80 - 48
            height: 9
            radius: height / 2
            anchors.verticalCenter: parent.verticalCenter
            color: "#44000000"

            Rectangle {
                width: Math.max(height, parent.width * Math.max(0, Math.min(1, meter.value)))
                height: parent.height
                radius: height / 2
                color: Colours.palette.m3primary

                Behavior on width {
                    NumberAnimation {
                        duration: 800
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }

        StyledText {
            anchors.right: parent.right
            text: root.percent(Math.max(0, meter.value))
            font: Tokens.font.label.builders.small.weight(Font.DemiBold).build()
        }
    }
}
