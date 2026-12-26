local vars = require("variables")
local fn   = require("utils.functions")


-- Flags
local locked           = { locked = true }
local mouse            = { mouse = true }
local release          = { release = true }
local repeating        = { repeating = true }
local locked_repeating = { locked = true, repeating = true }

local function normalise_keybind(key)
    return key:gsub("%s+", ""):lower()
end

local function valid_keybind(key)
    return type(key) == "string" and key:match("%S") ~= nil
end

local function repeating_unless_mouse(key)
    return not normalise_keybind(key):find("mouse", 1, true) and repeating or nil
end

local function flatten_keybinds(keybinds, keys)
    keys = keys or {}

    if type(keybinds) == "table" then
        for _, keybind in pairs(keybinds) do
            flatten_keybinds(keybind, keys)
        end
    elseif valid_keybind(keybinds) then
        keys[#keys + 1] = keybinds
    end

    return keys
end

-- Helper de atalhos (#53): `description` ("Categoria: texto") aparece no painel do Super + H.
-- Teclas de mídia (XF86) e de mouse ficam sem ela: o painel mostra só o que vale decorar.
local function create_bind(keybinds, action, flags, description)
    local get_flags = type(flags) == "function" and flags or function()
        return flags
    end

    for _, key in ipairs(flatten_keybinds(keybinds)) do
        local opts = get_flags(key)
        if description and not key:find("XF86", 1, true) and not key:find("mouse", 1, true) then
            local with_description = { description = description }
            for k, v in pairs(opts or {}) do with_description[k] = v end
            opts = with_description
        end
        hl.bind(key, action, opts)
    end
end

local function extend_keybind(base, suffix)
    return valid_keybind(base) and base .. " + " .. suffix or nil
end

-- Launcher
local launcher_default = normalise_keybind("SUPER + SUPER_L")
create_bind(
    vars.kbLauncher,
    hl.dsp.global("caelestia:launcher"),
    function(key)
        return normalise_keybind(key) == launcher_default and release or nil
    end,
    "Apps: launcher de apps"
)

-- Misc
create_bind(vars.kbSession, hl.dsp.global("caelestia:session"), nil, "Sistema: menu de sessão (desligar, reiniciar...)")
create_bind(vars.kbShowSidebar, hl.dsp.global("caelestia:sidebar"), nil, "Shell: barra lateral de notificações")
create_bind(vars.kbClearNotifs, hl.dsp.global("caelestia:clearNotifs"), locked, "Shell: limpa as notificações")
create_bind(vars.kbShowPanels, hl.dsp.global("caelestia:showall"), nil, "Shell: mostra todos os painéis")
create_bind(vars.kbLock, hl.dsp.global("caelestia:lock"), nil, "Sistema: bloqueia a tela")

-- Restore lock
create_bind(vars.kbRestoreLock, function()
    hl.dispatch(hl.dsp.exec_cmd("caelestia shell -d"))
    hl.dispatch(hl.dsp.global("caelestia:lock"))
end, nil, "Sistema: reabre o shell e bloqueia")

-- Kill/restart
create_bind("CTRL + SUPER + SHIFT + R", hl.dsp.exec_cmd("qs -c caelestia kill"), release, "Sistema: fecha o shell")
create_bind(
    "CTRL + SUPER + ALT + R",
    hl.dsp.exec_cmd("qs -c caelestia kill; sleep .1; caelestia shell -d"),
    release,
    "Sistema: reinicia o shell"
)

for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    create_bind(extend_keybind(vars.kbGoToWs, key), fn.wsaction("focus", "", i), nil, "Workspaces: vai para o workspace (1 a 10)")
    create_bind(extend_keybind(vars.kbMoveWinToWs, key), fn.wsaction("move", "", i), nil, "Workspaces: move a janela para o workspace (1 a 10)")
    -- Grupos de 10 (Ctrl+Super+N) desativados: só existem os workspaces 1..10.
end

-- Go to workspace -1/+1
create_bind(vars.kbPrevWs, fn.wsstep("focus", -1), repeating_unless_mouse, "Workspaces: workspace anterior ou próximo")
create_bind(vars.kbNextWs, fn.wsstep("focus", 1), repeating_unless_mouse, "Workspaces: workspace anterior ou próximo")

-- Move window to workspace -1/+1
create_bind(vars.kbMoveWinToWsNext, fn.wsstep("move", 1), repeating_unless_mouse, "Workspaces: move a janela para o workspace anterior ou próximo")
create_bind(vars.kbMoveWinToWsPrev, fn.wsstep("move", -1), repeating_unless_mouse, "Workspaces: move a janela para o workspace anterior ou próximo")

-- Move window to/from special workspace
create_bind(vars.kbMoveWinToWsSpecial, hl.dsp.window.move({ workspace = "special:special" }), nil, "Workspaces: manda a janela para o special")
create_bind(vars.kbMoveWinFromWsSpecial, hl.dsp.window.move({ workspace = "e+0" }), nil, "Workspaces: traz a janela do special")

-- Window groups
create_bind(vars.kbWindowCycleNext, hl.dsp.window.cycle_next(), repeating, "Janelas: alterna entre as janelas")
create_bind(vars.kbWindowCyclePrev, hl.dsp.window.cycle_next({ next = false }), repeating, "Janelas: alterna entre as janelas")
create_bind(vars.kbWindowGroupCycleNext, hl.dsp.group.next(), repeating, "Janelas: alterna as abas do grupo")
create_bind(vars.kbWindowGroupCyclePrev, hl.dsp.group.prev(), repeating, "Janelas: alterna as abas do grupo")
create_bind(vars.kbToggleGroup, hl.dsp.group.toggle(), nil, "Janelas: cria ou desfaz um grupo de abas")
create_bind(vars.kbUngroup, hl.dsp.window.move({ out_of_group = true }), nil, "Janelas: tira a janela do grupo")
create_bind(vars.kbGroupLockActive, hl.dsp.group.lock(), nil, "Janelas: trava o grupo")

-- Window actions
-- DIVERGÊNCIA NixOS (hábito do GNOME/Fedora):
--   SUPER+SHIFT+Left/Right      move a janela para o monitor da esquerda/direita
--   SUPER+SHIFT+ALT+Left/Right  move a janela para o workspace anterior/próximo (e vai junto)
-- Up/Down mantêm o comportamento original do upstream.
-- Layout scrolling (#15): os atalhos de coluna só valem nele; no dwindle (`layout-mode dwindle`)
-- voltam ao comportamento antigo. `tiled_scrolling()` = janela ativa tiled no layout scrolling.
local function tiled_scrolling()
    local a = hl.get_active_window()
    return a ~= nil and not a.floating and hl.get_config("general.layout") == "scrolling"
end

-- Foco: no scrolling o foco por direção genérico não alcança a coluna vizinha fora da tela,
-- então usa a mensagem do layout (que também rola a fita). Flutuante e dwindle seguem iguais.
-- #55: Super + Alt + ←/→ faz o mesmo que Super + ←/→ (nos dois layouts); o Super + Alt + ↑/↓
-- troca de workspace (kbPrevWs/kbNextWs).
for _, dir in ipairs({ "left", "right", "up", "down" }) do
    local horizontal = dir == "left" or dir == "right"
    create_bind({ "SUPER + " .. dir, horizontal and "SUPER + ALT + " .. dir or nil }, function()
        if tiled_scrolling() then
            hl.dispatch(hl.dsp.layout("focus " .. dir:sub(1, 1)))
        else
            hl.dispatch(hl.dsp.focus({ direction = dir }))
        end
    end, nil, horizontal and "Colunas: foco na coluna ao lado" or "Janelas: foco acima ou abaixo")
end
for _, dir in ipairs({ "up", "down" }) do
    create_bind("SUPER + SHIFT + " .. dir, hl.dsp.window.move({ direction = dir }), nil, "Janelas: move a janela para cima ou para baixo")
end
create_bind("SUPER + SHIFT + left", hl.dsp.window.move({ monitor = "l" }), nil, "Janelas: move a janela para o outro monitor")
create_bind("SUPER + SHIFT + right", hl.dsp.window.move({ monitor = "r" }), nil, "Janelas: move a janela para o outro monitor")
create_bind("SUPER + SHIFT + ALT + left", fn.wsstep("move", -1), nil, "Workspaces: move a janela para o workspace anterior ou próximo")
create_bind("SUPER + SHIFT + ALT + right", fn.wsstep("move", 1), nil, "Workspaces: move a janela para o workspace anterior ou próximo")

-- Largura: no scrolling, tiled alterna entre as larguras prontas da coluna
-- (scrolling.explicit_column_widths); flutuante e dwindle continuam mudando 10% por vez.
local function width_step(dir)
    local resize = fn.resize_active_window(10 * dir, 0)
    return function()
        if tiled_scrolling() then
            hl.dispatch(hl.dsp.layout(dir > 0 and "colresize +conf" or "colresize -conf"))
        else
            resize()
        end
    end
end
create_bind(vars.kbWindowDecreaseWidth, width_step(-1), repeating, "Colunas: largura da coluna (35, 50, 65, 100%)")
create_bind(vars.kbWindowIncreaseWidth, width_step(1), repeating, "Colunas: largura da coluna (35, 50, 65, 100%)")
create_bind(vars.kbWindowDecreaseHeight, fn.resize_active_window(0, -10), repeating, "Janelas: altura da janela")
create_bind(vars.kbWindowIncreaseHeight, fn.resize_active_window(0, 10), repeating, "Janelas: altura da janela")

create_bind({ vars.kbMoveWindow, "SUPER + mouse:272" }, hl.dsp.window.drag(), mouse, "Janelas: arrasta a janela com o mouse")
create_bind({ vars.kbResizeWindow, "SUPER + mouse:273" }, hl.dsp.window.resize(), mouse, "Janelas: redimensiona com o mouse")
-- Scrolling: centraliza a coluna na tela; flutuante (e dwindle): centraliza a janela.
create_bind(vars.kbCenterWindow, function()
    hl.dispatch(tiled_scrolling() and hl.dsp.layout("center") or hl.dsp.window.center())
end, nil, "Colunas: centraliza a coluna (ou a janela flutuante)")

-- Scrolling: mover a coluna na fita e juntar/separar janelas de colunas vizinhas.
-- No dwindle não fazem nada (as mensagens são do layout scrolling).
local function column_msg(msg)
    return function()
        if tiled_scrolling() then hl.dispatch(hl.dsp.layout(msg)) end
    end
end
create_bind(vars.kbColumnMoveLeft, column_msg("swapcol l"), nil, "Colunas: move a coluna para o lado")
create_bind(vars.kbColumnMoveRight, column_msg("swapcol r"), nil, "Colunas: move a coluna para o lado")
create_bind(vars.kbColumnConsumePrev, column_msg("consume_or_expel prev"), nil, "Colunas: junta ou separa da coluna vizinha")
create_bind(vars.kbColumnConsumeNext, column_msg("consume_or_expel next"), nil, "Colunas: junta ou separa da coluna vizinha")
create_bind(vars.kbNormalizeWindow, function()
    hl.dispatch(hl.dsp.window.resize(fn.resize_by_screen(55, 70)))
    hl.dispatch(hl.dsp.window.center())
end, nil, "Janelas: tamanho padrão, centralizada")
create_bind(vars.kbWindowPip, function()
    local a = hl.get_active_window()
    if a then
        local pip = fn.move_actions(a) or {}
        if not a.floating then table.insert(pip, 1, hl.dsp.window.float()) end
        table.insert(pip, hl.dsp.window.pin({ action = "on", window = "address:" .. a.address }))

        for _, x in ipairs(pip) do
            hl.dispatch(x)
        end
    end
end, nil, "Janelas: picture-in-picture")
create_bind(vars.kbPinWindow, hl.dsp.window.pin(), nil, "Janelas: fixa em todos os workspaces")
create_bind(vars.kbWindowFullscreen, hl.dsp.window.fullscreen({ mode = "fullscreen" }), nil, "Janelas: tela cheia")
create_bind(vars.kbWindowBorderedFullscreen, hl.dsp.window.fullscreen({ mode = "maximized" }), nil, "Janelas: maximiza")
create_bind(vars.kbToggleWindowFloating, hl.dsp.window.float(), nil, "Janelas: flutuar")
create_bind(vars.kbCloseWindow, hl.dsp.window.close(), nil, "Janelas: fecha a janela")

-- Special workspace toggles
create_bind(vars.kbSpecialWs, fn.toggle("specialws"), nil, "Workspaces: abre ou fecha o special")
create_bind(vars.kbSystemMonitorWs, fn.toggle("sysmon"), nil, "Workspaces: monitor do sistema (btop)")
create_bind(vars.kbMusicWs, fn.toggle("music"), nil, "Workspaces: modo música")
create_bind(vars.kbCommunicationWs, fn.toggle("communication"), nil, "Workspaces: modo mensagens")
create_bind(vars.kbTodoWs, fn.toggle("todo"), nil, "Workspaces: modo todo")
create_bind(vars.kbDropTermWs, fn.toggle("dropterm"), nil, "Apps: terminal rápido (dropdown)")

-- Apps
create_bind(vars.kbTerminal, hl.dsp.exec_cmd(vars.terminal), nil, "Apps: terminal")
create_bind(vars.kbBrowser, hl.dsp.exec_cmd(vars.browser), nil, "Apps: navegador")
create_bind(vars.kbIdePicker, hl.dsp.global("caelestia:idePicker"), nil, "Apps: seletor de IDE")
create_bind(vars.kbCommandBar, hl.dsp.global("caelestia:commandBar"), nil, "Apps: Command Bar (apps, janelas e arquivos)")
create_bind(vars.kbKeybindHelper, hl.dsp.global("caelestia:keybindHelper"), nil, "Shell: atalhos (este painel)")
create_bind(vars.kbSystemCard, hl.dsp.global("caelestia:systemCard"), nil, "Shell: card do sistema")
create_bind(vars.kbControlCenter, hl.dsp.global("caelestia:controlCenter"), nil, "Shell: Control Center")
create_bind(vars.kbFileExplorer, hl.dsp.exec_cmd(vars.fileExplorer), nil, "Apps: arquivos")
create_bind(vars.kbAudioSettings, hl.dsp.exec_cmd(vars.audioSettings), nil, "Apps: controle de áudio")

-- Utilities
create_bind(vars.kbScreenshot, hl.dsp.exec_cmd("caelestia screenshot"), locked, "Captura: print da tela")
create_bind(vars.kbScreenshotFreeze, hl.dsp.global("caelestia:screenshotFreeze"), nil, "Captura: congela a tela e escolhe a área")
create_bind(vars.kbScreenshotRegion, hl.dsp.global("caelestia:screenshot"), nil, "Captura: print de uma área")
create_bind(vars.kbRecord, hl.dsp.exec_cmd("caelestia record"), nil, "Captura: grava a tela")
create_bind(vars.kbRecordSound, hl.dsp.exec_cmd("caelestia record -s"), nil, "Captura: grava a tela com som")
create_bind(vars.kbRecordRegion, hl.dsp.exec_cmd("caelestia record -r"), nil, "Captura: grava uma área")
create_bind(vars.kbColorPicker, hl.dsp.exec_cmd("hyprpicker -a"), nil, "Captura: conta-gotas de cor")

-- Brightness
create_bind("XF86MonBrightnessUp", hl.dsp.global("caelestia:brightnessUp"), locked)
create_bind("XF86MonBrightnessDown", hl.dsp.global("caelestia:brightnessDown"), locked)

-- Media
create_bind({ vars.kbMediaToggle, "XF86AudioPlay", "XF86AudioPause" }, hl.dsp.global("caelestia:mediaToggle"), locked, "Mídia: tocar ou pausar")
create_bind({ vars.kbMediaNext, "XF86AudioNext" }, hl.dsp.global("caelestia:mediaNext"), locked, "Mídia: próxima")
create_bind({ vars.kbMediaPrev, "XF86AudioPrev" }, hl.dsp.global("caelestia:mediaPrev"), locked, "Mídia: anterior")
create_bind({ vars.kbMediaStop, "XF86AudioStop" }, hl.dsp.global("caelestia:mediaStop"), locked, "Mídia: parar")

-- Volume
create_bind({ vars.kbVolumeMute, "XF86AudioMute" }, hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), locked, "Mídia: mudo")
create_bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), locked)
create_bind(
    "XF86AudioRaiseVolume",
    hl.dsp.exec_cmd(
        "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume -l " ..
        (vars.volumeMax / 100) .. " @DEFAULT_AUDIO_SINK@ " .. vars.volumeStep .. "%+"
    ),
    locked_repeating
)
create_bind(
    "XF86AudioLowerVolume",
    hl.dsp.exec_cmd(
        "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume @DEFAULT_AUDIO_SINK@ " .. vars.volumeStep .. "%-"
    ),
    locked_repeating
)

