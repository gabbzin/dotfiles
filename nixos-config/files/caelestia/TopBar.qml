// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/bar/ no build).
// Barra horizontal no topo, usada em todas as variantes (ver services/UiVariant.qml).
// Logo, workspaces, título da janela, Now Bar (#73, nowbar/), Clawd (Claude Code), bandeja, ícones de
// status, relógio e power.
// No Nava (UiVariant.nava): logo e app à esquerda, workspaces no centro da tela e
// bandeja, status e relógio à direita; sem o power (ele vai para o Control Center).
// Os popouts (rede, bluetooth, bateria, áudio, bandeja, janela ativa) descem da barra:
// checkPopout(x) é chamado pelo Interactions com a posição horizontal do ponteiro.
pragma ComponentBehavior: Bound

import "components"
import "components/status"
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.SystemTray
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.services
import qs.utils
import "popouts" as BarPopouts

Item {
    id: root

    required property ShellScreen screen
    required property ScreenState screenState
    required property BarPopouts.Wrapper popouts
    required property bool fullscreen

    readonly property bool nava: UiVariant.nava
    // Texto e ícones neutros; a cor primária fica só no que está ativo.
    readonly property color statusColour: Colours.palette.m3onSurface

    readonly property string windowTitle: {
        const title = Hypr.activeToplevel?.title;
        if (!title)
            return Tr.trCtx("Desktop", "shown when no window is focused");
        if (Config.bar.activeWindow.compact) {
            const parts = title.split(/\s+[\-–—]\s+/);
            if (parts.length > 1)
                return parts[parts.length - 1].trim();
        }
        return title;
    }

    // Sem modo compacto na bandeja do topo: nada a recolher.
    function closeTray(): void {
    }

    function openPopout(name: string, centerFn: var): void {
        popouts.currentName = name;
        popouts.currentCenter = Qt.binding(centerFn);
        popouts.hasCurrent = true;
    }

    // px = posição horizontal do ponteiro dentro da barra.
    function checkPopout(px: real): void {
        const mid = root.height / 2;

        // Título da janela (hover só se configurado; senão abre por clique)
        const tp = titleText.mapFromItem(root, px, mid);
        if (tp.x >= 0 && tp.x <= Math.min(titleText.implicitWidth, titleText.width)) {
            if (Config.bar.popouts.activeWindow && Config.bar.activeWindow.showOnHover)
                openPopout("activewindow", () => titleText.mapToItem(root, Math.min(titleText.implicitWidth, titleText.width) / 2, 0).x);
            return;
        }

        // Pílula de música: só abre no clique; o hover em cima dela não fecha o card.
        const np = nowPill.mapFromItem(root, px, mid);
        if (nowPill.visible && nowPill.contains(Qt.point(np.x, np.y)))
            return;

        // Bandeja do sistema
        const trp = trayRow.mapFromItem(root, px, mid);
        const trayHit = trayRow.childAt(trp.x, trp.y);
        if (trayHit && Config.bar.popouts.tray) {
            for (let i = 0; i < trayRepeater.count; i++) {
                const it = trayRepeater.itemAt(i);
                if (it === trayHit) {
                    openPopout(`traymenu${i}`, () => it.mapToItem(root, it.width / 2, 0).x);
                    return;
                }
            }
        }

        // Ícones de status
        const sp = statusRow.mapFromItem(root, px, mid);
        const icon = statusRow.childAt(sp.x, sp.y);
        if (icon && icon.name && Config.bar.popouts.statusIcons) {
            openPopout(icon.name, () => icon.mapToItem(root, icon.width / 2, 0).x);
            return;
        }

        popouts.hasCurrent = false;
    }

    Loader {
        anchors.fill: parent
        opacity: NowBarState.enabled && Players.active?.isPlaying ? 1 : 0
        active: opacity > 0

        sourceComponent: NowWaves {
            colour: nowPill.colour
            quietLeft: (Tokens.padding.large + (nowPill.visible ? nowPill.x + nowPill.width : titleText.x + titleText.width) + 48) / root.width
            quietRight: (Tokens.padding.large + trayRow.x - 48) / root.width
        }

        Behavior on opacity {
            Anim {}
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Tokens.padding.large
        anchors.rightMargin: Tokens.padding.large
        spacing: Tokens.spacing.large

        OsIcon {
            Layout.alignment: Qt.AlignVCenter
        }

        TopWorkspaces {
            visible: !root.nava // no Nava ficam centralizadas, fora do RowLayout
            Layout.alignment: Qt.AlignVCenter
            screen: root.screen
        }

        StyledText {
            id: titleText

            Layout.fillWidth: true
            // No Nava o título para antes das workspaces centralizadas (elide em vez de passar por baixo).
            Layout.maximumWidth: root.nava ? Math.min(Math.ceil(implicitWidth), Math.max(0, centerWorkspaces.x - parent.x - x - Tokens.spacing.large - (nowPill.visible ? nowPill.implicitWidth + Tokens.spacing.large : 0))) : Math.ceil(implicitWidth)
            Layout.alignment: Qt.AlignVCenter
            text: root.windowTitle
            elide: Text.ElideRight
            animate: true

            // Sem hover configurado, o clique no título abre/fecha o popout da janela ativa.
            MouseArea {
                anchors.fill: parent
                enabled: !Config.bar.activeWindow.showOnHover
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (root.popouts.hasCurrent)
                        root.popouts.hasCurrent = false;
                    else
                        root.openPopout("activewindow", () => titleText.mapToItem(root, Math.min(titleText.implicitWidth, titleText.width) / 2, 0).x);
                }
            }
        }

        NowPill {
            id: nowPill

            Layout.alignment: Qt.AlignVCenter
            visible: (Players.active?.trackTitle ?? "") !== ""

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (root.popouts.hasCurrent && root.popouts.currentName === "nowplaying")
                        root.popouts.hasCurrent = false;
                    else
                        root.openPopout("nowplaying", () => Math.round(nowPill.mapToItem(root, nowPill.width / 2, 0).x));
                }
            }
        }

        // No Nava o título tem largura máxima; o espaço que sobra empurra o resto para a direita.
        Item {
            Layout.fillWidth: true
        }

        // Clawd reagindo ao Claude Code (services/ClaudeState.qml), nas duas variantes. Liga e desliga
        // no Control Center; ligado e sem sessão aberta, ele dorme aqui.
        // Altura da barra inteira: os GIFs já trazem folga em cima (balão de "!", chapéu de festa).
        ClaudePet {
            Layout.alignment: Qt.AlignVCenter
            visible: ClaudeState.showInBar
            size: root.height
            source: ClaudeState.barGif
        }

        // Bandeja do sistema
        Row {
            id: trayRow

            Layout.alignment: Qt.AlignVCenter
            spacing: Tokens.spacing.small

            Repeater {
                id: trayRepeater

                model: ScriptModel {
                    values: SystemTray.items.values.filter(i => i.status !== Status.Passive && !GlobalConfig.bar.tray.hiddenIcons.includes(i.id))
                }

                TrayItem {}
            }
        }

        // Ícones de status (mesma lista configurável do Config.bar.statusIcons)
        BarPill {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: statusRow.implicitWidth + Tokens.padding.medium * 2

            RowLayout {
                id: statusRow

                anchors.centerIn: parent
                spacing: Tokens.spacing.medium

                Repeater {
                    model: ScriptModel {
                        values: root.Config.bar.statusIcons.values.filter(e => e.enabled)
                    }

                    DelegateChooser {
                        role: "id"

                        DelegateChoice {
                            roleValue: "audio"
                            delegate: EntryWrapper {
                                MaterialIcon {
                                    animate: true
                                    text: Icons.getVolumeIcon(Audio.volume, Audio.muted)
                                    color: root.statusColour
                                    fontStyle: Tokens.font.icon.medium
                                    fill: 1
                                }
                            }
                        }
                        DelegateChoice {
                            roleValue: "microphone"
                            delegate: EntryWrapper {
                                name: "audio" // o microfone abre o popout de áudio

                                MaterialIcon {
                                    animate: true
                                    text: Icons.getMicVolumeIcon(Audio.sourceVolume, Audio.sourceMuted)
                                    color: root.statusColour
                                    fontStyle: Tokens.font.icon.medium
                                    fill: 1
                                }
                            }
                        }
                        DelegateChoice {
                            roleValue: "kbLayout"
                            delegate: EntryWrapper {
                                StyledText {
                                    animate: true
                                    text: Hypr.kbLayout
                                    color: root.statusColour
                                    font: Tokens.font.mono.medium
                                }
                            }
                        }
                        DelegateChoice {
                            roleValue: "idleInhibitor"
                            delegate: EntryWrapper {
                                KeepAwakeStatus {
                                    colour: root.statusColour
                                }
                            }
                        }
                        DelegateChoice {
                            roleValue: "network"
                            delegate: EntryWrapper {
                                MaterialIcon {
                                    animate: true
                                    text: Nmcli.activeEthernet ? "cable" : Nmcli.active ? Icons.getNetworkIcon(Nmcli.active.strength ?? 0) : "wifi_off"
                                    color: root.statusColour
                                }
                            }
                        }
                        DelegateChoice {
                            roleValue: "bluetooth"
                            delegate: EntryWrapper {
                                MaterialIcon {
                                    animate: true
                                    text: {
                                        if (!Bluetooth.defaultAdapter?.enabled) // qmllint disable unresolved-type
                                            return "bluetooth_disabled";
                                        if (Bluetooth.devices.values.some(d => d.connected)) // qmllint disable unresolved-type
                                            return "bluetooth_connected";
                                        return "bluetooth";
                                    }
                                    color: root.statusColour
                                }
                            }
                        }
                        DelegateChoice {
                            roleValue: "battery"
                            delegate: EntryWrapper {
                                BatteryStatus {
                                    colour: root.statusColour
                                }
                            }
                        }
                    }
                }
            }
        }

        // Relógio horizontal: "sex 31  22:41", com a hora em destaque.
        Row {
            Layout.alignment: Qt.AlignVCenter
            spacing: Tokens.spacing.small

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                visible: Config.bar.clock.showDate
                text: Time.format("ddd d")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.builders.small.scale(1.1).build()
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: Time.hourStr + ":" + Time.minuteStr + (Config.bar.clock.showSeconds ? ":" + Time.format("ss") : "")
                font: Tokens.font.body.builders.small.scale(1.1).weight(Font.DemiBold).build()
            }
        }

        Power {
            visible: !root.nava
            Layout.alignment: Qt.AlignVCenter
            screenState: root.screenState
        }
    }

    // Workspaces no centro exato da barra (só no Nava). Ficam fora do RowLayout porque
    // o centro do layout depende da largura dos itens dos lados.
    TopWorkspaces {
        id: centerWorkspaces

        visible: root.nava
        anchors.centerIn: parent
        screen: root.screen
    }

    // Envolve cada ícone de status com o nome do popout correspondente (igual ao StatusIcons.qml).
    component EntryWrapper: Item {
        required property var modelData
        default property Item item
        property string name: modelData.id.toLowerCase()

        Layout.alignment: Qt.AlignVCenter
        implicitWidth: item?.implicitWidth ?? 0
        implicitHeight: item?.implicitHeight ?? 0

        children: item
    }
}
