local structures = require("backend.calculation.structures")

local production_order = {}

-- The component traversal is adapted from Factory Planner upstream, commit 58d5e567.
---@class SortNode
---@field line_object LineObject
---@field products SolverMap
---@field position integer
---@field index integer
---@field component LineObject[]?

---@param nodes SortNode[]
---@param consumers table<SolverItemKey, SortNode[]>
---@return LineObject[]
local function sort_nodes(nodes, consumers)
    -- Tarjan's algorithm emits strongly connected components in consumer-first order
    local components = {}  ---@type LineObject[][]
    local stack = {}  ---@type SortNode[]
    local next_index = 1

    ---@param node SortNode
    ---@return integer lowlink
    local function visit(node)
        node.index = next_index
        next_index = next_index + 1
        table.insert(stack, node)

        -- Track the lowest discovery index reached via tree edges and at most one edge back to the stack
        local lowlink = node.index
        local neighbors, seen = {}, {}
        for item_key in pairs(node.products) do
            for _, consumer in ipairs(consumers[item_key] or {}) do
                if not seen[consumer] then
                    seen[consumer] = true
                    neighbors[#neighbors+1] = consumer
                end
            end
        end
        table.sort(neighbors, function(a, b) return a.position < b.position end)
        for _, consumer in ipairs(neighbors) do
            if consumer.index == 0 then
                lowlink = math.min(lowlink, visit(consumer))
            elseif not consumer.component then  -- still on the stack
                lowlink = math.min(lowlink, consumer.index)
            end
        end

        -- If no earlier node on the stack is reachable, this node starts the component
        if lowlink == node.index then
            local component = {}  ---@type LineObject[]
            table.insert(components, component)
            repeat
                local member = table.remove(stack)  ---@as SortNode
                member.component = component
            until member == node
        end
        return lowlink
    end

    for _, node in ipairs(nodes) do
        if node.index == 0 then visit(node) end
    end

    -- Populate each component in floor order instead of stack order
    for _, node in ipairs(nodes) do
        table.insert(node.component--[[@cast -nil]], node.line_object)
    end

    local order = {}  ---@type LineObject[]
    for _, component in ipairs(components) do
        for _, line_object in ipairs(component) do table.insert(order, line_object) end
    end
    return order
end

---@param item SimpleItem
local function is_material_flow(item)
    return item.amount > 0 and (item.proto.type == "item" or item.proto.type == "fluid")
end

---@param line LineObject
---@return SolverMap products, SolverMap ingredients
local function material_flows(line)
    local products, ingredients = {}, {}
    for _, item in ipairs(line.products) do
        if is_material_flow(item) then structures.map.add(products, item) end
    end
    for _, item in ipairs(line.ingredients) do
        if is_material_flow(item) then
            local name = (line.class == "Floor") and item.proto.name or line.recipe:get_name_with_temperature(item.proto)
            structures.map.add(ingredients, {type=item.proto.type, name=name,
                quality_proto=item.quality_proto, amount=item.amount})
        end
    end

    -- The solver exposes a line's fuel separately from its ingredients.
    if line.class == "Line" then
        local fuel = line.machine.fuel
        if fuel and fuel.amount > 0 then
            structures.map.add(ingredients, {type=fuel.proto.type, name=fuel:get_name_with_temperature(),
                quality_proto=fuel.quality_proto, amount=fuel.amount})
        end
    end
    structures.map.reduce_items(products, ingredients, true)
    return products, ingredients
end

--- Return a display order without changing the floor or its calculated results.
---@param floor Floor
---@param statuses table<LineObject, LineStatus|FloorStatus|false>
---@return LineObject[]
function production_order.by_dependencies(floor, statuses)
    local rows, nodes, consumers = {}, {}, {}
    local can_sort = not floor.solver_error and not floor:is_suspended() and not floor:get_factory().top_floor.solver_error
    for line in floor:iterator() do
        local position = #rows + 1
        rows[position] = line

        -- Keep the defining recipe and rows without usable results in their original slots.
        if can_sort and (floor.level == 1 or line ~= floor.first) then
            local status = line:get_status()
            statuses[line] = status or false
            if not status then
                local products, ingredients = material_flows(line)
                if next(products) or next(ingredients) then
                    local node = {line_object=line, products=products, position=position, index=0}
                    nodes[#nodes+1] = node
                    for item_key in pairs(ingredients) do
                        consumers[item_key] = consumers[item_key] or {}
                        table.insert(consumers[item_key], node)
                    end
                end
            end
        end
    end

    local sorted = sort_nodes(nodes, consumers)
    for index, node in ipairs(nodes) do rows[node.position] = sorted[index] end
    return rows
end

return production_order
