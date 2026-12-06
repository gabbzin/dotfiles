// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/dock/ no build).
// Dock (#12): vidro embaixo, escondida até o mouse encostar na borda inferior.
//
// Nas duas variantes (elas só mudam o layout); uma por tela. Não reserva espaço nem pega teclado.
// A janela de layer fica sempre mapeada com a altura máxima (dock + popup); a máscara de input
// decide o que recebe o mouse: a faixa de 2 px da borda e, com a dock visível, a área da dock.
//
// Camada Overlay, não Top: no monitor principal a janela "drawers" do Caelestia (Top, criada antes)
// fica por cima e a máscara dela sempre cobre a borda inferior (border.clampedThickness é no mínimo
// 2 px, mesmo com border.thickness 0), engolindo o hover da faixa. A faixa fica só no centro, na
// largura da dock: os cantos de baixo continuam do Caelestia (Utilities no hover). Com tela cheia ela
// sai da máscara, senão o Overlay pegaria a borda de vídeos e jogos.
//
// Config em ~/.config/caelestia/dock.json (gerado pelo caelestia.nix), recarregada ao vivo.
// IPC para teste: `caelestia-shell ipc call dock open|close|isOpen` (tela focada).
// Com uma sessão do Claude Code aberta, o ClaudePet substitui o gato (ver services/ClaudeState.qml).
pragma ComponentBehavior: Bound

import "logic.js" as Logic
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Services
import qs.components
import qs.components.containers
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.launcher.services

