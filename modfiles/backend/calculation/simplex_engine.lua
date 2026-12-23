local SimplexTableau = require("backend.calculation.SimplexTableau")
local structures = require("backend.calculation.structures")

--- Matrix solver based on the simplex method
local simplex_engine = {}


-- The objective function is maximized, so positive values indicate a score,
-- and negative values indicate a cost
local objective_vector = {
    target_product = 1e9,
    target_machine = 1e9,
    limited_ingredient = 1e9,
    product = 0,
    ingredient = -0.001,
    intermediate_out = -1,
    intermediate_in = -1000,
    research_substitute = 10,
    floor_transfer_out = 0,
    floor_transfer_in = 0,

    machine_limit = 0,
    fluid_modifier = 0.01,
    energy_modifier = 1e-9,
    resource_modifier = 0,
    weight_modifier = 0.01,
}

---@param factory_data FactoryData
---@param floor_id ObjectID
---@return FloorResult?
local function solve_floor(factory_data, floor_id, baseline)
    local relevant_line_data = {}  ---@type LineData[]
    local products = {}  ---@type SolverSet
    local ingredients = {}  ---@type SolverSet
    local floor_data = factory_data.floor_data_map[floor_id]
    local policies = floor_data.flow_constraints or {}
    local accepted, eligible, swaps, explicit_inputs, research_primary = {}, {}, {}, {}, {}
    if baseline then
        for _, item in ipairs(factory_data.ingredients) do
            if floor_data.level == 1 and item.amount > 0 then
                local key = structures.pack_item(item)
                local policy = policies[key]
                if policy ~= "balance" and policy ~= "output" then
                    eligible[key], explicit_inputs[key] = true, item.amount
                end
            end
        end
    end

    ---@param key SolverItemKey
    ---@param direction FlowDirection
    ---@return number
    local function item_cost(key, direction)
        local item = structures.unpack_item(key)
        local weights = not factory_data.adjustable_blocks and floor_data.simplex_item_weights or {}
        local base_key = structures.pack_item{type=item.type, name=item.name}
        local cost = objective_vector.weight_modifier ^ (weights[key] or weights[base_key] or 0)

        if item.type == "fluid" then
            cost = cost * objective_vector.fluid_modifier
        end
        if item.type == "entity" then
            -- Uncaptured fragments and untargeted asteroids have no disposal cost.
            if direction == "out" and item.name:sub(1, 13) == "custom-space-" then return 0 end
            if lib.is_special_power_item(item.name) then
                cost = cost * objective_vector.energy_modifier
            elseif direction == "in" then  -- assume ingredient entity is a resource
                cost = cost * objective_vector.resource_modifier
            end
        end

        return cost
    end

    -- Consider only lines on this floor
    local subtrees = {}
    local function collect(id, parent_scope)
        local data = factory_data.floor_data_map[id]
        local subtree = {products={}, ingredients={}, outputs={}, parent_scope=parent_scope}
        subtrees[id] = subtree
        for _, line_id in ipairs(data.line_ids) do
            if factory_data.adjustable_blocks and factory_data.floor_data_map[line_id] then
                collect(line_id, id ~= floor_id and id or nil)
                local child = subtrees[line_id]
                for key in pairs(child.products) do subtree.products[key] = true end
                for key in pairs(child.ingredients) do subtree.ingredients[key] = true end
                for key, policy in pairs(factory_data.floor_data_map[line_id].flow_constraints) do
                    if child.products[key] and (policy == "output" or policy == "free") then subtree.outputs[key] = "explicit" end
                end
                for key in pairs(child.outputs) do
                    local policy = factory_data.floor_data_map[line_id].flow_constraints[key]
                    if (line_id == data.defining_line_id or child.outputs[key] == "explicit") and policy ~= "balance" and policy ~= "input" then
                        subtree.outputs[key] = subtree.outputs[key] or child.outputs[key]
                    end
                end
            else
                local line = factory_data.line_data_map[line_id]
                if factory_data.adjustable_blocks then line.scope_id = id ~= floor_id and id or nil end
                table.insert(relevant_line_data, line)
                for key in pairs(line.products) do
                    subtree.products[key] = true
                    if line_id == data.defining_line_id then subtree.outputs[key] = true end
                end
                for key in pairs(line.ingredients) do subtree.ingredients[key] = true end
                if baseline and baseline.line_result_map[line_id] then
                    for key in pairs(line.products) do eligible[key] = true end
                end
            end
        end
    end
    collect(floor_id, false)

    -- Do not continue if the floor is empty
    if not next(relevant_line_data) then return end

    if baseline then
        local function register(scope, key)
            subtrees[scope].ingredients[key] = true
            if subtrees[scope].parent_scope then register(subtrees[scope].parent_scope, key) end
        end
        for _, line in ipairs(relevant_line_data) do
            for base, choices in pairs(line.research_alternatives or {}) do
                for key, equivalent in pairs(choices) do
                    if eligible[key] then
                        swaps[line.id] = swaps[line.id] or {}
                        swaps[line.id][base] = swaps[line.id][base] or {}
                        swaps[line.id][base][key] = equivalent
                        accepted[key], ingredients[key] = true, true
                        research_primary[base] = true
                        register(line.scope_id or floor_id, key)
                    end
                end
            end
        end
        if not next(swaps) then return baseline end
    end

    -- Populate the item sets based on the line data
    for _, line_data in pairs(relevant_line_data) do
        for item_key, _ in pairs(line_data.products) do
            products[item_key] = true
        end
        for item_key, _ in pairs(line_data.ingredients) do
            ingredients[item_key] = true
        end
    end

    local intermediates = solver.util.set.intersection(products, ingredients)  ---@type SolverSet

    local unconstrained_products = {}  ---@type SolverSet
    if (floor_data.quality_enabled or factory_data.platform_model) and floor_data.level == 1 and next(factory_data.products)
            and objective_vector.product == 0 then
        local targets = {}  ---@type SolverSet
        for _, item in pairs(factory_data.products) do targets[structures.pack_item(item)] = true end
        -- A terminal surplus may cross only unrestricted block boundaries.
        local scoped = {}
        for id, subtree in pairs(subtrees) do
            if id ~= floor_id then
                for key in pairs(factory_data.floor_data_map[id].flow_constraints) do
                    if subtree.products[key] then scoped[key] = true end
                end
            end
        end
        for item_key in pairs(products) do
            if not scoped[item_key] and not ingredients[item_key] and not targets[item_key] and not policies[item_key]
                    and not (factory_data.machine_products or {})[item_key] then
                unconstrained_products[item_key] = true
            end
        end
    end

    -- Create the simplex tableau
    local tableau = SimplexTableau:init()

    if factory_data.adjustable_blocks then
        for id, subtree in pairs(subtrees) do
            if id ~= floor_id then
                local local_policies = factory_data.floor_data_map[id].flow_constraints
                for key in pairs(solver.util.set.union(subtree.products, subtree.ingredients)) do
                    local policy = local_policies[key]
                    if policy == "free" then
                        tableau:join_item_scope(key, id, subtree.parent_scope)
                    end
                end
            end
        end
    end

    -- Add line variables to the tableau
    for _, line_data in pairs(relevant_line_data) do
        if next(unconstrained_products) then
            local constrained = lib.flib.shallow_copy(line_data)
            constrained.products = {}
            for item_key, amount in pairs(line_data.products) do
                if not unconstrained_products[item_key] then constrained.products[item_key] = amount end
            end
            tableau:add_line_variable(constrained)
        else tableau:add_line_variable(line_data) end
        for base, choices in pairs(swaps[line_data.id] or {}) do
            tableau:add_research_substitutes(line_data, base, choices, objective_vector.research_substitute)
        end
    end

    local function allows_external_surplus(id, key)
        local policy = factory_data.floor_data_map[id].flow_constraints[key]
        if policy == "balance" or policy == "input" then return false end
        local parent = subtrees[id].parent_scope
        return id == floor_id or allows_external_surplus(parent or floor_id, key)
    end

    local function export_cost(key, cost)
        -- A substitution saving one primary pack must not pay for exporting that same pack.
        if research_primary[key] then return math.min(cost, -objective_vector.research_substitute - 1) end
        return cost
    end

    if factory_data.adjustable_blocks then
        for id, subtree in pairs(subtrees) do
            if id ~= floor_id then
                local local_policies = factory_data.floor_data_map[id].flow_constraints
                for key in pairs(solver.util.set.union(subtree.products, subtree.ingredients)) do
                    local policy = local_policies[key]
                    local joined = policy == "free"
                    if not joined and (policy == "input" or not policy and subtree.ingredients[key] and not subtree.products[key]) then
                        tableau:add_transfer_variable(key, id, subtree.parent_scope, "in")
                    end
                    if not unconstrained_products[key] and not joined and (policy == "output" or not policy and subtree.products[key] and (subtree.outputs[key] or not ingredients[key])) then
                        tableau:add_transfer_variable(key, id, subtree.parent_scope, "out")
                    elseif not policy and subtree.products[key] and not subtree.outputs[key] and ingredients[key]
                            and allows_external_surplus(id, key) then
                        -- Keep secondary surplus out of the parent supply without forcing its consumption.
                        tableau:add_item_variable(key, "export", export_cost(key,
                            item_cost(key, "out") * objective_vector.intermediate_out), id)
                    end
                end
            end
        end
    end

    local internal_consumption = {}
    if floor_data.level == 1 and factory_data.platform_model then
        for _, item in ipairs(factory_data.ingredients) do
            local key = structures.pack_item(item)
            if item.type == "item" and prototypes.asteroid_chunk[item.name] and products[key] and ingredients[key]
                    and (not policies[key] or policies[key] == "balance") then
                internal_consumption[key] = true
            end
        end
    end

    -- Require the measured supply chain to feed its own downstream recipes.
    local onboard = {}
    if floor_data.level == 1 and factory_data.platform_measured_collection then
        for key in pairs(ingredients) do
            local item = structures.unpack_item(key)
            if item.type == "item" and (prototypes.asteroid_chunk[item.name]
                    or item.name == "firearm-magazine" and products[key]) then onboard[key] = true end
        end
        local changed = true
        while changed do
            changed = false
            for _, line in ipairs(relevant_line_data) do
                for key in pairs(line.ingredients) do
                    if onboard[key] then
                        for product in pairs(line.products) do
                            if not onboard[product] then onboard[product], changed = true, true end
                        end
                        break
                    end
                end
            end
        end
    end

    -- Explicit policies govern the plan's external balance, including qualified intermediates.
    local all_items = solver.util.set.union(products, ingredients)
    for item_key in pairs(all_items) do
        local policy = policies[item_key]
        local export_allowed = policy and (policy == "free" or policy == "output")
            or not policy and products[item_key]
        if export_allowed and not unconstrained_products[item_key] then
            local objective = item_cost(item_key, "out") * (intermediates[item_key]
                and objective_vector.intermediate_out or objective_vector.product)
            tableau:add_item_variable(item_key, "export", export_cost(item_key, objective))
        end

        local import_allowed = policy and (policy == "free" or policy == "input")
            or not policy and ingredients[item_key]
        -- Only configured input amounts or already required imports can supply substitute qualities.
        local import_limit = accepted[item_key] and math.max(0, (baseline.ingredients[item_key] or 0)
            - (explicit_inputs[item_key] or 0))
        if import_limit == 0 then import_allowed = false end
        local item = structures.unpack_item(item_key)
        if (floor_data.level == 1 or products[item_key]) and item.type == "entity" and (item.name:match("^custom%-platform%-") and item.name ~= "custom-platform-capacity"
            or item.name == "custom-thrust" and factory_data.platform_model and not factory_data.platform_preview_fixed and products[item_key]) then import_allowed = false end
        if onboard[item_key] and not policy then import_allowed = false end
        if floor_data.level == 1 and factory_data.platform_capacity_limited
                and item.name == "custom-platform-capacity" then import_allowed = false end
        if import_allowed and not internal_consumption[item_key] then
            local objective = item_cost(item_key, "in") * (intermediates[item_key]
                and objective_vector.intermediate_in or objective_vector.ingredient)
            tableau:add_item_variable(item_key, "import", objective)
            if import_limit then tableau:add_item_constraint(item_key, "import", "<=", import_limit) end
        end
    end

    if floor_data.level == 1 then
        -- Add additional variable and constraint to target products, so we get a bounded solution
        for _, item in pairs(factory_data.products) do  ---@cast item SolverItem
            local item_key = structures.pack_item(item)
            if products[item_key] then
                local objective = item_cost(item_key, "out") * objective_vector.target_product
                tableau:add_item_variable(item_key, "output", objective)
                tableau:add_item_constraint(item_key, "output", "<=", item.amount, objective)
            end
        end

        if factory_data.adjustable_blocks then
            for key in pairs(factory_data.machine_products) do
                if products[key] then tableau:add_item_variable(key, "output", 0) end
            end
        end

        -- Add additional variable and constraint for limited ingredients
        for _, item in pairs(factory_data.ingredients) do  ---@cast item SolverItem
            local item_key = structures.pack_item(item)
            local policy = policies[item_key]
            if internal_consumption[item_key] then
                tableau:add_consumption_target(item_key, relevant_line_data, item.amount, objective_vector.limited_ingredient)
            elseif ingredients[item_key] and policy ~= "balance" and policy ~= "output" then
                local optional = (factory_data.optional_research_inputs or {})[item_key]
                local objective = optional and 0 or item_cost(item_key, "in") * objective_vector.limited_ingredient
                tableau:add_item_variable(item_key, "input", objective)
                tableau:add_item_constraint(item_key, "input", item.name == "custom-platform-capacity" and "==" or "<=", item.amount, objective)
            end
        end

        -- Add aditional constraint for machine requirements
        for _, line_data in pairs(relevant_line_data) do
            if line_data.measured_collection_limit then
                tableau:add_line_constraint(line_data.id, "<=", line_data.measured_collection_limit, nil, nil, "collection")
            end
            if line_data.machine_requirement then
                local limit = line_data.machine_requirement.count
                tableau:add_line_constraint(line_data.id, "==", limit, objective_vector.machine_limit, line_data.collection_capacity)
            end
        end
    else
        -- Artificially limit the top line to one machine so we get a solution for this subfloor
        local _, line_data = next(relevant_line_data)  ---@cast line_data -nil
        tableau:add_line_constraint(line_data.id, "==", 1, objective_vector.target_machine, line_data.collection_capacity)
    end

    if baseline then
        -- Keep existing supply and research demand as ceilings when redirecting optional packs.
        for index, line in ipairs(relevant_line_data) do
            local fixed = floor_data.level == 1 and line.machine_requirement or floor_data.level > 1 and index == 1
            if not fixed and (swaps[line.id] or next(solver.util.set.intersection(line.products, accepted))) then
                local previous = baseline.line_result_map[line.id]
                tableau:add_line_constraint(line.id, "<=", previous and previous.machine_amount or 0)
            end
        end
    end

    -- Solve the tableau
    local result = tableau:solve(floor_id, factory_data.adjustable_blocks or floor_data.quality_enabled)
    if result.status == "solved" and next(unconstrained_products) then
        -- Free exports have no objective weight or consumer; recover their full output from the solved lines.
        for _, line_data in pairs(relevant_line_data) do
            local line_result = result.line_result_map[line_data.id]
            if line_result then
                for item_key, amount in pairs(line_data.products) do
                    if unconstrained_products[item_key] then
                        structures.map.add(result.products, structures.unpack_item(item_key,
                            amount * line_result.machine_amount))
                    end
                end
            end
        end
    end
    return result
