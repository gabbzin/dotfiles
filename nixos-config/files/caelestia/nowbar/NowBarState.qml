// DIVERGÊNCIA NixOS (arquivo novo, copiado para services/ no build).
// Ondas da barra: liga/desliga e tamanho, escolhidos no Control Center e salvos entre reinícios.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils
import "nowbar/logic.js" as Logic

Singleton {
    id: root

    property bool enabled: true
    property string level: "strong"
    readonly property real gain: Logic.waveGain(level)

    function save(): void {
        file.setText((enabled ? "on " : "off ") + level + "\n");
    }

    function setEnabled(on: bool): void {
        enabled = on;
        save();
    }

    function setLevel(l: string): void {
        level = l;
        enabled = true;
        save();
    }

    FileView {
        id: file

        path: `${Paths.state}/now-bar-waves`
        printErrors: false
        onLoaded: {
            const saved = Logic.parseWaves(text());
            root.enabled = saved.enabled;
            root.level = saved.level;
        }
    }
}
