// PROTÓTIPO: tamanho das ondas da barra, escolhido no Control Center e salvo entre reinícios.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils

Singleton {
    id: root

    readonly property var levels: ["soft", "medium", "strong"]
    property bool enabled: true
    property string level: "strong"
    readonly property real gain: level === "strong" ? 1.9 : level === "medium" ? 1.4 : 1.0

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
            const [on, l] = text().trim().split(" ");
            root.enabled = on !== "off";
            root.level = root.levels.includes(l) ? l : "strong";
        }
    }
}
