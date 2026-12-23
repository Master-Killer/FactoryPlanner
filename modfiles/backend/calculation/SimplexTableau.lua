local LUDecomposition = require("backend.calculation.LUDecomposition")
local structures = require("backend.calculation.structures")
local util = require("__core__.lualib.util")

local TOLERANCE = 1e-10  -- Tolerance for entering/exiting variable comparisons
local MAX_FACTORIZATION_INTERVAL = 50


---@alias InequalityType "==" | "<=" | ">="
---@alias ItemFlow "import" | "export" | "input" | "output"
---@alias FlowDirection "in" | "out"
---@alias SimplexSolverStatus "solved" | "in_progress" | "unbounded" | "no_solution" | "numerical"
---@alias VariableType "unassigned" | "basic" | "non-basic"
---@alias ConstraintKey string `"item;<floor_id>;<proto-key>"` | `"c;<var-key>"`
---@alias VariableKey string `"line;<line_id>"` | `"item;<floor_id>;<in|out>;<proto-key>"` | `"s;<n>"` | `"y;<n>"`

---@class SimplexTableau
---@field matrix number[][] column-major order
---@field objective number[]
---@field solution number[]
---@field rows table<ConstraintKey, integer> constraints
---@field cols table<VariableKey, integer> variables
local SimplexTableau = {}
SimplexTableau.__index = SimplexTableau

---@class VariableMap
---@field key VariableKey
---@field type VariableType

local SEPARATOR = ";"

---@param item_key SolverItemKey
---@return ConstraintKey
local function pack_item_constraint(item_key, scope_id)
    return "item" .. SEPARATOR .. (scope_id and (scope_id .. "@") or "") .. item_key
end

---@param key string | integer
---@return ConstraintKey
local function pack_generic_constraint(key)
    return "c" .. SEPARATOR .. key
end

---@param item_key SolverItemKey
---@param flow ItemFlow
---@return VariableKey
local function pack_item_variable(item_key, flow)
    return "item" .. SEPARATOR .. item_key .. SEPARATOR .. flow
end

---@param line_id ObjectID
---@return VariableKey
local function pack_line_variable(line_id)
    return "line" .. SEPARATOR .. line_id
end

---@param key string | integer
---@param is_virtual boolean?
---@return VariableKey
local function pack_slack_variable(key, is_virtual)
    return (is_virtual and "y" or "s") .. SEPARATOR .. key
end

---@param key ConstraintKey | VariableKey
---@return string[]
local function unpack_key(key)
    return util.split(key--[[@as string]], SEPARATOR)
end

---@param flow ItemFlow
---@return FlowDirection
local function flow_direction(flow)
    return (flow == "export" or flow == "output") and "out" or "in"
end


---@return SimplexTableau
function SimplexTableau:init()
    ---@diagnostic disable-next-line: missing-fields
    local instance = {
        matrix = {},
        objective = {},
        solution = {},
        rows = {},
        cols = {}
    }  ---@type SimplexTableau

    setmetatable(instance, self)
    return instance
end

-- A free boundary has no independent restriction and can share its conservation row.
function SimplexTableau:join_item_scope(item, scope_id, parent_scope_id)
    self.item_scopes = self.item_scopes or {}
    self.item_scopes[scope_id] = self.item_scopes[scope_id] or {}
    self.item_scopes[scope_id][item] = parent_scope_id or false
end

function SimplexTableau:item_row_key(item, scope_id)
    while scope_id and self.item_scopes and self.item_scopes[scope_id]
            and self.item_scopes[scope_id][item] ~= nil do
        scope_id = self.item_scopes[scope_id][item] or nil
    end
    return pack_item_constraint(item, scope_id)
end

