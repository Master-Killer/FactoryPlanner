---@diagnostic disable
return {check=function()
    assert(not script.active_mods['space-age'])
    assert(not prototyper.util.find('items','custom-thrust','entity'))
    for _,recipe in pairs(storage.prototypes.recipes) do assert(not recipe.propulsion_fill) end
    for _,recipe in pairs(storage.prototypes.recipes) do assert(not recipe.asteroid_collection) end
    for _,category in pairs(storage.prototypes.machines) do
        for _,machine in pairs(category.members) do assert(not machine.virtual_source) end
    end
end}
