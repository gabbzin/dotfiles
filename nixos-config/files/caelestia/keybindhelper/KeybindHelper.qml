// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/keybindhelper/ no build).
// Helper de atalhos (#53): painel no canto inferior direito com os atalhos do Hyprland, para
// revisar e treinar. Abre e fecha com o atalho global `caelestia:keybindHelper` (Super + H,
// kbKeybindHelper no variables.lua) ou com `caelestia shell keybindHelper toggle`.
//
// Fica aberto enquanto se usa o sistema e não rouba o teclado: só pega o foco com o mouse em
// cima (para rolar e filtrar) e devolve quando o mouse sai. Os atalhos vêm ao vivo do
// `hyprctl binds -j`, pela descrição de cada um ("Categoria: texto", create_bind no
// keybinds.lua); a lógica fica no logic.js (testada com Node).
pragma ComponentBehavior: Bound

import "logic.js" as Logic
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.components.controls
import qs.components.misc
import qs.services

Scope {
    id: root

    property bool open: false
    // Monitor em que o painel abre: o que tinha o foco no momento do atalho.
    property ShellScreen screen: Quickshell.screens[0]

    // Linhas { category, text, combos } (Logic.parseBinds) e o erro de leitura, se houve.
    property var rows: []
    property bool loadFailed: false
    readonly property var shown: Logic.filterRows(rows, search.text)

    function toggle(): void {
        if (!open)
            screen = Quickshell.screens.find(s => Hypr.monitorFor(s) === Hypr.focusedMonitor) ?? Quickshell.screens[0];
        open = !open;
    }

    // Relê os atalhos toda vez que abre: uma tecla trocada já aparece certa.
    onOpenChanged: {
        if (open) {
            binds.running = true;
        } else {
            search.text = "";
            hovered = false;
        }
    }

    Process {
        id: binds

        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.loadFailed = !Logic.isBindList(text);
                root.rows = Logic.parseBinds(text);
            }
        }
    }

    CustomShortcut {
        name: "keybindHelper"
        description: "Toggle keybind helper"
        onPressed: root.toggle()
    }

    IpcHandler {
        target: "keybindHelper"

        function toggle(): void {
            root.toggle();
        }
    }

    // Mouse em cima do painel: só aí ele pega o teclado (filtro e rolagem).
    property bool hovered: false

    StyledWindow {
        id: win

        name: "keybindhelper"
        screen: root.screen
        // Continua visível até a animação de saída terminar.
        visible: root.open || panel.opacity > 0

        anchors.bottom: true
        anchors.right: true
        // Por cima do canto, sem reservar espaço: as janelas não se espremem.
        exclusionMode: ExclusionMode.Ignore
        margins.bottom: 6
        margins.right: 6

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.open && root.hovered ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        // Tamanho fixo da superfície (animar a janela redimensiona a superfície a cada quadro);
        // quem anima é o retângulo de dentro, e só ele recebe o mouse (mask).
        implicitWidth: 440
        implicitHeight: Math.round((root.screen?.height ?? 1080) * 0.6)
        mask: Region {
            item: panel
        }

        StyledRect {
            id: panel

            readonly property int padding: Tokens.padding.large

            anchors.bottom: parent.bottom
            anchors.right: parent.right
            width: parent.width
            height: Math.min(parent.height, content.implicitHeight + padding * 2)
            clip: true

            radius: Tokens.rounding.large
            color: Colours.tPalette.m3surfaceContainer

            // Mesmo movimento do Control Center (curva do Nava), subindo do canto.
            opacity: root.open ? 1 : 0
            transform: Translate {
                y: root.open ? 0 : 12

                Behavior on y {
                    NavaAnim {}
                }
            }

            Behavior on opacity {
                NavaAnim {}
            }

            HoverHandler {
                onHoveredChanged: root.hovered = hovered
            }

            ColumnLayout {
                id: content

                anchors.fill: parent
                anchors.margins: panel.padding
                spacing: Tokens.spacing.medium

                // Cabeçalho: NixOS + Tux, título e o filtro.
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    StyledText {
                        text: "" // nf-linux-nixos
                        color: "#7EBAE4"
                        font.family: "JetBrainsMono Nerd Font Propo"
                        font.pointSize: Tokens.font.headline.medium.pointSize * 1.3
                    }

                    StyledText {
                        text: "" // nf-linux-tux
                        color: Colours.palette.m3onSurface
                        font.family: "JetBrainsMono Nerd Font Propo"
                        font.pointSize: Tokens.font.headline.medium.pointSize * 1.3
                    }

                    StyledText {
                        Layout.leftMargin: Tokens.spacing.small
                        text: "Atalhos"
                        color: Colours.palette.m3onSurface
                        font: Tokens.font.headline.builders.small.weight(Font.Medium).build()
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    IconButton {
                        icon: "close"
                        type: IconButton.Text
                        onClicked: root.open = false
                    }
                }

                SearchBar {
                    id: search

                    Layout.fillWidth: true
                    placeholderText: root.hovered ? "Filtrar atalhos" : "Passe o mouse para filtrar"
                    focus: root.hovered
                    Keys.onEscapePressed: root.open = false
                }

                // Lista vazia: falha ao ler, nenhum atalho descrito ou filtro sem resultado.
                StyledText {
                    visible: root.shown.length === 0 && !binds.running
                    Layout.fillWidth: true
                    text: root.loadFailed ? "Não foi possível ler os atalhos" : root.rows.length === 0 ? "Nenhum atalho tem descrição ainda" : "Nenhum atalho encontrado"
                    color: root.loadFailed ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
                    wrapMode: Text.WordWrap
                }

                StyledListView {
                    id: list

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: contentHeight
                    clip: true
                    spacing: 0
                    model: root.shown

                    section.property: "category"
                    section.delegate: StyledText {
                        required property string section

                        width: ListView.view?.width ?? 0
                        topPadding: Tokens.spacing.medium
                        bottomPadding: Tokens.spacing.extraSmall
                        leftPadding: Tokens.padding.small
                        text: section.toUpperCase()
                        color: Colours.palette.m3primary
                        font: Tokens.font.label.builders.small.weight(Font.Medium).build()
                    }

                    // Linha: teclas à esquerda, descrição à direita, as duas centralizadas na altura
                    // da maior (RowLayout), para uma descrição de duas linhas não invadir a de cima.
                    delegate: RowLayout {
                        id: row

                        required property var modelData
                        readonly property var shown: Logic.shownCombos(modelData.combos)

                        width: ListView.view?.width ?? 0
                        spacing: Tokens.spacing.medium

                        Flow {
                            Layout.preferredWidth: 160
                            Layout.leftMargin: Tokens.padding.small
                            Layout.topMargin: Tokens.spacing.extraSmall
                            Layout.bottomMargin: Tokens.spacing.extraSmall
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 6

                            // Sequência numerada (os 10 workspaces): "primeira … última".
                            Repeater {
                                model: row.shown.combos

                                Row {
                                    id: combo

                                    required property var modelData
                                    required property int index

                                    spacing: 3

                                    StyledText {
                                        visible: combo.index === 1 && row.shown.collapsed
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "…"
                                        color: Colours.palette.m3onSurfaceVariant
                                    }

                                    Repeater {
                                        model: combo.modelData

                                        StyledRect {
                                            id: cap

                                            required property string modelData

                                            implicitWidth: Math.max(capText.implicitWidth + 10, 22)
                                            implicitHeight: capText.implicitHeight + 4
                                            radius: Tokens.rounding.small
                                            color: Colours.tPalette.m3surfaceContainerHighest

                                            StyledText {
                                                id: capText

                                                anchors.centerIn: parent
                                                text: cap.modelData
                                                color: Colours.palette.m3onSurface
                                                font: Tokens.font.label.builders.small.weight(Font.Medium).build()
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        StyledText {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            text: row.modelData.text
                            color: Colours.palette.m3onSurface
                            wrapMode: Text.WordWrap
                            font: Tokens.font.body.small
                        }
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
}
