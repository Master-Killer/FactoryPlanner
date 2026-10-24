---@diagnostic disable

local items = require("suite.items")
local helpers = require("helpers")

local function dispatch(player, element, event_name, control, shift, input)
    lib.globals.ui_state(player).last_action = nil
    script.get_event_handler(event_name){name=event_name, tick=game.tick,
        player_index=player.index, element=element, input_name=input,
        button=control and defines.mouse_button_type.right or defines.mouse_button_type.left,
        control=control or false, shift=shift or false, alt=false,
        cursor_display_location={x=100,y=100}}
end

local function fixture(context, player, player_table)
    local c = context.classes
    local district = c.District.init()
    player_table.realm:insert(district)
    local factory = c.Factory.init("restored-shortcuts", "sequential")
    district:insert(factory)
    local target = c.FactoryItem.init(prototyper.util.find("items", "iron-gear-wheel", "item"))
    target.definition.amount = 1
    factory:insert(target)
    local line = c.Line.init(prototyper.util.find("recipes", "iron-gear-wheel"), "produce")
    factory.top_floor:insert(line)
    line:change_machine_to_proto(player, helpers.find_machine("assembling-machine-2"))
    lib.context.set(player, factory)
    solver.update(player, factory)
    main_dialog.rebuild(player, false)
    return district, factory, line
end

return {
    cycle = {check=function(context)
        items.with_player(function(player, player_table)
            local prefs, ui = player_table.preferences.item_views, player_table.ui_state
            for _, preference in ipairs(prefs.views) do
                preference.enabled = preference.name == "items_per_timescale" or preference.name == "throughput"
            end
            ui.views_data = nil
            dispatch(player, nil, "fp_cycle_production_views")
            assert(prefs.selected.primary == "throughput" and prefs.selected.secondary == nil)
            dispatch(player, nil, "fp_reverse_cycle_production_views")
            assert(prefs.selected.primary == "items_per_timescale")
            local district = fixture(context, player, player_table)
            compact_dialog.rebuild(player, true)
            for _, compact in ipairs{false,true} do
                ui.compact_view = compact
                prefs.selected = {primary="items_per_timescale", secondary="throughput"}
                dispatch(player, nil, "fp_cycle_production_views")
                assert(prefs.selected.primary == "throughput" and prefs.selected.secondary == nil)
                for _, elements in ipairs{ui.main_elements,ui.compact_elements} do
                    local count = 0
                    for _, button in pairs(elements.views_flow.table_views.children) do
                        if button.toggled then count=count+1; assert(button.tags.view_name=="throughput") end
                    end
                    assert(count==1, "Cycling must select one view in both interfaces")
                end
                dispatch(player, nil, "fp_cycle_production_views")
                assert(prefs.selected.primary == "items_per_timescale", "Forward cycling must wrap and skip disabled views")
                dispatch(player, nil, "fp_reverse_cycle_production_views")
                assert(prefs.selected.primary == "throughput", "Reverse cycling must wrap")
            end
            for _, preference in ipairs(prefs.views) do preference.enabled=false end
            dispatch(player, nil, "fp_cycle_production_views")
            assert(prefs.selected.primary=="items_per_timescale" and prefs.selected.secondary==nil)
            player_table.realm:remove(district)
        end)
    end},
    actions = {check=function(context)
        items.with_player(function(player, player_table)
            local district, factory, line = fixture(context, player, player_table)
            defaults.set(player,"machines",{prototype="assembling-machine-1",quality="normal",modules={}},
                line.recipe.proto.combined_category)
            local saved_default = serpent.line(defaults.get(player,"machines",line.recipe.proto.combined_category))
            local module=context.classes.Module.init(prototyper.util.find("modules","speed-module","speed"),1,
                defaults.get_fallback("qualities").proto)
            line.machine.module_set:insert(module)
            local button = player.gui.screen.add{type="sprite-button",tags={mod="fp",
                on_gui_click="act_on_line_machine", machine_id=line.machine.id, flags={archived=false}}}
            dispatch(player,button,defines.events.on_gui_click,true)
            assert(line.machine.proto.name=="assembling-machine-1")
            assert(line.machine.module_set:count()==0,"Reset must restore the configured default modules")
            line:change_machine_to_proto(player,helpers.find_machine("assembling-machine-2"))
            button.tags={mod="fp",on_gui_click="act_on_line_machine",machine_id=line.machine.id,flags={archived=true}}
            dispatch(player,button,defines.events.on_gui_click,true)
            assert(line.machine.proto.name=="assembling-machine-2", "Archived machines must not be reset")
            button.tags={mod="fp",on_gui_click="act_on_line_machine",machine_id=line.machine.id,flags={archived=false}}
            local menu_action
            modal_dialog.open_context_menu(player,button.tags,"act_on_line_machine",
                GUI_HANDLERS.act_on_line_machine.actions,{x=100,y=100})
            for _, child in pairs(player_table.ui_state.context_menu.children[1].children) do
                if child.tags.action=="reset_to_default" then menu_action=child end
            end
            assert(menu_action and menu_action.enabled)
            dispatch(player,menu_action,defines.events.on_gui_click)
            assert(line.machine.proto.name=="assembling-machine-1")
            assert(serpent.line(defaults.get(player,"machines",line.recipe.proto.combined_category))==saved_default,
                "Resetting a machine must not save new defaults")
            button.destroy()

            for _, handler in ipairs{"act_on_line_item","act_on_line_fuel"} do
                assert(GUI_HANDLERS[handler].shortcuts["control-left"][1].name=="add_recipe_below")
                for _, action in pairs(GUI_HANDLERS[handler].actions) do
                    if action.name=="edit_temperature" then assert(action.binding_string==nil) end
                end
            end
            assert(GUI_HANDLERS.act_on_line_item.shortcuts["shift-left"]==nil,
                "Temperature pasting must remain a menu action only")
            button=player.gui.screen.add{type="sprite-button",tags={mod="fp",on_gui_click="act_on_line_item",
                line_id=line.id,item_category="ingredient",item_index=1,flags={ingredient=true,archived=false,can_produce=true}}}
            player_table.ui_state.last_action=nil
            script.get_event_handler(defines.events.on_gui_click){name=defines.events.on_gui_click,tick=game.tick,
                player_index=player.index,element=button,button=defines.mouse_button_type.left,
                control=true,shift=false,alt=false}
            if player_table.ui_state.modal_dialog_type=="recipe" then
                assert(lib.globals.modal_data(player).add_after_line_id==line.id,
                    "The recipe picker must target the position immediately below the line")
                lib.gui.close_dialog(player,"cancel")
            else
                assert(line.next and line.next.recipe.proto.name=="iron-plate",
                    "Ctrl-left must add the ingredient recipe immediately below its line")
            end
            button.destroy()
            player_table.realm:remove(district)
        end)
    end}
}
