local exchange = require("suite.research-pack-supply-export")
local helpers = require("helpers")

local pack = "chemical-science-pack"
local key = "item/" .. pack

local function amount(items, quality)
    for _, item in ipairs(items) do
        if item.proto.name == pack and item.quality_proto.name == quality then return item.amount end
    end
    return 0
end

return {check=function(context)
    local player = context.player
    local force = player.force
    for _, technology in pairs(force.technologies) do
        for _, effect in ipairs(technology.prototype.effects) do
            if effect.type == "unlock-quality" and (effect.quality == "uncommon" or effect.quality == "rare") then
                context.set(technology, "researched", true)
            end
        end
    end
    local imported, issue = lib.porter.process_export_string(player, exchange)
    assert(imported, issue)
    local factory = imported.factories[1]
    local district = context.classes.District.init()
    lib.globals.player_table(player).realm:insert(district)
    district:insert(factory)
    lib.context.set(player, factory)

    local lab = factory.top_floor.first
    local primary = lab.next
    local duplicate = factory.top_floor:find_last()
    assert(duplicate.recipe.proto.name == "advanced-circuit" and duplicate.recipe.quality_proto.name == "uncommon")

    -- The exported plan contains two identical uncommon advanced-circuit lines and a manual balance rule.
    local function check_mix()
        solver.update(player, factory, true)
        assert(not factory.top_floor.solver_error, tostring(factory.top_floor.solver_error))
        assert(helpers.approx(factory.first.amount, 135.36))
        local normal, uncommon = amount(lab.ingredients, "normal"), amount(lab.ingredients, "uncommon")
        assert(uncommon > 0 and normal < 120 and helpers.approx(normal + 2 * uncommon, 120))
        assert(helpers.approx(amount(primary.products, "normal"), normal),
            "The default flow must reduce production of the primary quality")
        assert(helpers.approx(amount(factory.top_floor.products, "normal"), 0))
        return normal
    end
    local constrained = check_mix()
    factory:set_flow_constraint(key, nil)
    assert(helpers.approx(check_mix(), constrained))
    factory.top_floor:remove(duplicate)
    assert(helpers.approx(check_mix(), constrained))

    lab.recipe.research_packs = nil
    solver.update(player, factory, true)
    assert(not factory.top_floor.solver_error)
    assert(helpers.approx(amount(primary.products, "normal"), 120))
    assert(helpers.approx(amount(lab.ingredients, "normal"), 120))
end}
