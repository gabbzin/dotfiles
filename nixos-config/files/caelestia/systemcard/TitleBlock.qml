// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/systemcard/ no build).
// NixOS com a versão, o codinome com a geração e a etiqueta dos dotfiles.
import QtQuick
import Caelestia.Config
import qs.components
import qs.services

Column {
    id: root

    required property var card
    // Dentro da água: alinhado à direita e com cores fixas, porque a água é azul em qualquer tema.
    property bool onWater

    spacing: 0

    StyledText {
        anchors.right: root.onWater ? parent.right : undefined
        text: ["NixOS", root.card.version].filter(t => t).join(" ")
        color: root.onWater ? "white" : Colours.palette.m3onSurface
        font: Tokens.font.headline.builders.medium.weight(Font.DemiBold).build()
    }

    StyledText {
        anchors.right: root.onWater ? parent.right : undefined
        text: [root.card.codename, root.card.generation].filter(t => t).join(", ")
        visible: text !== ""
        topPadding: 4
        color: root.onWater ? "white" : Colours.palette.m3onSurfaceVariant
        font: Tokens.font.body.small
    }

    Item {
        visible: tag.visible
        implicitWidth: 1
        implicitHeight: 14
    }

    StyledRect {
        id: tag

        anchors.right: root.onWater ? parent.right : undefined
        visible: root.card.dotfiles !== ""
        implicitWidth: tagText.implicitWidth + 24
        implicitHeight: tagText.implicitHeight + 12
        radius: Tokens.rounding.small
        color: root.onWater ? "white" : Colours.palette.m3primary

        StyledText {
            id: tagText

            anchors.centerIn: parent
            text: root.card.dotfiles
            color: root.onWater ? "#183348" : Colours.palette.m3onPrimary
            font: Tokens.font.label.builders.small.weight(Font.DemiBold).build()
        }
    }
}
