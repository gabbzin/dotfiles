// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/systemcard/ no build).
// O que os layouts do card (Aquario e Vitrine) recebem e avisam, para serem intercambiáveis.
import QtQuick

Item {
    id: layout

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
    // Avança as animações `dt` segundos.
    signal tick(dt: real)

    // Um relógio só, a 30 quadros por segundo: os movimentos são lentos, e seguir a taxa do monitor
    // (FrameAnimation, 100 Hz) triplicava o uso da GPU com o card aberto.
    Timer {
        property real last

        running: layout.running && layout.visible
        repeat: true
        interval: 33
        onRunningChanged: last = Date.now()
        onTriggered: {
            const now = Date.now();
            layout.tick(Math.min(0.1, (now - last) / 1000));
            last = now;
        }
    }

    function percent(v: real): string {
        return `${Math.round(v * 100)}%`;
    }
}
