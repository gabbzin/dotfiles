// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/commandbar/ no build).
// Command Bar (#11): barra de comando no centro da tela, nas duas variantes.
//
// Abre e fecha com o atalho global `caelestia:commandBar` (Super + Space, ver variables.lua) ou
// com `caelestia shell commandBar toggle`. Num campo só acha apps, janelas abertas e arquivos
// (índice do localsearch, #14). Com o prefixo das ações (">") lista as ações do Caelestia e a
// calculadora (">calc 2+2"). A lógica que não depende de QML fica no logic.js (testado com Node).
//
// Teclado: ↑/↓ (ou Tab/Shift+Tab) escolhem, Enter abre, Ctrl+Enter mostra o arquivo na pasta,
// Esc fecha.
pragma ComponentBehavior: Bound

import "logic.js" as Logic
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Caelestia
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.components.containers
import qs.components.controls
import qs.components.misc
import qs.services
import qs.utils
import qs.modules.launcher.services

Scope {
    id: root

    property bool open: false
    property ShellScreen screen: Quickshell.screens[0]

    // Página atual: "" (resultados) ou "openwith" (o "Abrir com" de `target`).
    property string page: ""
    // Item de arquivo do "Abrir com": { path, name, mime, isDir }.
    property var target: null

    // Linha selecionada na lista de resultados.
    property int current: 0
    // Resultados de arquivo do último termo consultado.
    property var files: []

    readonly property string text: search.text
    readonly property string prefix: GlobalConfig.launcher.actionPrefix
    readonly property bool calcMode: text.startsWith(`${prefix}calc `)
    readonly property bool actionMode: text.startsWith(prefix)

    readonly property var windowList: Hypr.toplevels.values.map(t => ({
                address: t.address,
                title: t.title ?? "",
                cls: t.lastIpcObject?.class ?? "",
                ws: t.workspace?.name ?? ""
            }))

    readonly property var rows: {
        if (calcMode)
            return [{ section: "Calculadora", kind: "calc", item: null }];
        if (actionMode)
            return Actions.query(text)
                .filter(a => !(a.command[0] === "autocomplete" && a.command[1] !== "calc"))
                .map(a => ({ section: "Ações", kind: "action", item: a }));
        const hasText = text.trim() !== "";
        return Logic.assembleResults(text, hasText ? Apps.search(text) : [], Logic.matchWindows(windowList, text, hasText ? 5 : 10), files);
    }

    onRowsChanged: current = 0

    function toggle(): void {
        if (!open)
            screen = Quickshell.screens.find(s => Hypr.monitorFor(s) === Hypr.focusedMonitor) ?? Quickshell.screens[0];
        open = !open;
    }

    function close(): void {
        open = false;
    }

    onOpenChanged: {
        if (open) {
            Qt.callLater(() => search.forceActiveFocus());
        } else {
            search.text = "";
            page = "";
            target = null;
            files = [];
            fileTimer.stop();
        }
    }

    // Arquivo ou pasta escolhido nos resultados. A Task 4 troca isto pelo "Abrir com".
    function openFile(item: var): void {
        Quickshell.execDetached(["gio", "open", item.path]);
        close();
    }

    function revealFile(item: var): void {
        Quickshell.execDetached(["nautilus", "--select", item.path]);
        close();
    }

    function runAction(action: var): void {
        const command = action.command;
        if (command.length === 0)
            return;
        if (command[0] === "autocomplete" && command.length > 1) {
            search.text = `${prefix}${command[1]} `;
            return;
        }
        close();
        if (command[0] === "setMode" && command.length > 1)
            Colours.setMode(command[1]);
        else if (!SessionManager.exec(command))
            Quickshell.execDetached(command);
    }

    function activate(row: var, reveal: bool): void {
        if (!row)
            return;
        switch (row.kind) {
        case "app":
            Apps.launch(row.item);
            close();
            break;
        case "window":
            Hypr.dispatch(Hypr.usingLua ? `hl.dsp.focus({ window = "address:0x${row.item.address}" })` : `focuswindow address:0x${row.item.address}`);
            close();
            break;
        case "file":
            if (reveal)
                revealFile(row.item);
            else
                openFile(row.item);
            break;
        case "action":
            runAction(row.item);
            break;
        case "calc":
            Quickshell.execDetached(["wl-copy", Qalculator.rawResult]);
            close();
            break;
        }
    }

    function move(delta: int): void {
        const n = rows.length;
        if (n > 0)
            current = (current + delta + n) % n;
    }

    // Busca de arquivos: espera 150 ms sem digitar e só aplica o resultado do termo atual.
    onTextChanged: {
        if (!open)
            return;
        if (calcMode && text.length > `${prefix}calc `.length)
            Qalculator.evalAsync(text.slice(`${prefix}calc `.length));
        if (actionMode || Logic.fileQuery(text, 8) === "") {
            fileTimer.stop();
            files = [];
        } else {
            fileTimer.restart();
        }
    }

    Timer {
        id: fileTimer

        interval: 150
        onTriggered: {
            const query = Logic.fileQuery(root.text, 8);
            if (query === "")
                return;
            fileProc.running = false;
            fileProc.term = root.text;
            fileProc.command = ["sh", "-c", "tinysparql query --dbus-service org.freedesktop.LocalSearch3 \"$1\" 2>/dev/null || true", "sh", query];
            fileProc.running = true;
        }
    }

    Process {
        id: fileProc

        // Termo desta consulta: um resultado atrasado de um termo antigo é descartado.
        property string term

        environment: ({
                LC_ALL: "C"
            })
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.open && fileProc.term === root.text)
                    root.files = Logic.parseFileResults(text);
            }
        }
    }

    CustomShortcut {
        name: "commandBar"
        description: "Toggle command bar"
        onPressed: root.toggle()
    }

    IpcHandler {
        target: "commandBar"

        function toggle(): void {
            root.toggle();
        }
    }

    StyledWindow {
        id: win

        name: "commandbar"
        screen: root.screen

        // Sempre mapeada (como o IdePicker): se só nascesse ao abrir, o começo da animação se
        // perdia. Fechada, a máscara vazia deixa os cliques passarem.
        visible: true
        mask: Region {
            x: panel.x
            y: panel.y
            width: root.open ? panel.width : 0
            height: root.open ? panel.height : 0
        }

        anchors.top: true
        margins.top: Math.round((root.screen?.height ?? 1080) / 5)
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        // Altura fixa (animar o tamanho da janela redimensiona a superfície a cada quadro); quem
        // anima é o painel de dentro, como no Control Center.
        implicitWidth: panel.implicitWidth
        implicitHeight: Math.round((root.screen?.height ?? 1080) * 0.7)

        HyprlandFocusGrab {
            active: root.open
            windows: [win]
            onCleared: root.close()
        }

        StyledRect {
            id: panel

            readonly property int padding: Tokens.padding.large
            readonly property int maxListHeight: Math.round((root.screen?.height ?? 1080) * 0.45)

            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            implicitWidth: Tokens.sizes.launcher.itemWidth + padding * 2
            implicitHeight: content.implicitHeight + padding * 2
            clip: true

            radius: Tokens.rounding.large
            color: Colours.tPalette.m3surfaceContainer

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
                enabled: root.open

                NavaAnim {}
            }

            ColumnLayout {
                id: content

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: panel.padding
                spacing: Tokens.spacing.medium

                SearchBar {
                    id: search

                    Layout.fillWidth: true
                    placeholderText: "Buscar apps, janelas e arquivos"

                    Keys.onPressed: event => {
                        const ctrl = event.modifiers & Qt.ControlModifier;
                        if (event.key === Qt.Key_Escape) {
                            root.close();
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            root.activate(root.rows[root.current], ctrl);
                        } else if (event.key === Qt.Key_Down || (event.key === Qt.Key_Tab && !(event.modifiers & Qt.ShiftModifier))) {
                            root.move(1);
                        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) {
                            root.move(-1);
                        } else {
                            return;
                        }
                        event.accepted = true;
                    }
                }

                // ---- Resultados ----
                StyledListView {
                    id: list

                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(contentHeight, panel.maxListHeight)
                    visible: root.rows.length > 0
                    clip: true
                    spacing: 0
                    model: root.rows
                    currentIndex: root.current
                    highlightFollowsCurrentItem: false
                    highlightRangeMode: ListView.ApplyRange
                    preferredHighlightBegin: 0
                    preferredHighlightEnd: height

                    highlight: StyledRect {
                        readonly property Item row: list.currentItem

                        y: (row?.y ?? 0) + (row?.rowOffset ?? 0)
                        implicitWidth: list.width
                        implicitHeight: row?.rowHeight ?? 0
                        radius: Tokens.rounding.medium
                        color: Qt.alpha(Colours.palette.m3primary, 0.16)

                        Behavior on y {
                            enabled: root.open

                            NavaAnim {
                                duration: 200
                            }
                        }
                    }

                    delegate: ResultRow {}
                }

                StyledText {
                    Layout.fillWidth: true
                    Layout.margins: Tokens.padding.small
                    visible: root.rows.length === 0 && root.text.trim() !== ""
                    text: "Nada encontrado"
                    color: Colours.palette.m3onSurfaceVariant
                }

                Hints {
                    keys: [["Enter", "abrir"], ["Ctrl+Enter", "mostrar na pasta"], ["Esc", "fechar"]]
                }
            }
        }
    }

    component NavaAnim: NumberAnimation {
        duration: 280
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.2, 0.8, 0.2, 1, 1, 1]
    }

    // Uma linha de resultado; o cabeçalho da seção aparece na primeira linha de cada seção.
    component ResultRow: ColumnLayout {
        id: rowItem

        required property var modelData
        required property int index

        readonly property bool selected: index === root.current
        readonly property bool showHeader: index === 0 || root.rows[index - 1]?.section !== modelData.section
        readonly property real rowOffset: header.visible ? header.height : 0
        readonly property real rowHeight: line.height

        readonly property string title: {
            const it = modelData.item;
            switch (modelData.kind) {
            case "app":
                return it.name;
            case "window":
                return it.title || it.cls;
            case "file":
                return it.name;
            case "action":
                return it.name;
            case "calc":
                return Qalculator.result || "…";
            }
            return "";
        }
        readonly property string subtitle: {
            const it = modelData.item;
            switch (modelData.kind) {
            case "app":
                return it.comment || it.genericName || "";
            case "window":
                return `${it.cls} · ${it.ws}`;
            case "file":
                return Paths.shortenHome(it.path.slice(0, it.path.lastIndexOf("/")) || "/");
            case "action":
                return it.desc;
            case "calc":
                return "Enter copia o resultado";
            }
            return "";
        }

        width: ListView.view?.width ?? 0
        spacing: 0

        StyledText {
            id: header

            visible: rowItem.showHeader
            Layout.fillWidth: true
            Layout.topMargin: rowItem.index === 0 ? 0 : Tokens.spacing.small
            Layout.leftMargin: Tokens.padding.small
            Layout.bottomMargin: Tokens.spacing.extraSmall
            text: rowItem.modelData.section.toUpperCase()
            color: Colours.palette.m3onSurfaceVariant
            opacity: 0.8
            font: Tokens.font.label.builders.small.weight(Font.Medium).build()
        }

        Item {
            id: line

            Layout.fillWidth: true
            implicitHeight: 48

            StateLayer {
                stateOpacity: 0
                color: Colours.palette.m3onSurface
                onEntered: root.current = rowItem.index
                onClicked: root.activate(rowItem.modelData, false)
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Tokens.padding.small
                anchors.rightMargin: Tokens.padding.medium
                spacing: Tokens.spacing.medium

                IconTile {
                    selected: rowItem.selected
                    image: {
                        const it = rowItem.modelData.item;
                        if (rowItem.modelData.kind === "app")
                            return Quickshell.iconPath(it.icon, "image-missing");
                        if (rowItem.modelData.kind === "window")
                            return Icons.getAppIcon(it.cls, "image-missing");
                        return "";
                    }
                    icon: {
                        const it = rowItem.modelData.item;
                        switch (rowItem.modelData.kind) {
                        case "file":
                            return it.isDir ? "folder" : "description";
                        case "action":
                            return it.icon;
                        case "calc":
                            return "calculate";
                        }
                        return "";
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        text: rowItem.title
                        color: Colours.palette.m3onSurface
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: rowItem.subtitle
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.small
                        elide: Text.ElideMiddle
                    }
                }
            }
        }
    }

    // Quadradinho do ícone (mockup B): imagem do app, ou ícone do Material. Selecionado, ganha a
    // cor de destaque e o ícone inverte.
    component IconTile: StyledRect {
        id: tile

        property bool selected
        property string image
        property string icon

        implicitWidth: 34
        implicitHeight: 34
        radius: Tokens.rounding.small
        color: selected ? Colours.palette.m3primary : Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)

        Behavior on color {
            CAnim {}
        }

        IconImage {
            anchors.centerIn: parent
            implicitSize: 24
            visible: tile.image !== ""
            source: tile.image
        }

        MaterialIcon {
            anchors.centerIn: parent
            visible: tile.image === ""
            text: tile.icon
            color: tile.selected ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant
            fill: tile.selected ? 1 : 0
        }
    }

    // Rodapé com as teclas do contexto em destaque, separado da lista por uma linha.
    component Hints: ColumnLayout {
        id: hints

        // [[tecla, ação], ...]
        required property var keys

        Layout.fillWidth: true
        spacing: Tokens.spacing.small

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Colours.palette.m3outlineVariant
            opacity: 0.5
        }

        StyledText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.StyledText
            text: hints.keys.map(k => `<b><font color="${Colours.palette.m3primary}">${k[0]}</font></b> ${k[1]}`).join(" · ")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
        }
    }
}
