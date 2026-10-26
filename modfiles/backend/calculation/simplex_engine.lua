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
function simplex_engine.solve_floor(factory_data, floor_id)
    local relevant_line_data = {}  ---@type LineData[]
    local products = {}  ---@type SolverSet
    local ingredients = {}  ---@type SolverSet
    local floor_data = factory_data.floor_data_map[floor_id]
    local policies = floor_data.flow_constraints or {}

    ---@param key SolverItemKey
    ---@param direction FlowDirection
    ---@return number
    local function item_cost(key, direction)
        local item = structures.unpack_item(key)
        local weights = floor_data.simplex_item_weights or {}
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
    for _, line_object_id in ipairs(floor_data.line_ids) do
        table.insert(relevant_line_data, factory_data.line_data_map[line_object_id])
    end

    -- Do not continue if the floor is empty
    if not next(relevant_line_data) then return end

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
        for item_key in pairs(products) do
            if not ingredients[item_key] and not targets[item_key] and not policies[item_key] then
                unconstrained_products[item_key] = true
            end
        end
    end

    -- Create the simplex tableau
    local tableau = SimplexTableau:init()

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
            tableau:add_item_variable(item_key, "export", objective)
        end

        local import_allowed = policy and (policy == "free" or policy == "input")
            or not policy and ingredients[item_key]
        local item = structures.unpack_item(item_key)
        if (floor_data.level == 1 or products[item_key]) and item.type == "entity" and (item.name:match("^custom%-platform%-") and item.name ~= "custom-platform-capacity"
            or item.name == "custom-thrust" and factory_data.platform_model and not factory_data.platform_preview_fixed and products[item_key]) then import_allowed = false end
        if import_allowed then
            local objective = item_cost(item_key, "in") * (intermediates[item_key]
                and objective_vector.intermediate_in or objective_vector.ingredient)
            tableau:add_item_variable(item_key, "import", objective)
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

        -- Add additional variable and constraint for limited ingredients
        for _, item in pairs(factory_data.ingredients) do  ---@cast item SolverItem
            local item_key = structures.pack_item(item)
            local policy = policies[item_key]
            if ingredients[item_key] and policy ~= "balance" and policy ~= "output" then
                local objective = item_cost(item_key, "in") * objective_vector.limited_ingredient
                tableau:add_item_variable(item_key, "input", objective)
                tableau:add_item_constraint(item_key, "input", item.name == "custom-platform-capacity" and "==" or "<=", item.amount, objective)
            end
        end

        -- Add aditional constraint for machine requirements
        for _, line_data in pairs(relevant_line_data) do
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

    -- Solve the tableau
    local result = tableau:solve(floor_id, floor_data.simplex_basis, floor_data.quality_enabled)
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

return simplex_engine