--- Adds a column representing the line recipe.
--- Missing items are automatically added.
---@param line_data LineData
function SimplexTableau:add_line_variable(line_data)
    local line_key = pack_line_variable(line_data.id)

    -- Line is already present in the tableau
    if self.cols[line_key] then return end

    local col_index = self:_add_column(line_key)

    ---@param items SolverMap
    ---@param sign 1 | -1
    local function add_rows(items, sign)
        for item, value in pairs(items) do
            if value > 0 then
                local item_row_key = self:item_row_key(item, line_data.scope_id)
                local row_index = 0

                -- Add the item to the tableau if not already present
                if not self.rows[item_row_key] then
                    row_index = self:_add_row(item_row_key)
                else
                    row_index = self.rows[item_row_key]
                end

                ---@diagnostic disable: need-check-nil
                local x = self.matrix[col_index][row_index]
                self.matrix[col_index][row_index] = x + sign * value
            end
        end
    end

    -- Populate the tableau matrix with the line results
    add_rows(line_data.products, 1)
    add_rows(line_data.ingredients, -1)
end

-- Connect a block to its parent without introducing an external resource cost.
function SimplexTableau:add_transfer_variable(item, scope_id, parent_scope_id, direction)
    local key = "transfer;" .. scope_id .. ";" .. item .. ";" .. direction
    local column = self:_add_column(key, 0)
    for _, endpoint in ipairs{{scope_id, direction == "in" and 1 or -1},
            {parent_scope_id or false, direction == "in" and -1 or 1}} do
        local row_key = self:item_row_key(item, endpoint[1] or nil)
        local row = self.rows[row_key] or self:_add_row(row_key)
        self.matrix[column][row] = endpoint[2]
    end
end

