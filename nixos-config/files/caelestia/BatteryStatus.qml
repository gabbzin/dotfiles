// DIVERGÊNCIA NixOS: ícone com a porcentagem ao lado (upstream só tem o ícone, sem chave
// de config pra isso). Mantido: cor de erro abaixo de 20% na bateria.
// Se upstream mover o arquivo, o build quebra avisando (revisar o patch).
import QtQuick
import Quickshell.Services.UPower
import Caelestia.Config
import qs.components
import qs.services
import qs.utils

Row {
    id: root

    required property color colour

    readonly property bool charging: [UPowerDeviceState.Charging, UPowerDeviceState.FullyCharged, UPowerDeviceState.PendingCharge].includes(UPower.displayDevice.state)
    readonly property real percent: UPower.displayDevice.percentage
    // Carregando = verde, perto de descarregar (<20% fora da tomada) = vermelho.
    readonly property color stateColour: charging ? Colours.palette.m3success : (!UPower.onBattery || percent > 0.2 ? colour : Colours.palette.m3error)

    // Sem bateria os dois somem e a linha fica com largura zero (esconder a linha deixaria o espaço).
    readonly property bool present: UPower.displayDevice.isLaptopBattery

    spacing: Tokens.spacing.extraSmall

    MaterialIcon {
        anchors.verticalCenter: parent.verticalCenter
        visible: root.present
        animate: true
        text: Icons.getBatteryIcon(root.percent, root.charging)
        color: root.stateColour
        fill: 1
    }

    StyledText {
        anchors.verticalCenter: parent.verticalCenter
        visible: root.present
        animate: true
        text: Math.round(root.percent * 100) + "%"
        color: root.stateColour
    }
}
