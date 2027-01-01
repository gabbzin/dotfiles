// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/idepicker/ no build).
// Seletor de IDE (#25): lista pequena no centro da tela para escolher qual editor abrir.
//
// Abre com o atalho global `caelestia:idePicker` (Super + I, nas duas variantes).
// Teclado: ↑/↓ (ou Tab) escolhem, Enter abre, 1–9 abrem direto, Esc fecha.
// A lista vem de ~/.config/caelestia/ide-picker.json, gerado pelo caelestia.nix:
//   [{ "name": "VS Code", "icon": "vscode", "command": ["code"] }, ...]
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.components.misc
import qs.services
import qs.utils

Scope {
    id: root

    property bool open: false
    property int current: 0
    property var entries: []
    property ShellScreen screen: Quickshell.screens[0]

    function toggle(): void {
        if (!open) {
            screen = Quickshell.screens.find(s => Hypr.monitorFor(s) === Hypr.focusedMonitor) ?? Quickshell.screens[0];
            // Se o monitor da janela sumiu (hibernação, cabo), o Quickshell a fechou e o `visible: true`
            // constante não a traz de volta: remapeia aqui.
            win.visible = true;
            current = 0;
        }
        open = !open;
    }

    function launch(index: int): void {
        const entry = entries[index];
        if (!entry)
            return;
        open = false;
        Quickshell.execDetached(entry.command);
    }

    CustomShortcut {
        name: "idePicker"
        description: "Toggle IDE picker"
        onPressed: root.toggle()
    }

    IpcHandler {
        target: "idePicker"

        function toggle(): void {
            root.toggle();
        }
    }

    FileView {
        path: `${Paths.config}/ide-picker.json`
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const list = JSON.parse(text());
                root.entries = Array.isArray(list) ? list.filter(e => e?.name && Array.isArray(e.command)) : [];
            } catch (e) {
                console.warn("ide-picker.json inválido:", e);
                root.entries = [];
            }
        }
    }

    StyledWindow {
        id: win

        name: "idepicker"
        screen: root.screen

        // A janela fica sempre mapeada (transparente e sem clique quando fechada).
        // Se ela só nascesse ao abrir, o compositor levaria alguns quadros para mostrá-la
        // e esse começo da animação se perdia: o seletor "pulava" em vez de crescer.
        visible: true
        mask: Region {
            width: root.open ? win.width : 0
            height: root.open ? win.height : 0
        }

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore

        // Sem âncoras: o layer-shell centraliza a janela na tela.
        implicitWidth: card.implicitWidth
        implicitHeight: card.implicitHeight

        HyprlandFocusGrab {
            active: root.open
            windows: [win]
            onCleared: root.open = false
        }

        StyledRect {
            id: card

            readonly property int padding: Tokens.padding.medium

            focus: true
            implicitWidth: 340
            implicitHeight: list.implicitHeight + padding * 2

            radius: Tokens.rounding.large
            color: Colours.tPalette.m3surfaceContainer

            // Abre "crescendo" um pouco, com a curva do Nava.
            opacity: root.open ? 1 : 0
            scale: root.open ? 1 : 0.96

            Behavior on opacity {
                PickerAnim {}
            }

            Behavior on scale {
                PickerAnim {}
            }

            Keys.onPressed: event => {
                const n = root.entries.length;
                if (event.key === Qt.Key_Escape) {
                    root.open = false;
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.launch(root.current);
                } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) {
                    root.current = (root.current + 1) % Math.max(n, 1);
                } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) {
                    root.current = (root.current - 1 + n) % Math.max(n, 1);
                } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                    root.launch(event.key - Qt.Key_1);
                } else {
                    return;
                }
                event.accepted = true;
            }

            // Realce único que desliza até a linha escolhida. Antes cada linha animava a
            // própria cor, e a troca piscava duas linhas ao mesmo tempo.
            StyledRect {
                id: highlight

                readonly property Item target: rows.count > 0 ? rows.itemAt(Math.min(root.current, rows.count - 1)) : null

                visible: target !== null
                x: list.x
                y: list.y + (target?.y ?? 0)
                implicitWidth: list.width
                implicitHeight: target?.height ?? 0
                radius: Tokens.rounding.medium
                color: Colours.palette.m3secondaryContainer

                // Com o card invisível (ao abrir), pula direto para a 1ª linha em vez de deslizar.
                Behavior on y {
                    enabled: card.opacity > 0

                    PickerAnim {
                        duration: 200
                    }
                }
            }

            ColumnLayout {
                id: list

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: card.padding
                spacing: Tokens.spacing.extraSmall

                StyledText {
                    visible: root.entries.length === 0
                    Layout.fillWidth: true
                    Layout.margins: Tokens.padding.small
                    text: "Nenhum editor em ide-picker.json"
                    color: Colours.palette.m3onSurfaceVariant
                }

                Repeater {
                    id: rows

                    model: root.entries

                    StyledRect {
                        id: item

                        required property var modelData
                        required property int index
                        readonly property bool selected: index === root.current

                        Layout.fillWidth: true
                        implicitHeight: 44
                        radius: Tokens.rounding.medium
                        color: "transparent"

                        StateLayer {
                            // Sem o fundo de hover: o mouse já move o realce (onEntered).
                            stateOpacity: 0
                            color: Colours.palette.m3onSurface
                            onEntered: root.current = item.index
                            onClicked: root.launch(item.index)
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Tokens.padding.small
                            anchors.rightMargin: Tokens.padding.medium
                            spacing: Tokens.spacing.medium

                            IconImage {
                                implicitSize: 26
                                source: Quickshell.iconPath(item.modelData.icon ?? "", "text-editor")
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: item.modelData.name
                                color: item.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                                elide: Text.ElideRight

                                Behavior on color {
                                    ColorAnimation {
                                        duration: 200
                                        easing.type: Easing.BezierSpline
                                        easing.bezierCurve: [0.2, 0.8, 0.2, 1, 1, 1]
                                    }
                                }
                            }

                            // Atalho numérico (só os 9 primeiros)
                            StyledText {
                                visible: item.index < 9
                                text: item.index + 1
                                color: Colours.palette.m3onSurfaceVariant
                                font: Tokens.font.mono.small
                            }
                        }
                    }
                }
            }
        }
    }

    component PickerAnim: NumberAnimation {
        duration: 220
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.2, 0.8, 0.2, 1, 1, 1]
    }
}
