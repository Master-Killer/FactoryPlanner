---@diagnostic disable

local helpers = require("helpers")

local function dispatch(player, element)
    lib.globals.ui_state(player).last_action = nil
    script.get_event_handler(defines.events.on_gui_click){name=defines.events.on_gui_click,
        tick=game.tick, player_index=player.index, element=element,
        button=defines.mouse_button_type.left, control=false, alt=false, shift=false}
end

return {check=function(context)
    local player, classes = game.players[1], context.classes
    local player_table = lib.globals.player_table(player)
    local previous_context = lib.flib.deep_copy(player_table.context)
    local previous_preferences = lib.flib.deep_copy(player_table.preferences)
    local district = classes.District.init()
    player_table.realm:insert(district)
    local factory = classes.Factory.init("Composants qualifiés", "simplex")
    factory.quality_future_mode = true
    district:insert(factory)
    lib.context.set(player, factory)
    local normal = prototyper.util.find("qualities", "normal")
    local uncommon = prototyper.util.find("qualities", "uncommon")
    local rare = prototyper.util.find("qualities", "rare")
    local subfloor = classes.Floor.init(2, "simplex")
    factory.top_floor:insert(subfloor)
    local function add_line(floor, recipe_name, machine_quality, module_quality)
        local proto = prototyper.util.find("items", recipe_name, "item")
        local product = classes.FactoryItem.init(proto, "product", normal)
        product.definition.amount = 10
        factory:insert(product)
        local line = classes.Line.init(prototyper.util.find("recipes", recipe_name))
        floor:insert(line)
        line:change_machine_to_proto(player, helpers.find_machine("assembling-machine-2"))
        line.machine.quality_proto = machine_quality
        line.machine.module_set:insert(classes.Module.init(
            prototyper.util.find("modules", "productivity-module", "productivity"), 1, module_quality))
        line.machine:summarize_effects()
        return line
    end
    local first = add_line(subfloor, "iron-gear-wheel", rare, uncommon)
    local second = add_line(factory.top_floor, "electronic-circuit", uncommon, rare)
    solver.update(player, factory)
    assert(not factory.top_floor.solver_error)
    main_dialog.rebuild(player, false)
    compact_dialog.rebuild(player, false)

    local function verify_conversion(scope, floor, skip_done)
        lib.context.set(player, factory)
        lib.context.set(player, floor)
        player_table.preferences.done_column = skip_done
        player_table.preferences.utility_scopes.components = scope
        lib.gui.run_refresh(player, "all")
        local expected = (scope == "Factory" and factory.top_floor or floor):get_component_data(skip_done, nil)
        local count = 0
        for _, group in pairs(expected) do
            for _, component in pairs(group) do
                if component.amount > 0 then count = count + 1 end
            end
        end
        lib.gui.open_dialog(player, {dialog="utility"})
        local modal = lib.globals.modal_elements(player)
        assert(modal.component_factory_button.enabled)
        dispatch(player, modal.component_factory_button)
        local result = lib.context.get(player, "Factory")
        assert(result ~= factory and result.quantity_total and result.top_floor.solver == "simplex")
        assert(result.quality_future_mode, "Retain the source factory's quality assumptions")
        assert(result:count() == count, "Keep separate component qualities and the selected scope")
        for _, group in pairs(expected) do
            for _, component in pairs(group) do
                if component.amount > 0 then
                    local proto = prototyper.util.find("items", component.proto.name, "item")
                    local product = result:find{proto=proto, quality_proto=component.quality_proto}
                    assert(product and product.definition.amount == component.amount,
                        "Preserve exact machine and module quantities with their qualities")
                end
            end
        end
        assert(not result.top_floor.solver_error, tostring(result.top_floor.solver_error))
        for line in result.top_floor:iterator() do
            assert(not line.recipe.proto.custom, "Keep resource sources outside the automatic crafting chain")
        end
    end

    local ok, message = xpcall(function()
        verify_conversion("Factory", factory.top_floor, false)
        verify_conversion("Floor", subfloor, false)
        second.done = true
        verify_conversion("Factory", factory.top_floor, true)
        assert(first.machine.quality_proto == rare and second.machine.quality_proto == uncommon)
        assert(not factory.quantity_total and factory:count() == 2)
        assert(factory:clone(player).quantity_total == false)
    end, debug.traceback)
    if player_table.ui_state.modal_dialog_type then lib.gui.close_dialog(player, "cancel") end
    player_table.realm:remove(district)
    player_table.preferences, player_table.context = previous_preferences, previous_context
    item_views.rebuild_data(player)
    assert(ok, message)
end}
