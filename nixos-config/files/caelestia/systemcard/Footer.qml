// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/systemcard/ no build).
// Rodapé do card: campos espalhados na largura. Campo vazio some.
import QtQuick
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root

    required property var card
    readonly property var values: [card.uptime, card.battery, card.packages, card.disk]
    readonly property int shown: values.filter(v => v).length

    visible: shown > 0
    implicitHeight: row.implicitHeight + 19

    Rectangle {
        width: parent.width
        height: 1
        color: Qt.alpha(Colours.palette.m3onSurface, 0.12)
    }

    Row {
        id: row

        // Sobra dividida entre os campos. Os itens são fixos (só o texto muda), então a soma se
        // atualiza sozinha.
        readonly property real used: {
            let sum = 0;
            for (let i = 0; i < fields.count; i++) {
                const f = fields.itemAt(i);
                if (f?.visible)
                    sum += f.implicitWidth;
            }
            return sum;
        }

        anchors.bottom: parent.bottom
        spacing: root.shown > 1 ? Math.max(12, (root.width - used) / (root.shown - 1)) : 0

        Repeater {
            id: fields

            model: ["Ligado há", "Bateria", "Pacotes", "Disco"]

            Column {
                id: field

                required property string modelData
                required property int index

                visible: value.text !== ""
                spacing: 2

                StyledText {
                    text: field.modelData
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.builders.small.scale(0.92).build()
                }

                StyledText {
                    id: value

                    text: root.values[field.index]
                    font: Tokens.font.body.builders.small.weight(Font.DemiBold).build()
                }
            }
        }
    }
}
