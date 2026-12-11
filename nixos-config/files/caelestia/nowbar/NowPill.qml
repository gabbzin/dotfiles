// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/bar/ no build).
// Now Bar (#73): pílula "tocando agora" na barra do topo.
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import Caelestia.Config
import qs.components
import qs.services

StyledRect {
    id: root

    readonly property var player: Players.active

    // Texto escuro ou claro conforme a luminância da cor.
    readonly property color textColour: 0.299 * colour.r + 0.587 * colour.g + 0.114 * colour.b > 0.7 ? "#141414" : "#ffffff"

    // Fundo sólido na cor da capa.
    color: colour

    radius: Tokens.rounding.full

    Behavior on color {
        CAnim {}
    }
    implicitWidth: row.implicitWidth + Tokens.padding.small * 2
    implicitHeight: Math.round(Tokens.sizes.bar.innerWidth * 0.62)

    readonly property color colour: swatch.colour

    CoverColour {
        id: swatch

        source: Players.getArtUrl(root.player)
    }

    RowLayout {
        id: row

        anchors.centerIn: parent
        spacing: Tokens.spacing.small

        ClippingRectangle {
            implicitWidth: root.implicitHeight - 6
            implicitHeight: implicitWidth
            radius: width / 2
            color: "transparent"

            Image {
                id: cover

                anchors.fill: parent
                source: Players.getArtUrl(root.player)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                mipmap: true
            }
        }

        Marquee {
            text: root.player?.trackTitle ?? ""
            color: root.textColour
            scrolling: root.player?.isPlaying ?? false
        }

        MaterialIcon {
            text: root.player?.isPlaying ? "graphic_eq" : "pause"
            color: root.textColour
        }
    }
}
