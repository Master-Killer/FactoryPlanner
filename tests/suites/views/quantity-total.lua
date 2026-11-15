---@diagnostic disable

local items = require("suite.items")
local options = require("options")

local function dispatch(player, element)
    lib.globals.ui_state(player).last_action = nil
    script.get_event_handler(defines.events.on_gui_click){name=defines.events.on_gui_click,
        tick=game.tick, player_index=player.index, element=element,
        button=defines.mouse_button_type.left, control=false, alt=false, shift=false}
end

local function find(parent, action, predicate)
    for _, child in pairs(parent.children) do
        if child.tags.on_gui_click == action and (not predicate or predicate(child)) then return child end
        local result = find(child, action, predicate)
        if result then return result end
    end
end

local function capture(context)
    local player = game.players[1]
    local classes = context.classes
    script.on_nth_tick(2, function()
        script.on_nth_tick(2, nil)
        local district = classes.District.init()
        lib.globals.player_table(player).realm:insert(district)
        local factory = classes.Factory.init("100 engrenages", "sequential")
        factory.quantity_total = true
        district:insert(factory)
        lib.context.set(player, factory)
        local target = classes.FactoryItem.init(prototyper.util.find("items", "iron-gear-wheel", "item"))
        target.definition.amount = 100
        factory:insert(target)
        for _, name in ipairs{"iron-gear-wheel", "iron-plate"} do
            local line = classes.Line.init(prototyper.util.find("recipes", name))
            factory.top_floor:insert(line)
            assert(line:change_machine_to_default(player))
        end
        solver.update(player, factory)
        main_dialog.rebuild(player, true)
        lib.gui.run_refresh(player, "all")
        local frame = lib.globals.main_elements(player).main_frame
        frame.visible = true
        player.opened = frame
        main_dialog.center(player)
        local components = options.filter and options.filter:find("Components", 1, true)
        if components then
            factory:set_quantity_total(false, 60)
            solver.update(player, factory)
            lib.gui.run_refresh(player, "all")
            lib.gui.open_dialog(player, {dialog="utility"})
        end
        script.on_nth_tick(8, function()
            script.on_nth_tick(8, nil)
            game.take_screenshot{player=player, show_gui=true, force_render=true,
                resolution=player.display_resolution, path=components
                    and "quality-ui/quantity-total-components.png" or "quality-ui/quantity-total-main.png"}
        end)
    end)
end

