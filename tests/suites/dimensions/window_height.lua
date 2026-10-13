---@diagnostic disable

local options = require("options")

local function find_height_dropdown(parent)
    for _, child in pairs(parent.children) do
        if child.tags.name == "factory_list_rows" then return child end
        local found = find_height_dropdown(child)
        if found then return found end
    end
end

return {check=function()
    local player = game.players[1]
    local preferences = lib.globals.preferences(player)
    local saved = lib.preferences.export(player)
    main_dialog.rebuild(player, false)
    lib.gui.open_dialog(player, {dialog="preferences"})
    local modal = lib.globals.modal_elements(player).modal_frame
    local dropdown = find_height_dropdown(modal)
    assert(dropdown, "Interface height must remain available in preferences")
    dropdown.selected_index = #lib.preferences.factory_list_rows_options
    script.get_event_handler(defines.events.on_gui_selection_state_changed){
        name=defines.events.on_gui_selection_state_changed, tick=game.tick,
        player_index=player.index, element=dropdown}
    assert(preferences.factory_list_rows == 0, "The last option must select full window height")
    modal = lib.globals.modal_elements(player).modal_frame
    dropdown = find_height_dropdown(modal)
    assert(dropdown.selected_index == #lib.preferences.factory_list_rows_options)

    local full_height_export = lib.preferences.export(player)
    preferences.factory_list_rows = 32
    assert(lib.preferences.import(player, full_height_export) == nil)
    assert(preferences.factory_list_rows == 0, "Full height must survive preference export/import")

    local root = lib.globals.main_elements(player).main_frame
    local overhead = MAGIC_NUMBERS.title_bar_height + MAGIC_NUMBERS.district_info_height
        + 3 * MAGIC_NUMBERS.frame_spacing
    -- Exercise display changes against real GUI elements without changing the user's display.
    for _, display in ipairs({{1920,1080,1}, {3840,2160,1}, {3840,2160,2}, {1600,900,1.25}}) do
        local proxy = setmetatable({index=player.index,
            display_resolution={width=display[1],height=display[2]},display_scale=display[3]},
            {__index=function(_, key) return player[key] end})
        main_dialog.resize(proxy)
        local dimensions = lib.globals.ui_state(player).main_dialog_dimensions
        assert(dimensions.height == math.floor(display[2] / display[3]))
        assert(root.style.minimal_height == dimensions.height and root.style.maximal_height == dimensions.height)
        assert(lib.globals.main_elements(player).factory_list.frame.style.minimal_height == dimensions.height - overhead)
        assert(root.location.y >= 0 and root.location.y < display[3], "Full height must start at the top")
        assert(root.valid and dropdown.valid and modal.valid, "Resizing must preserve the open preferences")
    end
    main_dialog.resize(player)
    lib.gui.close_dialog(player, "cancel")
    assert(lib.preferences.import(player, saved) == nil)
    preferences.factory_list_rows = 32
    main_dialog.rebuild(player, false)
    local expected = 32 * MAGIC_NUMBERS.list_element_height + MAGIC_NUMBERS.subheader_height + overhead
    assert(lib.globals.ui_state(player).main_dialog_dimensions.height == expected,
        "Fixed row heights must retain their existing dimensions")
    assert(lib.preferences.import(player, saved) == nil)
    main_dialog.rebuild(player, false)
    if options.screenshots then
        preferences.factory_list_rows = 0
        main_dialog.rebuild(player, false)
        script.on_nth_tick(8, function()
            script.on_nth_tick(8, nil)
            lib.globals.main_elements(player).main_frame.visible = true
            main_dialog.center(player)
            game.take_screenshot{player=player,show_gui=true,force_render=true,
                resolution={player.display_resolution.width,player.display_resolution.height},
                path="quality-ui/full-height.png"}
        end)
    end
end}
