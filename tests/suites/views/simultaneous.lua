---@diagnostic disable

local items = require("suite.items")

return {check=function(context)
    items.with_player(function(player, player_table)
        local district = context.classes.District.init()
        player_table.realm:insert(district)
        local factory = context.classes.Factory.init("single-view-without-compact", "sequential")
        district:insert(factory)
        lib.context.set(player, factory)
        main_dialog.rebuild(player, false)
        local ui = player_table.ui_state

        local function find_option(parent)
            for _, child in pairs(parent.children) do
                if child.tags.on_gui_checked_state_changed == "toggle_preference"
                        and child.tags.name == "simultaneous_item_views" then return child end
                local found = find_option(child)
                if found then return found end
            end
        end

        local function toggle_both_states()
            lib.gui.open_dialog(player, {dialog="preferences"})
            local option = find_option(lib.globals.modal_elements(player).modal_frame)
            assert(option, "The simultaneous units option must exist")
            for _, enabled in ipairs{false, true} do
                ui.last_action = nil
                option.state = enabled
                script.get_event_handler(defines.events.on_gui_checked_state_changed){
                    name=defines.events.on_gui_checked_state_changed, tick=game.tick,
                    player_index=player.index, element=option
                }
                assert(player_table.preferences.simultaneous_item_views == enabled)
            end
            lib.gui.close_dialog(player, "cancel")
        end

        assert(ui.compact_elements.name_label == nil)
        toggle_both_states() -- Compact view has never been built.
        assert(ui.compact_elements.compact_frame == nil, "Changing units must not create a compact view")
        compact_dialog.rebuild(player, false)
        toggle_both_states() -- Built but hidden.
        assert(not ui.compact_elements.compact_frame.visible)
        ui.compact_elements.compact_frame.visible = true
        toggle_both_states() -- Visible and ready to refresh.
        ui.compact_elements.compact_frame.destroy()
        toggle_both_states() -- Stale references after destruction.
        player_table.realm:remove(district)
    end)
end}
