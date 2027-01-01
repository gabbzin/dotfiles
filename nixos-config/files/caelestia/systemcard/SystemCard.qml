// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/systemcard/ no build).
// Card do sistema: um "fastfetch" de vidro no centro da tela, com o axolote do NixOS.
//
// Abre com o atalho global `caelestia:systemCard` (Super + Y, nas duas variantes) ou por IPC
// (`caelestia-shell ipc call systemCard toggle`). Esc e clique fora fecham. Clicar no axolote
// alterna com ~/gifs/axolotl.gif, se existir.
//
// Dados lentos (versões, geração, pacotes, disco) vêm do script system-card-info: o card abre com o último
// resultado e atualiza quando ele termina. O resto vem dos serviços do shell, que só medem com o card
// aberto. As listas de Agentes e Dev estão em ~/.config/caelestia/system-card.json, que é um link para
// o itens.json do repo: o botão de editar abre no Neovim, e salvar já atualiza o card.
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Wayland
import Caelestia
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.components.containers
import qs.components.controls
import qs.components.misc
import qs.services
import qs.utils
import "logic.js" as Logic

Scope {
    id: root

    property bool open: false
    property ShellScreen screen: Quickshell.screens[0]

    property var config: ({ agentes: [], dev: [] })
    // Com a lista quebrada, o script não acharia nenhum comando e os ícones sumiriam.
    property bool configBroken
    property var info: Logic.parseInfo("")
    property var prefs: Logic.parseState("")
    property var mood: Logic.initialMood()
    property real uptime: NaN

    readonly property string configPath: `${Paths.config}/system-card.json`
    readonly property string gifPath: `${Paths.home}/gifs/axolotl.gif`
    readonly property var os: Logic.parseOsRelease(osRelease.text())
    readonly property bool hasGpu: Gpu.type !== GpuType.None && !Gpu.detecting

    // Fora do `card`, para os ícones não serem recriados quando só um texto muda.
    readonly property var agentes: Logic.visibleItems(config.agentes, info)
    readonly property var dev: Logic.visibleItems(config.dev, info)
    readonly property var card: ({
            version: os.version,
            codename: os.codename,
            generation: info.generation === null ? "" : `geração ${info.generation}`,
            dotfiles: Logic.dotfilesLabel(info.dotfiles),
            agentes: agentes,
            dev: dev,
            uptime: Logic.formatUptime(uptime),
            battery: UPower.displayDevice.isLaptopBattery ? `${Math.round(UPower.displayDevice.percentage * 100)}%` : "",
            packages: Logic.formatCount(info.packages),
            disk: Logic.formatDisk(info.disk)
        })

    function toggle(): void {
        if (!open) {
            screen = Quickshell.screens.find(s => Hypr.monitorFor(s) === Hypr.focusedMonitor) ?? Quickshell.screens[0];
            // Se o monitor da janela sumiu (hibernação, cabo), o Quickshell a fechou e o `visible: true`
            // constante não a traz de volta: remapeia aqui.
            win.visible = true;
            mood = Logic.initialMood();
            // O saveItem não avisa se a janela sumir no meio da cópia.
            surface.capturing = false;
            // Se ainda estiver rodando da última vez, aproveita o resultado.
            if (!configBroken)
                collector.running = true;
        }
        open = !open;
    }

    function setConfig(text: string): void {
        const next = Logic.parseConfig(text);
        configBroken = !next;
        if (!next) {
            notify("Lista do card do sistema com erro: confira as vírgulas e as aspas", "dialog-error");
            return;
        }
        config = next;
        // Item novo pode ter um comando que ainda não foi consultado.
        if (open)
            collector.running = true;
    }

    // Fecha antes, para a janela do editor receber o foco. Abre o arquivo do repo, e não o link.
    function edit(): void {
        open = false;
        Quickshell.execDetached(["sh", "-c", 'exec kitty nvim "$(readlink -f "$1")"', "sh", configPath]);
    }

    function setInfo(text: string): void {
        // Script que falhou não apaga o que já está na tela.
        if (!text.trim())
            return;
        const next = Logic.parseInfo(text);
        if (JSON.stringify(next) !== JSON.stringify(info))
            info = next;
    }

    function setPrefs(change: var): void {
        prefs = Object.assign({}, prefs, change);
        stateFile.setText(JSON.stringify(prefs));
    }

    function togglePet(): void {
        if (prefs.pet === "gif")
            setPrefs({ pet: "axolote" });
        else
            gifCheck.running = true;
    }

    function notify(summary: string, icon: string): void {
        Quickshell.execDetached(["notify-send", "-a", "caelestia-cli", "-i", icon, summary]);
    }

    function copy(): void {
        const file = `${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/caelestia-system-card.png`;
        const failed = "Não foi possível copiar o card";
        surface.capturing = true;
        CUtils.saveItem(surface, `file://${file}`, () => {
            surface.capturing = false;
            Quickshell.execDetached(["sh", "-c", 'if wl-copy --type image/png < "$1"; then notify-send -a caelestia-cli -i "$1" "Card copiado"; else notify-send -a caelestia-cli -i dialog-error "$2"; fi', "sh", file, failed]);
        }, () => {
            surface.capturing = false;
            notify(failed, "dialog-error");
        });
    }

    CustomShortcut {
        name: "systemCard"
        description: "Toggle system card"
        onPressed: root.toggle()
    }

    IpcHandler {
        target: "systemCard"

        function toggle(): void {
            root.toggle();
        }
    }

    FileView {
        id: configFile

        path: root.configPath
        watchChanges: true
        printErrors: false
        // O editor salva em mais de um passo: espera terminar para não ler o arquivo pela metade.
        onFileChanged: configDelay.restart()
        onLoaded: root.setConfig(text())
    }

    Timer {
        id: configDelay

        interval: 200
        onTriggered: configFile.reload()
    }

    FileView {
        id: stateFile

        path: `${Paths.state}/system-card.json`
        printErrors: false
        onLoaded: root.prefs = Logic.parseState(text())
    }

    // Último resultado do script, para a primeira abertura.
    FileView {
        path: `${Paths.cache}/system-card.json`
        printErrors: false
        onLoaded: root.setInfo(text())
    }

    FileView {
        id: osRelease

        path: "/etc/os-release"
        blockLoading: true
        printErrors: false
    }

    Process {
        id: collector

        command: ["system-card-info", root.configPath]
        stdout: StdioCollector {
            onStreamFinished: root.setInfo(text)
        }
    }

    Process {
        id: gifCheck

        command: ["test", "-f", root.gifPath]
        onExited: code => {
            if (code === 0)
                root.setPrefs({ pet: "gif" });
        }
    }

    // Só com o card aberto: medições, humor e tempo ligado.
    Loader {
        active: root.open
        sourceComponent: Item {
            ServiceRef {
                service: Cpu
            }

            ServiceRef {
                service: Memory
            }

            ServiceRef {
                service: Gpu
            }

            Timer {
                running: true
                repeat: true
                interval: 1000
                onTriggered: root.mood = Logic.nextMood(root.mood, Cpu.percentage * 100, Date.now())
            }

            FileView {
                id: uptimeFile

                path: "/proc/uptime"
                printErrors: false
                onLoaded: root.uptime = parseFloat(text())
            }

            Timer {
                running: true
                repeat: true
                interval: 60000
                onTriggered: uptimeFile.reload()
            }
        }
    }

    StyledWindow {
        id: win

        name: "systemcard"
        screen: root.screen

        // Sempre mapeada (transparente e sem clique quando fechada) e de tamanho fixo, com folga para
        // os dois layouts: nascer ou mudar de tamanho ao abrir comeria o começo da animação.
        visible: true
        mask: Region {
            x: surface.x
            y: surface.y
            width: root.open ? surface.width : 0
            height: root.open ? surface.height : 0
        }

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore

        // Sem âncoras: o layer-shell centraliza a janela na tela.
        implicitWidth: 832
        implicitHeight: Math.max(680, surface.height + 32)

        HyprlandFocusGrab {
            active: root.open
            windows: [win]
            onCleared: root.open = false
        }

        StyledRect {
            id: surface

            // Troca de layout: some, troca e volta.
            property bool swapping
            property bool capturing

            anchors.centerIn: parent
            focus: true
            implicitWidth: layout.item?.implicitWidth ?? 640
            implicitHeight: layout.item?.implicitHeight ?? 600
            radius: Tokens.rounding.extraLarge
            color: Colours.tPalette.m3surfaceContainer

            opacity: root.open && !swapping ? 1 : 0
            scale: root.open ? 1 : 0.96

            Behavior on opacity {
                NavaAnim {}
            }

            Behavior on scale {
                NavaAnim {}
            }

            Keys.onEscapePressed: root.open = false

            // Fundo sem transparência, só na imagem copiada.
            Rectangle {
                anchors.fill: parent
                visible: surface.capturing
                radius: surface.radius
                color: Colours.palette.m3surfaceContainer
            }

            Loader {
                id: layout

                active: root.open || surface.opacity > 0
                sourceComponent: root.prefs.layout === "vitrine" ? vitrine : aquario
            }

            Component {
                id: aquario

                Aquario {
                    radius: surface.radius
                    card: root.card
                    cpu: Cpu.percentage
                    memory: Memory.percentage
                    mood: root.mood.mood
                    gif: root.prefs.pet === "gif" ? root.gifPath : ""
                    running: root.open
                    onPetClicked: root.togglePet()
                }
            }

            Component {
                id: vitrine

                Vitrine {
                    card: root.card
                    cpu: Cpu.percentage
                    memory: Memory.percentage
                    gpu: root.hasGpu ? Gpu.percentage : -1
                    mood: root.mood.mood
                    gif: root.prefs.pet === "gif" ? root.gifPath : ""
                    running: root.open
                    onPetClicked: root.togglePet()
                }
            }

            Row {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 14
                visible: !surface.capturing
                spacing: 2

                CornerButton {
                    icon: "swap_horiz"
                    onClicked: surface.swapping = true
                }

                CornerButton {
                    icon: "edit"
                    onClicked: root.edit()
                }

                CornerButton {
                    icon: "content_copy"
                    onClicked: root.copy()
                }

                CornerButton {
                    icon: "close"
                    onClicked: root.open = false
                }
            }

            Timer {
                running: surface.swapping
                interval: 170
                onTriggered: {
                    root.setPrefs({ layout: root.prefs.layout === "vitrine" ? "aquario" : "vitrine" });
                    surface.swapping = false;
                }
            }
        }
    }

    component CornerButton: IconButton {
        type: IconButton.Text
        padding: Tokens.padding.small
        isRound: true
        // Na água, branco em qualquer tema.
        inactiveOnColour: root.prefs.layout === "vitrine" ? Colours.palette.m3onSurfaceVariant : "white"
    }

    component NavaAnim: NumberAnimation {
        duration: 280
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.2, 0.8, 0.2, 1, 1, 1]
    }
}