-- Each substitute uses its own item balance and offsets the laboratory's primary demand.
function SimplexTableau:add_research_substitutes(line, base, alternatives, objective)
    local demand = self:_add_row("research-demand;" .. line.id .. ";" .. base)
    local slack = self:_add_column(pack_slack_variable(demand + 1))
    self.matrix[slack][demand] = 1
    self.matrix[self.cols[pack_line_variable(line.id)]][demand] = -line.ingredients[base]
    self.research_swaps = self.research_swaps or {}
    for item, equivalent in pairs(alternatives) do
        local key = "research;" .. (#self.matrix + 1)
        local column = self:_add_column(key, objective * equivalent)
        local base_key = self:item_row_key(base, line.scope_id)
        local item_key = self:item_row_key(item, line.scope_id)
        local base_row = self.rows[base_key] or self:_add_row(base_key)
        local item_row = self.rows[item_key] or self:_add_row(item_key)
        self.matrix[column][base_row] = equivalent
        self.matrix[column][item_row] = -1
        self.matrix[column][demand] = equivalent
        self.research_swaps[key] = {id=line.id, base=base, item=item, equivalent=equivalent}
    end
end

--- Adds a slack variable to the inequality constraint of the given item
---@param item SolverItemKey
---@param flow ItemFlow
---@param objective number?
---@param scope_id ObjectID?
function SimplexTableau:add_item_variable(item, flow, objective, scope_id)
    local item_row_key = self:item_row_key(item, scope_id)
    local item_col_key = pack_item_variable(item, flow)
    if scope_id then item_col_key = item_col_key .. SEPARATOR .. scope_id end

    -- This is opposite to recipes where products > 0 and ingredients < 0
    local direction = flow_direction(flow)
    local sign = (direction == "in" and 1) or (direction == "out" and -1) or 0
    if sign == 0 then return end

    -- Item variable is already present in the tableau
    if self.cols[item_col_key] then return end

    -- Check if the item constraint is present in the tableau
    local row_index = self.rows[item_row_key]
    if not row_index then
        -- Item not present in this floor (only used in subfloor)
        row_index = self:_add_row(item_row_key)
    end

    -- Fill the table values
    local col_index = self:_add_column(item_col_key, objective)
    self.matrix[col_index]--[[@cast -nil]][row_index] = sign
end

--- Adds an additional constraint to a given item (at most one per item)
---@param item SolverItemKey
---@param flow ItemFlow
---@param type InequalityType
---@param limit number must be non-negative (`>=0`)
---@param objective number?
function SimplexTableau:add_item_constraint(item, flow, type, limit, objective)
    self:_add_constraint(pack_item_variable(item, flow), type, limit, objective)
end

-- Measure the net draw of consuming recipes, independently of the external balance.
function SimplexTableau:add_consumption_target(item, lines, limit, objective)
    local key = "consumption;" .. item
    local column = self:_add_column(key, objective)
    local row = self:_add_row(key)
    self.matrix[column][row] = 1
    for _, line in ipairs(lines) do
        local amount = line.ingredients[item]
        local line_column = self.cols[pack_line_variable(line.id)]
        if amount and line_column then self.matrix[line_column][row] = -amount end
    end
    self:_add_constraint(key, "<=", limit)
end

--- Adds an additional constraint to a given line (machine limit)
---@param line_id ObjectID
---@param type InequalityType
---@param limit number must be non-negative (`>=0`)
---@param objective number?
---@param capacity_parts LineData[]?
---@param suffix string?
function SimplexTableau:add_line_constraint(line_id, type, limit, objective, capacity_parts, suffix)
    self:_add_constraint(pack_line_variable(line_id), type, limit, objective, suffix)
    if capacity_parts then
        local row = self.rows[pack_generic_constraint(pack_line_variable(line_id) .. (suffix or ""))]
        if row then
            for _, part in ipairs(capacity_parts) do
                local column = self.cols[pack_line_variable(part.id)]
                if column then self.matrix[column][row] = 1 end
            end
        end
    end
end

---@param key VariableKey
---@param type InequalityType
---@param limit number must be non-negative (`>=0`)
---@param objective number?
---@param suffix string?
function SimplexTableau:_add_constraint(key, type, limit, objective, suffix)
    -- Check that the variable is present in the tableau
    local var_col_index = self.cols[key]
    if not var_col_index then return end
    if limit < 0 then return end

    -- Add a new row for the constaint
    local row_index = self:_add_row(pack_generic_constraint(key .. (suffix or "")))

    -- Fill the row values
    ---@diagnostic disable: need-check-nil
    self.matrix[var_col_index][row_index] = 1
    self.solution[row_index] = limit

    -- Update the variable objective
    self.objective[var_col_index] = (self.objective[var_col_index] or 0) - (objective or 0)  -- objective coefficient is opposite

    -- We are done for equality constraints
    if type == "==" then return end

    -- Add a new slack variable for the inequality
    local slack_col_index = self:_add_column(pack_slack_variable(#self.matrix[1] + 1))

    -- Fill the inequality between the given variable and the slack variable
    local sign = (type == "<=" and 1) or (type == ">=" and -1) or 0
    self.matrix[slack_col_index][row_index] = sign
end

---@param floor_id ObjectID
---@param preserve_small_values boolean?
---@return FloorResult result
function SimplexTableau:solve(floor_id, preserve_small_values)
    local result = {
        status = "in_progress",
        id = floor_id,
        products = {},
        ingredients = {},
        line_result_map = {}
    }  ---@type FloorResult

    local variable_map = {}  ---@type VariableMap[]
    local basic = {}  ---@type VariableKey[]
    local non_basic = {}  ---@type VariableKey[]
    local basis_scalars = {}  ---@type number[]

    -- Populate the column index to variable key map
    for key, column in pairs(self.cols) do
        variable_map[column] = {key = key, type = "unassigned"}
    end

    -- Find basic variables (positive coefficient in one row, 0 on the rest)
    for k = 1, #self.matrix[1] do
        if not basic[k] then
            for j = 1, #self.matrix do
                local map = variable_map[j]  ---@as VariableMap
                if map.type == "unassigned" and self.matrix[j][k] > MAGIC_NUMBERS.margin_of_error then
                    local is_basic = true
                    for i = 1, #self.matrix[j] do
                        if i ~= k and self.matrix[j][i] ~= 0 then
                            is_basic = false
                            break
                        end
                    end

                    if is_basic then
                        map.type = "basic"
                        basic[k] = map.key
                        basis_scalars[k] = self.matrix[j][k]
                    else
                        map.type = "non-basic"
                        table.insert(non_basic, map.key)
                    end
                end
            end
        end
    end

    -- Artificial variables complete the initial basis for the feasibility phase.
    local artificial = {}
    local phase_one = false
    for i = 1, #self.matrix[1] do
        if not basic[i] then
            local virtual_key = pack_slack_variable(#self.matrix + 1, true)
            local col_index = self:_add_column(virtual_key)
            artificial[virtual_key] = true
            phase_one = true
            self.matrix[col_index]--[[@cast -nil]][i] = 1
            basic[i] = virtual_key
            basis_scalars[i] = 1
        end
    end

    -- Mark unassigned variables as non-basic
    for _, map in ipairs(variable_map) do
        if map.type == "unassigned" then
            map.type = "non-basic"
            table.insert(non_basic, map.key)
        end
    end

    -- Re-scale the tableau only after the basis has been chosen
    self:_normalize(basis_scalars)

    -- Row scaling alone can leave transfer columns several orders smaller
    -- than recipe columns, particularly for electricity. Scale variables as well.
    local column_scales = {}
    for index, column in ipairs(self.matrix) do
        local maximum = 0
        for _, value in ipairs(column) do maximum = math.max(maximum, math.abs(value)) end
        local scale = maximum > 0 and 1 / maximum or 1
        column_scales[index] = scale
        self.objective[index] = self.objective[index] * scale
        for row, value in ipairs(column) do column[row] = value * scale end
    end
    for row, key in ipairs(basic) do basis_scalars[row] = basis_scalars[row] * column_scales[self.cols[key]] end

    local lu = LUDecomposition:init(basis_scalars)
    -- Solve the scaled initial basis; its diagonal is not necessarily one.
    local x_vector = lu:solve_right(self.solution)
    local iterations = 0
    local last_factorization = iterations
    local needs_factorization = false

    -- Keep track of the iterations in which variables enter the basis
    local last_considered = {}  ---@type table<VariableKey, integer>
    for key, _ in pairs(self.cols) do last_considered[key] = 0 end
    local duplicate_columns = {}

    local function refactorize()
        local b_matrix = {}  ---@type number[][]
        for j = 1, #self.matrix[1] do
            b_matrix[j] = self.matrix[self.cols[basic[j]--[[@cast -nil]]]]
        end

        local new_lu = LUDecomposition:decompose(b_matrix)
        if new_lu then
            lu = new_lu
            x_vector = lu:solve_right(self.solution)
            needs_factorization = false
            last_factorization = iterations
        else
            lu = nil
        end
    end

    local function finish_phase()
        if not phase_one then return true, "solved" end
        for row, key in ipairs(basic) do
            if artificial[key] and x_vector[row] > TOLERANCE then return true, "no_solution" end
        end

        -- Pivot zero artificial variables out, including degenerate pivots.
        -- A remaining artificial basic variable represents a redundant row.
        for row, key in ipairs(basic) do
            if artificial[key] then
                for index, candidate in ipairs(non_basic) do
                    if not artificial[candidate] then
                        local direction = lu:solve_right(self.matrix[self.cols[candidate]])
                        if math.abs(direction[row]) > TOLERANCE then
                            basic[row], non_basic[index] = candidate, key
                            needs_factorization = true
                            return false, "in_progress"
                        end
                    end
                end
            end
        end
        phase_one = false
        return false, "in_progress"
    end

    local function cost(key)
        if phase_one then return artificial[key] and 1 or 0 end
        return self.objective[self.cols[key]]
    end

    ---@return boolean done
    ---@return SolverStatus state
    local function iterate()
        -- Compute the objective vector for the current basis
        local c_basic, basic_set = {}, {}
        for k = 1, #basic do
            c_basic[k] = cost(basic[k])
            basic_set[basic[k]] = true
        end
        local y_vector = lu:solve_left(c_basic)

        local entering_index = 0
        local min = -TOLERANCE
        for j, key in ipairs(non_basic) do
            local equivalent = false
            local duplicates = duplicate_columns[key]
            if duplicates then
                for duplicate in pairs(duplicates) do
                    if basic_set[duplicate] then equivalent = true; break end
                end
            end
            if not artificial[key] and not equivalent then
                local column = self.matrix[self.cols[key]]
                local reduced = cost(key)
                local magnitude = math.abs(reduced)
                for row, dual in ipairs(y_vector) do
                    local term = dual * column[row]
                    reduced = reduced - term
                    magnitude = magnitude + math.abs(term)
                end
                if reduced < min and reduced < -1e-14 * magnitude then
                    entering_index, min = j, reduced
                end
            end
        end

        if entering_index == 0 then
            if iterations > last_factorization then
                needs_factorization = true
                return false, "in_progress"
            end
            return finish_phase()
        end
        last_considered[non_basic[entering_index]] = iterations

        -- Compute the coefficients of the entering variable
        local entering_column = self.cols[non_basic[entering_index]]  ---@type integer
        local d_vector, u_vector = lu:solve_right(self.matrix[entering_column]--[[@cast -nil]])

        -- Select the basis with the smallest ratio as the leaving variable
        local leaving_index = 0
        min = math.huge
        for i = 1, #d_vector do
            if d_vector[i] > TOLERANCE then
                local ratio = x_vector[i]--[[@cast -nil]] / d_vector[i]
                if ratio < min then
                    leaving_index = i
                    min = ratio
                elseif ratio == min and last_considered[basic[i]] < last_considered[basic[leaving_index]] then
                    -- Choose the oldest variable in the basis to prevent cycling
                    leaving_index = i
                end
            end
        end

        if leaving_index == 0 then
            -- Updated LU factors can create a false improving direction through roundoff.
            -- Confirm unboundedness using a fresh factorization of the current basis.
            if iterations > last_factorization then
                needs_factorization = true
                return false, "in_progress"
            end
            -- Confirm the ray in the scaled original equations using the same
            -- direction and the primal objective, independently of the dual price.
            local gain, magnitude = cost(non_basic[entering_index]), math.abs(cost(non_basic[entering_index]))
            for row, key in ipairs(basic) do
                if d_vector[row] > TOLERANCE or artificial[key] and math.abs(d_vector[row]) > TOLERANCE then
                    return true, "numerical"
                end
                local term = cost(key) * d_vector[row]
                gain, magnitude = gain - term, magnitude + math.abs(term)
            end
            for row, coefficient in ipairs(self.matrix[entering_column]) do
                local residual, scale = coefficient, math.abs(coefficient)
                for i, key in ipairs(basic) do
                    local term = self.matrix[self.cols[key]][row] * d_vector[i]
                    residual, scale = residual - term, scale + math.abs(term)
                end
                if math.abs(residual) > TOLERANCE * math.max(1, scale) then return true, "numerical" end
            end
            return true, not phase_one and gain < -math.max(TOLERANCE, 1e-14 * magnitude) and "unbounded" or "numerical"
        end

        -- Exactly equal columns at the same cost have zero reduced cost, even if the dual
        -- calculation reports a small gain. Skipping the pair keeps identical recipes from cycling.
        local entering_key, leaving_key = non_basic[entering_index], basic[leaving_index]
        local leaving_column = self.cols[leaving_key]
        if self.objective[entering_column] == self.objective[leaving_column] then
            local equal = true
            for row, coefficient in ipairs(self.matrix[entering_column]) do
                if coefficient ~= self.matrix[leaving_column][row] then equal = false; break end
            end
            if equal then
                duplicate_columns[entering_key] = duplicate_columns[entering_key] or {}
                duplicate_columns[entering_key][leaving_key] = true
                return false, "in_progress"
            end
        end

        -- Swap the variables
        local temp = basic[leaving_index]
        basic[leaving_index] = non_basic[entering_index]
        non_basic[entering_index] = temp

        -- Update the solution
        ---@diagnostic disable-next-line: need-check-nil
        local theta = x_vector[leaving_index] / d_vector[leaving_index]
        for i = 1, #x_vector do
            if i == leaving_index then
                x_vector[i] = theta
            else
                x_vector[i] = x_vector[i]--[[@cast -nil]] - theta * d_vector[i]  ---@as number
                -- If this becomes even slightly negative, bad things will happen
                x_vector[i] = x_vector[i] > 0 and x_vector[i] or 0
            end
        end

        if theta <= TOLERANCE or not lu:update(u_vector, leaving_index) then
            needs_factorization = true
        end

        return false, "in_progress"
    end

    -- Find a solution
    local done = false
    -- Keep a finite budget while allowing enough pivots for quality alternatives.
    local max_iterations = math.max(1000, 20 * (#basic + #non_basic))
    local factorization_interval = math.min(#basic, MAX_FACTORIZATION_INTERVAL)
    repeat
        if iterations - last_factorization >= factorization_interval then needs_factorization = true end
        -- Re-factorize if needed
        if needs_factorization then refactorize() end
        if not lu then
            result.status = "numerical"
            break
        end

        -- Iterate through the solution
        done, result.status = iterate()
        iterations = iterations + 1
    until done or iterations == max_iterations
    if result.status ~= "solved" then return result end
    for row, key in ipairs(basic) do
        if x_vector[row] < -TOLERANCE or artificial[key] and math.abs(x_vector[row]) > TOLERANCE then
            result.status = "numerical"
            return result
        end
    end

    -- Interpret the result
    local research_deltas = {}
    for row, key in pairs(basic) do
        local amount = (x_vector[row] or 0) * column_scales[self.cols[key]]
        if amount > (preserve_small_values and 0 or MAGIC_NUMBERS.margin_of_error) then
            local var_unpacked = unpack_key(key)
            if var_unpacked[1] == "line" then
                local id = tonumber(var_unpacked[2])  ---@as ObjectID
                result.line_result_map[id] = {
                    id = id,
                    machine_amount = amount
                }
            elseif var_unpacked[1] == "research" then
                local swap = self.research_swaps[key]
                local delta = research_deltas[swap.id] or {}
                delta[swap.base] = (delta[swap.base] or 0) - amount * swap.equivalent
                delta[swap.item] = (delta[swap.item] or 0) + amount
                research_deltas[swap.id] = delta
            elseif var_unpacked[1] == "consumption" then
                result.consumption_targets = result.consumption_targets or {}
                result.consumption_targets[var_unpacked[2]] = amount
            elseif var_unpacked[1] == "item" then
                local item_key = var_unpacked[2]  ---@as SolverItemKey

                local direction = flow_direction(var_unpacked[3]--[[@as ItemFlow]])
                if direction == "out" then
                    structures.map.add(result.products, structures.unpack_item(item_key, amount))
                elseif direction == "in" then
                    structures.map.add(result.ingredients, structures.unpack_item(item_key, amount))
                end
            end
        end
    end
    for id, delta in pairs(research_deltas) do
        if result.line_result_map[id] then result.line_result_map[id].research_delta = delta end
    end

    structures.map.reduce_items(result.products, result.ingredients, true)
    return result
end

--- Re-scales the conditions based on the highest coefficient in the row.
--- Returns the scalars by which each row was scaled by
---@param scalars number[] (in/out) - the coefficients of the basis variables
function SimplexTableau:_normalize(scalars)
    for i = 1, #self.matrix[1] do
        -- Find the maximum coefficient in the row
        local max = 0.0
        for j = 1, #self.matrix do
            max = math.max(max, math.abs(self.matrix[j][i]--[[@cast -nil]]))
        end

        -- Re-scale the row
        scalars[i] = (scalars[i] or 1) / max
        for j = 1, #self.matrix do
            self.matrix[j][i] = self.matrix[j][i]--[[@cast -nil]] / max
        end
        self.solution[i] = self.solution[i]--[[@cast -nil]] / max
    end
end

---@param key ConstraintKey
---@param limit number?
---@return integer index
function SimplexTableau:_add_row(key, limit)
    local row_index = #(self.matrix[1] or {}) + 1  -- handle special case when cols == 0
    self.rows[key] = row_index

    -- Populate the row
    self.solution[row_index] = limit or 0
    for j = 1, #self.matrix do
        self.matrix[j][row_index] = 0
    end

    return row_index
end

---@param key VariableKey
---@param objective number?
---@return integer index
function SimplexTableau:_add_column(key, objective)
    local col_index = #self.matrix + 1
    self.cols[key] = col_index
    self.matrix[col_index] = {}

    -- Populate the column
    self.objective[col_index] =-(objective or 0)  -- objective coefficient is opposite
    for i = 1, #self.matrix[1] do
        self.matrix[col_index][i] = 0
    end

    return col_index
end

return SimplexTableau
