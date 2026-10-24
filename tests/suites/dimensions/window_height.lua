---@diagnostic disable
local options = require("options")
local function find_height_dropdown(parent)
    for _, child in pairs(parent.children) do
        if child.tags.name == "main_height_percentage" then return child end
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
    dropdown.selected_index = #lib.preferences.main_dimension_percentages
    script.get_event_handler(defines.events.on_gui_selection_state_changed){
        name=defines.events.on_gui_selection_state_changed, tick=game.tick,
        player_index=player.index, element=dropdown}
    assert(preferences.main_height_percentage == 100, "The last option must select full window height")
    local full_height_export = lib.preferences.export(player)
    preferences.main_height_percentage = 90
    assert(lib.preferences.import(player, full_height_export) == nil)
    assert(preferences.main_height_percentage == 100, "Full height must survive preference export/import")

    for _, display in ipairs({{1920,1080,1}, {3840,2160,1}, {3840,2160,2}, {1600,900,1.25}}) do
        local proxy = setmetatable({index=player.index,
            display_resolution={width=display[1],height=display[2]},display_scale=display[3]},
            {__index=function(_, key) return player[key] end})
        local dimensions = main_dialog.get_dimensions(proxy)
        assert(dimensions.height == math.floor(display[2] / display[3]))
    end
    main_dialog.resize(player)
    local root = lib.globals.main_elements(player).main_frame
    local dimensions = main_dialog.get_dimensions(player)
    assert(root.style.minimal_height == dimensions.height and root.style.maximal_height == dimensions.height)
    assert(root.location.y >= 0 and root.location.y < player.display_scale, "Full height must start at the top")
    assert(dropdown.valid and modal.valid, "Resizing must preserve the open preferences")
    lib.gui.close_dialog(player, "cancel")

    local legacy = lib.porter.unpack_export_string(saved)
    legacy.version, legacy.main_height_percentage, legacy.main_width_percentage = 9, nil, nil
    legacy.factory_list_rows, legacy.products_per_row = 0, 8
    assert(lib.preferences.import(player,lib.porter.pack_export_string(legacy)) == nil)
    assert(preferences.main_height_percentage == 100, "Legacy full-window preferences must migrate to 100%")
    assert(lib.preferences.import(player, saved) == nil)
    main_dialog.rebuild(player, false)
    if options.screenshots then
        preferences.main_height_percentage = 100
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
