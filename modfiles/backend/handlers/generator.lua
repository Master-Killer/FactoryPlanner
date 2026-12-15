local asteroid_profiles = require("backend.handlers.asteroid_profiles")
local propulsion = require("backend.handlers.propulsion")
local asteroid_chain = require("backend.handlers.asteroid_chain")
local generator = {
    util = require("backend.handlers.generator_util"),

    recipes = {},
    items = {},
    machines = {},
    fuels = {},
    belts = {},
    pumps = {},
    silos = {},
    wagons = {},
    modules = {},
    beacons = {},
    locations = {},
    qualities = {}
}

---@class ResearchSet
---@field category string
---@field pack_set table<string, boolean>
---@field costs table<string, ResearchCost>

---@class ResearchCost
---@field ticks double
---@field technology_name string
---@field amounts table<string, uint>

---@alias SurfaceConditionsMap table<string, SurfaceCondition[]>
---@alias CompatibleLocationSet table<string, boolean>

-- Data collected during recipe generation, reused by later stages of the same build
---@class GeneratorContext
---@field resource_deposits LuaEntityPrototype[]
---@field first_generator string?
---@field rocket_parts table<string, boolean>
---@field pumped_tiles LuaTilePrototype[]
---@field tile_can_have_plant table<string, string[]>
---@field asteroid_collector LuaEntityPrototype?
---@field asteroid_targets table<string, LuaEntityPrototype>
---@field asteroid_weapons table[]
---@field research_sets table<string, ResearchSet>
---@field research_groups {group: ItemGroup, subgroup: ItemGroup}?
---@field recipe_surface_conditions SurfaceConditionsMap
---@field machine_surface_conditions SurfaceConditionsMap


---@class FPPrototype
---@field id integer
---@field data_type DataType
---@field name string
---@field localised_name LocalisedString
---@field sprite SpritePath
---@field factoriopedia_id FPFactoriopediaID?
---@field technology_name string?

---@class FPPrototypeWithCategory: FPPrototype
---@field category_id integer

---@alias AnyFPPrototype FPPrototype | FPPrototypeWithCategory


---@param list AnyNamedPrototypes
---@param prototype FPPrototype
---@param category string?
local function insert_prototype(list, prototype, category)
    if category == nil then
        ---@cast list NamedPrototypes<FPPrototype>
        list[prototype.name] = prototype
    else
        ---@cast list NamedPrototypesWithCategory<FPPrototype>
        list[category] = list[category] or { name = category, members = {} }
        list[category].members[prototype.name] = prototype
    end
end

---@param list AnyNamedPrototypes
---@param name string
---@param category string?
local function remove_prototype(list, name, category)
    if category == nil then
        ---@cast list NamedPrototypes<FPPrototype>
        list[name] = nil
    else
        ---@cast list NamedPrototypesWithCategory<FPPrototype>
        list[category].members[name] = nil
        if next(list[category].members) == nil then list[category] = nil end
    end
end


---@class FPRecipePrototype: FPPrototype
---@field data_type "recipes"
---@field categories table<string, boolean>
---@field combined_category string
---@field energy double
---@field emissions_multiplier double
---@field emissions_per_craft EmissionsMap?
---@field ingredients Ingredient[]
---@field products FormattedProduct[]
---@field main_product FormattedProduct?
---@field allowed_effects AllowedEffects?
---@field allowed_module_categories table<string, boolean>?
---@field maximum_productivity IntegerEffectValue
---@field productivity_recipe string?
---@field type_counts { products: ItemTypeCounts, ingredients: ItemTypeCounts }
---@field compatible_locations CompatibleLocationSet
---@field recycling boolean
---@field barreling boolean
---@field enabling_technologies string[]?
---@field heat_capacity double?
---@field asteroid_collection "orbit" | "route"?
---@field propulsion_fill number?
---@field asteroid_stage "collection" | "defence" | "arrivals" | "source" | "origin" | "platform"?
---@field shared_collection boolean?
---@field space_origin {kind: string, name: string}?
---@field origin_selection {kind: string, name: string, size: string}?
---@field origin_targets string[]?
---@field platform_model boolean?
---@field asteroid_target string?
---@field asteroid_weapon table?
---@field custom boolean
---@field additional_unlock_requirements UnlockableID[]?
---@field unlock_without_machine boolean?
---@field location_restricted boolean?
---@field enabled_from_the_start boolean
---@field hidden boolean
---@field order string
---@field group ItemGroup
---@field subgroup ItemGroup
---@field tooltip LocalisedString?

