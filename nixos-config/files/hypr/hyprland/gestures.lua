local vars = require("variables")
local fn   = require("utils.functions")

hl.config({
    gestures = {
        workspace_swipe_distance                 = 700,
        workspace_swipe_cancel_ratio             = 0.15,
        workspace_swipe_min_speed_to_force       = 5,
        workspace_swipe_direction_lock           = true,
        workspace_swipe_direction_lock_threshold = 10,
        workspace_swipe_create_new               = false, -- só existem os workspaces 1..10
    },
})

-- Vertical, como a animação (#15): o eixo horizontal é das colunas do layout scrolling.
hl.gesture({ fingers = vars.workspaceSwipeFingers, direction = "vertical", action = "workspace" })
-- Layout scrolling (#15): deslizar na horizontal rola a fita de colunas, como no Niri.
hl.gesture({ fingers = vars.scrollMoveFingers, direction = "horizontal", action = "scroll_move" })
hl.gesture({ fingers = vars.gestureFingers, direction = "up", action = "special", workspace_name = "special" })
hl.gesture({
    fingers   = vars.gestureFingers,
    direction = "down",
    action    = fn.toggle("specialws"),
})

-- Sem gesto de suspender (era 4 dedos para baixo): com o swipe de workspace em 4 dedos (#15),
-- um toque torto apagava a máquina. Suspender fica no Super + Shift + L e no menu de sessão.
