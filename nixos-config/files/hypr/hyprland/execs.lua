local vars = require("variables")
local fn   = require("utils.functions")

hl.on("hyprland.start", function()
    -- Keyring (services.gnome.gnome-keyring.enable no NixOS; este exec é redundância inofensiva)
    hl.exec_cmd("gnome-keyring-daemon --start --components=secrets")
    -- Polkit agent do Hyprland (pkgs.hyprpolkitagent no systemPackages; path Arch /usr/lib/... não existe no NixOS)
    hl.exec_cmd("hyprpolkitagent")

    -- Clipboard history
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")

    -- Auto delete trash 30 days old
    hl.exec_cmd("trash-empty 30")

    -- Cursors
    hl.exec_cmd("hyprctl setcursor " .. vars.cursorTheme .. " " .. vars.cursorSize)
    hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-theme " .. vars.cursorTheme)
    hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-size " .. vars.cursorSize)

    -- Location provider and night light (TODO Etapa 3: gammastep/geoclue no NixOS; paths Arch removidos)
    -- Forward bluetooth media commands to MPRIS
    hl.exec_cmd("mpris-proxy")

    -- Shell via systemd user service (programs.caelestia.systemd.enable); NÃO duplicar com `caelestia shell -d`.
end)

-- Resizer listeners
local function apply_resizer_rules(win)
    local float_center = {
        hl.dsp.window.float({ action = "on", window = win }),
        hl.dsp.window.center({ window = win }),
    }
    local pip_actions = fn.move_actions(win) or {}

    -- Bitwarden
    fn.resizer(win, "Bitwarden", 20, 54, float_center, true, "class")                                       -- Native app
    fn.resizer(win, "^Extension: %(Bitwarden Password Manager%) %- Bitwarden", 20, 54, float_center, false) -- Firefox
    fn.resizer(win, "nngceckbapebfimnlniiiahkandclblb", 20, 54, float_center, true, "class")                -- Chromium

    -- Picture in picture
    fn.resizer(win, "Picture[- ]in[- ][Pp]icture", 0, 0, pip_actions, false)
end

hl.on("window.title", apply_resizer_rules)
hl.on("window.open", apply_resizer_rules)

-- Popup de login do Google no Brave (#13). O Chromium abre o popup como "Sem título - Brave" e
-- só depois troca para "Sign In - Google Accounts - Brave", então uma window_rule (decidida na
-- abertura) não pega: vai no evento de título. O título inicial "Sem título"/"Untitled" separa o
-- popup de uma janela normal do Brave com uma aba de login do Google, que não deve flutuar.
local function google_login_popup(win)
    if not win or win.floating or win.class ~= "brave-browser" then return end

    local initial = win.initial_title or ""
    if not (initial:find("^Sem título") or initial:find("^Untitled")) then return end

    local title = win.title or ""
    if not (title:find("Google Accounts", 1, true) or title:find("Contas do Google", 1, true)) then return end

    hl.dispatch(hl.dsp.window.float({ action = "on", window = win }))
    local sz = fn.resize_by_screen(28, 60)
    if sz then
        sz.window = win
        hl.dispatch(hl.dsp.window.resize(sz))
    end
    hl.dispatch(hl.dsp.window.center({ window = win }))
end

hl.on("window.title", google_login_popup)
