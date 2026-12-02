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
import Quickshell.Widgets
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.services
import qs.utils
import qs.modules.launcher.services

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

    // Fixados + abertos (logic.js). App sem .desktop fica com a classe como id.
    readonly property var items: Logic.buildItems(config.pinned, windowList, Hypr.activeToplevel?.address ?? "", cls => DesktopEntries.heuristicLookup(cls)?.id ?? "", id => !!DesktopEntries.byId(id))

    function focusWindow(address: string): void {
        Hypr.dispatch(Hypr.usingLua ? `hl.dsp.focus({ window = "address:0x${address}" })` : `focuswindow address:0x${address}`);
    }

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
            // App do popup de miniaturas ("" = fechado) e o ícone onde ele se ancora.
            property string popupApp: ""
            property Item popupAnchor: null
            readonly property bool popupOpen: popupApp !== ""
            readonly property bool shown: revealed || (root.ipcOpen && focusedScreen)

            function hide(): void {
                revealed = false;
                popupApp = "";
                root.ipcOpen = false;
            }

            function activate(item: var, icon: Item): void {
                switch (Logic.clickAction(item)) {
                case "launch":
                    {
                        const entry = DesktopEntries.byId(item.appId);
                        if (entry)
                            Apps.launch(entry);
                        hide();
                        break;
                    }
                case "focus":
                    root.focusWindow(item.windows[0].address);
                    hide();
                    break;
                case "previews":
                    if (popupApp === item.appId) {
                        popupApp = "";
                    } else {
                        popupAnchor = icon;
                        popupApp = item.appId;
                    }
                    break;
                }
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

                            spacing: Tokens.spacing.extraSmall

                            Repeater {
                                model: root.items

                                DockIcon {
                                    dock: win
                                    height: panel.height
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Ícone de um app: imagem, pontos de janelas abertas e o nome acima no hover.
    component DockIcon: Item {
        id: icon

        required property var modelData
        required property var dock
        readonly property var entry: DesktopEntries.byId(modelData.appId)
        readonly property int dots: Logic.dotCount(modelData)

        implicitWidth: 48

        StyledRect {
            id: tile

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 4
            implicitWidth: 44
            implicitHeight: 44
            radius: Tokens.rounding.medium
            color: icon.dock.popupApp === icon.modelData.appId ? Qt.alpha(Colours.palette.m3primary, 0.16) : "transparent"

            StateLayer {
                id: state

                radius: tile.radius
                color: Colours.palette.m3onSurface
                onClicked: icon.dock.activate(icon.modelData, icon)
            }

            IconImage {
                anchors.centerIn: parent
                implicitSize: 36
                source: icon.entry ? Quickshell.iconPath(icon.entry.icon, "application-x-executable") : Icons.getAppIcon(icon.modelData.appId, "application-x-executable")
            }
        }

        // Um ponto por janela (até 3); com a janela focada, primários e o primeiro em pílula.
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 3
            spacing: 3

            Repeater {
                model: icon.dots

                StyledRect {
                    required property int index

                    implicitWidth: icon.modelData.focused && index === 0 ? 12 : 4
                    implicitHeight: 4
                    radius: 2
                    color: icon.modelData.focused ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant

                    Behavior on implicitWidth {
                        NavaAnim {}
                    }
                }
            }
        }

        // Nome do app acima do ícone, no hover (só sem popup aberto).
        StyledRect {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.top
            anchors.bottomMargin: 10
            implicitWidth: label.implicitWidth + Tokens.padding.medium * 2
            implicitHeight: label.implicitHeight + Tokens.padding.small * 2
            radius: Tokens.rounding.full
            color: Qt.alpha(Colours.palette.m3surfaceContainer, 0.95)
            opacity: state.containsMouse && !icon.dock.popupOpen ? 1 : 0
            visible: opacity > 0

            Behavior on opacity {
                NavaAnim {
                    duration: 150
                }
            }

            StyledText {
                id: label

                anchors.centerIn: parent
                text: icon.entry?.name ?? icon.modelData.appId
                font: Tokens.font.body.small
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
