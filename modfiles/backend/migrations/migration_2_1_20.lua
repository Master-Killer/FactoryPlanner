---@diagnostic disable

local migration = {}

local function initialize_target(item)
    item.category = item.category or "product"
    if item.active == nil then item.active = true end
end

function migration.player_table(player_table)
    local function clear_legacy_items(floor)
        floor.byproducts = nil
        for line in floor:iterator() do
            if line.class == "Floor" then clear_legacy_items(line)
            else line.byproducts = nil end
        end
    end
    for district in player_table.realm:iterator() do
        for factory in district:iterator() do
            for item in factory:iterator() do initialize_target(item) end
            clear_legacy_items(factory.top_floor)
        end
    end
end

function migration.packed_factory(packed_factory)
    packed_factory.items = packed_factory.items or packed_factory.products or {}
    for _, item in pairs(packed_factory.items) do initialize_target(item) end
    packed_factory.products = nil
end

return migration
