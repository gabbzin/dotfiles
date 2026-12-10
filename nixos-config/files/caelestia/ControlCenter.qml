// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/controlcenter/ no build).
// Control Center (#10): painel de vidro que desce da barra, no canto direito. Nasceu no Nava e
// vale nas duas variantes (o movimento usa a curva do Nava nas duas).
//
// Abre e fecha com o atalho global `caelestia:controlCenter` (Super + C, kbControlCenter
// no variables.lua) ou com `caelestia shell controlCenter toggle`. Fecha com Esc e com
// clique fora. As listas de Wi-Fi e Bluetooth são os próprios popouts da barra
// (BarPopouts.Network/Bluetooth), com um PopoutState só deste painel.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Wayland
import Caelestia.Config
import Caelestia.State
import qs.components
import qs.components.containers
import qs.components.controls
import qs.components.misc
import qs.services
import qs.utils
import qs.modules.nexus
import qs.modules.bar.popouts as BarPopouts

Scope {
    id: root

    property bool open: false
    readonly property bool hasMusic: (Players.active?.trackTitle ?? "") !== ""
    // Monitor em que o painel abre: o que tinha o foco no momento do atalho.
    property ShellScreen screen: Quickshell.screens[0]

    function toggle(): void {
        if (!open)
            screen = Quickshell.screens.find(s => Hypr.monitorFor(s) === Hypr.focusedMonitor) ?? Quickshell.screens[0];
        open = !open;
    }

    function close(): void {
        open = false;
    }

    // Última lista aberta. Continua carregada enquanto a página faz o fade de saída
    // (senão o conteúdo some antes da animação); é limpa quando a janela some.
    property string lastPage: ""

    // Ao fechar, volta sempre para a tela principal do painel. Ao abrir, relê o limite de carga
    // o layout (pode ter mudado pelo `layout-mode` no terminal) e a luz noturna (o horário pode
    // ter virado com o painel fechado).
    onOpenChanged: {
        if (!open) {
            pages.currentName = "";
        } else {
            refreshCharge();
            layoutStatus.running = true;
            refreshNightLight();
        }
    }

    // Carga completa (#38): o script `battery-full-charge` (modules/system/hardware.nix) grava o
    // limite de carga. "on" = até 100%; "off" = limite do Nix; "" = sem bateria ou sem o script
    // (o tile some). Ao tirar da tomada, o udev volta para "off" sozinho.
    property string fullCharge: ""
    property string chargeEnd: ""

    function refreshCharge(): void {
        chargeStatus.running = true;
    }

    Component.onCompleted: {
        refreshCharge();
        layoutStatus.running = true;
        refreshNightLight();
    }

    function toggleFullCharge(): void {
        chargeSet.command = ["battery-full-charge", fullCharge === "on" ? "off" : "on"];
        chargeSet.running = true;
    }

    Process {
        id: chargeStatus

        command: ["battery-full-charge", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.trim().match(/^(on|off) (\d+)$/);
                root.fullCharge = m ? m[1] : "";
                root.chargeEnd = m ? m[2] : "";
            }
        }
    }

    Process {
        id: chargeSet

        onExited: root.refreshCharge()
    }

    // A volta automática acontece no udev junto com a troca de fonte; relê um pouco depois.
    Timer {
        id: chargeRecheck

        interval: 1000
        onTriggered: root.refreshCharge()
    }

    // Layout das janelas (#15): o script `layout-mode` (home/gab/hyprland.nix) troca entre o
    // scrolling (colunas) e o dwindle e guarda a escolha. "" = sem o script (o tile some).
    property string windowLayout: ""

    Process {
        id: layoutStatus

        command: ["layout-mode", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim();
                root.windowLayout = (l === "scrolling" || l === "dwindle") ? l : "";
            }
        }
    }

    Process {
        id: layoutSet

        command: ["layout-mode", "toggle"]
        onExited: layoutStatus.running = true
    }

    // Luz noturna (#31): o script `night-light` (home/gab/night-light.nix) fala com o hyprsunset.
    // "on" = ligada até `nightLightNext`; "off" = liga em `nightLightNext`; "" = sem hyprsunset
    // (o tile some). O toggle manual vale até o próximo horário do perfil.
    property string nightLight: ""
    property string nightLightNext: ""

    function refreshNightLight(): void {
        nightLightStatus.running = true;
    }

    function toggleNightLight(): void {
        nightLightSet.command = ["night-light", nightLight === "on" ? "off" : "on"];
        nightLightSet.running = true;
    }

    Process {
        id: nightLightStatus

        command: ["night-light", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.trim().match(/^(on|off) (\d{2}:\d{2})$/);
                root.nightLight = m ? m[1] : "";
                root.nightLightNext = m ? m[2] : "";
            }
        }
    }

    Process {
        id: nightLightSet

        onExited: root.refreshNightLight()
    }

    Connections {
        target: UPower

        function onOnBatteryChanged(): void {
            chargeRecheck.restart();
        }
    }

    CustomShortcut {
        name: "controlCenter"
        description: "Toggle control center"
        onPressed: root.toggle()
    }

    IpcHandler {
        target: "controlCenter"

        function toggle(): void {
            root.toggle();
        }
    }

    // Página atual: "" (principal), "network", "wirelesspassword" ou "bluetooth".
    // Os nomes são os mesmos que os popouts da barra usam no currentName.
    BarPopouts.PopoutState {
        id: pages
    }

    Connections {
        target: pages

        function onCurrentNameChanged(): void {
            if (pages.currentName !== "")
                root.lastPage = pages.currentName;
        }

        // "Abrir configurações" no popout de Bluetooth: troca o painel pelo Nexus.
        function onDetachRequested(mode: string): void {
            root.close();
            WindowFactory.create();
        }
    }

    StyledWindow {
        id: win

        name: "controlcenter"
        screen: root.screen
        // Continua visível até a animação de saída terminar.
        visible: root.open || panel.opacity > 0

        anchors.top: true
        anchors.right: true
        // Respeita a zona da barra: o painel nasce logo abaixo dela.
        exclusionMode: ExclusionMode.Normal
        margins.top: 6
        margins.right: 6

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        // Altura fixa: animar o tamanho da janela redimensiona a superfície Wayland a cada
        // quadro (era isso que travava). A janela fica transparente e só o painel recebe
        // clique (mask); quem anima é o retângulo de dentro.
        implicitWidth: panel.implicitWidth
        implicitHeight: Math.round((root.screen?.height ?? 1080) * 0.8)
        mask: Region {
            item: panel
        }

        onVisibleChanged: {
            if (!visible)
                root.lastPage = "";
        }

        HyprlandFocusGrab {
            active: root.open
            windows: [win]
            onCleared: root.close()
        }

        StyledRect {
            id: panel

            readonly property int padding: Tokens.padding.large

            anchors.top: parent.top
            anchors.right: parent.right
            focus: true
            implicitWidth: Tokens.sizes.bar.networkWidth + padding * 2
            implicitHeight: (pages.currentName === "" ? main.implicitHeight : sub.implicitHeight) + padding * 2
            clip: true

            radius: Tokens.rounding.large
            color: Colours.tPalette.m3surfaceContainer

            // Movimento calmo do Nava: desce e aparece com a curva `nava` (0.2, 0.8, 0.2, 1).
            opacity: root.open ? 1 : 0
            transform: Translate {
                y: root.open ? 0 : -12

                Behavior on y {
                    NavaAnim {}
                }
            }

            Behavior on opacity {
                NavaAnim {}
            }

            Behavior on implicitHeight {
                NavaAnim {}
            }

            // Esc numa lista volta para a tela principal; na principal, fecha.
            Keys.onEscapePressed: {
                if (pages.currentName === "")
                    root.close();
                else
                    pages.currentName = "";
            }

            // ---- Tela principal ----
            ColumnLayout {
                id: main

                // Troca de página com fade, junto com a animação de altura do painel.
                opacity: pages.currentName === "" ? 1 : 0
                visible: opacity > 0
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: panel.padding
                spacing: Tokens.spacing.medium

                Behavior on opacity {
                    NavaAnim {
                        duration: 200
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    rowSpacing: Tokens.spacing.small
                    columnSpacing: Tokens.spacing.small

                    Tile {
                        icon: Nmcli.wifiEnabled ? "wifi" : "wifi_off"
                        label: "Wi-Fi"
                        detail: !Nmcli.wifiEnabled ? "Desligado" : (Nmcli.active?.ssid ?? "Desconectado")
                        checked: Nmcli.wifiEnabled
                        expandable: true
                        onToggled: Nmcli.toggleWifi()
                        onExpanded: pages.currentName = "network"
                    }

                    Tile {
                        readonly property var connected: Bluetooth.devices.values.find(d => d.connected) ?? null // qmllint disable unresolved-type

                        icon: !checked ? "bluetooth_disabled" : connected ? "bluetooth_connected" : "bluetooth"
                        label: "Bluetooth"
                        detail: !checked ? "Desligado" : (connected?.name ?? "Ligado")
                        checked: Bluetooth.defaultAdapter?.enabled ?? false // qmllint disable unresolved-type
                        expandable: true
                        onToggled: {
                            const adapter = Bluetooth.defaultAdapter; // qmllint disable unresolved-type
                            if (adapter)
                                adapter.enabled = !adapter.enabled;
                        }
                        onExpanded: pages.currentName = "bluetooth"
                    }

                    Tile {
                        icon: "notifications_off"
                        label: "Não perturbe"
                        detail: checked ? "Ligado" : "Desligado"
                        checked: PersistentState.doNotDisturb
                        onToggled: PersistentState.doNotDisturb = !PersistentState.doNotDisturb
                    }

                    Tile {
                        visible: root.fullCharge !== "" && UPower.displayDevice.isLaptopBattery
                        icon: "battery_charging_full"
                        label: "Carga completa"
                        detail: checked ? "Até 100%" : `Limite em ${root.chargeEnd}%`
                        checked: root.fullCharge === "on"
                        onToggled: root.toggleFullCharge()
                    }

                    Tile {
                        visible: root.nightLight !== ""
                        icon: "nightlight"
                        label: "Luz noturna"
                        detail: checked ? `Até ${root.nightLightNext}` : `Liga às ${root.nightLightNext}`
                        checked: root.nightLight === "on"
                        onToggled: root.toggleNightLight()
                    }

                    // Clawd na barra do topo (services/ClaudeState.qml): a escolha fica salva.
                    Tile {
                        icon: "smart_toy"
                        label: "Clawd na barra"
                        detail: !checked ? "Escondido" : ClaudeState.state === "off" ? "Dormindo" : "Com o Claude"
                        checked: ClaudeState.barEnabled
                        onToggled: ClaudeState.setBarEnabled(!checked)
                    }

                    Tile {
                        visible: root.hasMusic
                        icon: "graphic_eq"
                        label: "Ondas"
                        detail: checked ? "Na barra" : "Desligadas"
                        checked: NowBarState.enabled
                        onToggled: NowBarState.setEnabled(!checked)
                    }

                    Tile {
                        visible: root.windowLayout !== ""
                        icon: "view_column"
                        label: "Colunas"
                        detail: checked ? "Scrolling" : "Lado a lado"
                        checked: root.windowLayout === "scrolling"
                        onToggled: layoutSet.running = true
                    }
                }

                // Tamanho das ondas: só com música (tocando ou pausada) e as ondas ligadas.
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small
                    visible: root.hasMusic && NowBarState.enabled

                    Repeater {
                        model: [["soft", "Suave"], ["medium", "Média"], ["strong", "Forte"]]

                        StyledRect {
                            id: option

                            required property var modelData
                            readonly property bool selected: NowBarState.level === modelData[0]

                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            implicitHeight: 36
                            radius: Tokens.rounding.full
                            color: selected ? Colours.palette.m3primary : Colours.tPalette.m3surfaceContainer

                            StyledText {
                                anchors.centerIn: parent
                                text: option.modelData[1]
                                color: option.selected ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NowBarState.setLevel(option.modelData[0])
                            }
                        }
                    }
                }

                // Volume: o ícone liga e desliga o mudo.
                SliderRow {
                    icon: Icons.getVolumeIcon(Audio.volume, Audio.muted)
                    value: Audio.volume
                    onIconClicked: {
                        const audio = Audio.sink?.audio;
                        if (audio)
                            audio.muted = !audio.muted;
                    }
                    onMoved: v => Audio.setVolume(v)
                }

                // Brilho do monitor em que o painel abriu (some se o monitor não tiver controle).
                SliderRow {
                    readonly property var monitor: Brightness.getMonitorForScreen(root.screen)

                    visible: !!monitor
                    icon: `brightness_${Math.round(value * 6) + 1}`
                    value: monitor?.brightness ?? 0
                    onMoved: v => monitor?.setBrightness(v)
                }

                // Sessão: bloquear, configurações (Nexus) e o menu de desligar, que saiu da barra.
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: Tokens.spacing.small
                    spacing: Tokens.spacing.small

                    Item {
                        Layout.fillWidth: true
                    }

                    ActionButton {
                        icon: "lock"
                        onClicked: {
                            root.close();
                            Hypr.dispatch(Hypr.usingLua ? `hl.dsp.global("caelestia:lock")` : "global caelestia:lock");
                        }
                    }

                    ActionButton {
                        icon: "settings"
                        onClicked: {
                            root.close();
                            WindowFactory.create();
                        }
                    }

                    ActionButton {
                        icon: "power_settings_new"
                        onClicked: {
                            root.close();
                            const s = ShellState.forScreen(root.screen);
                            if (s)
                                s.session = true;
                        }
                    }
                }
            }

            // ---- Listas (Wi-Fi, senha do Wi-Fi, Bluetooth) ----
            ColumnLayout {
                id: sub

                opacity: pages.currentName !== "" ? 1 : 0
                visible: opacity > 0
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: panel.padding
                spacing: Tokens.spacing.small

                Behavior on opacity {
                    NavaAnim {
                        duration: 200
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    IconButton {
                        icon: "arrow_back"
                        type: IconButton.Text
                        onClicked: pages.currentName = ""
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: root.lastPage === "bluetooth" ? "Bluetooth" : "Wi-Fi"
                        font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
                    }
                }

                // A lista de redes fica carregada também na tela de senha: é ela que guarda
                // a rede escolhida (passwordNetwork).
                Loader {
                    id: networkList

                    // Assíncrono: montar a lista de redes no mesmo quadro do clique travava a animação.
                    asynchronous: true
                    active: root.lastPage === "network" || root.lastPage === "wirelesspassword"
                    visible: root.lastPage === "network"
                    Layout.fillWidth: true

                    sourceComponent: BarPopouts.Network {
                        popouts: pages
                        view: Nmcli.activeEthernet ? "ethernet" : "wireless"
                    }
                }

                Loader {
                    asynchronous: true
                    active: root.lastPage === "wirelesspassword"
                    Layout.fillWidth: true

                    sourceComponent: BarPopouts.WirelessPassword {
                        popouts: pages
                        network: (networkList.item as BarPopouts.Network)?.passwordNetwork ?? null
                    }
                }

                Loader {
                    asynchronous: true
                    active: root.lastPage === "bluetooth"
                    Layout.fillWidth: true

                    sourceComponent: BarPopouts.Bluetooth {
                        popouts: pages
                    }
                }
            }
        }
    }

    component NavaAnim: NumberAnimation {
        duration: 280
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.2, 0.8, 0.2, 1, 1, 1]
    }

    // Bloco de toggle: clique liga e desliga; a seta (se houver) abre a lista.
    component Tile: StyledRect {
        id: tile

        required property string icon
        required property string label
        property string detail
        property bool checked
        property bool expandable

        signal toggled
        signal expanded

        readonly property color onColour: checked ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface

        Layout.fillWidth: true
        implicitHeight: 56
        radius: Tokens.rounding.medium
        color: checked ? Colours.palette.m3primary : Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)

        Behavior on color {
            CAnim {}
        }

        StateLayer {
            color: tile.onColour
            onClicked: tile.toggled()
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Tokens.padding.medium
            anchors.rightMargin: Tokens.padding.small
            spacing: Tokens.spacing.small

            MaterialIcon {
                text: tile.icon
                color: tile.onColour
                fill: tile.checked ? 1 : 0
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    text: tile.label
                    color: tile.onColour
                    font: Tokens.font.body.builders.small.weight(Font.Medium).build()
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    text: tile.detail
                    color: tile.onColour
                    opacity: 0.75
                    font: Tokens.font.body.small
                    elide: Text.ElideRight
                }
            }

            IconButton {
                visible: tile.expandable
                icon: "chevron_right"
                type: IconButton.Text
                inactiveOnColour: tile.onColour
                onClicked: tile.expanded()
            }
        }
    }

    // Linha com ícone (clicável) e slider de 0 a 1.
    component SliderRow: RowLayout {
        id: row

        required property string icon
        property real value

        signal iconClicked
        signal moved(v: real)

        Layout.fillWidth: true
        spacing: Tokens.spacing.medium

        IconButton {
            icon: row.icon
            type: IconButton.Text
            onClicked: row.iconClicked()
        }

        StyledSlider {
            Layout.fillWidth: true
            implicitHeight: 24
            value: row.value
            onInteraction: v => row.moved(v)
        }
    }

    component ActionButton: IconButton {
        type: IconButton.Tonal
        isRound: true
    }
}
