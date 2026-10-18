---@diagnostic disable

local export = require("suite.rare-factory-export")

return {check=function(context)
    local player = game.players[1]
    player.force.research_all_technologies()
    local imported, err = lib.porter.process_export_string(player, export)
    assert(imported, err)
    local factory = imported.factories[1]
    local district = context.classes.District.init()
    lib.globals.player_table(player).realm:insert(district)
    district:insert(factory)
    lib.context.set(player, factory)
    assert(factory:validate(player), "Imported factory must retain all its prototypes")
    local function check_floor(floor)
        assert(not floor.solver_error, "Subfloor: " .. tostring(floor.solver_error))
        for line in floor:iterator() do
            if line.class == "Floor" then check_floor(line) end
        end
    end
    for attempt = 1, 4 do
        if attempt == 3 then
            player.force.technologies["epic-quality"].researched = false
            player.force.technologies["legendary-quality"].researched = false
            player.force.mining_drill_productivity_bonus = 0
            player.force.laboratory_productivity_bonus = 0
        end
        solver.update(player, factory)
        assert(not factory.top_floor.solver_error, "Imported rare factory: " .. tostring(factory.top_floor.solver_error))
        check_floor(factory.top_floor)
        for target in factory:iterator() do
            local expected = target.definition.amount
            assert(math.abs(target.amount - expected) <= math.max(1e-9, expected * 1e-6),
                target.proto.name .. ": target not satisfied (" .. target.amount .. " / " .. expected .. ")")
        end
    end
end}
