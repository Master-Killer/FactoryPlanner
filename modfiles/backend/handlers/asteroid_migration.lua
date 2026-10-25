local Line = require("backend.data.Line")
local chain = require("backend.handlers.asteroid_chain")
local migration = {}

-- Preserve production and settings while upgrading the previous collection models.
function migration.run(factory, player)
    local changed, unfold = false, {}
    local function insert(floor, recipe, before, old)
        local line = Line.init(recipe)
        floor:insert(line, before, "previous")
        line:change_machine_to_default(player)
        if old then
            line.active, line.done, line.comment = old.active, old.done, old.comment
            if line.recipe.proto.shared_collection and old.machine.proto.asteroid_collector then
                line.machine.quality_proto = old.machine.quality_proto
            end
        end
        line:validate(player)
        return line
    end
    local function scan(floor)
        local obsolete, collection, origins = {}, nil, {}
        for line in floor:iterator() do
            local recipe = line.class == "Line" and line.recipe.proto
            if not recipe then scan(line)
            elseif recipe.shared_collection then collection = line
            elseif recipe.asteroid_stage == "collection" or recipe.asteroid_stage == "arrivals" or recipe.asteroid_collection then
                obsolete[#obsolete+1] = line
                local origin = factory.space_context
                if recipe.asteroid_collection then
                    local kind = recipe.asteroid_collection
                    origin = {kind=kind, name=recipe.name:sub(#("impostor-asteroid-" .. kind .. "-")+1)}
                end
                if origin then origins[origin.kind .. "-" .. origin.name] = origin end
            end
        end
        for _, old in ipairs(obsolete) do
            if old.recipe.proto.asteroid_stage ~= "arrivals" and not collection then
                collection = insert(floor, assert(prototyper.util.find("recipes", "impostor-collect-asteroids")), old, old)
            elseif collection and old.comment ~= "" then
                collection.comment = collection.comment == "" and old.comment or collection.comment .. "\n" .. old.comment
            end
            floor:remove(old, true)
            changed = true
        end
        for key, origin in pairs(origins) do
            local environment = chain.environment(origin)
            local sizes = {}
            for _, product in ipairs(environment and environment.products or {}) do
                local size = product.name:find("custom-space-chunk-", 1, true) and "chunks"
                    or product.name:match("^custom%-space%-asteroid%-(%w+)%-")
                if size then sizes[size] = true end
            end
            if environment then
                for size in pairs(sizes) do
                    local recipe = prototyper.util.find("recipes", "impostor-space-" .. key .. "-" .. size)
                    local exists = false
                    for line in floor:iterator() do
                        if line.class == "Line" and line.recipe.proto.name == recipe.name then exists = true end
                    end
                    if not exists then insert(floor, recipe) end
                end
                -- Legacy flattened recipes implicitly included every destruction size.
                local seen = {}
                local function visit(name)
                    if seen[name] then return end
                    seen[name] = true
                    local asteroid = name:match("^custom%-space%-asteroid%-(.+)$")
                    if not asteroid then return end
                    local destruction = prototyper.util.find("recipes", "impostor-destroy-" .. asteroid .. "-gun-turret-firearm-magazine")
                    if not destruction then return end
                    for _, child in ipairs(destruction.products) do visit(child.name) end
                    for line in floor:iterator() do
                        if line.class == "Line" and line.recipe.proto.asteroid_target == asteroid then return end
                    end
                    insert(floor, destruction)
                end
                local environment = chain.environment(origin)
                for _, product in ipairs(environment and environment.products or {}) do visit(product.name) end
            end
        end
        if floor.level > 1 and floor.first and floor.first.class == "Line" and floor.first.recipe.proto.shared_collection then
            unfold[#unfold+1] = floor
        end
    end
    scan(factory.top_floor)
    for _, floor in ipairs(unfold) do
        local parent, lines = floor.parent, {}
        for line in floor:iterator() do lines[#lines+1] = line end
        for _, line in ipairs(lines) do
            floor:remove(line, true)
            parent:insert(line, floor, "previous")
        end
        parent:remove(floor, true)
        changed = true
    end
    if changed then
        factory.space_context = nil
        factory.top_floor:reset_location()
        factory:clear_solver_cache()
    end
    return changed
end

return migration
