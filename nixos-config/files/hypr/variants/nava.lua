-- Variante "nava": parte da base (vidro) e muda três coisas:
--   * vidro mais "leitoso" (blur maior e mais vibrancy);
--   * cantos menos arredondados que a base;
--   * um movimento só, calmo: a curva `nava` em todas as animações, sem overshoot.
local base = require("variants.default")

-- O require devolve a tabela em cache: copiar os vars antes de sobrescrever,
-- senão a mudança vaza para a base.
local vars = {}
for k, v in pairs(base.vars) do
    vars[k] = v
end

-- Vidro leitoso
vars.blurSize            = 14
vars.windowOpacity       = 0.80

-- Control Center (#10): só existe no Nava
vars.kbControlCenter     = "SUPER + C"

-- Cantos discretos: os valores originais do Caelestia (a base em vidro usa 22/3)
vars.windowRounding      = 15
vars.windowRoundingPower = 2

return {
    vars = vars,

    apply = function(v)
        -- Herda da base as layer rules de blur e os parâmetros de blur; o que vem
        -- depois sobrescreve.
        base.apply(v)

        hl.config({
            decoration = {
                blur = {
                    vibrancy          = 0.32,
                    vibrancy_darkness = 0.25,
                },
            },
        })

        -- Control Center em vidro; a animação é do próprio QML (curva nava), então sem a do Hyprland.
        hl.layer_rule({ match = { namespace = "caelestia-controlcenter" }, blur = true, ignore_alpha = 0.3, no_anim = true })
        -- Dock (#12) em vidro; a animação também é do QML. O fundo dela é quase transparente (22%):
        -- com o ignore_alpha padrão (0.3) o painel não seria desfocado.
        hl.layer_rule({ match = { namespace = "caelestia-dock" }, blur = true, ignore_alpha = 0.05, no_anim = true })

        -- Movimento único: a mesma curva em tudo (janelas, fade, borda, workspaces e layers).
        hl.curve("nava", { type = "bezier", points = { { 0.2, 0.8 }, { 0.2, 1 } } })

        hl.animation({ leaf = "windowsIn", enabled = true, speed = 5, bezier = "nava", style = "popin 90%" })
        hl.animation({ leaf = "windowsOut", enabled = true, speed = 4, bezier = "nava", style = "popin 94%" })
        hl.animation({ leaf = "windowsMove", enabled = true, speed = 5, bezier = "nava" })

        hl.animation({ leaf = "fade", enabled = true, speed = 5, bezier = "nava" })
        hl.animation({ leaf = "fadeDim", enabled = true, speed = 5, bezier = "nava" })
        hl.animation({ leaf = "fadeLayers", enabled = true, speed = 5, bezier = "nava" })
        hl.animation({ leaf = "border", enabled = true, speed = 6, bezier = "nava" })

        hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "nava", style = "slidefadevert 15%" }) -- vertical (#15)
        hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 4, bezier = "nava", style = "slidefadevert 15%" })

        hl.animation({ leaf = "layersIn", enabled = true, speed = 4, bezier = "nava", style = "slide" })
        hl.animation({ leaf = "layersOut", enabled = true, speed = 4, bezier = "nava", style = "slide" })
    end,
}
