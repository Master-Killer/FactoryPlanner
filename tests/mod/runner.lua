---@diagnostic disable

local configuration = require("configuration")
local fixtures = require("fixtures")
local options = require("options")

local context = {
    classes = {
        District = require("__factoryplanner__.backend.data.District"),
        Factory = require("__factoryplanner__.backend.data.Factory"),
        FactoryItem = require("__factoryplanner__.backend.data.FactoryItem"),
        Floor = require("__factoryplanner__.backend.data.Floor"),
        Line = require("__factoryplanner__.backend.data.Line"),
        Machine = require("__factoryplanner__.backend.data.Machine"),
        Beacon = require("__factoryplanner__.backend.data.Beacon"),
        Module = require("__factoryplanner__.backend.data.Module"),
        Fuel = require("__factoryplanner__.backend.data.Fuel"),
    }
}

local function run()
    local player = game.players[1]
    assert(player and storage.players[player.index], "Test player was not initialized")
    local names = configuration.names

    local lines, error_count = {}, 0
    for index, name in ipairs(names) do
        local check = configuration.cases[name].check
        local ok, error, clean
        if options.screenshots then
            -- Keep the live player and GUI for captures scheduled on later ticks.
            context.player = player
            ok, error = xpcall(check, debug.traceback, context)
            clean = true
        else
            ok, error, clean = fixtures.run(context, check)
        end
        local label = name .. configuration.suffix
        if ok then
            table.insert(lines, "  ✓ " .. label)
        else
            error_count = error_count + 1
            table.insert(lines, "  ✗ " .. label .. ": " .. tostring(error):gsub("\n", "\n    "))
        end
        if not clean then
            -- Later cases cannot be trusted after incomplete cleanup
            for remaining = index + 1, #names do
                error_count = error_count + 1
                lines[#lines + 1] = "  ✗ " .. names[remaining] .. configuration.suffix .. ": skipped after cleanup failure"
            end
            break
        end
    end

    if #names == 0 then
        table.insert(lines, "  ✗ no test cases selected" .. configuration.suffix)
    end

    -- run.py lifts everything between these markers out of the game log for display
    log("FPTEST_REPORT\n" .. table.concat(lines, "\n") .. "\nFPTEST_REPORT_END")
    log(string.format("FPTEST_PASSED %d", #names - error_count))
    if options.benchmark then
        log(string.format("FPTEST_RESULT %d %d", #names - error_count, error_count))
    else
        script.finish_test(#names > 0 and error_count == 0)
    end
end

local function prepare()
    for _, name in ipairs(configuration.names) do
        local prepare_case = configuration.cases[name].prepare
        if prepare_case then prepare_case(context) end
    end
end

if options.benchmark then
    return function()
        if not configuration.ticks then run(); return end
        prepare()
        script.on_nth_tick(configuration.ticks, function()
            script.on_nth_tick(configuration.ticks, nil)
            run()
        end)
    end
end

return {{game = {on_tick = function(event)
    if event.tick == 1 then prepare() end
    if event.tick == (configuration.ticks or 1) then run() end
end}}}