---@param context GeneratorContext
---@return NamedPrototypes<FPRecipePrototype>
function generator.recipes.generate(context)
    local recipes = {}   ---@type NamedPrototypes<FPRecipePrototype>

    ---@return FPRecipePrototype
    local function custom_recipe()
        ---@diagnostic disable-next-line: missing-fields
        local recipe = {
            combined_category = "",  -- filled in by machine generator
            custom = true,
            can_set_quality = false,
            enabled_from_the_start = true,
            hidden = false,
            maximum_productivity = 2^53,
            emissions_multiplier = 1,
            compatible_locations = {}
        }  ---@type FPRecipePrototype
        generator.util.add_default_groups(recipe)
        return recipe
    end

    -- Determine researchable & productivity recipes
    local researchable_recipes = {}  ---@type table<string, string[]>
    local productivity_recipes = {}  ---@type table<string, boolean>
    local any_mining_productivity = false

    local tech_filter = {{filter="has-effects"}}
    for _, tech_proto in pairs(prototypes.get_technology_filtered(tech_filter)) do
        for _, effect in pairs(tech_proto.effects) do
            if effect.type == "unlock-recipe" and not tech_proto.hidden then
                local recipe_name = effect.recipe
                researchable_recipes[recipe_name] = researchable_recipes[recipe_name] or {}
                table.insert(researchable_recipes[recipe_name], tech_proto.name)
            elseif effect.type == "change-recipe-productivity" then
                productivity_recipes[effect.recipe] = true
            elseif effect.type == "mining-drill-productivity-bonus" then
                any_mining_productivity = true

            end
        end
    end

    -- Determine plant->seed map and item->launch_result map
    local plant_seed_map, launch_products = {}, {}
    for _, item_proto in pairs(prototypes.item) do
        if item_proto.plant_result then
            plant_seed_map[item_proto.plant_result.name] = item_proto.name
        elseif #item_proto.rocket_launch_products > 0 then
            launch_products[item_proto.name] = item_proto.rocket_launch_products
        end
    end

    local recycling_recipes = storage.integrations.recycling_recipes
    local compacting_recipes = storage.integrations.compacting_recipes

    -- Add all standard recipes
    local recipe_filter = {{filter="energy", comparison=">", value=0},
        {filter="energy", comparison="<", value=1e+21, mode="and"},
        {filter="is-parameter", invert=true, mode="and"}}
    for recipe_name, proto in pairs(prototypes.get_recipe_filtered(recipe_filter)) do
        local categories = {}
        for _, category in pairs(proto.categories) do categories[category] = true end

        ---@diagnostic disable-next-line: missing-fields
        local recipe = {
            name = proto.name,
            localised_name = proto.localised_name,
            sprite = "recipe/" .. proto.name,
            categories = categories,
            combined_category = "",  -- filled in by machine generator
            energy = proto.energy,
            emissions_multiplier = proto.emissions_multiplier,
            allowed_effects = proto.allowed_effects,  -- can be nil
            allowed_module_categories = proto.allowed_module_categories,  -- can be nil
            maximum_productivity = math.floor(proto.maximum_productivity
                * MAGIC_NUMBERS.effect_precision + 1e-4),
            productivity_recipe = (productivity_recipes[proto.name] or categories["crushing"] and (not proto.allowed_effects or proto.allowed_effects.productivity)) and proto.name or nil,
            compatible_locations = {},
            recycling = recycling_recipes[proto.name],
            barreling = compacting_recipes[proto.name],
            enabling_technologies = researchable_recipes[recipe_name],  -- can be nil
            custom = false,
            can_set_quality = proto.can_set_quality,
            has_quality_rules = false,
            enabled_from_the_start = proto.enabled,
            hidden = proto.hidden,
            order = proto.order,
            group = generator.util.generate_group_table(proto.group),
            subgroup = generator.util.generate_group_table(proto.subgroup)
        }  ---@type FPRecipePrototype

        context.recipe_surface_conditions[proto.name] = proto.surface_conditions

        generator.util.format_recipe(recipe, proto.products, proto.main_product, proto.ingredients)
        for _, items in ipairs{proto.products, proto.ingredients} do
            for _, item in pairs(items) do
                if item.quality_min or item.quality_max or item.quality_change then
                    recipe.has_quality_rules = true
                end
            end
        end
        insert_prototype(recipes, recipe, nil)
    end

    -- Each tower has its own category, shared by all seeds it accepts.
    local agricultural_categories = {}
    for _, seed_name in pairs(plant_seed_map) do agricultural_categories[seed_name] = {} end
    local tower_filter = {{filter="type", type="agricultural-tower"},
        {filter="hidden", invert=true, mode="and"}}
    for _, tower in pairs(prototypes.get_entity_filtered(tower_filter)) do
        local category = "agricultural-tower-" .. tower.name
        if tower.accepted_seeds then
            for _, seed_name in pairs(tower.accepted_seeds) do
                if agricultural_categories[seed_name] then
                    agricultural_categories[seed_name][category] = true
                end
            end
        else
            for _, categories in pairs(agricultural_categories) do categories[category] = true end
        end
    end

    local pumped_fixed_fluids = {}  ---@type table<string, boolean>
    local boiler_recipes = {}  ---@type table<string, FPRecipePrototype>
    local silo_recipes = {}  ---@type table<string, FPRecipePrototype>

    -- Hidden plants can still be cultivated through a seed (for example fishing towers).
    local entity_filter = {{filter="hidden", invert=true}, {filter="type", type="plant"}}
    for _, proto in pairs(prototypes.get_entity_filtered(entity_filter)) do
        -- Note the alphabetically first power generating machine for the electricity recipe below
        if proto.type == "generator" or proto.type == "burner-generator" then
            if context.first_generator == nil or proto.name < context.first_generator then
                context.first_generator = proto.name
            end
        end

        -- Recipes fixed to machines are given a special category
        if proto.crafting_categories and proto.energy_usage and proto.fixed_recipe then
            local recipe = recipes[proto.fixed_recipe.name]
            if recipe ~= nil then
                local category = "impostor-fixed-" .. recipe.name
                recipe.categories[category] = true
                recipe.enabled_from_the_start = true
            end
        end

        if proto.type == "resource" then
            local products = proto.mineable_properties.products
            if not products then goto incompatible_proto end
            local main_product = products[1]  ---@as Product

            local recipe = custom_recipe()
            recipe.name = "impostor-" .. proto.name
            recipe.quality_kind = "mining"
            recipe.factoriopedia_id = {type="entity", name=proto.name}
            recipe.additional_unlock_requirements = {{type="entity", name=proto.name}}
            recipe.localised_name = {"", proto.localised_name, " ", {"fp.mining_recipe"}}
            local sprite = "fp_resource_" .. proto.name
            recipe.sprite = helpers.is_valid_sprite_path(sprite) and sprite or (main_product.type .. "/" .. main_product.name)
            recipe.order = proto.order
            recipe.categories = {[proto.resource_category] = true}
            recipe.allowed_effects = {speed=true, productivity=true, quality=true, consumption=true, pollution=true}
            recipe.productivity_recipe = (any_mining_productivity) and "custom-mining" or nil
            recipe.energy = (proto.infinite_resource) and 0 or proto.mineable_properties.mining_time
            recipe.location_restricted = true

            local ingredients = {{type="entity", name="custom-" .. proto.name, amount=1}--[[@as Ingredient]]}

            if proto.mineable_properties.required_fluid then
                table.insert(recipe.additional_unlock_requirements, {type="mining-with-fluid"})
                table.insert(recipe.additional_unlock_requirements, {type="fluid", name=proto.mineable_properties.required_fluid})
            end

            if not proto.infinite_resource and proto.mineable_properties.required_fluid then
                table.insert(ingredients, {
                    type = "fluid",
                    name = proto.mineable_properties.required_fluid,
                    -- fluid_amount is given for a 'set' of mining ops, with a set being 10 ore
                    amount = proto.mineable_properties.fluid_amount--[[@cast -nil]] / 10
                })
            end

            generator.util.format_recipe(recipe, products, main_product, ingredients)
            insert_prototype(recipes, recipe, nil)

            -- Note the deposit so item generation can create its custom item
            table.insert(context.resource_deposits, proto)

            ::incompatible_proto::

        -- Add offshore pump recipes based on fixed fluids
        elseif proto.type == "offshore-pump" then
            local fluid_box = proto.fluidbox_prototypes[1]
            local fluid = fluid_box and fluid_box.filter
            -- Offshore pumps producing the same fluid can share a recipe
            if fluid ~= nil and not pumped_fixed_fluids[fluid.name] then
                pumped_fixed_fluids[fluid.name] = true

                local recipe = custom_recipe()
                recipe.name = "impostor-" .. fluid.name .. "-pumped"
                recipe.factoriopedia_id = {type="fluid", name=fluid.name}
                recipe.localised_name = {"", fluid.localised_name, " ", {"fp.pumping_recipe"}}
                recipe.sprite = "fluid/" .. fluid.name
                recipe.order = fluid.order
                recipe.categories = {["offshore-pump-" .. fluid.name] = true}
                recipe.energy = 1

                local products = {{type="fluid", name=fluid.name, amount=60,
                    temperature=fluid.default_temperature}--[[@as Product]]}
                generator.util.format_recipe(recipe, products, products[1], {})
                insert_prototype(recipes, recipe, nil)
            end

        -- Add agricultural tower recipes
        elseif proto.type == "plant" then
            local products = proto.mineable_properties.products
            if not products then goto incompatible_proto end
            local seed_name = plant_seed_map[proto.name]
            if not seed_name then goto incompatible_proto end
            local main_product = products[1]  ---@as Product

            local recipe = custom_recipe()
            recipe.name = "impostor-" .. proto.name
            recipe.factoriopedia_id = {type="entity", name=proto.name}
            recipe.localised_name = {"", proto.localised_name, " ", {"fp.planting_recipe"}}
            recipe.additional_unlock_requirements = {{type="item", name=seed_name}}
            recipe.sprite = main_product.type .. "/" .. main_product.name
            recipe.order = proto.order
            recipe.categories = agricultural_categories[seed_name]
            recipe.energy = proto.growth_ticks--[[@cast -nil]] / 60
            recipe.location_restricted = proto.autoplace_specification ~= nil or false

            if proto.autoplace_specification then
                local plantable_tiles = {}  ---@type table<string, true>

                for _, tile_restriction in pairs(proto.autoplace_specification.tile_restriction or {}) do
                    if tile_restriction.first then
                        plantable_tiles[tile_restriction.first] = true
                    end
                end

                -- Also consider the tiles on which the plantable tile can be placed on
                for tile, _ in pairs(plantable_tiles) do
                    local tile_proto = prototypes.tile[tile]
                    for _, item in pairs(tile_proto.items_to_place_this or {}) do
                        local item_proto = prototypes.item[item.name]
                        local tile_condition = item_proto.place_as_tile_result and
                            item_proto.place_as_tile_result.tile_condition or {}
                        for _, tile_cond in pairs(tile_condition) do
                            plantable_tiles[tile_cond.name] = true
                        end

                        -- Plant can be planted on an universal tile. Restrictions should not apply
                        if #tile_condition == 0 then
                            recipe.location_restricted = false
                        end
                    end
                end

                -- Add the plant prototype name to the list of tiles it can be planted on
                if recipe.location_restricted then
                    for tile, _ in pairs(plantable_tiles) do
                        context.tile_can_have_plant[tile] = context.tile_can_have_plant[tile] or {}
                        table.insert(context.tile_can_have_plant[tile], proto.name)
                    end
                end
            end

            -- Each craft releases the harvest emissions plus a full growth period of the plant's emissions
            recipe.emissions_per_craft = {}
            for pollutant, amount in pairs(proto.harvest_emissions or {}) do
                recipe.emissions_per_craft[pollutant] = amount
            end
            for pollutant, amount in pairs(proto.emissions_per_second or {}) do
                recipe.emissions_per_craft[pollutant] = (recipe.emissions_per_craft[pollutant] or 0)
                    + (amount * recipe.energy)
            end

            local ingredients = {
                {type="item", name=seed_name, amount=1},
                {type="entity", name="custom-agriculture-square", amount=recipe.energy}
            }
            generator.util.format_recipe(recipe, products, main_product, ingredients)
            insert_prototype(recipes, recipe, nil)

            ::incompatible_proto::

        elseif proto.type == "rocket-silo" then
            local parts_recipes = generator.util.silo_parts_recipes(proto, recipes)
            local category = "launch-rocket-" .. proto.name

            for _, recipe in pairs(parts_recipes) do
                local parts_product = recipe.main_product  ---@cast parts_product -nil
                local suffix = "-from-" .. proto.rocket_parts_required .. "-" .. parts_product.name
                local rocket_parts_ingredient = {type="item", name=parts_product.name,
                    amount=proto.rocket_parts_required}  ---@as Ingredient

                -- Mark rocket part items so item generation can make them non-hidden
                context.rocket_parts[parts_product.name] = true

                -- Add rocket launch product recipes
                if not proto.launch_to_space_platforms then
                    for item_name, products in pairs(launch_products) do
                        local name = "impostor-launch-" .. item_name .. suffix
                        local launch_recipe = silo_recipes[name]

                        if launch_recipe == nil then
                            local main_product = prototypes.item[products[1].name]

                            launch_recipe = custom_recipe()
                            launch_recipe.name = name
                            launch_recipe.factoriopedia_id = {type="item", name=item_name}
                            launch_recipe.additional_unlock_requirements = {
                                {type="item", name=item_name}, {type="item", name=parts_product.name}}
                            launch_recipe.localised_name = {"", main_product.localised_name, " ", {"fp.launch_recipe"}}
                            launch_recipe.sprite = "item/" .. main_product.name
                            launch_recipe.order = main_product.order
                            launch_recipe.categories = {}
                            launch_recipe.energy = 1

                            local ingredients = {lib.flib.deep_copy(rocket_parts_ingredient),
                                {type="item", name=item_name, amount=1}}
                            generator.util.format_recipe(launch_recipe, products, products[1], ingredients)
                            -- Some items are only launched for their script effects, returning nothing
                            if not next(launch_recipe.products) then goto next_launch_product end

                            silo_recipes[name] = launch_recipe
                            insert_prototype(recipes, launch_recipe, nil)
                        end

                        launch_recipe.categories[category] = true
                        ::next_launch_product::
                    end
                end

                -- Add convenience recipe to build whole rocket instead of parts
                if script.feature_flags["space_travel"] then
                    local name = "impostor-rocket" .. suffix
                    local rocket_recipe = silo_recipes[name]

                    if rocket_recipe == nil then
                        rocket_recipe = custom_recipe()
                        rocket_recipe.name = name
                        rocket_recipe.factoriopedia_id = {type="item", name=parts_product.name}
                        rocket_recipe.additional_unlock_requirements = {{type="item", name=parts_product.name}}
                        rocket_recipe.localised_name = {"", {"entity-name.rocket"}, " ", {"fp.launch_recipe"}}
                        rocket_recipe.sprite = "fp_silo_rocket"
                        rocket_recipe.order = recipe.order .. "-" .. proto.order
                        rocket_recipe.categories = {}
                        rocket_recipe.energy = 1

                        local rocket_products = {{type="entity", name="custom-silo-rocket", amount=1}--[[@as Product]]}
                        local ingredients = {lib.flib.deep_copy(rocket_parts_ingredient)}
                        generator.util.format_recipe(rocket_recipe, rocket_products, rocket_products[1], ingredients)

                        silo_recipes[name] = rocket_recipe
                        insert_prototype(recipes, rocket_recipe, nil)
                    end

                    rocket_recipe.categories[category] = true
                end
            end

        elseif proto.type == "boiler" then
            -- Boilers that perform the same conversion use the same recipe, with
            --   one category for each boiler prototype.
            local category = "boiler-" .. proto.name

            for _, conversion in pairs(generator.util.get_boiler_conversions(proto)) do
                local input_proto, output_proto = conversion.input, conversion.output
                local name = table.concat({"impostor-boil", input_proto.name,
                    conversion.minimum_temperature, conversion.maximum_temperature,
                    output_proto.name, conversion.goal_temperature}, "-")
                local boiler_recipe = boiler_recipes[name]

                if boiler_recipe == nil then
                    boiler_recipe = custom_recipe()
                    boiler_recipe.name = name
                    boiler_recipe.factoriopedia_id = {type="fluid", name=output_proto.name}
                    boiler_recipe.additional_unlock_requirements = {{type="fluid", name=input_proto.name}}
                    boiler_recipe.localised_name = {"", input_proto.localised_name, " ", {"fp.boiling_recipe"}}
                    boiler_recipe.sprite = "fluid/" .. output_proto.name
                    boiler_recipe.order = input_proto.order .. "-" .. output_proto.order
                    boiler_recipe.categories = {}
                    boiler_recipe.energy = 1  -- treated separately by solver anyways
                    boiler_recipe.heat_capacity = input_proto.heat_capacity

                    local ingredients = {{type="fluid", name=input_proto.name, amount=1,
                        minimum_temperature=conversion.minimum_temperature,
                        maximum_temperature=conversion.maximum_temperature}}
                    -- Heating in place leaves the fluid alone, which this ratio comes out at 1 for
                    local amount = input_proto.heat_capacity / output_proto.heat_capacity
                    local products = {{type="fluid", name=output_proto.name,
                        temperature=conversion.goal_temperature, amount=amount}--[[@as Product]]}

                    generator.util.format_recipe(boiler_recipe, products, products[1], ingredients)

                    boiler_recipes[name] = boiler_recipe
                    insert_prototype(recipes, boiler_recipe, nil)
                end

                boiler_recipe.categories[category] = true
            end

        end
    end

    -- Add offshore pump recipes based on fluid tiles
    local pumped_fluids = {}
    for _, proto in pairs(prototypes.get_tile_filtered{{filter="hidden", invert=true}}) do
        if proto.fluid and not pumped_fluids[proto.fluid.name] then
            local fluid = proto.fluid  ---@cast fluid -nil
            pumped_fluids[fluid.name] = true

            -- Note the tile so item generation can create its custom item
            table.insert(context.pumped_tiles, proto)

            local recipe = custom_recipe()
            recipe.name = "impostor-" .. fluid.name .. "-tile"
            recipe.factoriopedia_id = {type="tile", name=proto.name}
            recipe.additional_unlock_requirements = {{type="tile", name=proto.name}}
            recipe.localised_name = {"", fluid.localised_name, " ", {"fp.pumping_recipe"}}
            recipe.sprite = "fluid/" .. fluid.name
            recipe.order = proto.order
            recipe.categories = {["offshore-pump"] = true}
            recipe.energy = 1
            recipe.location_restricted = true

            local products = {{type="fluid", name=fluid.name, amount=60,
                temperature=fluid.default_temperature}--[[@as Product]]}
            local ingredients = {{type="entity", name="custom-" .. proto.name, amount=60}--[[@as Ingredient]]}
            generator.util.format_recipe(recipe, products, products[1], ingredients)

            insert_prototype(recipes, recipe, nil)
        end
    end

    -- Add purposeful spoiling recipes
    for _, proto in pairs(prototypes.item) do
        if proto.get_spoil_ticks() > 0 and proto.spoil_result then
            local recipe = custom_recipe()
            recipe.name = "impostor-spoiling-" .. proto.name
            recipe.quality_kind = "spoiling"
            recipe.quality_source = proto.name
            recipe.can_set_quality = true
            recipe.unlock_without_machine = true
            recipe.additional_unlock_requirements = {{type="item", name=proto.name}}
            recipe.factoriopedia_id = {type="item", name=proto.name}
            recipe.localised_name = {"", proto.spoil_result.localised_name, " ", {"fp.spoiling_recipe"}}
            recipe.sprite = "item/" .. proto.spoil_result.name
            recipe.order = proto.spoil_result.order
            recipe.categories = {["purposeful-spoiling"] = true}
            recipe.energy = proto.get_spoil_ticks() / 60 / proto.stack_size

            local products = {{type="item", name=proto.spoil_result.name, amount=1,
                affected_by_quality=false,
                quality_change=proto.spoil_quality_change,
                quality_min=proto.spoil_quality_min and proto.spoil_quality_min.name,
                quality_max=proto.spoil_quality_max and proto.spoil_quality_max.name}--[[@as Product]]}
            local ingredients = {{type="item", name=proto.name, amount=1}--[[@as Ingredient]]}
            generator.util.format_recipe(recipe, products, products[1], ingredients)

            insert_prototype(recipes, recipe, nil)
        end
    end

    -- Add research pseudo-recipes: one per lab input set and cost bucket
    local science_subgroup = prototypes.item_subgroup["science-pack"]
    context.research_groups = (science_subgroup ~= nil) and {
        group = generator.util.generate_group_table(science_subgroup.group),
        subgroup = {name = "fp_research", localised_name = {"fp.research_recipes"},
            order = science_subgroup.order .. "-b", valid = true}
    } or nil

    -- Each technology retains its own cost and output. Categories only share lab compatibility.
    for _, tech in pairs(prototypes.get_technology_filtered({{filter="hidden", invert=true}})) do
        local cost = generator.util.research_cost(tech)
        if cost then
            local category = "research-" .. cost.key
            local set = context.research_sets[category]
            if not set then
                local packs = {}
                for name in pairs(cost.amounts) do packs[name] = true end
                set = {category=category, pack_set=packs, costs={}}
                context.research_sets[category] = set
            end
            cost.technology_name = tech.name
            set.costs[tech.name] = cost
        end
    end

    for _, set in pairs(context.research_sets) do
        for _, cost in pairs(set.costs) do
            local ingredients = {}  ---@type Ingredient[]
            local unlock_requirements = {}  ---@type UnlockableID[]
            for pack_name, amount in pairs(cost.amounts) do
                local pack_proto = prototypes.item[pack_name]
                local capacity = pack_proto.get_durability("normal")
                    or (pack_proto.science_capacity * prototypes.quality.normal.science_capacity_multiplier)
                table.insert(ingredients, {type="item", name=pack_name, amount=amount / capacity})
                table.insert(unlock_requirements, {type="item", name=pack_name})
            end
            generator.util.sort_by_item_order(ingredients)

            local value, unit = generator.util.research_time(cost.ticks)
            local recipe = custom_recipe()
            recipe.name = "impostor-technology-" .. cost.technology_name
            recipe.technology_name = cost.technology_name
            local technology = prototypes.technology[cost.technology_name]
            recipe.quality_kind = "research"
            recipe.can_set_quality = true
            recipe.additional_unlock_requirements = unlock_requirements
            recipe.localised_name = technology.localised_name
            recipe.sprite = "technology/" .. technology.name
            recipe.order = technology.order .. "-" .. technology.name
            recipe.categories = {[set.category] = true}
            recipe.allowed_effects = {speed=true, productivity=true, quality=true,
                consumption=true, pollution=true}
            recipe.productivity_recipe = "custom-research"
            recipe.energy = cost.ticks / 60  -- research_unit_energy is given in ticks

            local products = {{type="entity", name="custom-technology-" .. cost.technology_name, amount=1}--[[@as Product]]}
            generator.util.format_recipe(recipe, products, products[1], ingredients)
            if context.research_groups then
                recipe.group = context.research_groups.group
                recipe.subgroup = context.research_groups.subgroup
            end  -- keeps the default groups otherwise
            insert_prototype(recipes, recipe, nil)
        end
    end

    -- Add the recipe that power generating machines run. There is only one of it, since what
    -- differs between those machines is their fuel, configured on the machine itself.
    if context.first_generator ~= nil then
        local electricity_recipe = custom_recipe()
        electricity_recipe.name = "impostor-electricity"
        electricity_recipe.localised_name = {"fp.electric_power"}
        electricity_recipe.sprite = "fp_electric_power"
        electricity_recipe.order = "z-a"
        electricity_recipe.categories = {["electricity"] = true}
        -- An energy of 1J means a machine speed given in watts yields that many joules per second
        electricity_recipe.energy = 1

        local products = {{type="entity", name="custom-electric-power", amount=1}--[[@as Product]]}
        generator.util.format_recipe(electricity_recipe, products, products[1], {})
        insert_prototype(recipes, electricity_recipe, nil)
    end

    context.propulsion_profiles = propulsion.profiles(prototypes)
    for _, profile in ipairs(context.propulsion_profiles) do
        local recipe = custom_recipe()
        recipe.name = "impostor-propulsion-" .. profile.proto.name .. "-" .. profile.fill
        recipe.localised_name = {"fp.propulsion_recipe", profile.proto.localised_name, profile.fill}
        recipe.sprite = "entity/" .. profile.proto.name
        recipe.factoriopedia_id = {type="entity", name=profile.proto.name}
        recipe.categories = {["propulsion-" .. profile.proto.name]=true}
        recipe.additional_unlock_requirements = {{type="entity", name=profile.proto.name}}
        recipe.allowed_effects, recipe.maximum_productivity, recipe.energy = {}, 0, 1
        recipe.propulsion_fill = profile.fill
        recipe.order = "z-propulsion-" .. profile.proto.name .. "-" .. profile.fill
        generator.util.add_entity_groups(recipe, profile.proto.name)
        local function ingredient(fluid, minimum, maximum)
            return {type="fluid", name=fluid.name, amount=profile.consumption,
                minimum_temperature=minimum, maximum_temperature=maximum}
        end
        local ingredients = {
            ingredient(profile.fuel, profile.proto.minimum_fuel_temperature, profile.proto.maximum_fuel_temperature),
            ingredient(profile.oxidizer, profile.proto.minimum_oxidizer_temperature, profile.proto.maximum_oxidizer_temperature)
        }
        local products = {{type="entity", name="custom-thrust", amount=profile.thrust}}
        generator.util.format_recipe(recipe, products, products[1], ingredients)
        insert_prototype(recipes, recipe, nil)
    end

    -- Collection sources describe a composition; their scale is a flow, not a machine count.
    local collectors = prototypes.get_entity_filtered{{filter="type", type="asteroid-collector"}}
    context.asteroid_collector = nil
    for name, proto in pairs(collectors) do
        if not proto.hidden and (not context.asteroid_collector or name < context.asteroid_collector.name) then
            context.asteroid_collector = proto
        end
    end
    storage.asteroid_profile_errors = {}
    if context.asteroid_collector then
        local collected, errors = asteroid_profiles.generate(prototypes)
        storage.asteroid_profile_errors = errors
        for _, profile in ipairs(collected) do
            local recipe = custom_recipe()
            recipe.name = "impostor-asteroid-" .. profile.kind .. "-" .. profile.name
            recipe.asteroid_collection = profile.kind
            recipe.hidden = true  -- Retain old plans without offering the flattened model in new chains.
            recipe.localised_name = {"fp.asteroid_" .. profile.kind, profile.proto.localised_name}
            recipe.sprite = "entity/" .. context.asteroid_collector.name
            recipe.factoriopedia_id = {type=profile.kind == "orbit" and "space-location" or "space-connection", name=profile.name}
            recipe.additional_unlock_requirements = {{type="entity", name=context.asteroid_collector.name}}
            if profile.kind == "orbit" then
                table.insert(recipe.additional_unlock_requirements, {type="space-location", name=profile.name})
            else
                table.insert(recipe.additional_unlock_requirements, {type="space-location", name=profile.proto.from.name})
                table.insert(recipe.additional_unlock_requirements, {type="space-location", name=profile.proto.to.name})
            end
            recipe.unlock_without_machine = true
            recipe.categories = {["asteroid-collection"]=true}
            recipe.allowed_effects = {}
            recipe.maximum_productivity = 0
            recipe.energy = 1
            recipe.order = "z-asteroid-" .. profile.kind .. "-" .. profile.name
            local first_propulsion = context.propulsion_profiles and context.propulsion_profiles[1]
            if profile.kind == "route" and first_propulsion then
                recipe.sprite = "entity/" .. first_propulsion.proto.name
            end
            recipe.group = {name="fp_asteroid_" .. profile.kind, localised_name={"fp.asteroid_group_" .. profile.kind},
                sprite=recipe.sprite, order="z-asteroid-" .. profile.kind, valid=true}
            if profile.kind == "orbit" and helpers.is_valid_sprite_path("space-location/" .. profile.name) then
                recipe.sprite = "space-location/" .. profile.name
            end
            recipe.subgroup = {name="fp_asteroid_" .. profile.kind, localised_name={"fp.asteroid_group_" .. profile.kind}, order=recipe.order, valid=true}
            generator.util.format_recipe(recipe, profile.products, nil, {})
            insert_prototype(recipes, recipe, nil)
        end
    end

    context.asteroid_weapons = asteroid_chain.weapons(prototypes)
    context.asteroid_targets = prototypes.get_entity_filtered{{filter="type", type="asteroid"}}
    storage.asteroid_environments = asteroid_chain.environments(prototypes)
    local function spatial_recipe(name, caption, sprite, stage, category, products, ingredients)
        local recipe = custom_recipe()
        recipe.name, recipe.localised_name, recipe.sprite = name, caption, sprite
        recipe.asteroid_stage = stage
        recipe.energy, recipe.maximum_productivity, recipe.allowed_effects = 1, 0, {}
        recipe.categories = {[category]=true}
        recipe.order = "z-space-" .. name
        recipe.group = {name="fp_asteroid_chain", localised_name={"fp.asteroid_chain"},
            sprite="entity/" .. context.asteroid_collector.name, order="z-space-chain", valid=true}
        if stage == "defence" then
            recipe.group = {name="fp_asteroid_" .. category, localised_name={"fp.asteroid_stage_defence"},
                sprite="entity/" .. category:sub(#"asteroid-defence-" + 1), order="z-space-defence", valid=true}
        end
        recipe.subgroup = {name="fp_asteroid_" .. stage, localised_name={"fp.asteroid_stage_" .. stage},
            order=stage, valid=true}
        generator.util.format_recipe(recipe, products, products[1], ingredients)
        insert_prototype(recipes, recipe, nil)
        return recipe
    end
    if context.asteroid_collector then
        local recovered, floating = {}, {}
        for name, chunk in pairs(prototypes.asteroid_chunk) do
            local products = {}
            for _, product in pairs(chunk.mineable_properties.products or {}) do
                if product.type == "item" then
                    local formatted = generator.util.format_product(product)
                    products[#products+1] = {type="item", name=product.name, amount=formatted.amount,
                        affected_by_quality=false, quality_min="normal", quality_max="normal"}
                end
            end
            if #products > 0 then
                local recipe = spatial_recipe("impostor-collect-" .. name,
                    {"fp.asteroid_collect", chunk.localised_name}, "asteroid-chunk/" .. name,
                    "collection", "asteroid-recovery", products,
                    {{type="entity", name=asteroid_chain.name("chunk", name), amount=1}})
                recipe.additional_unlock_requirements = {{type="entity", name=context.asteroid_collector.name}}
                recipe.hidden = true -- Retained for migration of the previous single-material model.
                for _, product in ipairs(products) do recovered[#recovered+1] = product end
                floating[#floating+1] = {type="entity", name=asteroid_chain.name("chunk", name), amount=1}
            end
        end
        table.sort(recovered, function(a,b) return a.name < b.name end)
        table.sort(floating, function(a,b) return a.name < b.name end)
        if #recovered > 0 then
            local recipe = spatial_recipe("impostor-collect-asteroids", {"fp.asteroid_collect_all"},
                "entity/" .. context.asteroid_collector.name, "collection", "asteroid-recovery", recovered, floating)
            recipe.shared_collection = true
            recipe.factoriopedia_id = {type="entity", name=context.asteroid_collector.name}
            recipe.additional_unlock_requirements = {{type="entity", name=context.asteroid_collector.name}}
        end
        local motion = spatial_recipe("impostor-space-platform", {"fp.platform_recipe"}, "entity/space-platform-hub",
            "platform", "platform-model", {{type="entity", name="custom-platform-speed", amount=1},
                {type="entity", name="custom-platform-width", amount=1}, {type="entity", name="custom-platform-length", amount=1}},
            {{type="entity", name="custom-thrust", amount=1}})
        motion.platform_model, motion.unlock_without_machine = true, true
        motion.factoriopedia_id = {type="entity", name="space-platform-hub"}
        for name, asteroid in pairs(context.asteroid_targets) do
            local children = asteroid_chain.children(asteroid, prototypes)
            if children then
                local products = {}
                for child, amount in pairs(children) do products[#products+1] = {type="entity", name=child, amount=amount} end
                table.sort(products, function(a,b) return a.name < b.name end)
                for _, weapon in ipairs(context.asteroid_weapons) do
                    local category = "asteroid-defence-" .. weapon.turret
                    local recipe = spatial_recipe("impostor-destroy-" .. name .. "-" .. weapon.turret .. "-" .. weapon.ammo,
                        {"fp.asteroid_destroy", asteroid.localised_name, prototypes.item[weapon.ammo].localised_name},
                        "entity/" .. name, "defence", category, products,
                        {{type="entity", name=asteroid_chain.name("asteroid", name), amount=1},
                         {type="item", name=weapon.ammo, amount=1}})
                    recipe.asteroid_target, recipe.asteroid_weapon = name, weapon
                    recipe.factoriopedia_id = {type="entity", name=name}
                    recipe.additional_unlock_requirements = {{type="entity", name=weapon.turret}, {type="item", name=weapon.ammo}}
                end
            end
        end
        local seen, products = {}, {}
        for _, environment in ipairs(storage.asteroid_environments) do
            local proto = (environment.kind == "orbit" and prototypes.space_location or prototypes.space_connection)[environment.name]
            local sprite = environment.kind == "orbit" and "space-location/" .. environment.name or "space-connection/" .. environment.name
            local source = spatial_recipe("impostor-space-origin-" .. environment.kind .. "-" .. environment.name,
                {"fp.space_context_" .. environment.kind, proto.localised_name}, sprite, "source", "asteroid-arrivals", environment.products, {})
            source.space_origin = {kind=environment.kind, name=environment.name}
            source.hidden, source.unlock_without_machine = true, true
            source.factoriopedia_id = {type=environment.kind == "orbit" and "space-location" or "space-connection", name=environment.name}
            for _, size in ipairs{"chunks", "small", "medium", "big", "huge"} do
                local projected, targets = asteroid_chain.project(environment, size)
                if #projected > 0 then
                    local choice = spatial_recipe("impostor-space-" .. environment.kind .. "-" .. environment.name .. "-" .. size,
                        {"fp.space_context_" .. environment.kind, proto.localised_name}, sprite,
                        "origin", "asteroid-arrivals", projected, {})
                    choice.origin_selection = {kind=environment.kind, name=environment.name, size=size}
                    choice.origin_targets = targets
                    choice.unlock_without_machine = true
                    choice.factoriopedia_id = source.factoriopedia_id
                    choice.group = {name="fp_space_" .. environment.kind, localised_name={"fp.asteroid_origins_" .. environment.kind},
                        sprite=environment.kind == "route" and "entity/thruster" or "space-location/nauvis",
                        order="z-space-" .. environment.kind, valid=true}
                end
            end
            for _, product in ipairs(environment.products) do
                if not seen[product.name] then
                    seen[product.name] = true
                    products[#products+1] = {type="entity", name=product.name, amount=1}
                end
            end
        end
        if #products > 0 then
            local recipe = spatial_recipe("impostor-asteroid-arrivals", {"fp.asteroid_arrivals"},
                "entity/" .. context.asteroid_collector.name, "arrivals", "asteroid-arrivals", products, {})
            recipe.unlock_without_machine = true
            recipe.hidden = true  -- Older plans are migrated; the environment is now part of the factory.
        end
    end

    return recipes
end

---@param recipes NamedPrototypes<FPRecipePrototype>
---@param context GeneratorContext
function generator.recipes.second_pass(recipes, context)
    local machines = storage.prototypes.machines
    for _, recipe in pairs(recipes) do
        -- Check if recipes have a machine to produce them
        if not machines[recipe.combined_category] then
            remove_prototype(recipes, recipe.name, nil)
        -- Give custom recipes a tooltip after items have been generated
        elseif recipe.custom then
            recipe.tooltip = generator.util.recipe_tooltip(recipe)
        end
    end

    -- Build location compatibility data
    for _, recipe in pairs(recipes) do
        generator.util.compile_surface_conditions(recipe, context.recipe_surface_conditions[recipe.name])

        if recipe.location_restricted then
            local locations_with_resource = {}  ---@type table<string, true>
            local count = 0
            for _, location in pairs(storage.prototypes.locations) do
                if not location.resource_recipes or location.resource_recipes[recipe.name] then
                    locations_with_resource[location.name] = true
                    count = count + 1
                end
            end

            -- Only apply resource restricitions if it can be found on at least a surface other than "Universal"
            if count > 1 then
                for location_name, is_compatible in pairs(recipe.compatible_locations) do
                    recipe.compatible_locations[location_name] = (is_compatible and locations_with_resource[location_name])
                end
            end
        end
    end
end


---@class FPItemPrototype: FPPrototypeWithCategory
---@field data_type "items"
---@field type "item" | "fluid" | "entity"
---@field hidden boolean
---@field stack_size uint?
---@field weight double?
---@field temperature float?
---@field base_name string?
---@field order string
---@field group ItemGroup
---@field subgroup ItemGroup
---@field tooltip LocalisedString?
---@field spatial boolean?
---@field fixed_unit LocalisedString?
---@field special boolean
---@field spawnable boolean

---@alias RelevantItems table<ItemType, table<ItemName, ItemDetails>>

---@class ItemDetails
---@field temperature float?
---@field base_name string?

---@class CustomItemDetails
---@field name string
---@field factoriopedia_id FPFactoriopediaID?
---@field technology_name string?
---@field localised_name LocalisedString
---@field sprite SpritePath
---@field hidden boolean
---@field order string
---@field special boolean?
---@field fixed_unit LocalisedString|nil
---@field group ItemGroup?
---@field subgroup ItemGroup?

---@param context GeneratorContext
---@return NamedPrototypesWithCategory<FPItemPrototype>
function generator.items.generate(context)
    local items = {}   ---@type NamedPrototypesWithCategory<FPItemPrototype>

    local recipe_prototypes = storage.prototypes.recipes  ---@as NamedPrototypes<FPRecipePrototype>

    -- Build custom items, representing in-world entities mostly
    local custom_items = {}  ---@type NamedPrototypes<CustomItemDetails>

    -- Deposits and lakes match the entities/tiles that recipe generation created recipes for
    for _, proto in pairs(context.resource_deposits) do
        local item_name = "custom-" .. proto.name
        local sprite = "fp_resource_" .. proto.name
        if not helpers.is_valid_sprite_path(sprite) then sprite = "entity/" .. proto.name end
        custom_items[item_name] = {
            name = item_name,
            factoriopedia_id = {type="entity", name=proto.name},
            localised_name = {"", proto.localised_name, " ", {"fp.deposit"}},
            sprite = sprite,
            hidden = true,
            order = proto.order
        }
        generator.util.add_default_groups(custom_items[item_name])
    end

    for _, proto in pairs(context.pumped_tiles) do
        local item_name = "custom-" .. proto.name
        custom_items[item_name] = {
            name = item_name,
            factoriopedia_id = {type="tile", name=proto.name},
            localised_name = {"", proto.localised_name, " ", {"fp.lake"}},
            sprite = "tile/" .. proto.name,
            hidden = true,
            order = proto.order
        }
        generator.util.add_default_groups(custom_items[item_name])
    end

    if script.feature_flags["space_travel"] then
        -- Only need one rocket item for all silos/recipes, which means it only gets a
        -- Factoriopedia entry if every silo builds its rocket from the same parts
        local parts_name = next(context.rocket_parts)
        if parts_name and next(context.rocket_parts, parts_name) then parts_name = nil end
        local rocket_recipe = {
            name = "custom-silo-rocket",
            factoriopedia_id = (parts_name) and {type="item", name=parts_name} or nil,
            localised_name = {"", {"entity-name.rocket"}, " ", {"fp.launch_recipe"}},
            sprite = "fp_silo_rocket",
            hidden = false,
            order = "z-a"
        }
        local vanilla_parts_recipe = prototypes.recipe["rocket-part"]
        if vanilla_parts_recipe then  -- make it nicer for vanilla at least
            rocket_recipe.group = generator.util.generate_group_table(vanilla_parts_recipe.group)
            rocket_recipe.subgroup = generator.util.generate_group_table(vanilla_parts_recipe.subgroup)
        else
            generator.util.add_default_groups(rocket_recipe)
        end
        custom_items["custom-silo-rocket"] = rocket_recipe
    end

    custom_items["custom-agriculture-square"] = {
        name = "custom-agriculture-square",
        localised_name = {"fp.agriculture_square"},
        sprite = "fp_agriculture_square",
        hidden = true,
        order = "z-b",
        fixed_unit = {"fp.agriculture_unit"}
    }
    generator.util.add_default_groups(custom_items["custom-agriculture-square"])

    if context.asteroid_collector then
        local function spatial_item(kind, proto, sprite)
            local name = asteroid_chain.name(kind, proto.name)
            local item = {name=name, localised_name=kind == "chunk" and {"fp.asteroid_floating", proto.localised_name}
                    or proto.localised_name, sprite=sprite, hidden=false, special=true, spatial=true, order="z-space-" .. name,
                factoriopedia_id={type=kind == "asteroid" and "entity" or "asteroid-chunk", name=proto.name}}
            generator.util.add_entity_groups(item, context.asteroid_collector.name)
            custom_items[name] = item
        end
        for _, proto in pairs(context.asteroid_targets) do spatial_item("asteroid", proto, "entity/" .. proto.name) end
        for _, proto in pairs(prototypes.asteroid_chunk) do spatial_item("chunk", proto, "asteroid-chunk/" .. proto.name) end
    end

    if context.asteroid_collector then
        for _, name in ipairs{"speed", "width", "length", "capacity"} do
            local item = {name="custom-platform-" .. name, localised_name={"fp.platform_" .. name},
                sprite="entity/space-platform-hub", hidden=name == "capacity", special=true, order="z-platform-" .. name,
                fixed_unit={"fp.platform_unit_" .. name}, factoriopedia_id={type="entity", name="space-platform-hub"}}
            generator.util.add_entity_groups(item, context.asteroid_collector.name)
            custom_items[item.name] = item
        end
    end

    local first_propulsion = context.propulsion_profiles and context.propulsion_profiles[1]
    if first_propulsion then
        local thrust = {name="custom-thrust", localised_name={"fp.thrust"},
            sprite=helpers.is_valid_sprite_path("tooltip-category-thrust") and "tooltip-category-thrust"
                or "entity/" .. first_propulsion.proto.name, hidden=false, order="z-c0", special=true,
            fixed_unit={"fp.thrust_unit"}, factoriopedia_id={type="entity", name=first_propulsion.proto.name}}
        generator.util.add_entity_groups(thrust, first_propulsion.proto.name)
        custom_items[thrust.name] = thrust
    end

    local electric_power = {
        name = "custom-electric-power",
        localised_name = {"fp.electric_power"},
        sprite = "fp_electric_power",
        hidden = false,
        order = "z-c1",
        special = true
    }
    generator.util.add_entity_groups(electric_power, context.first_generator)
    custom_items["custom-electric-power"] = electric_power

    custom_items["custom-heat-power"] = {
        name = "custom-heat-power",
        localised_name = {"fp.heat_power"},
        sprite = "fp_heat_power",
        hidden = true,
        order = "z-c2",
        special = true
    }
    generator.util.add_default_groups(custom_items["custom-heat-power"])

    custom_items["custom-heating-power"] = {
        name = "custom-heating-power",
        localised_name = {"fp.heating_power"},
        sprite = "fp_heating_power",
        hidden = true,
        order = "z-c3",
        special = true
    }
    generator.util.add_default_groups(custom_items["custom-heating-power"])

    -- Technology outputs represent credited research units, independently of their duration.
    for _, set in pairs(context.research_sets) do
        for _, cost in pairs(set.costs) do
            local technology = prototypes.technology[cost.technology_name]
            local item = {
                name = "custom-technology-" .. technology.name,
                technology_name = technology.name,
                localised_name = technology.localised_name,
                sprite = "technology/" .. technology.name,
                hidden = false,
                order = technology.order .. "-" .. technology.name
            }
            if context.research_groups then
                item.group = context.research_groups.group
                item.subgroup = context.research_groups.subgroup
            else generator.util.add_default_groups(item) end
            custom_items[item.name] = item
        end
    end

    local relevant_items = {item={}, fluid={}, entity={}}
    local fluid_has_temperature = {}
    -- Extract all items used by recipes
    for _, recipe_proto in pairs(recipe_prototypes) do
        for _, item_category in pairs({"products", "ingredients"}) do
            for _, item_data in pairs(recipe_proto[item_category]) do
                local type_data = relevant_items[item_data.type]

                if type_data[item_data.name] == nil then
                    type_data[item_data.name] = {
                        temperature = item_data.temperature,
                        base_name = item_data.base_name
                    }
                end

                if item_data.type == "fluid" then
                    if item_data.temperature then
                        fluid_has_temperature[item_data.base_name] = true
                    else
                        fluid_has_temperature[item_data.name] = fluid_has_temperature[item_data.name] or false
                    end
                end
            end
        end
    end

    for name, exists in pairs(fluid_has_temperature) do
        -- Fuels without a selected temperature need the base fluid even if no recipe consumes it
        relevant_items.fluid[name] = relevant_items.fluid[name] or {}

        -- Add a default_temperature version for fluids that don't have any
        if not exists then
            local temperature = prototypes.fluid[name].default_temperature
            relevant_items["fluid"][lib.temperature.name_with(name, temperature)] = {
                temperature = temperature,
                base_name = name
            }
        end
    end

    -- Add a custom item for each kind of pollution
    for _, pollutant in pairs(prototypes.airborne_pollutant) do
        local item_name = "custom-" .. pollutant.name
        custom_items[item_name] = {
            name = item_name,
            localised_name = {"", pollutant.localised_name},
            sprite = "fp_emissions",
            hidden = true,
            order = "z-c3-" .. pollutant.order,
            special = true
        }
        generator.util.add_default_groups(custom_items[item_name])
        relevant_items["entity"][item_name] = {}
    end

    -- Electricity is normally produced by generators, add manually otherwise
    relevant_items["entity"]["custom-electric-power"] =
        relevant_items["entity"]["custom-electric-power"] or {}

    -- No recipes use these (yet) so they need to be added manually
    relevant_items["entity"]["custom-heat-power"] = {}
    relevant_items["entity"]["custom-heating-power"] = {}

    for type, item_table in pairs(relevant_items) do
        for item_name, item_details in pairs(item_table) do
            local proto_name = item_details.base_name or item_name
            local proto = (type == "entity") and custom_items[proto_name] or
                prototypes[type][proto_name]

            local item = {
                name = item_name,
                localised_name = proto.localised_name,
                sprite = (type .. "/" .. proto.name),
                type = type,
                hidden = (not context.rocket_parts[item_name]) and proto.hidden,
                stack_size = (type == "item") and proto.stack_size or nil,
                weight = (type == "item") and proto.weight or nil,
                temperature = item_details.temperature,
                base_name = item_details.base_name,
                order = proto.order,
                group = generator.util.generate_group_table(proto.group--[[@cast -nil]]),
                subgroup = generator.util.generate_group_table(proto.subgroup--[[@cast -nil]]),
                spawnable = false
            }

            if type == "entity" then
                item.technology_name = proto.technology_name
                item.factoriopedia_id = proto.factoriopedia_id
                item.sprite = proto.sprite
                item.group = proto.group
                item.subgroup = proto.subgroup
                item.tooltip = proto.localised_name
                item.fixed_unit = proto.fixed_unit -- can be nil
                item.spatial = proto.spatial
                item.special = proto.special or false
            elseif type == "fluid" and item.temperature then
                item.localised_name = {"fp.fluid_with_temperature", proto.localised_name, item.temperature}
                item.tooltip = item.localised_name
            elseif type == "item" then  ---@cast proto LuaItemPrototype
                item.spawnable = proto.has_flag("spawnable")
            end

            insert_prototype(items, item--[[@as FPPrototype]], item.type)
        end
    end

    return items
end


---@class FPMachinePrototype: FPPrototypeWithCategory
---@field data_type "machines"
---@field category string
---@field combined_category string
---@field elem_type ElemType
---@field prototype_category PrototypeCategory
---@field ingredient_limit integer
---@field product_limit integer
---@field fluid_channels FluidChannels
---@field speed double
---@field quality_affects_inventory_size boolean?
---@field crafting_speed_quality_multiplier table<QualityID, double>
---@field energy_type "burner" | "electric" | "heat" | "void"
---@field energy_usage double
---@field energy_drain double
---@field quality_affects_energy_usage boolean?
---@field energy_usage_quality_multiplier table<QualityID, double>
---@field emissions_per_joule EmissionsMap
---@field emissions_per_second EmissionsMap
---@field burner MachineBurner?
---@field built_by_item_name string?
---@field effect_receiver FormattedEffectReceiver
---@field allowed_effects AllowedEffects?
---@field allowed_module_categories table<string, boolean>?
---@field module_limit uint16
---@field quality_affects_module_slots boolean?
---@field module_slots_quality_bonus table<QualityID, uint16>
---@field compatible_locations CompatibleLocationSet
---@field resource_drain_rate number?
---@field uses_quality_drain_modifier boolean?
---@field uses_force_mining_productivity_bonus boolean?
---@field virtual_source boolean?
---@field environment_source boolean?
---@field asteroid_collector boolean?
---@field heating_energy double

---@class FluidChannels
---@field input integer
---@field output integer

---@class MachineBurner
---@field effectivity double
---@field categories table<string, boolean>
---@field combined_category string
---@field produces_spent_fluid boolean?
---@field spent_fluid SpentFluidSpecification?
---@field fluid_usage_per_tick double?
---@field scale_fluid_usage boolean?
---@field burns_fluid boolean?
---@field fluid_filter string?
---@field minimum_temperature float?
---@field maximum_temperature float?

---@alias EmissionsMap table<string, double>
---@alias PrototypeCategory ("crafter" | "launcher" | "mining_drill" | "boiler" | "offshore_pump" | "generator" | "lab" | "container" | "agricultural_tower" | "thruster")

---@param context GeneratorContext
---@return NamedPrototypesWithCategory<FPMachinePrototype>
function generator.machines.generate(context)
    local machines = {}  ---@type NamedPrototypesWithCategory<FPMachinePrototype>
    local machine_categories = {}  -- temporary list to be combined later

    local used_category_names = {}  ---@type table<string, boolean>
    for _, recipe_proto in pairs(storage.prototypes.recipes) do
        for category, _ in pairs(recipe_proto.categories) do
            used_category_names[category] = true
        end
    end

    ---@param burns_fluid boolean
    ---@param fluid_box LuaFluidBoxPrototype
    ---@return string
    local function fluid_fuel_category(burns_fluid, fluid_box)
        local fuel_category = (burns_fluid) and "fluid-fuel" or "fluid-heat"
        if fluid_box.filter then fuel_category = fuel_category .. "-filter-" .. fluid_box.filter.name end
        return fuel_category
    end

    -- A generator's boxes are plain entity ones, so unlike a fluid energy source it doesn't
    -- expose them separately and they have to be picked out by their production type
    ---@param proto LuaEntityPrototype
    ---@return LuaFluidBoxPrototype? input
    ---@return LuaFluidBoxPrototype? output
    local function generator_fluid_boxes(proto)
        local input, output = nil, nil
        for _, fluid_box in pairs(proto.fluidbox_prototypes) do
            if fluid_box.production_type == "output" then output = output or fluid_box
            else input = input or fluid_box end
        end
        return input, output
    end

    ---@param category string
    ---@param proto LuaEntityPrototype
    ---@param prototype_category PrototypeCategory
    ---@return FPMachinePrototype?
    local function generate_category_entry(category, proto, prototype_category)
        -- If no recipe uses this machine's category, it is pointless
        if used_category_names[category] == nil then return end
        -- First, determine if there is a valid sprite for this machine
        local sprite = generator.util.determine_entity_sprite(proto)
        if sprite == nil then return end

        local speed = generator.util.get_base_value(proto.get_crafting_speed(),
            proto.crafting_speed_quality_multiplier and proto.crafting_speed_quality_multiplier.normal)

        -- Determine data related to the energy source
        local energy_type, emissions_per_joule = "", {}  -- no emissions if no energy source is present
        local burner = nil  ---@type MachineBurner?

        local energy_usage  ---@type number
        if prototype_category == "generator" then
            -- For these machines this is the power they put out, not what they consume. It can't
            -- come from get_max_energy_usage(), which reports a burner generator's fuel consumption,
            -- ie. its output divided by its effectivity.
            energy_usage = generator.util.get_base_value(proto.get_max_energy_production()) or 0
        else
            local max_usage = generator.util.get_base_value(proto.get_max_energy_usage())
            energy_usage = proto.energy_usage or max_usage or 0
        end
        local energy_drain = 0.0

        -- Determine the item that actually builds this machine for the item requester
        -- There can technically be more than one, but bots use the first one, so I do too
        local built_by_item_name = (proto.items_to_place_this) and
            proto.items_to_place_this[1]--[[@cast -nil]].name or nil

        local burner_prototype = proto.burner_prototype
        local fluid_burner_prototype = proto.fluid_energy_source_prototype
        -- Only plain generators feed on a fluid box of their own; burner generators use a real burner
        local generator_fluid_box, generator_output_box = nil, nil
        if proto.type == "generator" then generator_fluid_box, generator_output_box = generator_fluid_boxes(proto) end

        -- Determine the details of this entity's energy source
        if generator_fluid_box then
            -- A generator's electric source is its output, so it's the fluid box that acts as its
            -- energy source. It carries the same fields a fluid energy source does, so it maps
            -- onto a burner in the same way, just with the resulting energy flowing outwards.
            energy_type = "burner"
            local electric_source = proto.electric_energy_source_prototype  ---@cast electric_source -nil
            emissions_per_joule = electric_source.emissions_per_joule

            local burns_fluid = proto.burns_fluid or false
            burner = {
                effectivity = proto.effectivity or 1,
                categories = {[fluid_fuel_category(burns_fluid, generator_fluid_box)] = true},
                combined_category = "",  -- filled in by fuel generator
                -- An output box without a spent_fluid falls back to the input fluid's own one
                produces_spent_fluid = (generator_output_box ~= nil),
                spent_fluid = proto.spent_fluid,
                fluid_usage_per_tick = generator.util.get_base_value(proto.get_fluid_usage_per_tick()),
                scale_fluid_usage = proto.scale_fluid_usage,
                burns_fluid = burns_fluid,
                fluid_filter = (generator_fluid_box.filter) and generator_fluid_box.filter.name or nil,
                -- Deliberately not proto.maximum_temperature: a generator clamps the energy it
                -- extracts rather than refusing hotter fluid, which is what wasted_share models
                minimum_temperature = proto.minimum_input_temperature,
                maximum_temperature = proto.maximum_input_temperature
            }

        elseif burner_prototype then
            energy_type = "burner"
            emissions_per_joule = burner_prototype.emissions_per_joule
            burner = {
                effectivity = burner_prototype.effectivity,
                categories = burner_prototype.fuel_categories,
                combined_category = ""  -- filled in by fuel generator
            }

        elseif fluid_burner_prototype then
            energy_type = "burner"
            emissions_per_joule = fluid_burner_prototype.emissions_per_joule

            local fluid_box = fluid_burner_prototype.fluid_box
            burner = {
                effectivity = fluid_burner_prototype.effectivity,
                categories = {[fluid_fuel_category(fluid_burner_prototype.burns_fluid, fluid_box)] = true},
                combined_category = "",  -- filled in by fuel generator
                produces_spent_fluid = (fluid_burner_prototype.output_fluid_box ~= nil),
                spent_fluid = fluid_burner_prototype.spent_fluid,
                -- A zero usage means the source doesn't cap its own consumption
                fluid_usage_per_tick = (fluid_burner_prototype.fluid_usage_per_tick > 0)
                    and fluid_burner_prototype.fluid_usage_per_tick or nil,
                scale_fluid_usage = fluid_burner_prototype.scale_fluid_usage,
                -- burns_fluid == true uses the fluid's fuel_value, otherwise its heat above the default temperature
                burns_fluid = fluid_burner_prototype.burns_fluid,
                fluid_filter = (fluid_box.filter) and fluid_box.filter.name or nil,
                minimum_temperature = fluid_burner_prototype.minimum_input_temperature,
                maximum_temperature = fluid_burner_prototype.maximum_input_temperature
            }

        elseif proto.electric_energy_source_prototype then
            energy_type = "electric"
            energy_drain = proto.electric_energy_source_prototype.drain
            emissions_per_joule = proto.electric_energy_source_prototype.emissions_per_joule

        elseif proto.heat_energy_source_prototype then
            energy_type = "heat"
            emissions_per_joule = proto.heat_energy_source_prototype.emissions_per_joule

        elseif proto.void_energy_source_prototype then
            energy_type = "void"
            emissions_per_joule = proto.void_energy_source_prototype.emissions_per_joule
        end

        -- Determine fluid input/output channels
        local input_channels, output_channels = 0, 0  ---@type integer, integer
        for _, fluidbox in pairs(proto.fluidbox_prototypes) do
            if fluidbox.production_type == "output" then
                output_channels = output_channels + 1
            else  -- "input" and "input-output"
                input_channels = input_channels + 1
            end
        end

        if generator_fluid_box then
            input_channels = input_channels - 1
            if generator_output_box then output_channels = output_channels - 1 end
        elseif fluid_burner_prototype then
            input_channels = input_channels - 1
            if fluid_burner_prototype.output_fluid_box then output_channels = output_channels - 1 end
        end

        context.machine_surface_conditions[proto.name] = proto.surface_conditions

        return {
            name = proto.name,
            localised_name = proto.localised_name,
            sprite = sprite,
            category = category,
            combined_category = nil,  -- set after all machines are generated
            elem_type = "entity",
            prototype_category = prototype_category,
            ingredient_limit = (proto.ingredient_count or 255),
            product_limit = (proto.max_item_product_count or 255),
            fluid_channels = {input = input_channels, output = output_channels},
            speed = speed,
            crafting_speed_quality_multiplier = proto.crafting_speed_quality_multiplier,
            energy_type = energy_type,
            energy_usage = energy_usage,
            energy_drain = energy_drain,
            quality_affects_energy_usage = proto.quality_affects_energy_usage,  -- can be nil
            energy_usage_quality_multiplier = proto.energy_usage_quality_multiplier,
            emissions_per_joule = emissions_per_joule,
            emissions_per_second = proto.emissions_per_second or {},
            burner = burner,
            built_by_item_name = built_by_item_name,
            effect_receiver = generator.util.format_effect_receiver(proto),
            allowed_effects = proto.allowed_effects,  -- can be nil
            allowed_module_categories = proto.allowed_module_categories,  -- can be nil
            module_limit = generator.util.get_base_module_limit(proto),
            quality_affects_module_slots = proto.quality_affects_module_slots,  -- can be nil
            module_slots_quality_bonus = proto.module_slots_quality_bonus,
            compatible_locations = {},
            uses_force_mining_productivity_bonus = proto.uses_force_mining_productivity_bonus,
            heating_energy = proto.heating_energy * 60
        }  ---@as FPMachinePrototype
    end

    ---@param machine FPMachinePrototype
    local function insert_machine(machine)
        machine_categories[machine.category] = machine_categories[machine.category] or {}
        table.insert(machine_categories[machine.category], machine)
    end

    local recipe_prototypes = storage.prototypes.recipes  ---@as NamedPrototypes<FPRecipePrototype>

    local entity_filter = {{filter="hidden", invert=true}}
    for _, proto in pairs(prototypes.get_entity_filtered(entity_filter)) do
        if proto.crafting_categories and proto.energy_usage ~= nil then
            -- Silo launch recipes use a separate machine
            if proto.type == "rocket-silo" then
                local machine = generate_category_entry("launch-rocket-" .. proto.name, proto, "launcher")
                if machine then
                    -- speed and energy_usage will be wrong here, but are determined
                    -- dynamically later on depending on quality

                    machine.built_by_item_name = nil
                    machine.effect_receiver = generator.util.format_effect_receiver()
                    machine.allowed_effects = nil
                    machine.module_limit = 0
                    machine.quality_affects_module_slots = false

                    insert_machine(machine)
                end
            end  -- silos are also added as normal machines to produce rocket parts

            if proto.fixed_recipe then  -- fixed recipe machines get their own category
                if recipe_prototypes[proto.fixed_recipe.name] ~= nil then
                    local category = "impostor-fixed-" .. proto.fixed_recipe.name
                    local machine = generate_category_entry(category, proto, "crafter")
                    if machine then insert_machine(machine) end
                end
            else  -- otherwise add machines as normal
                for category, _ in pairs(proto.crafting_categories) do
                    local machine = generate_category_entry(category, proto, "crafter")
                    if machine then insert_machine(machine) end
                end
            end


        elseif proto.type == "asteroid-collector" or proto.type == "ammo-turret" then
            local category = proto.type == "asteroid-collector" and "asteroid-recovery" or "asteroid-defence-" .. proto.name
            local machine = generate_category_entry(category, proto)
            if machine then
                machine.speed = 1
                machine.effect_receiver = generator.util.format_effect_receiver()
                machine.allowed_effects, machine.module_limit = {}, 0
                if proto.type == "asteroid-collector" then
                    machine.asteroid_collector = true
                    machine.energy_usage = proto.passive_energy_usage + proto.arm_energy_usage * proto.arm_count_base
                else
                    machine.energy_type, machine.energy_usage, machine.energy_drain = "void", 0, 0
                end
                insert_machine(machine)
            end

        elseif proto.type == "thruster" then
            local machine = generate_category_entry("propulsion-" .. proto.name, proto, "thruster")
            if machine then
                machine.speed, machine.energy_type = 1, "void"
                machine.energy_usage, machine.energy_drain = 0, 0
                machine.effect_receiver = generator.util.format_effect_receiver()
                machine.allowed_effects, machine.module_limit = {}, 0
                insert_machine(machine)
            end

        elseif proto.type == "mining-drill" then
            for category, _ in pairs(proto.resource_categories--[[@cast -nil]]) do
                local machine = generate_category_entry(category, proto, "mining_drill")
                if machine then
                    machine.speed = proto.mining_speed
                    machine.resource_drain_rate = proto.resource_drain_rate_percent--[[@cast -nil]] / 100
                    insert_machine(machine)
                end
            end

        elseif proto.type == "lab" then
            local input_set = {}
            for _, pack_name in pairs(proto.lab_inputs--[[@cast -nil]]) do input_set[pack_name] = true end

            for _, set in pairs(context.research_sets) do
                local all_inputs = true
                for pack_name, _ in pairs(set.pack_set) do
                    if not input_set[pack_name] then all_inputs = false; break end
                end
                if all_inputs then
                    local machine = generate_category_entry(set.category, proto, "lab")
                    if machine then
                        machine.speed = generator.util.get_base_value(proto.get_researching_speed("normal"),
                            prototypes.quality.normal.lab_research_speed_multiplier)--[[@cast -nil]]
                        machine.resource_drain_rate = proto.science_pack_drain_rate_percent--[[@cast -nil]] / 100
                        machine.uses_quality_drain_modifier = proto.uses_quality_drain_modifier
                        insert_machine(machine)
                    end
                end
            end

        elseif proto.type == "boiler" then
            -- Every boiler is its own category, assigned to the recipes that can use it
            local machine = generate_category_entry("boiler-" .. proto.name, proto, "boiler")
            if machine then
                machine.speed = machine.energy_usage * 60
                insert_machine(machine)
            end

        elseif proto.type == "offshore-pump" then
            local fluid_box = proto.fluidbox_prototypes[1]
            local fixed_fluid = (fluid_box and fluid_box.filter) and fluid_box.filter.name or nil
            local category = (fixed_fluid) and ("offshore-pump-" .. fixed_fluid) or "offshore-pump"
            local machine = generate_category_entry(category, proto, "offshore_pump")
            if machine then
                machine.speed = generator.util.get_base_value(proto.get_pumping_speed())
                insert_machine(machine)
            end

        elseif proto.type == "agricultural-tower" then
            local machine = generate_category_entry("agricultural-tower-" .. proto.name, proto, "agricultural_tower")
            if machine then
                local radius = proto.agricultural_tower_radius  ---@cast radius -nil
                local crane_energy_usage = proto.crane_energy_usage  ---@cast crane_energy_usage -nil
                -- One plant per grid square, with the tower occupying the center square
                machine.speed = ((2 * radius + 1) ^ 2) - 1
                -- Include the crane usage of a fully utilized tower
                machine.energy_usage = machine.energy_usage + crane_energy_usage
                machine.fluid_channels = {input = 255, output = 255}
                insert_machine(machine)
            end

        elseif proto.type == "container" then
            local machine = generate_category_entry("purposeful-spoiling", proto, "container")
            if machine then
                machine.speed = proto.get_inventory_size(defines.inventory.chest) or 1
                machine.quality_affects_inventory_size = proto.quality_affects_inventory_size
                if machine.quality_affects_inventory_size then
                    machine.speed = generator.util.get_base_value(machine.speed,
                        prototypes.quality.normal.inventory_size_multiplier)--[[@cast -nil]]
                end
                machine.energy_usage = 0
                insert_machine(machine)
            end

        elseif proto.type == "generator" or proto.type == "burner-generator" then
            local machine = generate_category_entry("electricity", proto, "generator")
            if machine then
                -- Speed in watts combines with the recipe energy of 1J to produce
                --   that many joules of power per second
                machine.speed = machine.energy_usage * 60
                insert_machine(machine)
            end
        end
    end

    if context.asteroid_collector then
        local machine = generate_category_entry("asteroid-collection", context.asteroid_collector)
        if machine then
            machine.name = "custom-asteroid-collection"
            machine.localised_name = {"fp.asteroid_source"}
            machine.virtual_source = true
            machine.speed = 1
            machine.energy_type = "void"
            machine.energy_usage, machine.energy_drain, machine.heating_energy = 0, 0, 0
            machine.burner, machine.built_by_item_name = nil, nil
            machine.emissions_per_joule, machine.emissions_per_second = {}, {}
            machine.effect_receiver = generator.util.format_effect_receiver()
            machine.allowed_effects, machine.module_limit = {}, 0
            machine.surface_conditions = nil
            insert_machine(machine)
        end
    end

    if context.asteroid_collector then
        local source = generate_category_entry("asteroid-arrivals", context.asteroid_collector)
        if source then
            source.name, source.localised_name = "custom-asteroid-arrivals", {"fp.asteroid_arrivals"}
            source.environment_source, source.virtual_source = true, true
            source.speed, source.energy_type, source.energy_usage, source.energy_drain = 1, "void", 0, 0
            source.built_by_item_name, source.heating_energy = nil, 0
            source.effect_receiver = generator.util.format_effect_receiver()
            source.allowed_effects, source.module_limit = {}, 0
            insert_machine(source)
        end
    end

    if context.asteroid_collector then
        local model = generate_category_entry("platform-model", prototypes.entity["space-platform-hub"])
        if model then
            model.name, model.localised_name = "custom-space-platform", {"fp.platform_recipe"}
            model.virtual_source, model.platform_model = true, true
            model.factoriopedia_id = {type="entity", name="space-platform-hub"}
            model.speed, model.energy_type, model.energy_usage, model.energy_drain = 1, "void", 0, 0
            model.built_by_item_name, model.heating_energy, model.burner = nil, 0, nil
            model.effect_receiver = generator.util.format_effect_receiver()
            model.allowed_effects, model.module_limit = {}, 0
            insert_machine(model)
        end
    end

    -- Create category for each combination of machines used by recipes
    local combined_list = {}  -- set of every possible combined_category
    for _, recipe_proto in pairs(recipe_prototypes) do
        -- This removes invalid machine categories and sets the combined category
        generator.util.format_category_data(recipe_proto, combined_list, machine_categories)

        if recipe_proto.combined_category == "" then
            -- An empty combined category means no valid machines, so remove this recipe
            remove_prototype(recipe_prototypes, recipe_proto.name, nil)
        end
    end

    -- Fill machine list, implicitly dropping machines that aren't used by any recipe
    generator.util.fill_categories(combined_list, machine_categories, machines, insert_prototype)

    return machines
end

---@param machine_categories IndexedPrototypesWithCategory<FPMachinePrototype>
---@param context GeneratorContext
function generator.machines.second_pass(machine_categories, context)
    -- Build location compatibility data
    for _, category in pairs(machine_categories) do
        for _, machine in pairs(category.members) do
            generator.util.compile_surface_conditions(machine, context.machine_surface_conditions[machine.name])
        end
    end
end

---@param a FPMachinePrototype
---@param b FPMachinePrototype
---@return boolean
function generator.machines.sorting_function(a, b)
    if a.speed < b.speed then return true
    elseif a.speed > b.speed then return false end
    return false
end


---@class FPFuelPrototype: FPPrototypeWithCategory
---@field data_type "fuels"
---@field type "item" | "fluid"
---@field combined_category string
---@field elem_type ElemType
---@field fuel_value float
---@field emissions_multiplier double

---@class FPItemFuelPrototype: FPFuelPrototype
---@field type "item"
---@field burnt_result string?
---@field stack_size uint?
---@field weight double?

---@class FPFluidFuelPrototype: FPFuelPrototype
---@field type "fluid"
---@field minimum_temperature float?
---@field exclusive_minimum boolean?
---@field spent_fluid SpentFluidSpecification?
---@field heat_capacity double?
---@field default_temperature float?

---@alias AnyFPFuelPrototype FPItemFuelPrototype | FPFluidFuelPrototype

---@return NamedPrototypesWithCategory<FPFuelPrototype>
function generator.fuels.generate()
    local fuels = {}  ---@type NamedPrototypesWithCategory<FPFuelPrototype>
    local fuel_categories = {}  -- temporary list to be combined later

    local fuel_filter = {{filter="fuel-value", comparison=">", value=0},
        {filter="fuel-value", comparison="<", value=1e+21, mode="and"},
        {filter="hidden", invert=true, mode="and"}}

    -- Build solid fuels - to be combined into categories afterwards
    local item_list = generator.util.get_item_members("item")
    for _, proto in pairs(prototypes.get_item_filtered(fuel_filter)) do
        -- Only use fuels that were actually detected/accepted to be items
        if item_list[proto.name] then
            local fuel = {
                name = proto.name,
                localised_name = proto.localised_name,
                sprite = "item/" .. proto.name,
                type = "item",
                elem_type = "item",
                combined_category = nil,  -- set below
                fuel_value = proto.fuel_value,
                emissions_multiplier = proto.fuel_emissions_multiplier,
                stack_size = proto.stack_size,
                weight = proto.weight,
                burnt_result = (proto.burnt_result) and proto.burnt_result.name or nil
                -- burnt_result item not explicitly added as FPItemPrototype, relies on mod to use it elsewhere
            }
            for _, category in pairs(proto.fuel_categories--[[@cast -nil]]) do
                fuel_categories[category] = fuel_categories[category] or {}
                table.insert(fuel_categories[category], fuel)
            end
        end
    end

    -- Add fluid fuels - which fluids are valid depends on the fluid energy source that wants them,
    -- so only the categories that machines actually asked for are generated
    local fluid_list = generator.util.get_item_members("fluid")

    -- Note which fluids exist above their default temperature, ie. can carry any usable heat at all
    local heated_fluids = {}  ---@type table<string, boolean>
    for _, item in pairs(fluid_list) do
        if item.base_name and item.temperature > prototypes.fluid[item.base_name].default_temperature then
            heated_fluids[item.base_name] = true
        end
    end

    local machine_prototypes = storage.prototypes.machines  ---@as NamedPrototypesWithCategory<FPMachinePrototype>

    -- Collect the fluid fuel categories machines ask for, keeping their burner around, as a
    -- category name doesn't say which fluids fit it
    local requested_categories = {}  ---@type table<string, MachineBurner>
    for _, machine_category in pairs(machine_prototypes) do
        for _, machine_proto in pairs(machine_category.members) do
            local burner = machine_proto.burner
            if burner and burner.burns_fluid ~= nil then
                for category, _ in pairs(burner.categories) do
                    requested_categories[category] = burner
                end
            end
        end
    end

    -- Burning uses the fuel value, so only fluids that have one qualify. Otherwise energy comes from
    -- the fluid's heat, which any fluid that can be heated up at all can provide.
    local burnable_fluids = prototypes.get_fluid_filtered(fuel_filter)
    local heatable_fluids = prototypes.get_fluid_filtered{{filter="hidden", invert=true}}

    for category, burner in pairs(requested_categories) do
        local burns_fluid, filter_name = burner.burns_fluid, burner.fluid_filter

        local relevant_fluids = (burns_fluid) and burnable_fluids or heatable_fluids
        for _, proto in pairs(relevant_fluids) do
            local usable = (burns_fluid) and (fluid_list[proto.name] ~= nil)
                or ((heated_fluids[proto.name] ~= nil) and proto.heat_capacity > 0)

            if usable and (filter_name == nil or filter_name == proto.name) then
                local fuel = {
                    name = proto.name,
                    localised_name = proto.localised_name,
                    sprite = "fluid/" .. proto.name,
                    type = "fluid",
                    elem_type = "fluid",
                    combined_category = nil,  -- set below
                    fuel_value = (burns_fluid) and proto.fuel_value or 0,
                    emissions_multiplier = proto.emissions_multiplier,
                    spent_fluid = proto.spent_fluid  -- can be nil
                    -- spent_fluid not explicitly added as FPItemPrototype, relies on mod to use it elsewhere
                }

                if not burns_fluid then
                    fuel.heat_capacity = proto.heat_capacity
                    fuel.default_temperature = proto.default_temperature
                    fuel.minimum_temperature = proto.default_temperature
                    fuel.exclusive_minimum = true
                end

                fuel_categories[category] = fuel_categories[category] or {}
                table.insert(fuel_categories[category], fuel)
            end
        end
    end

    local combined_list = {}  -- set of every possible combined_category

    -- Create category for each combination of fuels used by machines
    for _, machine_category in pairs(machine_prototypes) do
        for _, machine_proto in pairs(machine_category.members) do
            if machine_proto.energy_type == "burner" then  ---@cast machine_proto.burner -nil
                -- This removes invalid fuel categories and sets the combined category
                generator.util.format_category_data(machine_proto.burner, combined_list, fuel_categories)

                if machine_proto.burner.combined_category == "" then
                    -- An empty combined category means no valid fuels, so remove this machine
                    remove_prototype(machine_prototypes, machine_proto.name, machine_category.name)
                end
            end
        end
    end

    -- Fill fuel list, implicitly dropping fuels that aren't used by any machine
    generator.util.fill_categories(combined_list, fuel_categories, fuels, insert_prototype)

    return fuels
end

---@param a FPFuelPrototype
---@param b FPFuelPrototype
---@return boolean
function generator.fuels.sorting_function(a, b)
    local a_capacity = a--[[@as FPFluidFuelPrototype]].heat_capacity or 0
    local b_capacity = b--[[@as FPFluidFuelPrototype]].heat_capacity or 0

    if a.fuel_value < b.fuel_value then return true
    elseif a.fuel_value > b.fuel_value then return false
    elseif a_capacity < b_capacity then return true
    elseif a_capacity > b_capacity then return false end
    return false
end


---@class FPBeltPrototype: FPPrototype
---@field data_type "belts"
---@field elem_type ElemType
---@field rich_text string
---@field throughput double

---@return NamedPrototypes<FPBeltPrototype>
function generator.belts.generate()
    local belts = {} ---@type NamedPrototypes<FPBeltPrototype>

    local belt_filter = {{filter="type", type="transport-belt"},
        {filter="hidden", invert=true, mode="and"}}
    for _, proto in pairs(prototypes.get_entity_filtered(belt_filter)) do
        local sprite = generator.util.determine_entity_sprite(proto)
        if sprite ~= nil then
            ---@diagnostic disable-next-line: missing-fields
            local belt = {
                name = proto.name,
                localised_name = proto.localised_name,
                sprite = sprite,
                elem_type = "entity",
                rich_text = "[entity=" .. proto.name .. "]",
                throughput = proto.belt_speed--[[@cast -nil]] * 480
            }  ---@type FPBeltPrototype
            insert_prototype(belts, belt, nil)
        end
    end

    return belts
end

---@param a FPBeltPrototype
---@param b FPBeltPrototype
---@return boolean
function generator.belts.sorting_function(a, b)
    if a.throughput < b.throughput then return true
    elseif a.throughput > b.throughput then return false end
    return false
end


---@class FPPumpPrototype: FPPrototype
---@field data_type "pumps"
---@field elem_type ElemType
---@field rich_text string
---@field pumping_speed double

---@return NamedPrototypes<FPPumpPrototype>
function generator.pumps.generate()
    local pumps = {} ---@type NamedPrototypes<FPPumpPrototype>

    local pump_filter = {{filter="type", type="pump"},
        {filter="hidden", invert=true, mode="and"}}
    for _, proto in pairs(prototypes.get_entity_filtered(pump_filter)) do
        local sprite = generator.util.determine_entity_sprite(proto)
        local pumping_speed = generator.util.get_base_value(proto.get_pumping_speed())--[[@cast -nil]] * 60
        if sprite ~= nil and pumping_speed > 0 then
            ---@diagnostic disable-next-line: missing-fields
            local pump = {
                name = proto.name,
                localised_name = proto.localised_name,
                sprite = sprite,
                elem_type = "entity",
                rich_text = "[entity=" .. proto.name .. "]",
                pumping_speed = pumping_speed
                -- pumping_speed is unused as the mod uses get_pumping_speed(quality)
            }  ---@type FPPumpPrototype
            insert_prototype(pumps, pump, nil)
        end
    end

    return pumps
end


---@class FPSiloPrototype: FPPrototype
---@field data_type "silos"
---@field elem_type ElemType
---@field rich_text string
---@field rocket_lift_weight double

---@return NamedPrototypes<FPSiloPrototype>
function generator.silos.generate()
    local silos = {} ---@type NamedPrototypes<FPSiloPrototype>

    local silo_filter = {{filter="type", type="rocket-silo"},
        {filter="hidden", invert=true, mode="and"}}
    for _, proto in pairs(prototypes.get_entity_filtered(silo_filter)) do
        local sprite = generator.util.determine_entity_sprite(proto)
        if sprite ~= nil and proto.launch_to_space_platforms then
            ---@diagnostic disable-next-line: missing-fields
            local silo = {
                name = proto.name,
                localised_name = proto.localised_name,
                sprite = sprite,
                elem_type = "entity",
                rich_text = "[entity=" .. proto.name .. "]",
                rocket_lift_weight = proto.lift_weight  ---@as double
            }  ---@type FPSiloPrototype
            insert_prototype(silos, silo, nil)
        end
    end

    return silos
end


---@class FPWagonPrototype: FPPrototypeWithCategory
---@field data_type "wagons"
---@field category "cargo-wagon" | "fluid-wagon"
---@field elem_type ElemType
---@field rich_text string
---@field storage number

---@return NamedPrototypesWithCategory<FPWagonPrototype>
function generator.wagons.generate()
    local wagons = {}  ---@type NamedPrototypesWithCategory<FPWagonPrototype>

    -- Add cargo wagons
    local cargo_wagon_filter = {{filter="type", type="cargo-wagon"},
        {filter="hidden", invert=true, mode="and"}}
    for _, proto in pairs(prototypes.get_entity_filtered(cargo_wagon_filter)) do
        local sprite = generator.util.determine_entity_sprite(proto)
        local inventory_size = proto.get_inventory_size(defines.inventory.cargo_wagon)  ---@as number
        if sprite ~= nil and inventory_size > 0 then
            ---@diagnostic disable-next-line: missing-fields
            local wagon = {
                name = proto.name,
                localised_name = proto.localised_name,
                sprite = sprite,
                category = "cargo-wagon",
                elem_type = "entity",
                rich_text = "[entity=" .. proto.name .. "]",
                storage = inventory_size
                -- storage is unused as the mod uses get_inventory_size(quality)
            }  ---@type FPWagonPrototype
            insert_prototype(wagons, wagon, wagon.category)
        end
    end

    -- Add fluid wagons
    local fluid_wagon_filter = {{filter="type", type="fluid-wagon"},
        {filter="hidden", invert=true, mode="and"}}
    for _, proto in pairs(prototypes.get_entity_filtered(fluid_wagon_filter)) do
        local sprite = generator.util.determine_entity_sprite(proto)
        if sprite ~= nil and proto.fluid_capacity > 0 then
            ---@diagnostic disable-next-line: missing-fields
            local wagon = {
                name = proto.name,
                localised_name = proto.localised_name,
                sprite = sprite,
                category = "fluid-wagon",
                elem_type = "entity",
                rich_text = "[entity=" .. proto.name .. "]",
                storage = proto.fluid_capacity
                -- storage is unused as the mod uses get_fluid_capacity(quality)
            }  ---@type FPWagonPrototype
            insert_prototype(wagons, wagon, wagon.category)
        end
    end

    return wagons
end


---@class FPModulePrototype: FPPrototypeWithCategory
---@field data_type "modules"
---@field category string
---@field tier uint32
---@field effects IntegerModuleEffects
---@field quality_multipliers table<ModuleEffectName, float>

---@return NamedPrototypesWithCategory<FPModulePrototype>
function generator.modules.generate()
    local modules = {}  ---@type NamedPrototypesWithCategory<FPModulePrototype>

    local module_filter = {{filter="type", type="module"}, {filter="hidden", invert=true, mode="and"}}
    for _, proto in pairs(prototypes.get_item_filtered(module_filter)) do
        local sprite = "item/" .. proto.name
        if helpers.is_valid_sprite_path(sprite) then
            ---@diagnostic disable-next-line: missing-fields
            local module = {
                name = proto.name,
                localised_name = proto.localised_name,
                sprite = sprite,
                category = proto.category--[[@as string]],
                tier = proto.tier--[[@as uint32]],
                effects = generator.util.formatted_effects(proto.module_effects),
                quality_multipliers = {
                    consumption = proto.consumption_quality_multiplier--[[@as float]],
                    speed = proto.speed_quality_multiplier--[[@as float]],
                    productivity = proto.productivity_quality_multiplier--[[@as float]],
                    pollution = proto.pollution_quality_multiplier--[[@as float]],
                    quality = proto.quality_quality_multiplier--[[@as float]]
                }
            }  ---@type FPModulePrototype
            insert_prototype(modules, module, module.category)
        end
    end

    return modules
end

---@param a FPModulePrototype
---@param b FPModulePrototype
---@return boolean
function generator.modules.sorting_function(a, b)
    -- Sorting done so IDs can be used for order comparison
    if a.category < b.category then return true
    elseif a.category > b.category then return false
    elseif a.tier < b.tier then return true
    elseif a.tier > b.tier then return false end
    return false
end


---@class FPBeaconPrototype: FPPrototype
---@field data_type "beacons"
---@field category "beacon"
---@field elem_type ElemType
---@field prototype_category "beacon"
---@field built_by_item_name string?
---@field allowed_effects AllowedEffects?
---@field allowed_module_categories table<string, boolean>?
---@field module_limit uint16
---@field quality_affects_module_slots boolean
---@field effectivity double
---@field distribution_effectivity_bonus_per_quality_level double
---@field profile double[]
---@field energy_usage double

---@return NamedPrototypes<FPBeaconPrototype>
function generator.beacons.generate()
    local beacons = {}  ---@type NamedPrototypes<FPBeaconPrototype>

    local beacon_filter = {{filter="type", type="beacon"}, {filter="hidden", invert=true, mode="and"}}
    for _, proto in pairs(prototypes.get_entity_filtered(beacon_filter)) do
        local sprite = generator.util.determine_entity_sprite(proto)
        local any_effect_viable = generator.util.is_any_effect_viable(proto)
        if sprite ~= nil and any_effect_viable and proto.module_inventory_size > 0
                and proto.distribution_effectivity > 0 then
            local built_by_item_name = (proto.items_to_place_this) and
                proto.items_to_place_this[1]--[[@cast -nil]].name or nil

            local electric_source = proto.electric_energy_source_prototype
            local energy_usage = (electric_source) and (proto.energy_usage or 0) or 0

            ---@diagnostic disable-next-line: missing-fields
            local beacon = {
                name = proto.name,
                localised_name = proto.localised_name,
                sprite = sprite,
                category = "beacon",  -- custom category to be similar to machines
                elem_type = "entity",
                prototype_category = "beacon",
                built_by_item_name = built_by_item_name,
                allowed_effects = proto.allowed_effects,  -- can be nil
                allowed_module_categories = proto.allowed_module_categories,  -- can be nil
                module_limit = generator.util.get_base_module_limit(proto),
                quality_affects_module_slots = proto.quality_affects_module_slots--[[@as boolean]],
                effectivity = proto.distribution_effectivity--[[@as double]],
                distribution_effectivity_bonus_per_quality_level =
                    proto.distribution_effectivity_bonus_per_quality_level--[[@as double]],
                profile = ((#proto.profile == 0) and {1} or proto.profile)--[[@as double[] ]],
                energy_usage = energy_usage
            }  ---@type FPBeaconPrototype
            insert_prototype(beacons, beacon, nil)
        end
    end

    return beacons
end

---@param a FPBeaconPrototype
---@param b FPBeaconPrototype
---@return boolean
function generator.beacons.sorting_function(a, b)
    if a.module_limit < b.module_limit then return true
    elseif a.module_limit > b.module_limit then return false
    elseif a.effectivity < b.effectivity then return true
    elseif a.effectivity > b.effectivity then return false end
    return false
end


-- Doesn't need to be a lasting part of the generator as it's only used for LocationPrototypes generation
---@return LuaSurfacePropertyPrototype[]
local function generate_surface_properties()
    local properties = {}

    ---@param a LuaSurfacePropertyPrototype
    ---@param b LuaSurfacePropertyPrototype
    ---@return boolean
    local function property_sorting_function(a, b)
        if a.order < b.order then return true
        elseif a.order > b.order then return false end
        return false
    end

    for _, proto in pairs(prototypes.surface_property) do
        table.insert(properties, {
            name = proto.name,
            order = proto.order,
            localised_name = proto.localised_name,
            localised_unit_key = proto.localised_unit_key,
            default_value = proto.default_value,
            is_time = proto.is_time,
            hidden = proto.hidden
        })
    end

    table.sort(properties, property_sorting_function)
    return properties
end

---@class FPLocationPrototype: FPPrototype
---@field data_type "locations"
---@field tooltip LocalisedString
---@field is_planet boolean
---@field surface_properties SurfaceProperties?
---@field pollutant_type string?
---@field resource_recipes table<string, true>?
---@field entities_require_heating boolean

---@alias SurfaceProperties table<string, double>

-- Generates a table containing all 'places' with surface_conditions, like planets and platforms
---@param context GeneratorContext
---@return NamedPrototypes<FPLocationPrototype>
function generator.locations.generate(context)
    local locations = {}  ---@type NamedPrototypes<FPLocationPrototype>

    local property_prototypes = generate_surface_properties()

    ---@param proto LuaSpaceLocationPrototype | LuaSurfacePrototype
    ---@param category string
    ---@return FPLocationPrototype? location_proto
    local function build_location(proto, category)
        if proto.hidden or not proto.surface_properties then return nil end

        local sprite = category .. "/" .. proto.name
        if not helpers.is_valid_sprite_path(sprite) then return nil end

        local surface_properties = {}
        local tooltip = {""}  ---@type LocalisedString
        local current_table, next_index = tooltip, 2
        local resource_recipes = {}  ---@type table<string, true>
        local property_separator = ""

        for _, property_proto in ipairs(property_prototypes) do
            local value = proto.surface_properties[property_proto.name] or property_proto.default_value
            surface_properties[property_proto.name] = value

            if not property_proto.hidden then
                local value_and_unit = {property_proto.localised_unit_key, value}  ---@type LocalisedString
                if property_proto.is_time then value_and_unit = lib.format.time(value) end

                local property_tooltip = {"", property_separator,
                    {"fp.surface_property", property_proto.localised_name, value_and_unit}}
                current_table, next_index = lib.format.build_localised_string(property_tooltip, current_table, next_index)
                property_separator = "\n"
            end
        end

        if category == "space-location" and proto.map_gen_settings and proto.map_gen_settings.autoplace_settings then
            -- Check for minable resources
            local entity_autoplace = proto.map_gen_settings.autoplace_settings.entity
            if entity_autoplace then
                for key, _ in pairs(entity_autoplace.settings or {}) do
                    if prototypes.entity[key] and prototypes.entity[key].type == "resource" then
                        local recipe_key = "impostor-" .. key
                        resource_recipes[recipe_key] = true
                    end
                end
            end

            local tile_autoplace = proto.map_gen_settings.autoplace_settings.tile
            if tile_autoplace then
                for key, _ in pairs(tile_autoplace.settings or {}) do
                    -- Check for fluid tiles that can be extracted with offshore pumps
                    if prototypes.tile[key] and prototypes.tile[key].fluid then
                        local recipe_key = "impostor-" .. prototypes.tile[key].fluid.name .. "-tile"
                        resource_recipes[recipe_key] = true
                    end

                    -- Check for natural tiles that plants can grow on
                    if context.tile_can_have_plant[key] then
                        for _, plant in pairs(context.tile_can_have_plant[key]) do
                            resource_recipes["impostor-" .. plant] = true
                        end
                    end
                end
            end
        end

        ---@diagnostic disable-next-line: missing-fields
        local location = {
            name = proto.name,
            localised_name = proto.localised_name,
            sprite = sprite,
            tooltip = tooltip,
            is_planet = (category == "space-location" and proto.type == "planet"),
            surface_properties = surface_properties,
            pollutant_type = (category == "space-location" and proto.pollutant_type)
                and proto.pollutant_type.name or nil,
            resource_recipes = resource_recipes,
            entities_require_heating = (category == "space-location" and proto.entities_require_heating or false)
        }  ---@type FPLocationPrototype
        return location
    end

    for _, proto in pairs(prototypes.space_location) do
        local location = build_location(proto, "space-location")
        if location then insert_prototype(locations, location, nil) end
    end

    for _, proto in pairs(prototypes.surface) do
        local location = build_location(proto, "surface")
        if location then insert_prototype(locations, location, nil) end
    end

    -- Add special location that has no restrictions
    if table_size(locations) > 1 then
        ---@diagnostic disable-next-line: missing-fields
        local universal_location = {
            name = "universal",
            localised_name = {"fp.universal_location"},
            sprite = "fp_universal_planet",
            tooltip = {"fp.universal_location_tt"},
            is_planet = false,
            surface_properties = nil,  -- accepts all machines and recipes
            pollutant_type = nil,  -- no pollution produced
            resource_recipes = nil  -- no restrictions on mined resources
        }  ---@type FPLocationPrototype
        insert_prototype(locations, universal_location, nil)
    end

    return locations
end

-- Nauvis comes first, then planets and other locations alphabetically, with universal last
---@param proto FPLocationPrototype
---@return integer
local function location_priority(proto)
    if proto.name == "nauvis" then return 1 end
    if proto.name == "universal" then return 4 end
    return proto.is_planet and 2 or 3
end

---@param a FPLocationPrototype
---@param b FPLocationPrototype
---@return boolean
function generator.locations.sorting_function(a, b)
    local a_priority = location_priority(a)
    local b_priority = location_priority(b)

    if a_priority ~= b_priority then
        return a_priority < b_priority
    end
    return a.name < b.name
end


---@class FPQualityPrototype: FPPrototype
---@field data_type "qualities"
---@field rich_text LocalisedString
---@field always_show boolean
---@field level uint32
---@field default_multiplier double
---@field inventory_size_multiplier double
---@field beacon_power_usage_multiplier double
---@field mining_drill_resource_drain_multiplier double
---@field lab_research_speed_multiplier double
---@field science_pack_drain_multiplier float
---@field beacon_module_slots_bonus uint16
---@field mining_drill_module_slots_bonus uint16
---@field lab_module_slots_bonus uint16
---@field module_multipliers table<ModuleEffectName, float>

---@return NamedPrototypes<FPQualityPrototype>
function generator.qualities.generate()
    local qualities = {}  ---@type NamedPrototypes<FPQualityPrototype>

    for _, proto in pairs(prototypes.quality) do
        if proto.hidden == false or proto.name == "normal" then
            local sprite = "quality/" .. proto.name
            if helpers.is_valid_sprite_path(sprite) then
                ---@diagnostic disable-next-line: missing-fields
                local quality = {
                    name = proto.name,
                    localised_name = proto.localised_name,
                    sprite = sprite,
                    rich_text = {"", "[quality=" .. proto.name .. "] ",
                        generator.util.colored_rich_text(proto.localised_name, proto.color)},
                    always_show = proto.draw_sprite_by_default,
                    level = proto.level,
                    default_multiplier = proto.default_multiplier,
                    inventory_size_multiplier = proto.inventory_size_multiplier,
                    beacon_power_usage_multiplier = proto.beacon_power_usage_multiplier,
                    mining_drill_resource_drain_multiplier = proto.mining_drill_resource_drain_multiplier,
                    lab_research_speed_multiplier = proto.lab_research_speed_multiplier,
                    science_pack_drain_multiplier = proto.science_pack_drain_multiplier,
                    beacon_module_slots_bonus = proto.beacon_module_slots_bonus,
                    mining_drill_module_slots_bonus = proto.mining_drill_module_slots_bonus,
                    lab_module_slots_bonus = proto.lab_module_slots_bonus,
                    module_multipliers = {
                        consumption = proto.module_consumption_multiplier,
                        speed = proto.module_speed_multiplier,
                        productivity = proto.module_productivity_multiplier,
                        pollution = proto.module_pollution_multiplier,
                        quality = proto.module_quality_multiplier
                    }
                }  ---@type FPQualityPrototype
                insert_prototype(qualities, quality, nil)
            end
        end
    end

    return qualities
end

---@param a FPQualityPrototype
---@param b FPQualityPrototype
---@return boolean
function generator.qualities.sorting_function(a, b)
    if a.level < b.level then return true
    elseif a.level > b.level then return false end
    return false
end


return generator