Scope {
    id: root

    property var config: Logic.DEFAULTS
    // Glassmorphism: fundo quase transparente sobre o blur do Hyprland (regra caelestia-dock no
    // default.lua, que o Nava herda, com ignore_alpha abaixo deste valor para o blur não sumir).
    readonly property real glassAlpha: 0.22
    // Aberta pelo IPC (teste): mostra na tela focada e não esconde sozinha.
    property bool ipcOpen: false

    // Janelas do Hyprland no formato da logic.js (sem título: ver buildItems; com o estado de tela cheia).
    readonly property var windowList: Hypr.toplevels.values.map(t => ({
                address: t.address,
                cls: t.lastIpcObject?.class ?? "",
                ws: t.workspace?.name ?? "",
                fullscreen: t.lastIpcObject?.fullscreen ?? 0
            }))

    // Fixados + abertos (logic.js). App sem .desktop fica com a classe como id.
    readonly property var computedItems: Logic.buildItems(config.pinned, windowList, Hypr.activeToplevel?.address ?? "", cls => DesktopEntries.heuristicLookup(cls)?.id ?? "", id => !!DesktopEntries.byId(id))
    // O modelo do Repeater só troca quando os itens mudam de verdade: o windowList é refeito a cada
    // evento do Hyprland, e um array novo recriaria todos os ícones (hover piscando, clique perdido).
    property var items: []
    property string itemsKey: ""

    onComputedItemsChanged: {
        const key = JSON.stringify(computedItems);
        if (key !== itemsKey) {
            itemsKey = key;
            items = computedItems;
        }
    }
    Component.onCompleted: computedItemsChanged()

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
        model: Quickshell.screens

        StyledWindow {
            id: win

            required property ShellScreen modelData

            readonly property int edge: 2
            // Constante: o StyledWindow ainda não tem tela quando isto avalia (o Tokens avisaria).
            readonly property int margin: 10
            readonly property bool focusedScreen: Hypr.monitorFor(modelData) === Hypr.focusedMonitor
            readonly property bool blocked: Logic.revealBlocked(root.windowList, Hypr.monitorFor(modelData)?.activeWorkspace?.name ?? "")
            readonly property bool hovered: stripHover.hovered || dockHover.hovered || (popupOpen && popupHover.hovered)
            property bool revealed: false
            // App do popup de miniaturas ("" = fechado) e o ícone onde ele se ancora.
            property string popupApp: ""
            property Item popupAnchor: null
            readonly property bool popupOpen: popupApp !== ""
            // Item vivo do popup: acompanha as janelas abrindo e fechando.
            readonly property var popupItem: root.items.find(i => i.appId === popupApp) ?? null
            property real popupCenterX: 0

            // App fechou ou ficou com uma janela só: o popup não tem mais o que escolher.
            onPopupItemChanged: {
                if (popupOpen && (popupItem?.windows.length ?? 0) <= 1)
                    popupApp = "";
            }

            onPopupAppChanged: {
                if (popupOpen && popupAnchor)
                    popupCenterX = popupAnchor.mapToItem(contentItem, popupAnchor.width / 2, 0).x;
            }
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
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // Altura fixa (a superfície não muda de tamanho); quem anima é o painel.
            implicitHeight: Math.round((modelData?.height ?? 1080) * 0.45)

            mask: Region {
                Region {
                    x: strip.x
                    y: strip.y
                    width: win.blocked ? 0 : strip.width
                    height: win.blocked ? 0 : strip.height
                }
                Region {
                    x: dockArea.x
                    y: dockArea.y
                    width: win.shown ? dockArea.width : 0
                    height: win.shown ? dockArea.height : 0
                }
                Region {
                    x: popup.x
                    y: popup.y
                    width: win.shown && win.popupOpen ? popup.width : 0
                    height: win.shown && win.popupOpen ? popup.height : 0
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

            // Faixa invisível na borda que revela a dock: no centro, na largura dela (ver o topo).
            Item {
                id: strip

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: dockArea.width
                height: win.edge

                HoverHandler {
                    id: stripHover
                }
            }

            // Popup de miniaturas, acima do ícone (preso dentro da tela). A margem de baixo encosta
            // no painel: o mouse vai de um ao outro sem sair de uma área com hover.
            Item {
                id: popup

                readonly property int gap: 8

                x: Math.max(win.margin, Math.min(win.popupCenterX - width / 2, win.width - width - win.margin))
                anchors.bottom: dockArea.top
                width: popupPanel.width
                height: popupPanel.height + gap
                visible: opacity > 0
                opacity: win.shown && win.popupOpen ? 1 : 0

                Behavior on opacity {
                    NavaAnim {
                        duration: 200
                    }
                }

                HoverHandler {
                    id: popupHover
                }

                StyledRect {
                    id: popupPanel

                    readonly property int padding: Tokens.padding.small

                    anchors.top: parent.top
                    implicitWidth: thumbs.implicitWidth + padding * 2
                    implicitHeight: thumbs.implicitHeight + padding * 2
                    radius: Tokens.rounding.large
                    color: Qt.alpha(Colours.palette.m3surfaceContainer, root.glassAlpha)
                    border.width: 1
                    border.color: Qt.alpha("white", 0.16)

                    GlassSheen {}

                    Row {
                        id: thumbs

                        anchors.centerIn: parent
                        spacing: Tokens.spacing.small

                        Repeater {
                            model: win.popupItem?.windows ?? []

                            Thumbnail {
                                dock: win
                            }
                        }
                    }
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
                    color: Qt.alpha(Colours.palette.m3surfaceContainer, root.glassAlpha)
                    border.width: 1
                    border.color: Qt.alpha("white", 0.16)

                    GlassSheen {}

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

                        // Logo (Nix por padrão), só decorativa.
                        Item {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: root.config.logo !== ""
                            implicitWidth: 44
                            implicitHeight: 44

                            IconImage {
                                anchors.centerIn: parent
                                implicitSize: 32
                                source: Quickshell.iconPath(root.config.logo, true)
                            }
                        }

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

                        // Separador entre os apps e o canto de métricas/gato.
                        StyledRect {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: root.config.metrics.length > 0 || root.config.cat !== "off" || ClaudeState.showInDock
                            implicitWidth: 1
                            implicitHeight: 28
                            color: Qt.alpha(Colours.palette.m3onSurface, 0.15)
                        }

                        Repeater {
                            model: root.config.metrics

                            MetricChip {
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        // Claude Code aberto: o Clawd (ClaudeState) toma o lugar do gato enquanto houver sessão.
                        ClaudePet {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: ClaudeState.showInDock
                            size: 48
                            running: win.shown
                        }

                        // Bongocat do dashboard: "music" batuca com música, no ritmo; "always" sempre.
                        AnimatedImage {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: root.config.cat !== "off" && !ClaudeState.showInDock
                            height: 48
                            width: visible ? implicitWidth * height / Math.max(implicitHeight, 1) : 0
                            fillMode: AnimatedImage.PreserveAspectFit
                            asynchronous: true
                            source: Paths.absolutePath(root.config.gif || Config.paths.mediaGif)
                            playing: win.shown && (root.config.cat === "always" || (root.config.cat === "music" && (Players.active?.isPlaying ?? false)))
                            speed: root.config.cat === "music" ? (Audio.beatTracker.bpm / Config.general.mediaGifSpeedAdjustment) || 1 : 1
                        }

                        // Serviços das métricas e do ritmo: só ligados com a dock visível.
                        Loader {
                            visible: false // sem espaço na Row
                            active: win.shown && root.config.metrics.some(m => m === "cpu" || m === "cpuTemp")
                            sourceComponent: Item {
                                ServiceRef {
                                    service: Cpu
                                }
                            }
                        }
                        Loader {
                            visible: false // sem espaço na Row
                            active: win.shown && root.config.metrics.includes("memory")
                            sourceComponent: Item {
                                ServiceRef {
                                    service: Memory
                                }
                            }
                        }
                        Loader {
                            visible: false // sem espaço na Row
                            active: win.shown && root.config.metrics.some(m => m === "gpu" || m === "gpuTemp")
                            sourceComponent: Item {
                                ServiceRef {
                                    service: Gpu
                                }
                            }
                        }
                        Loader {
                            visible: false // sem espaço na Row
                            active: win.shown && root.config.metrics.includes("storage")
                            sourceComponent: Item {
                                ServiceRef {
                                    service: Storage
                                }
                            }
                        }
                        Loader {
                            visible: false // sem espaço na Row
                            active: win.shown && root.config.cat === "music"
                            sourceComponent: Item {
                                ServiceRef {
                                    service: Audio.beatTracker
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

    // Miniatura ao vivo de uma janela, com o título embaixo. Clique leva até ela.
    component Thumbnail: StyledRect {
        id: thumb

        required property var modelData
        required property var dock
        readonly property var toplevel: Hypr.toplevels.values.find(t => t.address === modelData.address) ?? null

        implicitWidth: 232
        implicitHeight: shot.height + title.implicitHeight + Tokens.padding.small * 3
        radius: Tokens.rounding.medium
        color: "transparent"

        StateLayer {
            radius: thumb.radius
            color: Colours.palette.m3onSurface
            onClicked: {
                root.focusWindow(thumb.modelData.address);
                thumb.dock.hide();
            }
        }

        Item {
            id: shot

            anchors.top: parent.top
            anchors.topMargin: Tokens.padding.small
            anchors.horizontalCenter: parent.horizontalCenter
            width: 216
            height: 136

            ScreencopyView {
                id: view

                anchors.centerIn: parent
                captureSource: thumb.dock.popupOpen ? (thumb.toplevel?.wayland ?? null) : null
                live: thumb.dock.popupOpen
                constraintSize.width: shot.width
                constraintSize.height: shot.height
            }

            // Sem quadro (janela em outro workspace que ainda não desenhou): o ícone do app.
            IconImage {
                anchors.centerIn: parent
                implicitSize: 48
                visible: !view.hasContent
                source: Icons.getAppIcon(thumb.toplevel?.lastIpcObject?.class ?? "", "application-x-executable")
            }
        }

        StyledText {
            id: title

            anchors.top: shot.bottom
            anchors.topMargin: Tokens.padding.small
            anchors.horizontalCenter: parent.horizontalCenter
            width: shot.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: thumb.toplevel?.title ?? ""
            font: Tokens.font.body.small
        }
    }

    // Uma métrica: anel de progresso com o ícone dentro e o valor ao lado. Acima de 80% o anel
    // ondula (o mesmo efeito do player do dashboard); acima de 90% fica na cor de erro.
    component MetricChip: Row {
        id: chip

        required property string modelData
        readonly property real raw: {
            switch (modelData) {
            case "cpu":
                return Cpu.percentage;
            case "cpuTemp":
                return Cpu.temperature;
            case "memory":
                return Memory.percentage;
            case "gpu":
                return Gpu.percentage;
            case "gpuTemp":
                return Gpu.temperature;
            case "storage":
                return Storage.percentage;
            }
            return NaN;
        }
        readonly property real ratio: Logic.metricRatio(modelData, raw)
        readonly property bool temp: modelData === "cpuTemp" || modelData === "gpuTemp"

        spacing: 6

        Item {
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 34
            implicitHeight: 34

            CircularProgress {
                anchors.fill: parent
                value: chip.ratio
                strokeWidth: 3
                wavy: chip.ratio > 0.8
                fgColour: chip.ratio > 0.9 ? Colours.palette.m3error : Colours.palette.m3primary
                bgColour: Colours.palette.m3secondaryContainer
            }

            MaterialIcon {
                anchors.centerIn: parent
                text: ({ cpu: "memory", cpuTemp: "thermostat", memory: "memory_alt", gpu: "developer_board", gpuTemp: "thermostat", storage: "hard_disk" })[chip.modelData] ?? ""
                color: Colours.palette.m3onSurfaceVariant
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter

            StyledText {
                text: chip.temp ? Units.formatSensorTemp(chip.raw) : Logic.formatPercent(chip.raw)
                font: Tokens.font.body.small
            }

            StyledText {
                text: ({ cpu: "CPU", cpuTemp: "CPU", memory: "RAM", gpu: "GPU", gpuTemp: "GPU", storage: "Disco" })[chip.modelData] ?? ""
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.label.small
            }
        }
    }

    // Brilho de vidro: luz suave vinda de cima, sumindo até o meio do painel.
    component GlassSheen: Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: parent.radius - 1
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.alpha("white", 0.10)
            }
            GradientStop {
                position: 0.5
                color: "transparent"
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
