local Line = require("backend.data.Line")
local asteroid_chain = require("backend.handlers.asteroid_chain")
local collection = {}

function collection.add_estimate(parent, machine, player, archived)
    local count = machine:get_collection_estimate()
    local tooltip = count and {"fp.collector_estimate_tt", count,
        lib.format.decimal(machine.collector_rate, lib.format.precision(player))}
        or {"fp.collector_estimate_unset"}
    local button = parent.add{type="button", style="tool_button", enabled=not archived,
        caption=count and {"fp.collector_estimate_count", count} or {"fp.collector_estimate_prompt"},
        tooltip=tooltip, tags={mod="fp", on_gui_click="configure_collection", machine_id=machine.id}}
    button.style.height = 28
end

-- Convert a copy so old comments, calibrations and mixed-location plans remain recoverable.
function collection.legacy_context(factory)
    local selected, count, mixed = nil, 0, false
    local function scan(floor)
        for line in floor:iterator() do
            if line.class == "Floor" then scan(line)
            elseif line.recipe.proto.asteroid_collection then
                count = count + 1
                local kind = line.recipe.proto.asteroid_collection
                local name = line.recipe.proto.name:sub(#("impostor-asteroid-" .. kind .. "-") + 1)
                if selected and (selected.kind ~= kind or selected.name ~= name) then mixed = true end
                selected = {kind=kind, name=name}
            end
        end
    end
    scan(factory.top_floor)
    return not mixed and selected or nil, count
end

function collection.convert_factory(player, factory)
    local context = collection.legacy_context(factory)
    local environment = asteroid_chain.environment(context)
    if not environment then return nil end
    local ordered, seen = {}, {}
    local function include(name)
        if seen[name] then return true end
        seen[name] = true
        local chunk = name:match("^custom%-space%-chunk%-(.+)$")
        local asteroid = name:match("^custom%-space%-asteroid%-(.+)$")
        local recipe
        if chunk then recipe = prototyper.util.find("recipes", "impostor-collect-" .. chunk)
        elseif asteroid then
            recipe = prototyper.util.find("recipes", "impostor-destroy-" .. asteroid .. "-gun-turret-firearm-magazine")
        end
        if not recipe then return false end
        for _, product in ipairs(recipe.products) do
            if product.type == "entity" and not include(product.name) then return false end
        end
        ordered[#ordered+1] = recipe
        return true
    end
    for _, product in ipairs(environment.products) do if not include(product.name) then return nil end end
    local source_proto = prototyper.util.find("recipes", "impostor-asteroid-arrivals")
    if not source_proto then return nil end
    local clone = factory:clone(player)
    clone.name = factory.name .. " [img=entity/asteroid-collector]"
    clone.space_context = context
    local function convert(floor)
        local old_lines = {}
        for line in floor:iterator() do old_lines[#old_lines+1] = line end
        for _, old in ipairs(old_lines) do
            if old.class == "Floor" then convert(old)
            elseif old.recipe.proto.asteroid_collection then
                local source = Line.init(source_proto)
                floor:replace(old, source)
                source:change_machine_to_default(player)
                source.active, source.done, source.comment = old.active, old.done, old.comment
                for _, recipe in ipairs(ordered) do
                    local line = Line.init(recipe)
                    floor:insert(line, source, "previous")
                    line:change_machine_to_default(player)
                    line.active = old.active
                end
            end
        end
    end
    convert(clone.top_floor)
    factory.parent:insert(clone, factory, "next")
    clone:validate(player)
    clone:clear_solver_cache()
    solver.update(player, clone)
    lib.context.set(player, clone)
    return clone
end

return collection
