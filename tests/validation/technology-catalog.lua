---@diagnostic disable
-- Compare the complete loaded technology catalogue against the final native prototypes.
return function()
    local checked, usable, imported, outputs = 0, 0, 0, {}
    for name, tech in pairs(prototypes.technology) do
        if not tech.hidden and not tech.research_trigger and #tech.research_unit_ingredients > 0
                and tech.research_unit_energy > 0 then
            checked = checked + 1
            if name:find("^validation%-py%-cost%-") then imported = imported + 1 end
            local recipe = prototyper.util.find("recipes", "impostor-technology-" .. name)
            if recipe then
                usable = usable + 1
                assert(recipe.technology_name == name and recipe.energy == tech.research_unit_energy / 60)
                local expected = {}
                for _, ingredient in pairs(tech.research_unit_ingredients) do
                    local pack = prototypes.item[ingredient.name]
                    local capacity = pack.get_durability("normal")
                        or pack.science_capacity * prototypes.quality.normal.science_capacity_multiplier
                    expected[ingredient.name] = ingredient.amount / capacity
                end
                assert(#recipe.ingredients == #tech.research_unit_ingredients)
                for _, ingredient in pairs(recipe.ingredients) do
                    assert(math.abs(ingredient.amount - expected[ingredient.name]) < 1e-10,
                        name .. ": incorrect pack amount " .. ingredient.name)
                end
                assert(not outputs[recipe.products[1].name], "Technology outputs must stay distinct")
                outputs[recipe.products[1].name] = true
                local item = prototyper.util.find("items", recipe.products[1].name, "entity")
                assert(item and item.technology_name == name)
            end
        end
    end
    assert(checked > 0 and usable > 0)
    log("FP_TECHNOLOGY_CATALOG_PASS " .. checked .. " " .. usable .. " " .. imported)
end
