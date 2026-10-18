---@diagnostic disable
return {check=function()
    assert(not script.active_mods['space-age'])
    for _,recipe in pairs(storage.prototypes.recipes) do assert(not recipe.asteroid_collection) end
    for _,category in pairs(storage.prototypes.machines) do
        for _,machine in pairs(category.members) do assert(not machine.virtual_source) end
    end
end}
