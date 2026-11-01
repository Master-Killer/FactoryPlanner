---@diagnostic disable

local helpers = require("helpers")
local options = script and require("options") or {}
local migrator = script and require("__factoryplanner__.backend.migrations.migrator")

return {
    setup = function()
        for _, source in ipairs{"iron-ore", "copper-ore"} do
            data:extend{{type="recipe", name="test-weight-" .. source, enabled=true, energy_required=1,
                ingredients={{type="item", name=source, amount=1}},
                results={{type="item", name="iron-plate", amount=1}}}}
        end
    end,
    check = function(context)
        local c, player = context.classes, game.players[1]
        player.force.research_all_technologies()
        local district = c.District.init()
        lib.globals.player_table(player).realm:insert(district)
        local factory = c.Factory.init("quality-simplex-weights", "simplex")
        factory:set_adjustable_blocks(false)
        factory.simplex_compatibility = "legacy"
        district:insert(factory)
        lib.context.set(player, factory)
        local rare = prototyper.util.find("qualities", "rare")
        local iron = prototyper.util.find("items", "iron-ore", "item")
        local target = c.FactoryItem.init(prototyper.util.find("items", "iron-plate", "item"), "product", rare)
        target.definition.amount = 1
        factory:insert(target)
        local lines = {}
        for _, source in ipairs{"iron-ore", "copper-ore"} do
            local line = c.Line.init(prototyper.util.find("recipes", "test-weight-" .. source))
            line.recipe.quality_proto = rare
            factory.top_floor:insert(line)
            line:change_machine_to_proto(player, helpers.find_machine("assembling-machine-2"))
            lines[source] = line
        end
        local weights = factory.top_floor.simplex_item_weights
        weights[1] = {proto=iron, weight=2}
        solver.update(player, factory)
        assert(helpers.approx(target.amount, 1) and lines["iron-ore"].machine.amount > 0
            and math.abs(lines["copper-ore"].machine.amount) < 1e-12,
            "Positive base-item weights must favor importing the qualified ingredient")
        weights[1].weight = -2
        solver.update(player, factory)
        assert(helpers.approx(target.amount, 1) and math.abs(lines["iron-ore"].machine.amount) < 1e-12
            and lines["copper-ore"].machine.amount > 0,
            "Changing a weight must replace the cached solution for qualified alternatives: status="
                .. tostring(factory.top_floor.solver_error) .. "; target=" .. target.amount
                .. "; iron=" .. lines["iron-ore"].machine.amount .. "; copper=" .. lines["copper-ore"].machine.amount)
        factory:set_flow_constraint("item@4:rare/iron-plate", "balance")
        solver.update(player, factory)
        assert(helpers.approx(target.amount, 1) and lines["copper-ore"].machine.amount > 0,
            "A weight must preserve production goals under explicit qualified flow constraints: status=" .. tostring(factory.top_floor.solver_error)
                .. "; target=" .. target.amount .. "; iron=" .. lines["iron-ore"].machine.amount)
        factory:set_flow_constraint("item@4:rare/iron-plate", nil)
        local clone = factory:clone(player)
        assert(clone.top_floor.simplex_item_weights[1].weight == -2)
        clone.top_floor.simplex_item_weights[1].weight = 3
        assert(weights[1].weight == -2, "Cloned weights must be independent")
        local imported, err = lib.porter.process_export_string(player, lib.porter.generate_export_string({factory}))
        assert(imported and not err and imported.factories[1].top_floor.simplex_item_weights[1].weight == -2)

        -- Earlier development versions are numerically newer than the official migration.
        local packed = factory:pack(false)
        packed.top_floor.simplex_item_weights = nil
        for _, line in pairs(packed.top_floor.lines) do line.recipe.production_type = "consume" end
        migrator.migrate_export_table{export_modset={factoryplanner="2.2.17"}, factories={packed}}
        local restored = c.Factory.unpack(packed)
        assert(restored:validate(player) and #restored.top_floor.simplex_item_weights == 0
            and restored.top_floor.first.recipe.quality_proto.name == "rare",
            "A previous development export must migrate without losing recipe quality")
        for _, line in pairs(packed.top_floor.lines) do assert(line.recipe.production_type == nil) end

        main_dialog.rebuild(player, false)
        lib.gui.run_refresh(player, "all")
        solver_bar.add_item_weight(player, iron)
        assert(#weights == 1, "Adding an existing weight must not duplicate it")
        local root = lib.globals.main_elements(player).main_frame
        local function find(parent, action)
            for _, child in pairs(parent.children) do
                if child.tags.on_gui_click == action then return child end
                local found = find(child, action)
                if found then return found end
            end
        end
        assert(find(root, "switch_simplex_flow") and find(root, "change_item_weight"),
            "Explicit flow controls and official weights must remain available together")
        local function change(shift)
            lib.globals.ui_state(player).last_action = nil
            script.get_event_handler(defines.events.on_gui_click){name=defines.events.on_gui_click,
                tick=game.tick, player_index=player.index, element=find(root, "change_item_weight"),
                button=defines.mouse_button_type.left, control=false, alt=false, shift=shift}
        end
        change(false)
        assert(weights[1].weight == -1)
        change(true)
        assert(weights[1].weight == -2)
        if options.screenshots then
            root.visible = true
            root.location = {24, 24}
            script.on_nth_tick(620, function()
                script.on_nth_tick(620, nil)
                game.take_screenshot{player=player, show_gui=true, force_render=true,
                    resolution={player.display_resolution.width, player.display_resolution.height},
                    path="quality-ui/simplex-weights.png"}
            end)
        end
    end
}
