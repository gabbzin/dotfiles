// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/bar/components/ no build).
// Fundo comum dos grupos da barra do topo (workspaces e ícones de status).
import QtQuick
import Caelestia.Config
import qs.components
import qs.services

StyledRect {
    // A cor do texto bem diluída: aparece sobre o vidro tanto no tema escuro quanto no claro.
    color: Qt.alpha(Colours.palette.m3onSurface, 0.1)
    radius: Tokens.rounding.full
    implicitHeight: Math.round(Tokens.sizes.bar.innerWidth * 0.7)
}
