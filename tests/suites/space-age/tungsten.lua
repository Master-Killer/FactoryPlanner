---@diagnostic disable

local export = require("suite.tungsten-export")

return {check=function(context)
    local c, player = context.classes, game.players[1]
    player.force.research_all_technologies()
    local old_bonus = player.force.mining_drill_productivity_bonus
    player.force.mining_drill_productivity_bonus = 0
    local imported, err = lib.porter.process_export_string(player, export)
    assert(imported, err)
    local factory = imported.factories[1]
    local district = c.District.init()
    district.location_proto = prototyper.util.find("locations", "vulcanus")
    lib.globals.player_table(player).realm:insert(district)
    district:insert(factory)
    lib.context.set(player, factory)
    assert(factory:validate(player))
    local mining = factory.top_floor:find_last()
    assert(mining.recipe.proto.name == "impostor-tungsten-ore")
    local function solve(label, mined)
        solver.update(player, factory)
        assert(not factory.top_floor.solver_error, label .. ": " .. tostring(factory.top_floor.solver_error))
        for target in factory:iterator() do
            assert(math.abs(target.amount - 100) < 1e-6, label .. ": science demand must be satisfied")
        end
        if mined then
            assert(mining.machine.amount > 0, label .. ": tungsten must be mined on site")
            for _, ingredient in pairs(factory.top_floor.ingredients) do
                assert(ingredient.proto.name ~= "tungsten-ore", label .. ": no external tungsten ore")
            end
        end
    end
    solve("Imported plan", true)
    solve("Repeated calculation", true)
    factory.top_floor:remove(mining)
    solve("Without tungsten mining", false)
    factory.top_floor:insert(mining)
    solve("Tungsten mining added", true)
    factory:set_flow_constraint("item/tungsten-ore", "free")
    solve("External ore allowed", false)
    factory:set_flow_constraint("item/tungsten-ore", nil)
    solve("Default ore rules restored", true)
    player.force.mining_drill_productivity_bonus = old_bonus
end}
