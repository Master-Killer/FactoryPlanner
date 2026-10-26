local Line = require("backend.data.Line")
local chain = require("backend.handlers.asteroid_chain")
local provenance = require("backend.handlers.asteroid_provenance")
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
        local obsolete, choices, collection, origins = {}, {}, nil, {}
        for line in floor:iterator() do
            local recipe = line.class == "Line" and line.recipe.proto
            if not recipe then scan(line)
            elseif recipe.origin_selection then choices[#choices+1] = line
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
        for _, line in ipairs(choices) do
            local source = provenance.add(player, floor, line.recipe.proto, line.previous)
            if line.comment ~= "" then source.comment = line.comment end
            floor:remove(line, true)
            changed = true
        end
        for key in pairs(origins) do
            local choice = prototyper.util.find("recipes", "impostor-space-" .. key .. "-chunks")
            if choice then provenance.add(player, floor, choice) end
        end
        if #obsolete > 0 and floor.level > 1 and floor.first and floor.first.class == "Line" and floor.first.recipe.proto.shared_collection then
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
