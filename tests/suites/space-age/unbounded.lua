---@diagnostic disable

local SimplexTableau = script and require("__factoryplanner__.backend.calculation.SimplexTableau")

return {check=function()
    -- x - y - z = 1; s + y - z = 1, maximizing y + z with nonnegative variables.
    -- A pivot introduces y, after which increasing z is genuinely unbounded.
    local tableau = SimplexTableau:init()
    tableau.matrix = {{1, 0}, {0, 1}, {-1, 1}, {-1, -1}}
    tableau.objective = {0, 0, -1, -1}
    tableau.solution = {1, 1}
    tableau.rows = {first=1, second=2}
    tableau.cols = {x=1, s=2, y=3, z=4}
    local result = tableau:solve(1)
    assert(result.status == "unbounded", "A fresh factorization must still reject a truly unbounded problem")
end}
