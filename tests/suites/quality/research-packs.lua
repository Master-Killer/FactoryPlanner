local helpers = require("helpers")
local fixtures = require("fixtures")

local blue = "chemical-science-pack"
local red = "automation-science-pack"
local green = "logistic-science-pack"

local function setup()
    local recipe = {
        type="recipe", name="test-research-pack-coproduct", energy_required=1,
        ingredients={{type="item", name="iron-plate", amount=1}},
        icon=data.raw.item["iron-gear-wheel"].icon,
        results={{type="item", name=blue, amount=1}, {type="item", name="iron-gear-wheel", amount=1}}
    }
    data:extend{recipe}
end

local function check(context)
    local player, classes = context.player, context.classes
    local factory = fixtures.factory(context, "Research packs", "simplex")
    factory.quality_future_mode = true
    local function item(name, category, quality, amount, type)
        local proto = prototyper.util.find("items", name, type or "item")
        local quality_proto = quality and prototyper.util.find("qualities", quality)
        local target = classes.FactoryItem.init(proto, category, quality_proto)
        target.definition.amount = amount
        factory:insert(target)
        return target
    end
    local function line(name, machine_name, quality)
        local proto = prototyper.util.find("recipes", name)
        local object = classes.Line.init(proto)
        if quality then object.recipe.quality_proto = prototyper.util.find("qualities", quality) end
        factory.top_floor:insert(object)
        object:change_machine_to_proto(player, prototyper.util.find("machines", machine_name, proto.combined_category))
        return object
    end
    local objective = item("custom-technology-research-speed-3", "product", nil, 120, "entity")
    local lab = line("impostor-technology-research-speed-3", "lab")
    local function rate(name, quality)
        for _, input in ipairs(lab.ingredients) do
            if input.proto.name == name and input.quality_proto.name == quality then return input.amount end
        end
        return 0
    end
    local function solve(ordinary, uncommon, rare)
        solver.update(player, factory)
        assert(not factory.top_floor.solver_error and helpers.approx(objective.amount, 120),
            tostring(factory.top_floor.solver_error) .. ", research: " .. objective.amount)
        assert(helpers.approx(rate(red, "normal"), 120) and helpers.approx(rate(green, "normal"), 120))
        assert(helpers.approx(rate(blue, "normal"), ordinary), "Normal: " .. rate(blue, "normal"))
        assert(helpers.approx(rate(blue, "uncommon"), uncommon), "Uncommon: " .. rate(blue, "uncommon"))
        assert(helpers.approx(rate(blue, "rare"), rare), "Rare: " .. rate(blue, "rare"))
    end

    local dedicated = line("chemical-science-pack", "assembling-machine-3", "rare")
    lab.recipe.research_packs = {[blue]={quality="normal", accepted={uncommon=true, rare=true}}}
    solve(120, 0, 0)
    assert(dedicated.machine.amount == 0, "Accepting rare packs must not create a rare production demand")
    local uncommon = item(blue, "ingredient", "uncommon", 15)
    local rare = item(blue, "ingredient", "rare", 10)
    local primary = line("chemical-science-pack", "assembling-machine-3")
    solve(60, 15, 10)
    assert(helpers.approx(uncommon.amount, 15) and helpers.approx(rare.amount, 10))
    assert(helpers.approx(primary.products[1].amount, 60))

    rare.active = false
    solve(90, 15, 0)
    factory:set_flow_constraint("item@8:uncommon/" .. blue, "output")
    solve(120, 0, 0)
    factory:set_flow_constraint("item@8:uncommon/" .. blue, nil)
    uncommon.active = false

    local gear = item("iron-gear-wheel", "product", "rare", 10)
    local coproduct = line("test-research-pack-coproduct", "assembling-machine-3", "rare")
    solve(90, 0, 10)
    assert(coproduct.machine.amount > 0 and dedicated.machine.amount == 0)
    gear.active = false
    solve(120, 0, 0)

    local preference = lab.recipe.research_packs[blue]
    preference.quality, preference.accepted = "uncommon", nil
    solve(0, 60, 0)
    preference.accepted = {normal=true}
    local normal = item(blue, "ingredient", "normal", 30)
    solve(30, 45, 0)
    normal.definition.amount = 250
    solve(120, 0, 0)

    local exported = lib.porter.generate_export_string{factory}
    assert(lib.porter.unpack_export_string(exported).quality_schema == 4)
    local imported, issue = lib.porter.process_export_string(player, exported)
    assert(imported, issue)
    local saved = imported.factories[1].top_floor.first.recipe.research_packs[blue]
    assert(saved.quality == "uncommon" and saved.accepted.normal, "Research settings must survive export")

    local block = classes.Floor.init(2, "simplex")
    factory.top_floor:insert(block)
    factory.top_floor:remove(lab)
    block:insert(lab)
    normal.definition.amount = 30
    solve(30, 45, 0)
    block:set_flow_constraint("item/" .. blue, "balance")
    solve(0, 60, 0)
    assert(block.simplex_flow_constraints["item/" .. blue] == "balance",
        "An accepted pack must retain its configured block boundary")
end

return {setup=setup, check=check}
