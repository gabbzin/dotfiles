// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/commandbar/ no build).
// Command Bar (#11): barra de comando no centro da tela, nas duas variantes.
//
// Abre e fecha com o atalho global `caelestia:commandBar` (Super + Space, ver variables.lua) ou
// com `caelestia shell commandBar toggle` (também `open` e `close`). Num campo só acha apps, janelas abertas e arquivos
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

    // "Abrir com": linhas de Logic.openWithRows, a selecionada e o app padrão do tipo.
    property var owRows: []
    property int owCurrent: 0
    property string owDefault: ""
    property var owApps: ({ registered: [], defaultId: null })
    // Apps favoritos (ids sem .desktop), guardados em command-bar.json.
    property var favorites: []
    // Última posição do mouse (na tela) vista sobre uma linha; -1 ao abrir. Dois números e não um
    // point: ler um point de uma propriedade dá uma referência, que mudaria junto com a nova.
    property real hoverX: -1
    property real hoverY: -1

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

    // Termo novo volta a seleção para o topo. Outras mudanças (um título de janela que mudou, os
    // arquivos que chegaram depois) mantêm a linha escolhida.
    onRowsChanged: {
        if (current >= rows.length)
            current = Math.max(0, rows.length - 1);
    }

    readonly property var owView: owRows.map(r => ({
                section: r.group,
                kind: r.kind === "app" ? "openApp" : r.kind,
                item: r
            }))

    function toggle(): void {
        if (!open) {
            screen = Quickshell.screens.find(s => Hypr.monitorFor(s) === Hypr.focusedMonitor) ?? Quickshell.screens[0];
            // Se o monitor da janela sumiu (hibernação, cabo), o Quickshell a fechou e o `visible: true`
            // constante não a traz de volta: remapeia aqui.
            win.visible = true;
        }
        open = !open;
    }

    function close(): void {
        open = false;
    }

    onOpenChanged: {
        if (open) {
            hoverX = -1;
            hoverY = -1;
            Qt.callLater(() => search.forceActiveFocus());
        } else {
            search.text = "";
            page = "";
            target = null;
            files = [];
            fileTimer.stop();
        }
    }

    // Arquivo ou pasta escolhido nos resultados: abre o "Abrir com" no lugar da lista.
    function openFile(item: var): void {
        target = item;
        owRows = [];
        owCurrent = 0;
        owDefault = "";
        page = "openwith";
        mimeProc.running = false;
        mimeProc.pendingPath = item.path;
        // O tipo vem do gio, não do índice (que pode não ter o tipo ainda).
        mimeProc.command = ["sh", "-c", "m=$(gio info -a standard::content-type -- \"$1\" 2>/dev/null | sed -n 's/^ *standard::content-type: *//p'); echo \"content-type: $m\"; [ -n \"$m\" ] && gio mime \"$m\" 2>/dev/null; true", "sh", item.path];
        mimeProc.running = true;
    }

    function back(): void {
        page = "";
        target = null;
        mimeProc.running = false;
    }

    function categoriesOf(id: string): var {
        return Array.from(DesktopEntries.byId(id)?.categories ?? []);
    }

    // Monta as linhas do "Abrir com". keepAppId/keepGroup: linha que deve continuar selecionada.
    function buildOpenWith(keepAppId: string, keepGroup: string): void {
        if (!target)
            return;
        const editors = DesktopEntries.applications.values
            .filter(e => !e.noDisplay && Logic.groupOf(Array.from(e.categories ?? [])) === "editors")
            .map(e => e.id.replace(/\.desktop$/, ""));
        const r = Logic.openWithRows({
            isDir: target.isDir,
            mime: target.mime,
            registered: owApps.registered,
            defaultId: owApps.defaultId,
            editors: editors,
            favorites: favorites,
            categoriesOf: id => categoriesOf(id)
        });
        owDefault = owApps.defaultId ?? "";
        owRows = r.rows;
        if (keepAppId === "") {
            owCurrent = r.selected;
            return;
        }
        let idx = r.rows.findIndex(x => x.appId === keepAppId && x.group === keepGroup);
        if (idx < 0)
            idx = r.rows.findIndex(x => x.appId === keepAppId);
        owCurrent = Math.max(0, idx);
    }

    function runOpenWith(row: var): void {
        if (!row || !target)
            return;
        const t = target;
        if (row.kind === "app")
            Quickshell.execDetached(["command-bar-open", row.appId, t.path]);
        else if (row.kind === "reveal")
            Quickshell.execDetached(t.isDir ? ["nautilus", t.path] : ["nautilus", "--select", t.path]);
        else if (row.kind === "terminalHere")
            Quickshell.execDetached({
                command: [...GlobalConfig.general.apps.terminal],
                workingDirectory: t.isDir ? t.path : (t.path.slice(0, t.path.lastIndexOf("/")) || "/")
            });
        close();
    }

    function toggleFavorite(): void {
        const row = owRows[owCurrent];
        if (!row || row.kind !== "app")
            return;
        favorites = Logic.toggleFavorite(favorites, row.appId);
        favFile.setText(JSON.stringify({ favorites: favorites }));
        buildOpenWith(row.appId, row.group === "Favoritos" ? "" : row.group);
    }

    function moveOw(delta: int): void {
        const n = owRows.length;
        if (n > 0)
            owCurrent = (owCurrent + delta + n) % n;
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
        current = 0;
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
            // Com uma consulta anterior ainda rodando, o Quickshell só começa esta quando a outra
            // sair: o termo vale a partir do started, não daqui.
            fileProc.running = false;
            fileProc.pendingTerm = root.text;
            fileProc.command = ["tinysparql", "query", "--dbus-service", "org.freedesktop.LocalSearch3", query];
            fileProc.running = true;
        }
    }

    Process {
        id: fileProc

        // Termo da consulta que está rodando: a saída de uma consulta de outro termo é descartada.
        // Uma saída com erro (localsearch fora do ar) não tem linhas file:// e vira lista vazia.
        property string pendingTerm
        property string term

        onStarted: term = pendingTerm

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

    // Tipo do arquivo e apps que o abrem (`gio info` + `gio mime`); um resultado de outro arquivo é
    // descartado.
    Process {
        id: mimeProc

        // Como no fileProc: o arquivo vale a partir do started.
        property string pendingPath
        property string forPath

        onStarted: forPath = pendingPath

        environment: ({
                LC_ALL: "C"
            })
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.page !== "openwith" || root.target?.path !== mimeProc.forPath)
                    return;
                const probe = Logic.parseOpenWithProbe(text);
                if (probe.mime !== "")
                    root.target = Object.assign({}, root.target, {
                        mime: probe.mime,
                        isDir: probe.mime === "inode/directory"
                    });
                root.owApps = probe;
                root.buildOpenWith("", "");
            }
        }
    }

    // Favoritos do "Abrir com". O arquivo pode não existir ainda: lista vazia.
    FileView {
        id: favFile

        path: `${Paths.state}/command-bar.json`
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const fav = JSON.parse(text()).favorites;
                root.favorites = Array.isArray(fav) ? fav.filter(x => typeof x === "string") : [];
            } catch (e) {
                root.favorites = [];
            }
        }
        onLoadFailed: root.favorites = []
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

        // Abrir e fechar sem depender do estado atual (scripts e testes).
        function open(): void {
            if (!root.open)
                root.toggle();
        }

        function close(): void {
            root.close();
        }

        function isOpen(): bool {
            return root.open;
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
            // Mais opaco que o resto do vidro (60%): é uma lista para ler, e o que está atrás
            // atrapalhava mesmo com blur.
            color: Qt.alpha(Colours.palette.m3surfaceContainer, 0.88)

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
                    // No "Abrir com" o texto fica guardado para a volta.
                    readOnly: root.page !== ""

                    Keys.onPressed: event => {
                        const ctrl = event.modifiers & Qt.ControlModifier;
                        if (root.page === "openwith") {
                            if (event.key === Qt.Key_Escape || event.key === Qt.Key_Left)
                                root.back();
                            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                                root.runOpenWith(root.owRows[root.owCurrent]);
                            else if (event.key === Qt.Key_Down || (event.key === Qt.Key_Tab && !(event.modifiers & Qt.ShiftModifier)))
                                root.moveOw(1);
                            else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab)
                                root.moveOw(-1);
                            else if (ctrl && event.key === Qt.Key_F)
                                root.toggleFavorite();
                            else
                                return;
                            event.accepted = true;
                            return;
                        }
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

                // Resultados e "Abrir com" ocupam o mesmo lugar e trocam com fade (200 ms).
                Item {
                    id: pages

                    Layout.fillWidth: true
                    implicitHeight: root.page === "openwith" ? owPage.implicitHeight : resultsPage.implicitHeight

                    // ---- Resultados ----
                    ColumnLayout {
                        id: resultsPage

                        anchors.left: parent.left
                        anchors.right: parent.right
                        spacing: 0
                        opacity: root.page === "" ? 1 : 0
                        visible: opacity > 0

                        Behavior on opacity {
                            NavaAnim {
                                duration: 200
                            }
                        }

                        ResultList {
                            id: list

                            visible: root.rows.length > 0
                            model: root.rows
                            selectedIndex: root.current
                            onPicked: i => root.current = i
                            onChosen: row => root.activate(row, false)
                        }

                        StyledText {
                            Layout.fillWidth: true
                            Layout.margins: Tokens.padding.small
                            visible: root.rows.length === 0 && root.text.trim() !== ""
                            text: "Nada encontrado"
                            color: Colours.palette.m3onSurfaceVariant
                        }
                    }

                    // ---- Abrir com ----
                    ColumnLayout {
                        id: owPage

                        anchors.left: parent.left
                        anchors.right: parent.right
                        spacing: Tokens.spacing.small
                        opacity: root.page === "openwith" ? 1 : 0
                        visible: opacity > 0

                        Behavior on opacity {
                            NavaAnim {
                                duration: 200
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spacing.medium

                            StyledRect {
                                implicitWidth: 34
                                implicitHeight: 34
                                radius: Tokens.rounding.full
                                color: "transparent"

                                StateLayer {
                                    color: Colours.palette.m3onSurface
                                    onClicked: root.back()
                                }

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    text: "arrow_back"
                                    color: Colours.palette.m3onSurface
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                StyledText {
                                    Layout.fillWidth: true
                                    text: root.target?.name ?? ""
                                    color: Colours.palette.m3onSurface
                                    font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
                                    elide: Text.ElideMiddle
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    text: {
                                        const t = root.target;
                                        if (!t)
                                            return "";
                                        const where = Paths.shortenHome(t.path.slice(0, t.path.lastIndexOf("/")) || "/");
                                        return `${t.isDir ? "Pasta" : (t.mime || "Arquivo")} · ${where}`;
                                    }
                                    color: Colours.palette.m3onSurfaceVariant
                                    font: Tokens.font.body.small
                                    elide: Text.ElideMiddle
                                }
                            }
                        }

                        ResultList {
                            id: owList

                            model: root.owView
                            selectedIndex: root.owCurrent
                            onPicked: i => root.owCurrent = i
                            onChosen: row => root.runOpenWith(row.item)
                        }
                    }
                }

                Hints {
                    keys: root.page === "openwith" ? [["Enter", "abrir"], ["Ctrl+F", "favoritar"], ["←/Esc", "voltar"]] : [["Enter", "abrir"], ["Ctrl+Enter", "mostrar na pasta"], ["Esc", "fechar"]]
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

        readonly property ListView view: ListView.view
        readonly property bool selected: index === (view?.currentIndex ?? -1)
        readonly property bool showHeader: index === 0 || view?.model[index - 1]?.section !== modelData.section
        readonly property var entry: modelData.kind === "openApp" ? DesktopEntries.byId(modelData.item.appId) : null
        readonly property bool favorite: modelData.kind === "openApp" && root.favorites.indexOf(modelData.item.appId) >= 0
        // Posição da linha dentro do item (abaixo do cabeçalho e das margens dele, se houver).
        readonly property real rowOffset: line.y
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
            case "openApp":
                return Logic.labelFor(it.appId, entry?.name ?? it.appId);
            case "reveal":
                return "Mostrar no Nautilus";
            case "terminalHere":
                return "Terminal na pasta";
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
            case "openApp":
                return it.appId === root.owDefault ? "Padrão do sistema" : "";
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
                // Só quando o mouse se mexe de verdade: a lista que surge (ou rola) embaixo de um
                // cursor parado não deve roubar a seleção. O Qt avisa a posição também na entrada,
                // por isso a comparação é com a última posição na tela.
                onPositionChanged: mouse => {
                    const g = mapToGlobal(mouse.x, mouse.y);
                    const moved = root.hoverX >= 0 && (g.x !== root.hoverX || g.y !== root.hoverY);
                    root.hoverX = g.x;
                    root.hoverY = g.y;
                    if (moved)
                        rowItem.view?.picked(rowItem.index);
                }
                onClicked: rowItem.view?.chosen(rowItem.modelData)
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
                        if (rowItem.modelData.kind === "openApp")
                            return Quickshell.iconPath(rowItem.entry?.icon ?? "", "application-x-executable");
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
                        case "reveal":
                            return "folder_open";
                        case "terminalHere":
                            return "terminal";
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

                MaterialIcon {
                    visible: rowItem.favorite
                    text: "star"
                    fill: 1
                    color: Colours.palette.m3primary
                }
            }
        }
    }

    // Lista com cabeçalhos de seção e o realce que desliza, usada nas duas páginas.
    component ResultList: StyledListView {
        id: rl

        // Linha escolhida (root.current ou root.owCurrent). O ListView volta o currentIndex dele
        // para 0 a cada modelo novo sem reavaliar um binding, então ele é reposto aqui.
        property int selectedIndex

        signal picked(int index)
        signal chosen(var row)

        currentIndex: selectedIndex
        onSelectedIndexChanged: currentIndex = selectedIndex
        onModelChanged: currentIndex = selectedIndex

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, panel.maxListHeight)
        clip: true
        spacing: 0
        highlightFollowsCurrentItem: false
        // Rola só o bastante para a linha inteira aparecer, com o cabeçalho da seção dela.
        onCurrentIndexChanged: Qt.callLater(() => positionViewAtIndex(currentIndex, ListView.Contain))
        onCountChanged: Qt.callLater(() => positionViewAtIndex(currentIndex, ListView.Contain))

        highlight: StyledRect {
            readonly property Item row: rl.currentItem

            y: (row?.y ?? 0) + (row?.rowOffset ?? 0)
            implicitWidth: rl.width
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