return {check=function(context)
    items.with_player(function(player, player_table)
        local classes = context.classes
        local district = classes.District.init()
        player_table.realm:insert(district)
        local factory = classes.Factory.init("Quantités de fabrication", "sequential")
        district:insert(factory)
        lib.context.set(player, factory)
        local target = classes.FactoryItem.init(prototyper.util.find("items", "iron-gear-wheel", "item"))
        target.definition.amount = 2
        factory:insert(target)
        local line = classes.Line.init(prototyper.util.find("recipes", "iron-gear-wheel"))
        factory.top_floor:insert(line)
        assert(line:change_machine_to_default(player))
        solver.update(player, factory)
        player_table.preferences.timescale = 60
        main_dialog.rebuild(player, false)
        compact_dialog.rebuild(player, false)
        lib.gui.run_refresh(player, "all")
        local ui = player_table.ui_state
        local root = ui.main_elements.main_frame
        local total_button = find(root, "change_timescale", function(button) return button.tags.quantity_total end)
        assert(total_button)
        dispatch(player, find(root, "change_timescale", function(button) return button.tags.quantity_total end))
        assert(factory.quantity_total and target:get_defined_amount() == 120)
        assert(ui.views_data.timescale == 1 and ui.views_data.quantity_total)
        assert(item_views.process_item(player, target.proto, 120, 1000) == 120)
        assert(not ui.main_elements.views_flow.table_views.visible)
        assert(not ui.compact_elements.views_flow.table_views.visible)
        local machine = find(root, "act_on_line_machine")
        assert(machine and not machine.children[1], "The machine remains configurable")
        for _, child in pairs(ui.main_elements.item_boxes.ingredient_item_table.children) do
            assert(child.sprite ~= "fp_electricity", "Hide power when displaying total materials")
        end
        lib.gui.open_dialog(player, {dialog="picker", modal_data={item_id=target.id, item_category="product"}})
        local modal = lib.globals.modal_elements(player)
        assert(modal.item_amount_textfield.text == "120")
        assert(not modal.belt_flow.visible and not modal.machine_flow.visible)
        modal.item_amount_textfield.text = "100"
        lib.gui.close_dialog(player, "submit")
        assert(target.definition.amount == 100)
        local plates
        for _, ingredient in pairs(factory.top_floor.ingredients) do
            if ingredient.proto.name == "iron-plate" then plates = ingredient.amount end
        end
        assert(plates == 200, "One hundred gears require two hundred plates without productivity")
        player.clear_cursor()
        lib.cursor.put_into_combinator(player, target.proto, 100, target.quality_proto)
        local blueprint = player.cursor_record or player.cursor_stack
        local filters = blueprint.get_blueprint_entities()[1].control_behavior.sections.sections[1].filters
        assert(filters[1].count == 100, "Copy total quantities without applying the rate period")
        player.clear_cursor()
        for _, case in ipairs{{"ingredient", "iron-plate", 200}, {"product", "iron-gear-wheel", 100}} do
            local button = find(root, "items_to_combinator", function(candidate)
                return candidate.tags.item_category == case[1]
            end)
            assert(button, "A calculated flow needs its combinator button")
            dispatch(player, button)
            blueprint = player.cursor_record or player.cursor_stack
            filters = blueprint.get_blueprint_entities()[1].control_behavior.sections.sections[1].filters
            local found = false
            for _, filter in ipairs(filters) do
                if filter.name == case[2] and filter.count == case[3] then found = true end
            end
            assert(found, "Copy the calculated flow in total quantities")
            player.clear_cursor()
        end
        local copy = factory:clone(player)
        assert(copy.quantity_total and copy.first.definition.amount == 100)
        district.needs_refresh = true
        district:refresh()
        assert(district.item_set.first == nil, "A finite quantity must not contribute to district rates")
        local minute = find(root, "change_timescale", function(button) return button.tags.timescale == 60 end)
        dispatch(player, find(root, "change_timescale", function(button) return button.tags.timescale == 60 end))
        assert(not factory.quantity_total and math.abs(target.definition.amount - 100 / 60) < 1e-9)
        assert(ui.views_data.timescale == 60 and not ui.views_data.quantity_total)
        target.definition = {type="belts", belt_count=1, belt_stack=1,
            belt_proto=defaults.get(player, "belts").proto}
        local expected = target:get_defined_amount() * 60
        solver.update(player, factory)
        dispatch(player, find(root, "change_timescale", function(button) return button.tags.quantity_total end))
        assert(target.definition.type == "amount" and target.definition.amount == expected)
        dispatch(player, find(root, "change_timescale", function(button) return button.tags.timescale == 60 end))
        target.definition = {type="machines", machine_count=3}
        solver.update(player, factory)
        expected = target.amount * 60
        dispatch(player, find(root, "change_timescale", function(button) return button.tags.quantity_total end))
        assert(target.definition.type == "amount" and math.abs(target.definition.amount - expected) < 1e-9)

        dispatch(player, find(root, "change_timescale", function(button) return button.tags.timescale == 60 end))
        player_table.preferences.utility_scopes.components = "Factory"
        local expected_components = factory.top_floor:get_component_data(false, nil)
        lib.gui.open_dialog(player, {dialog="utility"})
        modal = lib.globals.modal_elements(player)
        assert(modal.component_factory_button.enabled)
        dispatch(player, modal.component_factory_button)
        local generated = lib.context.get(player, "Factory")
        assert(generated ~= factory and generated.quantity_total)
        assert(generated.top_floor:count() > 0, "The action must create recipes, not only objectives")
        local ore = false
        for _, ingredient in pairs(generated.top_floor.ingredients) do
            if ingredient.proto.name == "iron-ore" and ingredient.amount > 0 then ore = true end
        end
        assert(ore, "Expand the unambiguous crafting chain down to raw materials")
        for _, group in pairs(expected_components) do
            for _, component in pairs(group) do
                if component.amount > 0 then
                    local proto = prototyper.util.find("items", component.proto.name, "item")
                    local product = generated:find{proto=proto, quality_proto=component.quality_proto}
                    assert(product and product:get_defined_amount() == component.amount,
                        "Keep the full displayed component quantity")
                end
            end
        end
        assert(factory:count() == 1 and not factory.quantity_total, "Preserve the source factory")
        lib.context.set(player, factory)
        lib.gui.run_refresh(player, "all")
        assert(not ui.views_data.quantity_total and ui.main_elements.views_flow.table_views.visible)
        copy.blueprints_inventory.destroy()
        player_table.realm:remove(district)
    end)
    if options.screenshots then capture(context) end
end}
