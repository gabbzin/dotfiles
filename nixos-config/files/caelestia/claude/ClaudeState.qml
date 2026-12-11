// DIVERGÊNCIA NixOS (arquivo novo, copiado para services/ no build; a logic.js vai para services/claude/).
// Estado do Claude Code no shell: os hooks do Claude Code (claude-shell-hook, instalado pelo
// caelestia.nix) chamam o IPC "claude" a cada evento; aqui vira um estado por sessão e o GIF do
// estado mais urgente. A dock e a barra do topo mostram o ClaudePet (components/), nas duas variantes.
// Na dock ele só aparece com sessão aberta (no lugar do gato). Na barra é um toggle do Control
// Center: ligado, fica sempre lá (dormindo sem sessão); desligado, não aparece.
//
// Config em ~/.config/caelestia/claude.json (gerado pelo caelestia.nix), recarregada ao vivo.
// IPC para teste:
//   caelestia-shell ipc call claude event PermissionRequest teste Bash ""   (simula um evento)
//   caelestia-shell ipc call claude current                                 (estado mostrado)
//   caelestia-shell ipc call claude reset                                   (esquece as sessões)
//   caelestia-shell ipc call claude toggleBar                               (o mesmo toggle do Control Center)
pragma Singleton

import "claude/logic.js" as Logic
import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils

Singleton {
    id: root

    property var config: Logic.DEFAULTS
    // id da sessão -> { state, since, last } (ms). Sempre reatribuído (a logic.js devolve objeto novo).
    property var sessions: ({})

    readonly property string state: Logic.aggregate(sessions)
    readonly property string gif: Logic.gifFor(config, state)
    readonly property bool showInDock: config.dock && gif !== ""

    // Clawd na barra: escolha do Control Center, salva em ~/.local/state/caelestia/claude-bar
    // ("on"/"off"); sem escolha ainda, vale o `bar` do claude.json.
    property string barChoice: ""
    readonly property bool barEnabled: barChoice === "" ? config.bar : barChoice === "on"
    // Sem sessão, dorme na barra em vez de sumir.
    readonly property string barGif: state === "off" ? Logic.gifFor(config, "sleeping") : gif
    readonly property bool showInBar: barEnabled && barGif !== ""

    function setBarEnabled(on: bool): void {
        barChoice = on ? "on" : "off";
        barFile.setText(barChoice + "\n");
    }

    FileView {
        path: `${Paths.config}/claude.json`
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const r = Logic.parseConfig(text(), root.config);
            if (r.error)
                console.warn(r.error);
            root.config = r.config;
        }
        onLoadFailed: console.warn("claude.json não encontrado; usando os padrões")
    }

    FileView {
        id: barFile

        path: `${Paths.state}/claude-bar`
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const v = text().trim();
            root.barChoice = v === "on" || v === "off" ? v : "";
        }
        onLoadFailed: root.barChoice = ""
    }

    IpcHandler {
        target: "claude"

        // Um evento de hook (hook_event_name, session_id, tool_name, notification_type).
        function event(name: string, session: string, tool: string, kind: string): void {
            root.sessions = Logic.applyEvent(root.sessions, {
                event: name,
                session: session,
                tool: tool,
                kind: kind
            }, Date.now());
        }

        function current(): string {
            return root.state;
        }

        function reset(): void {
            root.sessions = {};
        }

        function toggleBar(): void {
            root.setBarEnabled(!root.barEnabled);
        }
    }

    // Passageiros voltando a "idle", "idle" virando "sleeping" e sessões abandonadas sumindo.
    // Só roda com sessão aberta; o tick devolve o mesmo objeto quando nada muda (sem reatribuir).
    Timer {
        interval: 1000
        repeat: true
        running: Object.keys(root.sessions).length > 0
        onTriggered: {
            const next = Logic.tick(root.sessions, Date.now(), root.config);
            if (next !== root.sessions)
                root.sessions = next;
        }
    }
}
