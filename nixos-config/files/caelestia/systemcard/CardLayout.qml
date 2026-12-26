// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/systemcard/ no build).
// O que os layouts do card (Aquario e Vitrine) recebem e avisam, para serem intercambiáveis.
import QtQuick

Item {
    // Textos prontos do logic.js; "" = não mostrar. agentes e dev: [{ name, icon, tip }].
    property var card: ({
            version: "",
            codename: "",
            generation: "",
            dotfiles: "",
            agentes: [],
            dev: [],
            uptime: "",
            battery: "",
            packages: "",
            disk: ""
        })

    // De 0 a 1. gpu -1 = sem placa de vídeo.
    property real cpu
    property real memory
    property real gpu: -1

    property string mood: "normal"
    property string gif: ""
    property bool running: true

    signal petClicked

    function percent(v: real): string {
        return `${Math.round(v * 100)}%`;
    }
}
