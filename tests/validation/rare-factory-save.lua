---@diagnostic disable

local options = require("__factoryplanner-test__.options")

script.on_nth_tick(1, function()
    script.on_nth_tick(1, nil)
    local ok, message = xpcall(function()
        local player = game.players[1]
        local factory
        for district in lib.globals.player_table(player).realm:iterator() do
            for candidate in district:iterator() do
                if candidate.id == 11856 then factory = candidate end
            end
        end
        assert(factory and factory.valid, "The supplied save must contain the valid rare factory")
        lib.context.set(player, factory)
        local function check_floor(floor)
            assert(not floor.solver_error, "Saved floor failed: " .. tostring(floor.solver_error))
            for line in floor:iterator() do
                if line.class == "Floor" then check_floor(line)
                else
                    assert(line.machine.amount >= 0 and line.machine.amount < math.huge,
                        "Machine counts must be finite and nonnegative")
                end
            end
        end
        for sample = 1, 3 do
            factory:clear_solver_cache()
            local timer = helpers.create_profiler()
            solver.update(player, factory)
            timer.stop()
            log({"", "FP_SAVED_METRIC ", sample, " ", tostring(factory.top_floor.solver_error), " ", timer})
            if not options.reference then
                check_floor(factory.top_floor)
                for target in factory:iterator() do
                    local expected = target:get_defined_amount()
                    assert(math.abs(target.amount - expected) <= math.max(1e-9, expected * 1e-6),
                        target.proto.name .. ": saved production target not satisfied")
                end
            end
        end
        log("FP_SAVED_PASS")
    end, debug.traceback)
    if not ok then log("FP_SAVED_FAILED " .. message); error(message) end
end)

return function() end
