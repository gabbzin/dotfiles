-- Variante "default" (base): vidro translúcido estilo Liquid Glass (sem refração real).
-- Blur forte + vibrancy, janelas translúcidas, borda com brilho.
-- Outras variantes partem desta: `local base = require("variants.default")` e sobrescrevem.
-- vars  = sobrescritas de variables.lua (aplicadas ANTES do hypr-vars.lua do usuário)
-- apply = função opcional chamada no FIM do hyprland.lua (layer rules, animações, etc.)
return {
    vars = {
        -- Blur
        blurSize            = 12,
        blurPasses          = 3,
        blurXray            = false,

        -- Janelas
        windowOpacity       = 0.82,
        windowRounding      = 15, -- cantos discretos: os valores originais do Caelestia
        windowRoundingPower = 2,
        windowBorderSize    = 1,

        -- Borda: brilho claro diagonal na janela ativa, quase invisível nas outras
        -- (gradiente em Lua é tabela; a string "cor cor 45deg" do hyprlang é inválida aqui)
        activeWindowBorderColour   = { colors = { "rgba(ffffff66)", "rgba(ffffff14)" }, angle = 45 },
        inactiveWindowBorderColour = "rgba(ffffff1c)",

        -- Sombra grande e suave, neutra (sem tingir com a cor do tema)
        shadowRange       = 32,
        shadowRenderPower = 3,
        shadowColour      = "rgba(00000050)",
    },

    apply = function(vars)
        -- Parâmetros de blur que o decoration.lua base não expõe via variables
        hl.config({
            decoration = {
                blur = {
                    vibrancy          = 0.25,
                    vibrancy_darkness = 0.2,
                    noise             = 0.015,
                    contrast          = 1.0,
                    brightness        = 1.0,
                },
            },
        })

        -- Painéis do shell em vidro. O Caelestia também liga isso em runtime quando
        -- a transparência está ativa, mas o `hyprctl reload` apaga essa regra; manter
        -- estática aqui evita o painel ficar sem blur depois de trocar de variante.
        hl.layer_rule({ match = { namespace = "caelestia-drawers" }, blur = true, ignore_alpha = 0.3 })
        hl.layer_rule({ match = { namespace = "launcher" }, blur = true, ignore_alpha = 0.3 })
        -- Control Center (Super + C): vidro, e a animação fica com o QML
        hl.layer_rule({ match = { namespace = "caelestia-controlcenter" }, blur = true, ignore_alpha = 0.3, no_anim = true })
        -- Seletor de IDE (Super + I): vidro, e a animação fica com o QML
        hl.layer_rule({ match = { namespace = "caelestia-idepicker" }, blur = true, ignore_alpha = 0.3, no_anim = true })
        -- Command Bar (Super + Space): vidro, e a animação fica com o QML
        hl.layer_rule({ match = { namespace = "caelestia-commandbar" }, blur = true, ignore_alpha = 0.3, no_anim = true })
        -- Helper de atalhos (Super + H, #53): vidro, e a animação fica com o QML
        hl.layer_rule({ match = { namespace = "caelestia-keybindhelper" }, blur = true, ignore_alpha = 0.3, no_anim = true })
        -- Card do sistema (Super + Y): vidro, e a animação fica com o QML
        hl.layer_rule({ match = { namespace = "caelestia-systemcard" }, blur = true, ignore_alpha = 0.3, no_anim = true })
        -- Dock (#12), nas duas variantes: vidro, e a animação fica com o QML. O fundo dela é quase
        -- transparente (22%): com o ignore_alpha padrão (0.3) o painel não seria desfocado.
        hl.layer_rule({ match = { namespace = "caelestia-dock" }, blur = true, ignore_alpha = 0.05, no_anim = true })

        -- Animações mais fluidas, com leve overshoot
        hl.curve("baseSpring", { type = "bezier", points = { { 0.34, 1.25 }, { 0.64, 1 } } })
        hl.curve("baseSmooth", { type = "bezier", points = { { 0.25, 0.8 }, { 0.25, 1 } } })
        hl.animation({ leaf = "windowsIn", enabled = true, speed = 6, bezier = "baseSpring", style = "popin 88%" })
        hl.animation({ leaf = "windowsOut", enabled = true, speed = 4, bezier = "baseSmooth", style = "popin 92%" })
        hl.animation({ leaf = "windowsMove", enabled = true, speed = 6, bezier = "baseSpring" })
        hl.animation({ leaf = "fade", enabled = true, speed = 7, bezier = "baseSmooth" })
        hl.animation({ leaf = "border", enabled = true, speed = 8, bezier = "baseSmooth" })
    end,
}
