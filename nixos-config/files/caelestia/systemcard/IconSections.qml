// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/systemcard/ no build).
// Agentes (coloridos, em botões) e Dev (na cor do tema, em grade). Nome e versão ao passar o mouse.
// Seção sem itens some.
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.effects
import qs.services

Item {
    id: root

    required property var card
    property Item hovered

    // A dica passa por cima do que vier antes e depois no card.
    z: 1
    implicitHeight: sections.implicitHeight
    visible: card.agentes.length + card.dev.length > 0

    Column {
        id: sections

        width: parent.width
        spacing: 22

        Section {
            title: "Agentes"
            visible: root.card.agentes.length > 0

            Flow {
                width: parent.width
                spacing: 10

                Repeater {
                    model: root.card.agentes

                    StyledRect {
                        id: agent

                        required property var modelData

                        implicitWidth: 50
                        implicitHeight: 50
                        radius: Tokens.rounding.large
                        color: Qt.alpha(Colours.palette.m3onSurface, agentIcon.hovered ? 0.14 : 0.08)

                        CardIcon {
                            id: agentIcon

                            anchors.fill: parent
                            item: agent.modelData
                            size: 27
                            tint: Colours.palette.m3onSurface
                        }
                    }
                }
            }
        }

        Section {
            title: "Dev"
            visible: root.card.dev.length > 0

            Grid {
                id: grid

                width: parent.width
                columns: 9
                columnSpacing: 8
                rowSpacing: 14

                Repeater {
                    model: root.card.dev

                    CardIcon {
                        required property var modelData

                        width: (grid.width - 8 * grid.columnSpacing) / 9
                        height: 28
                        item: modelData
                        size: 25
                        tint: hovered ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                    }
                }
            }
        }
    }

    // Fora da Column: ela não desenha quem tem tamanho zero, e a dica não pode ocupar lugar.
    StyledRect {
        readonly property point at: root.hovered ? root.hovered.mapToItem(root, root.hovered.width / 2, 0) : Qt.point(0, 0)

        visible: root.hovered !== null
        x: Math.max(0, Math.min(root.width - width, at.x - width / 2))
        y: at.y - height - 7
        width: tip.implicitWidth + 20
        height: tip.implicitHeight + 12
        radius: Tokens.rounding.small
        color: Colours.palette.m3inverseSurface

        StyledText {
            id: tip

            anchors.centerIn: parent
            text: root.hovered?.item.tip ?? ""
            color: Colours.palette.m3inverseOnSurface
            font: Tokens.font.label.small
        }
    }

    component Section: Column {
        id: section

        property string title
        default property alias content: body.data

        width: root.width
        spacing: 10

        StyledText {
            text: section.title
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.label.builders.small.weight(Font.Medium).build()
        }

        Item {
            id: body

            width: parent.width
            implicitHeight: childrenRect.height
        }
    }

    component CardIcon: Item {
        id: icon

        property var item
        property real size
        property color tint
        readonly property bool hovered: hover.hovered
        // Arquivo desta pasta (.svg) ou nome no tema de ícones do sistema.
        readonly property bool bundled: item.icon.endsWith(".svg")

        onHoveredChanged: {
            if (hovered)
                root.hovered = icon;
            else if (root.hovered === icon)
                root.hovered = null;
        }

        HoverHandler {
            id: hover
        }

        Image {
            id: image

            anchors.centerIn: parent
            width: icon.size
            height: icon.size
            sourceSize: Qt.size(icon.size * 2, icon.size * 2)
            source: icon.bundled ? Qt.resolvedUrl(`icons/${icon.item.icon}`) : Quickshell.iconPath(icon.item.icon, true)
            smooth: true
            mipmap: true

            // Ícones de uma cor só são pretos no arquivo; aqui ganham a cor do tema.
            layer.enabled: icon.bundled && !icon.item.icon.endsWith("-color.svg")
            layer.effect: Colouriser {
                colorizationColor: icon.tint
            }
        }

        // Sem ícone no tema: a inicial, para não ficar um botão vazio.
        StyledText {
            anchors.centerIn: parent
            visible: image.status !== Image.Ready && image.status !== Image.Loading
            text: icon.item.name.charAt(0)
            color: icon.tint
            font: Tokens.font.title.small
        }
    }
}
