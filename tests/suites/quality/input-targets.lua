---@diagnostic disable

local helpers = require("helpers")
return {check=function(context)
    local classes, player = context.classes, game.players[1]
    local district = classes.District.init()
    lib.globals.player_table(player).realm:insert(district)
    local factory = classes.Factory.init("qualified-input-targets", "simplex")
    district:insert(factory)
    lib.context.set(player, factory)
    local normal = prototyper.util.find("qualities", "normal")
    local uncommon = prototyper.util.find("qualities", "uncommon")
    local ore = prototyper.util.find("items", "iron-ore", "item")
    local function line(quality)
        local result = classes.Line.init(prototyper.util.find("recipes", "test-quality-plate"))
        result.recipe.quality_proto = quality
        factory.top_floor:insert(result)
        result:change_machine_to_proto(player, helpers.find_machine("test-quality-oracle-machine"))
        return result
    end
    local ordinary, qualified = line(normal), line(uncommon)
    local function target(quality, amount)
        local item = classes.FactoryItem.init(ore, "ingredient", quality)
        item.definition.amount = amount
        factory:insert(item)
        return item
    end
    local ordinary_target, qualified_target = target(normal, 7), target(uncommon, 3)
    solver.update(player, factory)
    assert(not factory.top_floor.solver_error)
    assert(helpers.approx(ordinary.machine.amount, 7) and helpers.approx(qualified.machine.amount, 3))
    assert(helpers.approx(ordinary_target.amount, 7) and helpers.approx(qualified_target.amount, 3))
    qualified_target.definition = {type="machines", machine_count=4}
    solver.update(player, factory)
    assert(helpers.approx(ordinary.machine.amount, 7) and helpers.approx(qualified.machine.amount, 4),
        "A qualified input machine target must select the matching recipe quality")
    assert(helpers.approx(qualified.ingredients[1].target_amount, 4))
    qualified_target.active = false
    solver.update(player, factory)
    assert(helpers.approx(ordinary.machine.amount, 7) and qualified.machine.amount == 0)
    local packed = lib.porter.unpack_export_string(lib.porter.generate_export_string({factory}))
    assert(packed.quality_schema == 3)
    local imported, reason = lib.porter.process_export_string(player, lib.porter.pack_export_string(packed))
    assert(imported, reason)
    local first = imported.factories[1].first
    assert(first.category == "ingredient" and first.active and first.quality_proto.name == "normal")
    assert(first.next.category == "ingredient" and not first.next.active
        and first.next.quality_proto.name == "uncommon" and first.next.definition.machine_count == 4)
    qualified_target.active = true
    qualified_target.definition = {type="amount", amount=3}
    for _, policy in ipairs{"balance", "output"} do
        factory:set_flow_constraint("item@8:uncommon/iron-ore", policy)
        solver.update(player, factory)
        assert((factory.top_floor.solver_error == "flow_target_unsatisfied" or factory.top_floor.solver_error == "no_solution")
                and qualified_target.amount == 0,
            "An input target must not override an explicit prohibition of external supply: " .. policy .. " got=" .. tostring(factory.top_floor.solver_error) .. " amount=" .. qualified_target.amount)
    end
    factory:set_flow_constraint("item@8:uncommon/iron-ore", "input")
    solver.update(player, factory)
    assert(not factory.top_floor.solver_error and helpers.approx(qualified_target.amount, 3))
end}