end

function simplex_engine.solve_floor(factory_data, floor_id)
    local baseline = solve_floor(factory_data, floor_id)
    if baseline and baseline.status == "solved" then
        local function has_alternatives(id)
            for _, line_id in ipairs(factory_data.floor_data_map[id].line_ids) do
                local line = factory_data.line_data_map[line_id]
                if factory_data.adjustable_blocks and factory_data.floor_data_map[line_id] then
                    if has_alternatives(line_id) then return true end
                elseif line.research_alternatives then return true end
            end
            return false
        end
        if has_alternatives(floor_id) then
            local mixed = solve_floor(factory_data, floor_id, baseline)
            if mixed.status == "solved" then return mixed end
        end
    end
    return baseline
end

-- Recover net block exchanges from the solved recipe rates, cancelling opposite transfers.
function simplex_engine.solve_plan(factory_data, root_id)
    local solved = factory_data.floor_data_map[root_id] and simplex_engine.solve_floor(factory_data, root_id)
        or {id=root_id, status="solved", products={}, ingredients={}, line_result_map={}}
    local results = {}
    local function recover(id)
        local data = factory_data.floor_data_map[id]
        local result = {id=id, status=solved.status, products={}, ingredients={}, line_result_map={}}
        results[id] = result
        if data then
            for _, line_id in ipairs(data.line_ids) do
                local child = factory_data.floor_data_map[line_id]
                if child then
                    local child_result = recover(line_id)
                    result.line_result_map[line_id] = {id=line_id, machine_amount=1}
                    for _, category in ipairs{"products", "ingredients"} do
                        for key, amount in pairs(child_result[category]) do
                            structures.map.add(result[category], structures.unpack_item(key, amount))
                        end
                    end
                elseif solved.status == "solved" then
                    local line_result = solved.line_result_map[line_id]
                    result.line_result_map[line_id] = line_result
                    local count = line_result and line_result.machine_amount or 0
                    for _, category in ipairs{"products", "ingredients"} do
                        for key, amount in pairs(factory_data.line_data_map[line_id][category]) do
                            structures.map.add(result[category], structures.unpack_item(key, amount * count))
                        end
                    end
                    for key, amount in pairs(line_result and line_result.research_delta or {}) do
                        structures.map.add(result.ingredients, structures.unpack_item(key, amount), nil, true)
                    end
                end
            end
        end
        structures.map.reduce_items(result.products, result.ingredients, true)
        return result
    end
    recover(root_id)
    if solved.status == "solved" then
        local valid = true
        local root = results[root_id]
        local keys = solver.util.set.union(solver.util.set.union(root.products, root.ingredients),
            solver.util.set.union(solved.products, solved.ingredients))
        -- Verify global conservation after cancelling all internal transfers.
        for key in pairs(keys) do
            local actual = (root.products[key] or 0) - (root.ingredients[key] or 0)
            local external = (solved.products[key] or 0) - (solved.ingredients[key] or 0)
            if math.abs(actual - external) > MAGIC_NUMBERS.margin_of_error * math.max(1, math.abs(actual), math.abs(external)) then
                valid = false
            end
        end
        for id, result in pairs(results) do
            if id ~= root_id then
                for key, policy in pairs(factory_data.floor_data_map[id].flow_constraints) do
                    local input, output = result.ingredients[key] or 0, result.products[key] or 0
                    if (policy == "balance" or policy == "output") and input > MAGIC_NUMBERS.margin_of_error
                        or (policy == "balance" or policy == "input") and output > MAGIC_NUMBERS.margin_of_error then valid = false end
                end
            end
        end
        if not valid then
            for _, result in pairs(results) do
                result.status, result.products, result.ingredients, result.line_result_map = "no_solution", {}, {}, {}
            end
            return results
        end
    end
    results[root_id].products, results[root_id].ingredients = solved.products, solved.ingredients
    results[root_id].consumption_targets = solved.consumption_targets
    return results
end

return simplex_engine