-- Sleep
create_bind(vars.kbSleep, hl.dsp.exec_cmd(vars.sleepGestureCmd), locked, "Sistema: suspender")

-- Clipboard and emoji picker
create_bind(vars.kbClipboard, hl.dsp.exec_cmd("pkill fuzzel || caelestia clipboard"), nil, "Shell: histórico da área de transferência")
create_bind(vars.kbClipboardDel, hl.dsp.exec_cmd("pkill fuzzel || caelestia clipboard -d"), nil, "Shell: apaga um item do histórico")
create_bind(vars.kbEmoji, hl.dsp.exec_cmd("pkill fuzzel || caelestia emoji -p"), nil, "Shell: emojis")
create_bind(
    vars.kbClipboardPasteLatest,
    hl.dsp.exec_cmd('sleep 0.5s && ydotool type -d 1 "$(cliphist list | head -1 | cliphist decode)"'),
    locked,
    "Shell: digita o último item copiado"
)

-- Testing
create_bind(
    "SUPER + ALT + F12",
    hl.dsp.exec_cmd(
        "notify-send -u low -i dialog-information-symbolic 'Test notification' " ..
        [["Here's a really long message to test truncation and wrapping\nYou can middle click or flick this notification to dismiss it!"]] ..
        " -a 'Shell' -A 'Test1=I got it!' -A 'Test2=Another action'"
    )
)
