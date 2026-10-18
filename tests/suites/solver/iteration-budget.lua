---@diagnostic disable

local SimplexTableau = script and require("__factoryplanner__.backend.calculation.SimplexTableau")

return {check=function()
    -- The five-dimensional Klee-Minty problem needs more than four pivots per row
    -- with the solver's most-negative reduced-cost rule, despite having a finite optimum.
    local dimension = 5
    local rows = dimension + 1
    local tableau = SimplexTableau:init()
    for i = 1, rows do
        tableau.rows["constraint" .. i] = i
        tableau.solution[i] = i == rows and 1e6 or 5 ^ i
        tableau.cols["s;" .. i] = i
        tableau.matrix[i] = {}
        tableau.objective[i] = 0
        for row = 1, rows do tableau.matrix[i][row] = row == i and 1 or 0 end
    end
    -- A redundant bound prevents the last variable from being selected in the initial basis.
    for j = 1, dimension do
        local column = rows + j
        tableau.cols["line;" .. j] = column
        tableau.matrix[column] = {}
        tableau.objective[column] = -2 ^ (dimension - j)
        for row = 1, rows do
            tableau.matrix[column][row] = row == rows and 1 or (row < j and 0 or (row == j and 1 or 2 ^ (row - j + 1)))
        end
    end
    local result = tableau:solve(1)
    assert(result.status == "solved", "A bounded problem exceeding the old pivot budget must be solved: " .. result.status)
    assert(math.abs(result.line_result_map[dimension].machine_amount - 5 ^ dimension) < 1e-6,
        "The extended search must reach the known optimum: " .. serpent.line(result.line_result_map))
    local scaled = SimplexTableau:init()
    scaled.rows = {target=1}
    scaled.cols = {["line;1"]=1, ["s;1"]=2}
    scaled.matrix = {{2}, {-1}}
    scaled.solution = {6}
    scaled.objective = {0, 1}
    local scaled_result = scaled:solve(1)
    assert(scaled_result.status == "solved" and scaled_result.line_result_map[1].machine_amount == 3,
        "A scaled initial basis must preserve the original minimum x with 2x - s = 6")
    for j = 1, dimension - 1 do
        assert(not result.line_result_map[j] or result.line_result_map[j].machine_amount < 1e-6)
    end
end}
