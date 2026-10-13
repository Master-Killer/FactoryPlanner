---@diagnostic disable

local function with_player(check)
    local player = game.players[1]
    local player_table = lib.globals.player_table(player)
    local old_preferences, old_ui, old_context = player_table.preferences, player_table.ui_state, player_table.context
    player_table.preferences = lib.flib.deep_copy(old_preferences)
    player_table.preferences.item_views = item_views.default_preferences()
    player_table.preferences.simultaneous_item_views = true
    player_table.ui_state = lib.flib.deep_copy(old_ui)
    player_table.ui_state.main_elements, player_table.ui_state.compact_elements = {}, {}
    player_table.context = lib.flib.deep_copy(old_context)
    item_views.rebuild_data(player)
    local ok, message = xpcall(check, debug.traceback, player, player_table)
    local ui = player_table.ui_state
    if ui.modal_dialog_type then lib.gui.close_dialog(player, "cancel") end
    for _, frame in pairs{ui.main_elements.main_frame, ui.compact_elements.compact_frame} do
        if frame.valid then frame.destroy() end
    end
    player_table.preferences, player_table.ui_state, player_table.context = old_preferences, old_ui, old_context
    assert(ok, message)
end

return {
    with_player = with_player,
    formatting = {check=function()
        with_player(function(player, player_table)
            local prefs = player_table.preferences
            prefs.timescale = 1
            item_views.rebuild_data(player)
            local data = player_table.ui_state.views_data
            -- Supply a prepared capacity to exercise formatting even in the base-only test world.
            data.views.rockets_per_timescale.lift_capacity = 1000
            local item = {type="item", stack_size=50, weight=10}
            local cases = {
                {"items_per_timescale", 1, "item"},
                {"throughput", 1 / data.views.throughput.multiplier, prefs.belts_or_lanes:sub(1, -2)},
                {"items_per_second_per_machine", 2, "item", 2},
                {"stacks_per_timescale", 50, "stack"},
                {"wagons_per_timescale", data.views.wagons_per_timescale.cargo_capacity * 50, "wagon"},
                {"rockets_per_timescale", 100, "rocket"}
            }
            for _, case in ipairs(cases) do
                prefs.item_views.selected.primary = case[1]
                for _, value in ipairs{
                    {0, 0, "0"}, {1, 1, "1"}, {1.000000001, 1.000000001, "1"}, {2, 2, "2"},
                    {32.00001, 32.00001, "32"}, {32.004, 32.004, "32"}, {32.006, 32.006, "32.01"},
                    {32.04, 32.04, "32.04"}, {0.00001, 0.00001, "0"}
                } do
                    local amount, tooltip = item_views.process_item(player, item, case[2] * value[1], case[4])
                    assert(math.abs(amount - value[2]) < 1e-9, "Match button to tooltip precision in " .. case[1])
                    assert(tooltip[2] == value[3], "Keep tooltip precision across all views")
                    assert(tooltip[4][1] == "fp.pl_" .. case[3])
                    assert(tooltip[4][2] == (tonumber(value[3]) == 1 and 1 or 2), "Pluralize the displayed value")
                end
            end

            prefs.item_views.selected.primary = "items_per_second_per_machine"
            local _, without_machine = item_views.process_item(player, item, 1)
            local _, with_machine = item_views.process_item(player, item, 1, 1)
            assert(not serpent.line(without_machine):find("fp.pl_machine", 1, true))
            assert(serpent.line(with_machine):find("fp.pl_machine", 1, true))
            local amount, tooltip = item_views.process_item(player, item, 1, 0)
            assert(amount == 0 and tooltip == nil)
            _, tooltip = item_views.process_item(player, {type="fluid"}, 1)
            assert(tooltip[4][1] == "fp.l_fluid")

            prefs.item_views.selected.primary = "stacks_per_timescale"
            amount, tooltip = item_views.process_item(player, {type="fluid"}, 1)
            assert(amount == nil and tooltip[1] == "fp.fluid_item")
            prefs.item_views.selected.primary = "rockets_per_timescale"
            amount, tooltip = item_views.process_item(player, {type="item", weight=1001}, 1)
            assert(amount == nil and tooltip[1] == "fp.item_too_heavy")

            prefs.item_views.selected = {primary="items_per_timescale", secondary="stacks_per_timescale"}
            local secondary
            amount, tooltip, secondary = item_views.process_item(player, item, 100)
            assert(amount == 2 and secondary == 100)
            assert(tooltip[2][2] == "100" and tooltip[4][2] == "2", "Tooltips follow upper/main number order")
            amount, tooltip, secondary = item_views.process_item(player, {type="fluid"}, 100)
            assert(amount == nil and secondary == 100 and tooltip[4][1] == "fp.fluid_item")
            amount, tooltip, secondary = item_views.process_item(player, {type="entity", fixed_unit="units"}, 100)
            assert(amount == 100 and secondary == nil, "Entity amounts must not be duplicated")
            amount, tooltip, secondary = item_views.process_item(player, item, 100.00001)
            assert(math.abs(amount - 2.0000002) < 1e-9 and secondary == 100.00001, "Retain raw values until display scaling")
            amount, tooltip, secondary = item_views.process_item(player, item, 1e-12)
            assert(amount == -1 and tooltip == nil and secondary == nil)
            amount, tooltip, secondary = item_views.process_item(player, item, 0)
            assert(amount == 0 and secondary == 0)

            prefs.timescale = 60
            item_views.rebuild_data(player)
            prefs.item_views.selected = {primary="items_per_timescale"}
            for _, proto in ipairs{item, {type="fluid"}, {type="entity"}, {type="entity", fixed_unit="units"}} do
                local rate = proto.fixed_unit and 32.00001 or 32.00001 / 60
                amount, tooltip = item_views.process_item(player, proto, rate)
                assert(math.abs(amount - 32.00001) < 1e-9 and tooltip[2] == "32", "Round after applying the view's timescale")
            end
        end)
    end},
    selection = {check=function(context)
        with_player(function(player, player_table)
            local district = context.classes.District.init()
            player_table.realm:insert(district)
            local factory = context.classes.Factory.init("item-view-selection", "sequential")
            district:insert(factory)
            lib.context.set(player, factory)
            main_dialog.rebuild(player, false)
            compact_dialog.rebuild(player, false)
            local ui, prefs = player_table.ui_state, player_table.preferences.item_views

            local function dispatch(element, event_name)
                ui.last_action = nil
                script.get_event_handler(event_name){
                    name=event_name, tick=game.tick, player_index=player.index, element=element,
                    button=defines.mouse_button_type.left, control=false, alt=false, shift=false
                }
            end

            local function assert_selection(name, second)
                assert(prefs.selected.primary == name)
                assert(prefs.selected.secondary == second)
                for _, elements in ipairs{ui.main_elements, ui.compact_elements} do
                    local selected = 0
                    for _, button in pairs(elements.views_flow.table_views.children) do
                        if button.toggled then
                            assert((button.tags.view_name == name or button.tags.view_name == second) and button.visible)
                            selected = selected + 1
                        end
                    end
                    assert(selected == (second and 2 or 1), "Both selectors must keep the named selections")
                end
            end

            local function find_element(parent, handler, index)
                for _, child in pairs(parent.children) do
                    local tags = child.tags
                    if (tags.on_gui_click == handler and tags.index == index and tags.direction == "up")
                            or (tags.on_gui_checked_state_changed == handler and tags.name == index)
                            or (tags.on_gui_selection_state_changed == handler and tags.name == index) then
                        return child
                    end
                    local found = find_element(child, handler, index)
                    if found then return found end
                end
            end

            dispatch(ui.main_elements.views_flow.table_views.children[2], defines.events.on_gui_click)
            assert_selection("items_per_timescale", "throughput")
            assert(not ui.main_elements.views_flow.table_views.children[3].enabled)
            dispatch(ui.main_elements.views_flow.table_views.children[3], defines.events.on_gui_click)
            assert_selection("items_per_timescale", "throughput")
            dispatch(ui.main_elements.views_flow.table_views.children[1], defines.events.on_gui_click)
            assert_selection("throughput")
            dispatch(ui.main_elements.views_flow.table_views.children[2], defines.events.on_gui_click)
            assert_selection("throughput")
            local amount = item_views.process_item(player, {type="item"}, defaults.get(player, "belts").proto.throughput)

            lib.gui.open_dialog(player, {dialog="preferences"})
            local function move_up(index)
                local button = find_element(lib.globals.modal_elements(player).views_table, "move_preferences_view", index)
                assert(button and button.enabled)
                dispatch(button, defines.events.on_gui_click)
            end
            move_up(2) -- move the selected view
            assert(prefs.views[1].name == "throughput")
            assert_selection("throughput")
            move_up(2) -- move another view across the selection
            assert(prefs.views[2].name == "throughput")
            assert_selection("throughput")
            assert(item_views.process_item(player, {type="item"}, defaults.get(player, "belts").proto.throughput) == amount,
                "Reordering must retain the view used to format items")

            local checkbox = find_element(lib.globals.modal_elements(player).views_table, "toggle_preference_view", "throughput")
            assert(checkbox and checkbox.enabled)
            checkbox.state = false
            dispatch(checkbox, defines.events.on_gui_checked_state_changed)
            assert_selection("items_per_timescale")
            lib.gui.close_dialog(player, "cancel")

            for _, compact in ipairs{false, true} do
                ui.compact_view = compact
                local elements = compact and ui.compact_elements or ui.main_elements
                dispatch(elements.views_flow.table_views.children[1], defines.events.on_gui_click)
                assert_selection("items_per_timescale")
                dispatch(elements.views_flow.table_views.children[3], defines.events.on_gui_click)
                assert_selection("items_per_timescale", "items_per_second_per_machine")
                dispatch(elements.views_flow.table_views.children[1], defines.events.on_gui_click)
                assert_selection("items_per_second_per_machine")
                dispatch(elements.views_flow.table_views.children[1], defines.events.on_gui_click)
                assert_selection("items_per_timescale", "items_per_second_per_machine")
                dispatch(elements.views_flow.table_views.children[3], defines.events.on_gui_click)
                assert_selection("items_per_timescale")
            end
            lib.gui.open_dialog(player, {dialog="preferences"})
            local option = find_element(lib.globals.modal_elements(player).modal_frame,
                "toggle_preference", "simultaneous_item_views")
            assert(option and option.state, "The option must be exposed in preferences")
            option.state = false
            dispatch(option, defines.events.on_gui_checked_state_changed)
            assert(player_table.preferences.simultaneous_item_views == false)
            lib.gui.close_dialog(player, "cancel")
            assert_selection("items_per_timescale")
            for _, compact in ipairs{false, true} do
                ui.compact_view = compact
                local elements = compact and ui.compact_elements or ui.main_elements
                dispatch(elements.views_flow.table_views.children[3], defines.events.on_gui_click)
                assert_selection("items_per_second_per_machine")
                assert(elements.views_flow.table_views.children[1].enabled)
                dispatch(elements.views_flow.table_views.children[1], defines.events.on_gui_click)
                assert_selection("items_per_timescale")
            end
            prefs.selected.secondary = "throughput"
            local _, _, second = item_views.process_item(player, {type="item"}, 100, 1)
            assert(second == nil, "Single mode must suppress a stored secondary value")
            item_views.rebuild_data(player)
            assert_selection("items_per_timescale")
            lib.gui.open_dialog(player, {dialog="preferences"})
            local decimals = find_element(lib.globals.modal_elements(player).modal_frame,
                "choose_preference", "number_decimals")
            assert(decimals and decimals.selected_index == 2)
            local target = context.classes.FactoryItem.init(prototyper.util.find("items", "iron-plate", "item"))
            target.definition.amount = player_table.preferences.timescale
            target.amount = 0.9996
            factory:insert(target)
            for _, precision in ipairs{1, 2} do
                decimals.selected_index = precision
                dispatch(decimals, defines.events.on_gui_selection_state_changed)
                assert(player_table.preferences.number_decimals == precision)
                local product_button = ui.main_elements.item_boxes.product_item_table.children[1]
                assert(product_button.style.name == "fflib_slot_button_yellow", "Rounding a percentage to 100 must not hide a deficit")
                assert(target.amount == 0.9996, "Changing display precision must not change calculated amounts")
                local _, tooltip = item_views.process_item(player, {type="item"}, 0.716 / player_table.preferences.timescale)
                assert(tooltip[2] == lib.format.decimal(0.716, precision))
                local button = lib.gui.add_amount_button(player.gui.screen,
                    {type="sprite-button", sprite="item/iron-plate", number=0.716})
                assert(button.children[1].children[1].caption == lib.format.decimal(0.716, precision))
                button.destroy()
            end
            lib.gui.close_dialog(player, "cancel")
            local exported = lib.preferences.export(player)
            player_table.preferences.simultaneous_item_views = true
            assert(lib.preferences.import(player, exported) == nil)
            assert(player_table.preferences.simultaneous_item_views == false)
            assert(player_table.preferences.number_decimals == 2)
            local old_export = lib.porter.unpack_export_string(exported)
            old_export.version, old_export.simultaneous_item_views, old_export.number_decimals = 5, nil, nil
            player_table.preferences.simultaneous_item_views = true
            assert(lib.preferences.import(player, lib.porter.pack_export_string(old_export)) == nil)
            assert(player_table.preferences.simultaneous_item_views == false, "Older exports restore single mode")
            assert(player_table.preferences.number_decimals == 2)
            old_export.version, old_export.simultaneous_item_views = 6, true
            assert(lib.preferences.import(player, lib.porter.pack_export_string(old_export)) == nil)
            assert(player_table.preferences.number_decimals == 2 and player_table.preferences.simultaneous_item_views)
            local invalid = lib.porter.unpack_export_string(exported)
            for _, value in ipairs{0, 3, 4, -1, 1.5, "2"} do
                invalid.number_decimals = value
                assert(lib.preferences.import(player, lib.porter.pack_export_string(invalid)) == "unpacking_failure")
            end
            player_table.preferences.number_decimals = nil
            lib.preferences.reload(player_table)
            assert(player_table.preferences.number_decimals == 2)
            player_table.preferences.simultaneous_item_views = nil
            lib.preferences.reload(player_table)
            assert(player_table.preferences.simultaneous_item_views == false, "Missing preferences default to single mode")
            player_table.preferences.simultaneous_item_views = true
            lib.preferences.reload(player_table)
            assert(player_table.preferences.simultaneous_item_views == true, "Reload preserves explicit opt-in")
            player_table.realm:remove(district)
        end)
    end}
}
