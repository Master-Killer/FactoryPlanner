local Line = require("backend.data.Line")
local chain = require("backend.handlers.asteroid_chain")
local migration = {}

-- Upgrade old collection lines in place; factory targets and unrelated production stay intact.
function migration.run(factory, player)
    local old_lines, selected, mixed = {}, nil, false
    local function scan(floor)
        for line in floor:iterator() do
            if line.class == "Floor" then scan(line)
            elseif line.recipe.proto.asteroid_collection or line.recipe.proto.asteroid_stage == "arrivals" then
                old_lines[#old_lines+1] = line
                local kind = line.recipe.proto.asteroid_collection
                if kind then
                    local name = line.recipe.proto.name:sub(#("impostor-asteroid-" .. kind .. "-") + 1)
                    if selected and (selected.kind ~= kind or selected.name ~= name) then mixed = true end
                    selected = {kind=kind, name=name}
                end
            end
        end
    end
    scan(factory.top_floor)
    if #old_lines == 0 then return false end
    if not factory.space_context and selected and not mixed then factory.space_context = selected end
    for _, old in ipairs(old_lines) do
        local floor = old.parent
        if old.recipe.proto.asteroid_collection then
            local recipes, seen = {}, {}
            local function include(name)
                if seen[name] then return end
                seen[name] = true
                local chunk = name:match("^custom%-space%-chunk%-(.+)$")
                local asteroid = name:match("^custom%-space%-asteroid%-(.+)$")
                local recipe_name = chunk and "impostor-collect-" .. chunk or asteroid
                    and "impostor-destroy-" .. asteroid .. "-gun-turret-firearm-magazine"
                local recipe = recipe_name and prototyper.util.find("recipes", recipe_name)
                if not recipe then return end
                for _, product in ipairs(recipe.products) do
                    if product.type == "entity" then include(product.name) end
                end
                recipes[#recipes+1] = recipe
            end
            local environment = chain.environment(factory.space_context)
            if environment then
                for _, product in ipairs(environment.products) do include(product.name) end
            else
                for _, product in ipairs(old.recipe.proto.products) do
                    if product.type == "item" then include(chain.name("chunk", product.name)) end
                end
            end
            for index, recipe in ipairs(recipes) do
                local line = Line.init(recipe)
                floor:insert(line, old, "previous")
                line:change_machine_to_default(player)
                line:validate(player)
                line.active, line.done = old.active, old.done
                if index == 1 then line.comment = old.comment end
            end
        end
        floor:remove(old, true)
        if not floor.first and floor.level > 1 then floor.parent:remove(floor, true) end
    end
    factory.top_floor:reset_location()
    factory:clear_solver_cache()
    return true
end

return migration
