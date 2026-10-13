---@diagnostic disable

local options = script and require("options") or {}

return {
setup=function()
    local style = data.raw["gui-style"].default.fp_amount_label
    for _, property in ipairs{"font_color", "parent_hovered_font_color", "hovered_font_color", "clicked_font_color"} do
        local color = style[property]
        assert(color[1] == 1 and color[2] == 1 and color[3] == 1, property .. " must stay white")
    end
end,
check=function()
    local player = game.players[1]
    local frame = player.gui.screen.add{type="frame", caption="Number formatting", direction="vertical"}
    frame.location = {24, 120}
    local grid = frame.add{type="table", column_count=4}
    for _, case in ipairs{
        {1.999999999, "2"}, {0.701, "0.7"}, {0.705, "0.71"}, {32.04, "32.04"},
        {12e3, "12k"}, {32.04e6, "32.04M"}, {999994, "999.99k"}, {999995, "1M"},
        {234.561, "234.56"}, {0.005, "0.01"}, {1.005, "1.01"}, {-0.705, "-0.71"}
    } do
        local cell = grid.add{type="flow", direction="vertical"}
        cell.add{type="label", caption=tostring(case[1])}
        local button = lib.gui.add_amount_button(cell, {type="sprite-button", sprite="item/iron-plate",
            quality="rare", style="fflib_slot_button_default", number=case[1]})
        assert(button.children[1].children[1].caption == case[2])
    end
    local button = lib.gui.add_amount_button(grid, {type="sprite-button", sprite="item/iron-plate",
        quality="rare", style="fflib_slot_button_default", number=0.701, secondary_number=999994})
    assert(button.children[1].children[1].caption == "999.99k")
    assert(button.children[1].children[2].caption == "0.7")
    local preferences = lib.globals.preferences(player)
    local previous_precision = preferences.number_decimals
    for precision, expected in ipairs{"0.7", "0.72"} do
        preferences.number_decimals = precision
        local cell = grid.add{type="flow", direction="vertical"}
        cell.add{type="label", caption=precision .. " decimal(s)"}
        local precise_button = lib.gui.add_amount_button(cell, {type="sprite-button", sprite="item/iron-plate",
            quality="rare", style="fflib_slot_button_default", number=0.716})
        assert(precise_button.children[1].children[1].caption == expected)
    end
    preferences.number_decimals = previous_precision
    if options.screenshots then
        script.on_nth_tick(603, function()
            script.on_nth_tick(603, nil)
            game.take_screenshot{player=player, show_gui=true, force_render=true,
                resolution={1920,1080}, path="quality-ui/number-formatting.png"}
        end)
        script.on_nth_tick(604, function()
            script.on_nth_tick(604, nil)
            main_dialog.rebuild(player, false)
            lib.gui.open_dialog(player, {dialog="preferences"})
            game.take_screenshot{player=player, show_gui=true, force_render=true,
                resolution={player.display_resolution.width, player.display_resolution.height}, path="quality-ui/number-preferences.png"}
        end)
        script.on_nth_tick(605, function()
            script.on_nth_tick(605, nil)
            lib.gui.close_dialog(player, "cancel")
            frame.destroy()
        end)
    else
        frame.destroy()
    end
end}
