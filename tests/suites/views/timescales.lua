---@diagnostic disable

local items = require("suite.items")
local options = require("options")

local function capture(context)
    script.on_nth_tick(2, function()
        script.on_nth_tick(2, nil)
        local player = game.players[1]
        local player_table = lib.globals.player_table(player)
        player_table.preferences.timescale = 3600
        local district = context.classes.District.init()
        player_table.realm:insert(district)
        local factory = context.classes.Factory.init("Production par heure", "sequential")
        district:insert(factory)
        lib.context.set(player, factory)
        main_dialog.rebuild(player, true)
        player_table.ui_state.main_elements.main_frame.visible = true
        main_dialog.center(player)
        compact_dialog.rebuild(player, true)
        player_table.ui_state.compact_elements.compact_frame.visible = true
        script.on_nth_tick(8, function()
            script.on_nth_tick(8, nil)
            game.take_screenshot{player=player,show_gui=true,force_render=true,
                resolution={player.display_resolution.width,player.display_resolution.height},
                path="quality-ui/timescale-views.png"}
        end)
    end)
end

return {check=function(context)
    items.with_player(function(player, player_table)
        local district = context.classes.District.init()
        player_table.realm:insert(district)
        local factory = context.classes.Factory.init("timescale-selection", "sequential")
        district:insert(factory)
        local target = context.classes.FactoryItem.init(prototyper.util.find("items", "iron-plate", "item"))
        target.definition.amount = 2
        factory:insert(target)
        lib.context.set(player, factory)
        main_dialog.rebuild(player, false)
        local ui, prefs = player_table.ui_state, player_table.preferences

        local function verify(scale)
            assert(prefs.timescale == scale and ui.views_data.timescale == scale)
            assert(target:get_defined_amount() == 2, "Changing periods must preserve the objective's rate")
            for _, elements in ipairs{ui.main_elements, ui.compact_elements} do
                if elements.views_flow then
                    local selected = 0
                    for _, button in pairs(elements.views_flow.table_timescales.children) do
                        if button.toggled then
                            selected = selected + 1
                            assert(button.tags.timescale == scale)
                        end
                    end
                    assert(selected == 1, "Both selectors must show the same single period")
                end
            end
            prefs.item_views.selected = {primary="items_per_timescale"}
            local amount, tooltip = item_views.process_item(player, {type="item", stack_size=50}, 2)
            assert(amount == 2 * scale)
            assert(tooltip[5][3][1] == "fp.unit_" .. lib.gui.timescale_as_string(scale))
            for _, name in ipairs{"stacks_per_timescale", "wagons_per_timescale", "rockets_per_timescale"} do
                assert(serpent.line(ui.views_data.views[name].caption):find("fp.unit_" .. lib.gui.timescale_as_string(scale), 1, true))
            end
            prefs.item_views.selected = {primary="items_per_second_per_machine"}
            assert(item_views.process_item(player, {type="item"}, 2, 2) == 1, "Explicit per-second machine rates keep their unit")
        end

        local function click(elements, index)
            ui.last_action = nil
            script.get_event_handler(defines.events.on_gui_click){name=defines.events.on_gui_click,
                tick=game.tick, player_index=player.index, element=elements.views_flow.table_timescales.children[index],
                button=defines.mouse_button_type.left, control=false, alt=false, shift=false}
        end

        click(ui.main_elements, 3) -- No compact view exists yet.
        verify(3600)
        assert(ui.compact_elements.compact_frame == nil)
        compact_dialog.rebuild(player, true)
        for _, elements in ipairs{ui.main_elements, ui.compact_elements} do
            for index, scale in ipairs{1, 60, 3600} do
                click(elements, index)
                verify(scale)
            end
        end
        local exported = lib.preferences.export(player)
        prefs.timescale = 1
        assert(lib.preferences.import(player, exported) == nil and prefs.timescale == 3600)
        lib.preferences.reload(player_table)
        prefs = player_table.preferences
        assert(prefs.timescale == 3600)
        main_dialog.rebuild(player, false)
        compact_dialog.rebuild(player, true)
        verify(3600)
        local invalid = lib.porter.unpack_export_string(exported)
        invalid.timescale = 120
        assert(lib.preferences.import(player, lib.porter.pack_export_string(invalid)) == "unpacking_failure")
        invalid.timescale, invalid.version = 60, 7
        assert(lib.preferences.import(player, lib.porter.pack_export_string(invalid)) == nil)
        ui.main_elements.main_frame.destroy()
        ui.main_elements = {}
        click(ui.compact_elements, 3) -- Main view has been destroyed.
        verify(3600)
        player_table.realm:remove(district)
    end)
    if options.screenshots then capture(context) end
end}
