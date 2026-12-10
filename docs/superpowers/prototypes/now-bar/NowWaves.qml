// PROTÓTIPO: ondas de som atravessando a barra inteira, desenhadas num shader.
// Compilar depois de editar o waves.frag: qsb --qt6 -o waves.frag.qsb waves.frag
import QtQuick
import Caelestia.Services
import qs.services

ShaderEffect {
    id: root

    property color colour: Colours.palette.m3primary
    property matrix4x4 low
    property matrix4x4 high

    // 32 bandas, tiradas das que o cava entrega.
    function pack(values: var, from: int): matrix4x4 {
        const n = values.length;
        const v = Array.from({
            length: 16
        }, (_, i) => Math.max(0, Math.min(1, values[Math.floor((from + i) * n / 32)] ?? 0)));
        return Qt.matrix4x4(...v);
    }

    blending: true
    fragmentShader: Qt.resolvedUrl("waves.frag.qsb")

    ServiceRef {
        service: Audio.cava
    }

    Connections {
        target: Audio.cava
        function onValuesChanged(): void {
            const v = Array.from(Audio.cava.values);
            root.low = root.pack(v, 0);
            root.high = root.pack(v, 16);
        }
    }

    // Diagnóstico do protótipo.
    Timer {
        running: true
        interval: 2000
        repeat: true
        onTriggered: console.log("NOWDBG max", Math.max(...Array.from(Audio.cava.values)), "status", root.status, root.log)
    }
}
