---@diagnostic disable

local SimplexTableau = script and require("__factoryplanner__.backend.calculation.SimplexTableau")
local data = require("suite.rare-factory-tableau-data")

return {check=function()
    -- Retain the exact coefficients and column order that cycle in the supplied save.
    for attempt = 1, 2 do
        local tableau = setmetatable(helpers.json_to_table(data), SimplexTableau)
        local result = tableau:solve(1, nil, true)
        assert(result.status == "solved", "Saved rare factory must converge: " .. result.status)
        local targets = {
            ["entity/custom-technology-advanced-oil-processing"]=120,
            ["item@4:rare/steel-chest"]=1/36,
            ["item@4:rare/cargo-wagon"]=1/36,
            ["item@4:rare/steel-furnace"]=1/36
        }
        for key, expected in pairs(targets) do
            assert(result.products[key] and result.products[key] >= expected * (1 - 1e-6),
                key .. ": saved target not satisfied")
        end
        -- Check every original item equation, independently of the solver status.
        local original = helpers.json_to_table(data)
        for key, row in pairs(original.rows) do
            if key:sub(1,5) == "item;" then
                local balance, scale = 0, 0
                for variable, column in pairs(original.cols) do
                    local line = variable:match("^line;(%d+)$")
                    local amount = line and result.line_result_map[tonumber(line)]
                    if amount then
                        local contribution = original.matrix[column][row] * amount.machine_amount
                        balance = balance + contribution
                        scale = scale + math.abs(contribution)
                    end
                end
                local item = key:sub(6)
                balance = balance + (result.ingredients[item] or 0) - (result.products[item] or 0)
                assert(math.abs(balance) <= math.max(1e-8, scale * 1e-7), key .. ": item balance violated")
            end
        end
    end
end}
