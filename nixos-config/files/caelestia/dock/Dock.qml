// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/dock/ no build).
// Dock do Nava (#12): vidro embaixo, escondida até o mouse encostar na borda inferior.
//
// Só existe na variante Nava (UiVariant.nava); uma por tela. Não reserva espaço nem pega teclado.
// A janela de layer fica sempre mapeada com a altura máxima (dock + popup); a máscara de input
// decide o que recebe o mouse: a faixa de 2 px da borda e, com a dock visível, a área da dock.
//
// Config em ~/.config/caelestia/dock.json (gerado pelo caelestia.nix), recarregada ao vivo.
// IPC para teste: `caelestia-shell ipc call dock open|close|isOpen` (tela focada).
pragma ComponentBehavior: Bound

import "logic.js" as Logic
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.services
import qs.utils

Scope {
    id: root

    property var config: Logic.DEFAULTS
    // Aberta pelo IPC (teste): mostra na tela focada e não esconde sozinha.
    property bool ipcOpen: false

    // Janelas do Hyprland no formato da logic.js (o mesmo da Command Bar, mais o estado de tela cheia).
    readonly property var windowList: Hypr.toplevels.values.map(t => ({
                address: t.address,
                title: t.title ?? "",
                cls: t.lastIpcObject?.class ?? "",
                ws: t.workspace?.name ?? "",
                fullscreen: t.lastIpcObject?.fullscreen ?? 0
            }))

    FileView {
        path: `${Paths.config}/dock.json`
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const r = Logic.parseConfig(text(), root.config);
            if (r.error)
                console.warn(r.error);
            root.config = r.config;
        }
        onLoadFailed: console.warn("dock.json não encontrado; usando os padrões")
    }

    IpcHandler {
        target: "dock"

        function open(): void {
            root.ipcOpen = true;
        }

        function close(): void {
            root.ipcOpen = false;
        }

        function isOpen(): bool {
            return root.ipcOpen;
        }
    }

    Variants {
        model: UiVariant.nava ? Quickshell.screens : []

        StyledWindow {
            id: win

            required property ShellScreen modelData

            readonly property int edge: 2
            // Constante: o StyledWindow ainda não tem tela quando isto avalia (o Tokens avisaria).
            readonly property int margin: 10
            readonly property bool focusedScreen: Hypr.monitorFor(modelData) === Hypr.focusedMonitor
            readonly property bool blocked: Logic.revealBlocked(root.windowList, Hypr.monitorFor(modelData)?.activeWorkspace?.name ?? "")
            readonly property bool hovered: stripHover.hovered || dockHover.hovered
            property bool revealed: false
            property bool popupOpen: false
            readonly property bool shown: revealed || (root.ipcOpen && focusedScreen)

            function hide(): void {
                revealed = false;
                popupOpen = false;
            }

            onHoveredChanged: {
                if (hovered) {
                    hideTimer.stop();
                    if (!blocked)
                        revealed = true;
                } else {
                    hideTimer.restart();
                }
            }

            // Tela cheia de verdade aparecendo com a dock aberta (ex.: vídeo): esconde na hora.
            onBlockedChanged: {
                if (blocked)
                    hide();
            }

            name: "dock"
            screen: modelData
            visible: true

            anchors.bottom: true
            anchors.left: true
            anchors.right: true
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // Altura fixa (a superfície não muda de tamanho); quem anima é o painel.
            implicitHeight: Math.round((modelData?.height ?? 1080) * 0.45)

            mask: Region {
                Region {
                    item: strip
                }
                Region {
                    x: dockArea.x
                    y: dockArea.y
                    width: win.shown ? dockArea.width : 0
                    height: win.shown ? dockArea.height : 0
                }
            }

            Timer {
                id: hideTimer

                interval: 400
                onTriggered: {
                    if (!win.hovered)
                        win.hide();
                }
            }

            // Faixa invisível na borda que revela a dock.
            Item {
                id: strip

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: win.edge

                HoverHandler {
                    id: stripHover
                }
            }

            // Área da dock com hover: o painel e a margem até a borda (sem vão entre a faixa e o
            // painel). O popup (Task 4) entra aqui dentro, colado no painel.
            Item {
                id: dockArea

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: panel.width
                height: panel.height + win.margin

                HoverHandler {
                    id: dockHover
                }

                StyledRect {
                    id: panel

                    readonly property int padding: Tokens.padding.small

                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    implicitWidth: Math.max(content.implicitWidth + padding * 2, 120)
                    implicitHeight: 56
                    radius: Tokens.rounding.large
                    color: Qt.alpha(Colours.palette.m3surfaceContainer, 0.88)

                    opacity: win.shown ? 1 : 0
                    transform: Translate {
                        y: win.shown ? 0 : panel.height + win.margin
                        Behavior on y {
                            NavaAnim {}
                        }
                    }

                    Behavior on opacity {
                        NavaAnim {}
                    }

                    Behavior on implicitWidth {
                        NavaAnim {}
                    }

                    Row {
                        id: content

                        anchors.centerIn: parent
                        spacing: Tokens.spacing.small

                        Row {
                            id: apps

                            spacing: Tokens.spacing.small
                        }
                    }
                }
            }
        }
    }

    // Curva única do Nava (a mesma do Control Center e da Command Bar).
    component NavaAnim: NumberAnimation {
        duration: 280
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.2, 0.8, 0.2, 1, 1, 1]
    }
}
