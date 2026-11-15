---@diagnostic disable

lib = require("__factoryplanner__.util.lib")

local configuration = require("configuration")

-- The first run tells the launcher which configurations to run next, without a discovery launch
for _, entry in ipairs(configuration.configurations) do log("FPTEST_CONFIGURATION " .. entry.name) end
log("FPTEST_SELECTED " .. configuration.name)

-- Configuration setup is independent of the runtime case filter
local lines = {}
local setup_functions = configuration.setup
if not setup_functions then
    setup_functions = {}
    local names = {}
    for name in pairs(configuration.cases) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local setup = configuration.cases[name].setup
        if setup then setup_functions[#setup_functions + 1] = setup end
    end
end
for index, setup in ipairs(setup_functions) do
    local ok, error = xpcall(setup, debug.traceback)
    if not ok then
        table.insert(lines, "  ✗ setup " .. index .. configuration.suffix .. ": "
            .. tostring(error):gsub("\n", "\n    "))
    end
end

if #lines > 0 then
    log("FPTEST_REPORT\n" .. table.concat(lines, "\n") .. "\nFPTEST_REPORT_END")
    error("FPTEST_SETUP_FAILED: Prototype setup failed")
end
