local vars = require("variables")

-- Layout (#15): "scrolling" (padrão) ou "dwindle", escolhido em runtime pelo script `layout-mode`,
-- que grava em ~/.local/state/caelestia/layout e troca na hora. Qualquer outra coisa vira scrolling.
local function load_layout()
    local f = io.open((os.getenv("HOME") or "") .. "/.local/state/caelestia/layout", "r")
    if not f then return "scrolling" end
    local content = f:read("*l")
    f:close()
    return content == "dwindle" and "dwindle" or "scrolling"
end

hl.config({
    general = {
        -- Scrolling (#15): colunas numa fita que rola, como no Niri. Layout nativo do Hyprland,
        -- sem o plugin hyprscroller. Vale para o sistema todo (as duas variantes).
        layout          = load_layout(),

        allow_tearing   = false, -- Allows `immediate` window rule to work

        gaps_workspaces = vars.workspaceGaps,
        gaps_in         = vars.windowGapsIn,
        gaps_out        = vars.windowGapsOut,
        border_size     = vars.windowBorderSize,

        col             = {
            active_border   = vars.activeWindowBorderColour,
            inactive_border = vars.inactiveWindowBorderColour,
        },
    },

    dwindle = {
        preserve_split = true,
        smart_split    = false,
        smart_resizing = true,
    },

    scrolling = {
        fullscreen_on_one_column = true,
        focus_fit_method         = 1,
        column_width             = 0.5,
        follow_focus             = true,
        follow_min_visible       = 0.0,
        explicit_column_widths   = "0.35, 0.5, 0.65, 1.0", -- Super + -/= alterna entre elas
        wrap_focus               = false, -- Super + ← na primeira coluna não pula para a última
        wrap_swapcol             = false, -- mover a coluna da ponta não dá a volta na fita
    },
})
