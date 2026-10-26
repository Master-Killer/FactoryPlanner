local Line = require("backend.data.Line")
local platform = require("backend.handlers.space_platform")
local provenance = {}

function provenance.add(player, floor, choice, relative)
    local selection = choice.origin_selection
    local last = relative
    local function insert(recipe)
        local line = Line.init(recipe)
        floor:insert(line, last, last and "next" or nil)
        line.recipe:apply_temperature_defaults(player)
        line:change_machine_to_default(player)
        line:validate(player)
        last = line
        return line
    end
    for _, target in ipairs(choice.origin_targets) do
        local exists = false
        for line in floor:iterator() do
            if line.class == "Line" and line.recipe.proto.asteroid_target == target and line.active then exists = true end
        end
        if not exists then
            local recipe = prototyper.util.find("recipes", "impostor-destroy-" .. target .. "-gun-turret-firearm-magazine")
            if recipe then insert(recipe) end
        end
    end
    local name = "impostor-space-origin-" .. selection.kind .. "-" .. selection.name
    local source
    for line in floor:iterator() do
        if line.class == "Line" and line.recipe.proto.name == name then source = line end
    end
    if not source then source = insert(assert(prototyper.util.find("recipes", name))) end
    local model = platform.model(lib.get_ancestor(floor, "Factory"))
    if not model then
        model = insert(assert(prototyper.util.find("recipes", "impostor-space-platform")))
        model.machine.platform_free_axis = selection.kind == "orbit" and "length" or "speed"
    end
    return source
end

return provenance
