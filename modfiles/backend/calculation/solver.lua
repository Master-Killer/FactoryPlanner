local sequential_engine = require("backend.calculation.sequential_engine")
local gaussian_engine = require("backend.calculation.gaussian_engine")
local simplex_engine = require("backend.calculation.simplex_engine")
local structures = require("backend.calculation.structures")
local SimpleItem = require("backend.data.SimpleItem")
local quality = require("backend.calculation.quality")

local asteroid_chain = require("backend.handlers.asteroid_chain")
local space_platform = require("backend.handlers.space_platform")

local MINIMUM_ENERGY = 0.001  -- Lower bound for recipe energy

---@alias SolverName "sequential" | "simplex" | "gaussian"

solver = {
    util = require("backend.calculation.solver_util"),
    choices = {"sequential", "simplex", "gaussian"}  ---@type SolverName[]
}


-- ** LOCAL UTIL **
---@param factory Factory
---@return SolverItem[] products
---@return SolverItem[] ingredients
local function get_factory_items(factory)
    local products = {}  ---@type SolverItem[]
    local ingredients = {}  ---@type SolverItem[]
    for factory_item in factory:iterator() do
        ---@cast factory_item.proto.type -nil
        local amount = factory_item:get_defined_amount()
        if factory_item.active and amount ~= nil then  -- skip machine-defined targets
            local item = {
                name = factory_item.proto.name,
                type = factory_item.proto.type,
                quality = factory_item.quality_proto and factory_item.quality_proto.name,
                amount = amount
            }  ---@type SolverItem
            if factory_item.category == "product" then
                table.insert(products, item)
            else
                table.insert(ingredients, item)
            end
        end
    end
    if factory._platform_solution and not factory._platform_solution.preview then
        ingredients[#ingredients+1] = {type="entity", name=space_platform.capacity_item, amount=1}
    end
    return products, ingredients
end

---@param recipe Recipe
---@return SolverItem[]
local function line_ingredients(recipe)
    local ingredients = {}  ---@type SolverItem[]
    for _, ingredient in pairs(recipe.ingredients) do
        local item = {
            name = recipe:get_name_with_temperature(ingredient),
            type = ingredient.type,
            amount = ingredient.amount,
            temperature = recipe:get_temperature(ingredient)  -- don't need min/max temperatures here
        }  ---@as SolverItem
        item.quality = ingredient.quality
        table.insert(ingredients, item)
    end
    return ingredients
end

---@class MachineRequirement
---@field count number

-- Resolve the first usable match in displayed order, including subfloors' defining recipes
---@param factory Factory
---@return table<ObjectID, MachineRequirement>
local function resolve_machine_requirements(factory, line_data_map)
    local first_lines = {product={}, ingredient={}}  ---@type table<ItemCategory, table<SolverItemKey, ObjectID>>

    for line_object in factory.top_floor:iterator() do
        local line = line_object
        while line and line.class == "Floor" do line = line.first end
        ---@cast line Line

        -- Skip over lines that are blocked or don't calculate machine counts at all
        local blocker = line and line:get_blocker()
        if line and not line.machine.proto.virtual_source and line.recipe.proto.energy > MINIMUM_ENERGY
                and (not blocker or blocker == "disabled") then
            local data = line_data_map[line.id]
            local recipe_items = data and {product=structures.map.list(data.products),
                ingredient=structures.map.list(data.ingredients)}
                or {product=line.recipe.products, ingredient=line.recipe.ingredients}
            for category, items in pairs(recipe_items) do
                for _, item in pairs(items) do
                    local name = (category == "ingredient") and line.recipe:get_name_with_temperature(item) or item.name
                    local key = structures.pack_item{type=item.type, name=name,
                        quality=item.quality or line.recipe.quality_proto.name}
                    first_lines[category][key] = first_lines[category][key] or line.id
                end
            end
        end
    end

    local requirements = {}  ---@type table<ObjectID, MachineRequirement>
    local missing = false
    for item in factory:iterator() do
        local definition = item.definition
        if item.active and definition.type == "machines" then
            ---@cast definition MachineItemDefinition
            local line_id = first_lines[item.category][structures.pack_item(item)]
            if definition.machine_count > 0 and (not line_id or not line_data_map[line_id]) then missing = true end
            if line_id and not requirements[line_id] then
                requirements[line_id] = {count=definition.machine_count}  ---@type MachineRequirement
            end
        end
    end
    return requirements, missing
end

---@class LineData
---@field id ObjectID
---@field floor_id ObjectID
---@field scope_id ObjectID?
---@field crafts_per_second number
---@field products SolverMap
---@field ingredients SolverMap
---@field fuel_item SolverItem?
---@field priority_item SolverItem?
---@field machine_requirement MachineRequirement?
---@field research_alternatives table<SolverItemKey, table<SolverItemKey, number>>?

--- Applies all effects on the machine of the line and returns how many
--- products/ingredients are produced/consumed per second by one machine
--- Emmisions, fuel, power and heat are also included
---@param player LuaPlayer
---@param factory Factory
---@param line Line
---@param requirement MachineRequirement
---@return LineData
local function generate_line_data(player, factory, line, requirement, quality_enabled)
    local products = {}  ---@type SolverMap
    local ingredients = {}  ---@type SolverMap
    local machine_amount = 1

    local machine_proto = line.machine.proto  ---@as FPMachinePrototype
    local recipe_proto = line.recipe.proto  ---@as FPRecipePrototype
    local machine_speed = line.machine:get_speed()
    local recipe_energy = recipe_proto.energy  ---@as number
    if recipe_proto.quality_kind == "spoiling" then
        local source = prototypes.item[recipe_proto.quality_source]
        recipe_energy = source.get_spoil_ticks(line.recipe.quality_proto.name) / 60 / source.stack_size
    end

    -- Update line effects
    local force = player.force  ---@as LuaForce
    local mod_changed = line.machine:update_mod_effects(force)
    local recipe_changed = line.recipe:update_effects(force, factory)
    if mod_changed or recipe_changed then line.machine:summarize_effects() end
    if quality_enabled then
        local resolved_products, resolved_ingredients = quality.build(
            line.recipe, force, line.total_effects, factory.quality_future_mode)
        line.recipe:build_items(resolved_products, resolved_ingredients)
    else
        line.recipe:build_items()
    end

    local measured_collection_limit
    if recipe_proto.asteroid_stage then
        local resolved_products, resolved_ingredients, resolved_energy, limit = asteroid_chain.resolve(line, factory, force)
        measured_collection_limit = limit
        line.recipe:build_items(resolved_products, resolved_ingredients)
        recipe_energy = resolved_energy
    end

    -- Lab speed bonus is multiplicative, not additive to effects
    if machine_proto.prototype_category == "lab" then
        machine_speed = machine_speed * (1 + factory:get_laboratory_speed_modifier(force))
    end

    -- Get boiler energy
    if machine_proto.prototype_category == "boiler" then
        local goal_temperature = recipe_proto.products[1]--[[@cast -nil]].temperature  ---@as float
        local input_temperature = line.recipe:get_temperature(recipe_proto.ingredients[1]--[[@cast -nil]])  ---@as float
        recipe_energy = (goal_temperature - input_temperature) * recipe_proto.heat_capacity  ---@as number
    end

    -- Get amount of crafts in 1 second
    local fuel_performance, wasted_share = line.machine:get_fuel_performance()
    local speed_multiplier = machine_speed * fuel_performance * (1 + (line.total_effects.speed / MAGIC_NUMBERS.effect_precision))
    local energy = math.max(recipe_energy, MINIMUM_ENERGY)
    local crafts_per_second = machine_amount * speed_multiplier / energy

    -- Get simple products
    for _, item in pairs(line.recipe.products) do
        local amount = crafts_per_second * solver.util.determine_prodded_amount(item, line.total_effects)
        structures.map.add(products, item, amount)
    end

    -- Get simple ingredients
    for _, item in pairs(line_ingredients(line.recipe)) do
        local amount = item.amount * crafts_per_second * (item.type ~= "fluid" and line.machine:get_resource_drain_rate() or 1)
        structures.map.add(ingredients, item, amount)
    end

    -- Get fuel
    local fuel_proto = nil
    local fuel_name = nil
    local fuel_value = nil
    if machine_proto.burner then
        ---@cast line.machine.fuel -nil
        fuel_proto = line.machine.fuel.proto  ---@as AnyFPFuelPrototype
        fuel_name = line.machine.fuel:get_name_with_temperature()
        fuel_value = line.machine.fuel:get_fuel_value()
    end

    local power = 0.0
    local emissions = 0.0
    local calculate_emissions = lib.globals.preferences(player).calculate_emissions
    local pollutant_type = (calculate_emissions) and factory.top_floor:get_current_location().pollutant_type

    local fuel_amount = 0.0
    local power_amount = 0.0
    local heat_amount = 0.0
    local heating_amount = 0.0

    if energy > MINIMUM_ENERGY then
        -- Get power
        local consumption_multiplier = 1 + (line.total_effects.consumption / MAGIC_NUMBERS.effect_precision)
        -- A fuel-starved machine only draws what it can get, and pollutes proportionally less
        local machine_power = machine_amount * (line.machine:get_energy_usage() * 60) * consumption_multiplier * fuel_performance
        -- Drain follows the exact machine count rather than the whole machines that'd actually be
        -- built, so that power stays proportional to it. The matrix solver relies on that to balance
        -- power against the machines producing it, since it works in amounts for a single machine.
        local machine_drain = machine_amount * (machine_proto.energy_drain * 60)
        power = machine_power + machine_drain

        -- Get emissions
        if pollutant_type then

            local fuel_multiplier = fuel_proto and fuel_proto.emissions_multiplier or 1
            local pollution_multiplier = 1 + (line.total_effects.pollution / MAGIC_NUMBERS.effect_precision)
            local total_multiplier = fuel_multiplier * pollution_multiplier * recipe_proto.emissions_multiplier

            -- Pollution comes from the fuel that's burned, not the energy the machine puts to use: an
            -- effectivity below 1 burns extra, and a source that doesn't scale its usage burns its full
            -- amount even when the machine can't use all of it
            local burned_energy = machine_power
            if machine_proto.burner then
                burned_energy = burned_energy / machine_proto.burner.effectivity
                if wasted_share > 0 and wasted_share < 1 then burned_energy = burned_energy / (1 - wasted_share) end
            end

            local emissions_per_joule = burned_energy * (machine_proto.emissions_per_joule[pollutant_type] or 0)
            local emissions_per_second = machine_amount * (machine_proto.emissions_per_second[pollutant_type] or 0)
            local emissions_per_craft = (recipe_proto.emissions_per_craft) and
                crafts_per_second * (recipe_proto.emissions_per_craft[pollutant_type] or 0) or 0
            emissions = (emissions_per_joule + emissions_per_second + emissions_per_craft) * total_multiplier * 60
        end

        -- Get fuel/power/heat energy requirements
        if machine_proto.burner then
            local fluid_usage_per_tick = line.machine:get_fluid_usage_per_tick()

            if fluid_usage_per_tick and not machine_proto.burner.scale_fluid_usage then
                -- Without scaling, the source always moves its full usage, wasting any energy beyond demand
                fuel_amount = machine_amount * fluid_usage_per_tick * 60
            else
                -- Power is already reduced by the fuel performance, so this collapses to the usage per tick
                -- when the source can't keep up, and to the demanded amount when it can
                fuel_amount = (power / machine_proto.burner.effectivity) / fuel_value  ---@as number
            end
        elseif machine_proto.energy_type == "electric" then
            power_amount = power
        elseif machine_proto.energy_type == "heat" then
            heat_amount = power
        end  -- else "void", but we don't care
    end

    -- Get beacon power
    power_amount = power_amount + (line.beacon and line.beacon:get_power_per_machine() or 0)

    -- Get heat requirements (frozen surfaces e.g. Aquillo)
    if factory.top_floor:get_current_location().entities_require_heating then
        heating_amount = machine_proto.heating_energy
    end

    -- Add fuel to the ingredients
    local fuel_item = nil  ---@type SolverItem?
    if machine_proto.burner then
        ---@cast fuel_name -nil
        ---@cast fuel_proto -nil
        fuel_item = {
            name = fuel_name,
            type = fuel_proto.type,
            quality_proto = line.machine.fuel.quality_proto,
            amount = fuel_amount
        }  ---@type SolverItem
        structures.map.add(ingredients, fuel_item)

        -- Add burnt result
        if fuel_proto.burnt_result then
            local burnt_item = {
                name = fuel_proto.burnt_result,
                type = "item",
                quality_proto = line.machine.fuel.quality_proto,
                amount = fuel_amount
            }  ---@type SolverItem
            structures.map.add(products, burnt_item)
        end

        -- Add spent fluid
        local spent_fluid = machine_proto.burner.produces_spent_fluid and (machine_proto.burner.spent_fluid or fuel_proto.spent_fluid)
        if spent_fluid then
            local spent_fluid_item = {
                name = lib.temperature.name_with(spent_fluid.name, spent_fluid.temperature),
                type = "fluid",
                amount = fuel_amount * spent_fluid.amount
            }  ---@type SolverItem
            structures.map.add(products, spent_fluid_item)
        end
    end

    -- Add other special categories
    if power_amount > 0 then
        local item = {name="custom-electric-power", type="entity", amount=power_amount}
        structures.map.add(ingredients, item)
    end
    if heat_amount > 0 then
        local item = {name="custom-heat-power", type="entity", amount=heat_amount}
        structures.map.add(ingredients, item)
    end
    if heating_amount > 0 then
        local item = {name="custom-heating-power", type="entity", amount=heating_amount}
        structures.map.add(ingredients, item)
    end
    if pollutant_type and emissions ~= 0 then
        local item = {name="custom-"..pollutant_type, type="entity", amount=math.abs(emissions)}
        if emissions > 0 then
            structures.map.add(products, item)
        else
            structures.map.add(ingredients, item)
        end
    end

    -- Get the priority product
    local priority_item = nil
    if line.recipe.priority_item then
        priority_item = {
            name = line.recipe.priority_item.name,
            type = line.recipe.priority_item.type--[[@cast -nil]],
            amount = 0
        }  ---@type SolverItem
    end

    -- Needed to reduce looped fuel + safeguard
    structures.map.reduce_items(products, ingredients)

    local research_alternatives
    if recipe_proto.quality_kind == "research" and line.recipe.research_packs then
        for _, item in ipairs(line.recipe.ingredients) do
            local preference = line.recipe.research_packs[item.name]
            if preference and preference.accepted then
                local pack = prototypes.item[item.name]
                local base = structures.pack_item(item)
                for name in pairs(preference.accepted) do
                    local alternative = prototypes.quality[name]
                    if alternative and name ~= item.quality and (factory.quality_future_mode or force.is_quality_unlocked(name))
                            and (ingredients[base] or 0) > 0 then
                        local key = structures.pack_item{type="item", name=item.name, quality=name}
                        research_alternatives = research_alternatives or {}
                        research_alternatives[base] = research_alternatives[base] or {}
                        research_alternatives[base][key] = quality.science_capacity(pack, alternative)
                            / quality.science_capacity(pack, prototypes.quality[item.quality])
                    end
                end
            end
        end
    end

    return {
        id = line.id,
        floor_id = line.parent.id,
        crafts_per_second = crafts_per_second,
        products = products,
        ingredients = ingredients,
        fuel_item = fuel_item,
        priority_item = priority_item,
        machine_requirement = requirement,
        measured_collection_limit = measured_collection_limit,
        research_alternatives = research_alternatives,
    }  ---@type LineData
end

---@alias FloorResultMap table<ObjectID, FloorResult>
---@alias LineResultMap table<ObjectID, LineResult>
---@alias SolverStatus SequentialSolverStatus | SimplexSolverStatus | GaussianSolverStatus

---@class FloorResult
---@field status SolverStatus
---@field id ObjectID
---@field products SolverMap
---@field ingredients SolverMap
---@field line_result_map LineResultMap
---@field consumption_targets SolverMap?
---@field gaussian_free_items FPItemPrototype[]?  -- gaussian
---@field linear_dependence_data LinearDependanceData?  -- gaussian

---@class LineResult
---@field id ObjectID
---@field machine_amount number
---@field is_invalid boolean?
---@field research_delta SolverMap? Absolute changes to ingredient rates on the solved floor.

---@param factory_data FactoryData
---@param floor_id ObjectID
---@param subfloor_result FloorResult
local function generate_line_data_from_result(factory_data, floor_id, subfloor_result)
    if subfloor_result.status ~= "solved" then return end
    local subfloor_data = factory_data.floor_data_map[subfloor_result.id]
    local subfloor_line = factory_data.line_data_map[subfloor_data.line_ids[1]--[[@cast -nil]]]
    factory_data.line_data_map[subfloor_result.id] = {
        id = subfloor_result.id,
        floor_id = floor_id,
        crafts_per_second = 1,
        products = subfloor_result.products,
        ingredients = subfloor_result.ingredients,
        priority_item = subfloor_line.priority_item,
        machine_requirement = subfloor_line.machine_requirement,
    }
end

---@class FloorData
---@field id ObjectID
---@field level integer
---@field solver_choice SolverName
---@field line_ids ObjectID[]
---@field gaussian_free_items FPItemPrototype[]
---@field result_cache FloorResult?
---@field simplex_item_weights SolverMap

---@alias FloorDataMap table<ObjectID, FloorData>
---@alias LineDataMap table<ObjectID, LineData>

--- Generates structured data of the given floor for calculation
---@param player LuaPlayer
---@param factory Factory
---@param floor Floor
---@param machine_requirements table<ObjectID, MachineRequirement>
---@return FloorDataMap
---@return LineDataMap
local function generate_floor_data(player, factory, floor, machine_requirements, quality_enabled)
    if factory.adjustable_blocks and floor:is_suspended() then return {}, {} end
    local free_items = floor.gaussian_free_items  ---@as FPItemPrototype[]
    local floor_data = {
        id = floor.id,
        level = floor.level,
        defining_line_id = floor.first and floor.first.id,
        solver_choice = floor.solver,
        line_ids = {},
        gaussian_free_items = free_items,
        result_cache = floor.solver_result_cache,
        simplex_item_weights = {},
    }  ---@type FloorData
    floor_data.quality_enabled = quality_enabled
    floor_data.flow_constraints = lib.flib.shallow_copy(floor.level == 1 and factory.simplex_flow_constraints or floor.simplex_flow_constraints or {})

    local floor_data_map = {}  ---@type FloorDataMap
    local line_data_map = {}  ---@type LineDataMap

    for _, item_weight in ipairs(floor.simplex_item_weights) do
        ---@cast item_weight.proto FPItemPrototype
        floor_data.simplex_item_weights[structures.pack_item(item_weight.proto)] = item_weight.weight
    end

    for line_object in floor:iterator() do
        if line_object.class == "Floor" then
            local subfloor_floor_map, subfloor_line_map
            subfloor_floor_map, subfloor_line_map = generate_floor_data(player, factory, line_object, machine_requirements, quality_enabled)
            if subfloor_floor_map[line_object.id] then table.insert(floor_data.line_ids, line_object.id) end
            for k, v in pairs (subfloor_floor_map) do floor_data_map[k] = v end
            for k, v in pairs (subfloor_line_map) do line_data_map[k] = v end
        else  -- Line
            local requirement = machine_requirements[line_object.id]
            if line_object:get_blocker() then
                -- A blocked defining recipe disables the entire subtree
                if not factory.adjustable_blocks and line_object == floor.first and floor.level > 1 then break end
            else
                line_data_map[line_object.id] = generate_line_data(player, factory, line_object, requirement, quality_enabled)
                table.insert(floor_data.line_ids, line_object.id)
            end
        end
    end

    local supplied = {}
    for _, data in pairs(line_data_map) do
        if data.floor_id == floor.id then for key in pairs(data.products) do supplied[key] = true end end
    end
    for _, data in pairs(line_data_map) do
        if data.floor_id == floor.id then
            for _, items in ipairs{data.products, data.ingredients} do
                for key in pairs(items) do
                    local item = structures.unpack_item(key)
                    if (floor.level == 1 or supplied[key]) and item.type == "entity" and item.name:sub(1, 13) == "custom-space-"
                        and not floor_data.flow_constraints[key] then floor_data.flow_constraints[key] = "output" end
                end
            end
        end
    end

    for _, data in pairs(line_data_map) do
        if data.floor_id == floor.id then
            for key in pairs(data.ingredients) do
                if floor.level == 1 and key:match("^entity/custom%-space%-asteroid%-") then floor_data.flow_constraints[key] = "balance" end
            end
        end
    end
    if #floor_data.line_ids > 0 then floor_data_map[floor.id] = floor_data end
    return floor_data_map, line_data_map
end

---@class FactoryData
---@field player_index uint32
---@field factory_id ObjectID
---@field adjustable_blocks boolean?
---@field products SolverItem[]
---@field ingredients SolverItem[]
---@field floor_data_map FloorDataMap
---@field line_data_map LineDataMap
---@field optional_research_inputs SolverSet
---@field platform_measured_collection boolean?

--- Returns a table containing all the data needed to run the calculations for the given factory
---@param player LuaPlayer
---@param factory Factory
---@return FactoryData
local function generate_factory_data(player, factory)
    local function refresh_effects(floor)
        for line in floor:iterator() do
            if line.class == "Floor" then refresh_effects(line)
            else
                local machine_changed = line.machine:update_mod_effects(player.force)
                local recipe_changed = line.recipe:update_effects(player.force, factory)
                if machine_changed or recipe_changed then line.machine:summarize_effects() end
            end
        end
    end
    refresh_effects(factory.top_floor)
    local quality_enabled = solver.uses_quality(factory)
    local floor_data_map, line_data_map =
        generate_floor_data(player, factory, factory.top_floor, {}, quality_enabled)
    local requirements, missing_machine_target = resolve_machine_requirements(factory, line_data_map)
    for id, requirement in pairs(requirements) do
        local data = line_data_map[id]
        if data then
            data.machine_requirement = requirement
        end
    end

    local products, ingredients = get_factory_items(factory)
    local optional_research_inputs = {}
    if #ingredients > 0 then
        local ordinary = {}
        for _, data in pairs(line_data_map) do
            for key in pairs(data.ingredients) do ordinary[key] = true end
            for _, choices in pairs(data.research_alternatives or {}) do
                for key in pairs(choices) do optional_research_inputs[key] = true end
            end
        end
        for key in pairs(ordinary) do optional_research_inputs[key] = nil end
    end
    local machine_products = {}
    if factory.adjustable_blocks then
        for item in factory:iterator({category="product"}) do
            if item.active and item.definition.type == "machines" then machine_products[structures.pack_item(item)] = true end
        end
    end
    local fixed_propulsion = false
    for id, data in pairs(line_data_map) do
        local line = OBJECT_INDEX[id]
        if data.machine_requirement and line and line.class == "Line" and line.recipe.proto.propulsion_fill then fixed_propulsion = true end
    end

    local factory_data = {
        platform_measured_collection = space_platform.measured_collection(factory) ~= nil,
        player_index = player.index,
        factory_id = factory.id,
        adjustable_blocks = factory.adjustable_blocks == true,
        machine_products = machine_products,
        missing_machine_target = missing_machine_target,
        platform_model = factory._platform_solution ~= nil,
        platform_capacity_limited = factory._platform_solution and not factory._platform_solution.preview,
        platform_preview_fixed = factory._platform_solution and factory._platform_solution.preview and fixed_propulsion,
        products = products,
        ingredients = ingredients,
        optional_research_inputs = optional_research_inputs,
        floor_data_map = floor_data_map,
        line_data_map = line_data_map,
    }  ---@type FactoryData

    return factory_data
end


---@alias SolverItemCategory "products" | "ingredients"

---@param a SimpleItem
---@param b SimpleItem
---@return boolean
local function item_comparator(a, b)
    local a_type, b_type = a.proto.type, b.proto.type
    if a_type < b_type then return false
    elseif a_type > b_type then return true
    elseif a.amount < b.amount then return false
    elseif a.amount > b.amount then return true end
    return false
end

---@param object LineObject
---@param item_category SolverItemCategory
---@param item_results SolverMap
local function update_object_items(object, item_category, item_results)
    local item_list = {}

    for _, item_result in pairs(structures.map.list(item_results)) do
        if item_result.name ~= space_platform.capacity_item then
            local item_proto = prototyper.util.find("items", item_result.name, item_result.type)  ---@as FPItemPrototype

            -- Floor items keep their temperature, since they can't be configured from there
            if object.class ~= "Floor" and item_category == "ingredients" and item_proto.base_name then
                item_proto = prototyper.util.find("items", item_proto.base_name, "fluid")  ---@as FPItemPrototype
            end

            if object.class ~= "Floor" or item_proto.type ~= "entity" or item_proto.special then
                local quality_proto = item_result.quality and prototyper.util.find("qualities", item_result.quality)
                table.insert(item_list, SimpleItem.init(object, item_proto, item_result.amount, quality_proto))
            end
        end
    end
    table.sort(item_list, item_comparator)
    object[item_category] = item_list
end

---@param line Line
---@param item_category SolverItemCategory
---@param items FormattedProduct[] | Ingredient[]
local function set_zeroed_items(line, item_category, items)
    local item_list = {}

    for _, item in pairs(items) do
        if item.name ~= space_platform.capacity_item then
            local item_proto = prototyper.util.find("items", item.name, item.type)  ---@as FPItemPrototype
            local quality_proto = item.quality and prototyper.util.find("qualities", item.quality)
            table.insert(item_list, SimpleItem.init(line, item_proto, 0, quality_proto))
        end
    end

    line[item_category] = item_list
end


-- Allocate each floor's targets locally and pass parent requirements to its subfloors
---@param floor Floor
---@param category SolverItemCategory
local function update_item_allocations(floor, category)
    local opposite_category = (category == "products") and "ingredients" or "products"
    local target_flow = {}  ---@type SolverMap
    for _, item in pairs(floor[category]) do
        structures.map.add(target_flow, item, item.required_amount or 0)
    end

    ---@param line_object LineObject
    ---@param item SimpleItem
    ---@return SolverItem
    local function flow_item(line_object, item)
        local name = (line_object.class == "Floor") and item.proto.name
            or line_object.recipe--[[@cast -nil]]:get_name_with_temperature(item.proto)
        return {type=item.proto.type, name=name, amount=item.amount, quality_proto=item.quality_proto}
    end

    local total_flow = lib.flib.shallow_copy(target_flow)
    for line_object in floor:iterator() do
        for _, item in pairs(line_object[opposite_category]) do
            structures.map.add(total_flow, flow_item(line_object, item))
        end

        if category == "products" and line_object.class == "Line" and line_object.machine.fuel then
            local fuel = line_object.machine.fuel
            ---@cast fuel.proto FPFuelPrototype
            structures.map.add(total_flow, {type=fuel.proto.type, name=fuel:get_name_with_temperature(),
                amount=fuel.amount, quality_proto=fuel.quality_proto})
        end
    end

    -- Allocate from the bottom up when several lines produce or consume the same item
    for line_object in floor:iterator(nil, floor:find_last(), "previous") do
        for _, item in pairs(line_object[category]) do
            local flow = flow_item(line_object, item)
            local key = structures.pack_item(flow)
            local supplied = math.min(total_flow[key] or 0, item.amount)
            local desired = math.min(target_flow[key] or 0, supplied)
            item.target_amount = desired
            if line_object.class == "Floor" then item.required_amount = supplied end
            structures.map.subtract(total_flow, flow, supplied)
            structures.map.subtract(target_flow, flow, desired)
        end
        if line_object.class == "Floor" then update_item_allocations(line_object, category) end
    end
end

---@param items SolverMap
---@param scale_factor number
---@return SolverMap
local function scale_item_map(items, scale_factor)
    local result = {}  ---@type SolverMap
    for key, amount in pairs(items) do
        local scaled_amount = amount * scale_factor
        if scaled_amount ~= 0 then result[key] = scaled_amount end
    end
    return result
end

---@param line_id ObjectID
---@param line_data LineData?
---@param result LineResult?
---@param scale_factor number
---@return number machine_amount
local function update_line(line_id, line_data, result, scale_factor)
    local line = OBJECT_INDEX[line_id]  ---@as Line

    local machine_amount = 0.0
    local crafts_per_second = 0.0

    local product_result = {}  ---@type SolverMap
    local ingredient_result = {}  ---@type SolverMap

    local fuel_amount = 0.0

    if line_data and result then
        -- Update the machine
        machine_amount = scale_factor * result.machine_amount
        crafts_per_second = machine_amount * line_data.crafts_per_second

        product_result = scale_item_map(line_data.products, machine_amount)
        ingredient_result = scale_item_map(line_data.ingredients, machine_amount)
        for key, amount in pairs(result.research_delta or {}) do
            structures.map.add(ingredient_result, structures.unpack_item(key), amount * scale_factor, true)
        end

        -- Update the fuel
        if line_data.fuel_item then
            fuel_amount = line_data.fuel_item.amount * machine_amount
            structures.map.subtract(ingredient_result, line_data.fuel_item, fuel_amount)
        end

        structures.map.reduce_items(product_result, ingredient_result, true)
    end

    line.machine.amount = machine_amount
    -- Workaround for recipes with 0 energy
    if line.recipe.proto.energy <= MINIMUM_ENERGY then line.machine.amount = 0 end

    line.production_ratio = crafts_per_second
    if line.machine.fuel ~= nil then line.machine.fuel.amount = fuel_amount end

    line.machine_requirement = line_data and line_data.machine_requirement
    line.is_linearly_dependent = nil
    line.is_result_invalid = nil

    if line.production_ratio == 0 then
        set_zeroed_items(line, "products", line.recipe.products)
        set_zeroed_items(line, "ingredients", line.recipe.ingredients)
    else
        update_object_items(line, "products", product_result)
        update_object_items(line, "ingredients", ingredient_result)
    end

    return line.machine.proto.virtual_source and 0 or machine_amount
end

---@param factory_data FactoryData
---@param result_map FloorResultMap
---@param floor_id ObjectID
---@param scale_factor number
---@param use_cache boolean
---@return integer machine_amount
local function update_floor(factory_data, result_map, floor_id, scale_factor, use_cache)
    local floor = OBJECT_INDEX[floor_id]  ---@as Floor
    local result = result_map[floor_id]
    local floor_machines = 0

    for line_object in floor:iterator(nil, floor:find_last(), "previous") do
        local line_result = result and result.status == "solved" and result.line_result_map[line_object.id] or nil
        if line_object.class == "Line" then
            local line_data = factory_data.line_data_map[line_object.id]
            local line_machines = update_line(line_object.id, line_data, line_result, scale_factor)
            floor_machines = floor_machines + math.ceil(line_machines - MAGIC_NUMBERS.margin_of_error)
        else  -- Floor
            local blank_result = {
                status = "solved",
                id = line_object.id,
                products = {},
                ingredients = {},
                line_result_map = {}
            }  ---@type FloorResult
            local subfloor_result = result_map[line_object.id] or blank_result
            local subfloor_scale_factor = (line_result and line_result.machine_amount or 0) * scale_factor

            local product_result = scale_item_map(subfloor_result.products, subfloor_scale_factor)
            local ingredient_result = scale_item_map(subfloor_result.ingredients, subfloor_scale_factor)

            update_object_items(line_object, "products", product_result)
            update_object_items(line_object, "ingredients", ingredient_result)

            local subfloor_machines = update_floor(factory_data, result_map, line_object.id, subfloor_scale_factor, use_cache)
            line_object.machine_amount = subfloor_machines
            floor_machines = floor_machines + subfloor_machines
        end
    end

    floor.is_linearly_dependent = nil
    if result then
        floor.gaussian_free_items = result.gaussian_free_items or floor.gaussian_free_items
        floor.linear_dependence_data = result.linear_dependence_data
        floor.solver_result_cache = use_cache and result.status == "solved" and result or nil

        if result.linear_dependence_data then
            for line_object in floor:iterator() do
                if result.linear_dependence_data.linearly_dependent_lines[line_object.id] then
                    line_object.is_linearly_dependent = true
                end
            end
        end

        if result.status == "result_invalid" then
            for line_object in floor:iterator() do
                local line_result = result.line_result_map[line_object.id]
                if line_result and line_result.is_invalid then line_object.is_result_invalid = true end
            end
        end

        floor.solver_error = result.status ~= "solved" and result.status or nil
    else
        floor.linear_dependence_data = nil
        floor.solver_result_cache = nil
        floor.solver_error = nil
    end

    return floor_machines
end

---@param factory_data FactoryData
---@param result_map FloorResultMap
---@param use_cache boolean
local function update_factory(factory_data, result_map, use_cache)
    local factory = OBJECT_INDEX[factory_data.factory_id]  ---@as Factory

    local top_floor_result = result_map[factory.top_floor.id]
    local product_result = top_floor_result and top_floor_result.products or {}
    local ingredient_result = top_floor_result and top_floor_result.ingredients or {}

    update_floor(factory_data, result_map, factory.top_floor.id, 1, use_cache)

    if factory.parent then factory.parent.needs_refresh = true end

    update_object_items(factory.top_floor, "products", product_result)
    update_object_items(factory.top_floor, "ingredients", ingredient_result)

    for category, result in pairs{product=product_result, ingredient=ingredient_result} do
        local requested_items = {}  ---@type SolverMap
        for item in factory:iterator({category=category}) do
            local key = structures.pack_item(item)
            local measured = category == "ingredient" and item.active and top_floor_result and top_floor_result.consumption_targets
            item.amount = measured and measured[key] or result[key] or 0
            if item.active then
                -- Machine targets use the calculated net production or consumption
                structures.map.add(requested_items, item, item:get_defined_amount() or item.amount)
            end
        end

        for _, item in pairs(factory.top_floor[category .. "s"]) do
            item.target_amount = math.min(item.amount, requested_items[structures.pack_item(item)] or 0)
            item.required_amount = item.target_amount
        end
    end

    update_item_allocations(factory.top_floor, "products")
    update_item_allocations(factory.top_floor, "ingredients")
end


-- Asteroid targets require a complete provenance chain even at normal quality.
function solver.has_collection(factory)
    local function scan(floor)
        for line in floor:iterator() do
            if line.class == "Floor" then
                if scan(line) then return true end
            elseif line.active and (line.recipe.proto.asteroid_collection or line.recipe.proto.asteroid_stage) then return true end
        end
        return false
    end
    return scan(factory.top_floor)
end

-- ** TOP LEVEL **
function solver.uses_quality(factory)
    for product in factory:iterator() do
        if product.active and product.quality_proto and product.quality_proto.name ~= "normal" then return true end
    end
    local function floor_uses_quality(floor)
        if factory.adjustable_blocks and floor:is_suspended() then return false end
        for line in floor:iterator() do
            if not factory.adjustable_blocks or line.class == "Floor" or not line:get_blocker() then
                if line.class == "Floor" then
                    if floor_uses_quality(line) then return true end
                elseif (line.machine.ammo_quality and line.machine.ammo_quality ~= "normal")
                    or (line.recipe.quality_proto and line.recipe.quality_proto.name ~= "normal")
                    or next(line.recipe.research_packs or {})
                    or (line.machine.fuel and line.machine.fuel.quality_proto and line.machine.fuel.quality_proto.name ~= "normal")
                    or (line.total_effects and line.total_effects.quality ~= 0) then return true end
                if line.class == "Line" and line.recipe.proto.has_quality_rules then
                    local native = not line.recipe.proto.custom and prototypes.recipe[line.recipe.proto.name]
                    if native then
                        for index,item in pairs(native.products) do
                            if item.type == "item" and native.get_product_quality(index,"normal").name ~= "normal" then return true end
                        end
                        for index,item in pairs(native.ingredients) do
                            if item.type == "item" and native.get_ingredient_quality(index,"normal").name ~= "normal" then return true end
                        end
                    else
                        for _,product in pairs(line.recipe.proto.raw_products or {}) do
                            if product.type == "item" and quality.custom_base(product,prototypes.quality.normal).name ~= "normal" then return true end
                        end
                    end
                end
            end
        end
        return false
    end
    return floor_uses_quality(factory.top_floor)
end

local function prune_spatial_lines(floor_data, line_data_map)
    -- A transformation whose spatial inputs have no source must remain at zero.
    -- Remove these variables before solving, including unused collector materials.
    -- This avoids artificial zero-only rows in the matrix without importing space resources.
    for _, id in ipairs(floor_data.line_ids) do
        local line = OBJECT_INDEX[id]
        if line and line.class == "Line" then line.missing_spatial_source = nil end
    end
    if floor_data.level > 1 then return end
    local available, pending = {}, true
    while pending do
        pending = false
        for _, id in ipairs(floor_data.line_ids) do
            local data, reachable = line_data_map[id], true
            for key in pairs(data and data.ingredients or {}) do
                if key:sub(1, 20) == "entity/custom-space-" and not available[key] then reachable = false end
            end
            if data and reachable then
                for key in pairs(data.products) do
                    if key:sub(1, 20) == "entity/custom-space-" and not available[key] then
                        available[key], pending = true, true
                    end
                end
            end
        end
    end
    for index = #floor_data.line_ids, 1, -1 do
        local id = floor_data.line_ids[index]
        for key in pairs(line_data_map[id] and line_data_map[id].ingredients or {}) do
            if key:sub(1, 20) == "entity/custom-space-" and not available[key] then
                table.remove(floor_data.line_ids, index)
                local line = OBJECT_INDEX[id]
                if line and line.class == "Line" and not line.recipe.proto.shared_collection then
                    line.missing_spatial_source = true
                end
                break
            end
        end
    end


end

--- Updates the whole factory from top to bottom.
---@param player LuaPlayer
---@param factory Factory
---@param flush_cache boolean?
local function update_once(player, factory, flush_cache)
    -- Cancel any pending update as it'll be running right now
    if factory.tick_of_solver_update then
        flush_cache = true
        lib.nth_tick.cancel(factory.tick_of_solver_update)
        factory.tick_of_solver_update = nil
    end

    factory.search_index = nil

    local uses_quality = solver.uses_quality(factory)
    local has_collection = solver.has_collection(factory)
    local floor = lib.context.get(player, "Floor")
    local use_cache = not (factory.adjustable_blocks or uses_quality or has_collection or factory._platform_solution)
    for target in factory:iterator({active=true}) do
        if target.definition.type == "machines" then
            use_cache = false
            break
        end
    end
    if flush_cache or not use_cache
        or not floor or floor:get_factory() ~= factory then
        factory:clear_solver_cache()
    else
        floor:clear_solver_cache("top")
    end

    local factory_data = generate_factory_data(player, factory)
    local result_map = {}  ---@type FloorResultMap
    local quality_problem = factory.adjustable_blocks and factory_data.missing_machine_target and "flow_target_unsatisfied" or nil
    if not factory.adjustable_blocks and next(factory.simplex_flow_constraints or {}) and factory.top_floor.solver ~= "simplex" then
        quality_problem = "flow_requires_simplex"
    end
    if uses_quality then
        local function inspect(floor)
            if not factory.adjustable_blocks and floor.solver ~= "simplex" then quality_problem = "quality_requires_simplex" end
            for line in floor:iterator() do
                if factory.adjustable_blocks and line.class == "Line" and not factory_data.line_data_map[line.id] then
                    -- Unavailable recipes do not participate in the shared problem.
                elseif line.class == "Floor" then inspect(line)
                elseif not line.recipe.proto.can_set_quality
                    and line.recipe.quality_proto.name ~= "normal" then
                    quality_problem = "quality_recipe_unsupported"
                elseif line.recipe.proto.custom and line.total_effects.quality ~= 0
                    and line.recipe.proto.quality_kind ~= "mining" then
                    quality_problem = "quality_synthetic_unsupported"
                elseif not factory.quality_future_mode and (not player.force.is_quality_unlocked(
                    line.recipe.quality_proto.name) or (line.machine.ammo_quality and not player.force.is_quality_unlocked(line.machine.ammo_quality)) or (line.machine.fuel and line.machine.fuel.quality_proto
                    and not player.force.is_quality_unlocked(line.machine.fuel.quality_proto.name))) then
                    quality_problem = "quality_locked"
                end
                if line.class == "Line" and not factory.quality_future_mode
                        and (not factory.adjustable_blocks or factory_data.line_data_map[line.id]) then
                    for _, preference in pairs(line.recipe.research_packs or {}) do
                        if not player.force.is_quality_unlocked(preference.quality) then quality_problem = "quality_locked" end
                    end
                end
            end
        end
        inspect(factory.top_floor)
    end

    ---@param floor_id ObjectID
    local function solve_floor(floor_id)
        -- Recurse the floor tree from the leaves to the top floor (root)
        local floor_data = factory_data.floor_data_map[floor_id]
        if not floor_data then return end
        if quality_problem then
            result_map[floor_id] = {id=floor_id, status=quality_problem,
                products={}, ingredients={}, line_result_map={}}
            for _, line_id in pairs(floor_data.line_ids) do
                if factory_data.floor_data_map[line_id] then solve_floor(line_id) end
            end
            return
        end
        for _, line_object_id in pairs(floor_data.line_ids) do
            if factory_data.floor_data_map[line_object_id] then
                solve_floor(line_object_id)
            end
        end

        for _, id in ipairs(floor_data.line_ids) do
            if factory_data.floor_data_map[id] and not factory_data.line_data_map[id] then
                local child = result_map[id]
                result_map[floor_id] = {id=floor_id, status=child and child.status or "spatial_target_unsatisfied",
                    products={}, ingredients={}, line_result_map={}}
                return
            end
        end
        prune_spatial_lines(floor_data, factory_data.line_data_map)
        local result = floor_data.result_cache
        if not result then
            if floor_data.solver_choice == "sequential" then
                result = sequential_engine.solve_floor(factory_data, floor_id)
            elseif floor_data.solver_choice == "simplex" then
                result = simplex_engine.solve_floor(factory_data, floor_id)
            elseif floor_data.solver_choice == "gaussian" then
                result = gaussian_engine.solve_floor(factory_data, floor_id)
            end
        end

        if result then
            result_map[floor_id] = result
            if floor_data.level > 1 then  -- no need to do this for the top floor
                generate_line_data_from_result(factory_data, floor_id, result)
            end
        end
    end

    if factory.adjustable_blocks and not quality_problem then
        result_map = simplex_engine.solve_plan(factory_data, factory.top_floor.id)
    else
        solve_floor(factory.top_floor.id)
    end
    update_factory(factory_data, result_map, use_cache)
    if (factory.adjustable_blocks or uses_quality or has_collection or next(factory.simplex_flow_constraints or {}))
            and not factory.top_floor.solver_error then
        for product in factory:iterator() do
            local target = product:get_defined_amount()
            if product.active and target and product.amount < target - math.abs(target) * MAGIC_NUMBERS.margin_of_error
                    and (product.category == "product" or not factory_data.optional_research_inputs[structures.pack_item(product)]) then
                factory.top_floor.solver_error = (next(factory.simplex_flow_constraints or {})
                    or factory.adjustable_blocks and not uses_quality)
                    and "flow_target_unsatisfied" or has_collection and "spatial_target_unsatisfied" or "quality_target_unsatisfied"
                break
            end
        end
    end
end


-- Retain rules referenced by any recipe in the block, including disabled recipes.
-- Rebuild produced qualities from the force so a previously solved rate is unnecessary.
local function clean_block_flows(player, factory)
    local requires_common = false
    local function visit(floor, collect)
        local policies = floor.level > 1 and floor.simplex_flow_constraints or nil
        local referenced = (collect or policies and next(policies)) and {} or nil
        local function add(items, recipe)
            for _, item in pairs(items) do
                local name = recipe and recipe:get_name_with_temperature(item) or item.name
                referenced[structures.pack_item{type=item.type, name=name, quality=item.quality}] = true
            end
        end
        for line in floor:iterator() do
            if line.class == "Floor" then
                local child = visit(line, referenced ~= nil)
                if referenced and child then
                    for key in pairs(child) do referenced[key] = true end
                end
            else
                if floor.level > 1 and line.active then
                    for _, preference in pairs(line.recipe.research_packs or {}) do
                        if next(preference.accepted or {}) then requires_common = true; break end
                    end
                end
                if referenced then
                    local products, ingredients = quality.build(
                        line.recipe, player.force, line.total_effects, factory.quality_future_mode)
                    add(products)
                    add(ingredients, line.recipe)
                    for name, preference in pairs(line.recipe.research_packs or {}) do
                        for accepted in pairs(preference.accepted or {}) do
                            local key = structures.pack_item{type="item", name=name, quality=accepted}
                            referenced[key] = true
                        end
                    end
                    local fuel = line.machine.fuel
                    local burner = line.machine.proto.burner
                    if fuel and burner then
                        local quality_name = fuel.quality_proto and fuel.quality_proto.name
                        referenced[structures.pack_item{type=fuel.proto.type, name=fuel:get_name_with_temperature(),
                            quality=quality_name}] = true
                        if fuel.proto.burnt_result then
                            referenced[structures.pack_item{type="item", name=fuel.proto.burnt_result, quality=quality_name}] = true
                        end
                        local spent = burner.produces_spent_fluid and (burner.spent_fluid or fuel.proto.spent_fluid)
                        if spent then
                            referenced[structures.pack_item{type="fluid",
                                name=lib.temperature.name_with(spent.name, spent.temperature)}] = true
                        end
                    end
                end
            end
        end
        if policies and referenced then
            for key, policy in pairs(policies) do
                if not referenced[key] then
                    policies[key] = nil
                elseif policy ~= "balance" or floor.solver ~= "simplex" then
                    -- A closed boundary is already enforceable in an independent Simplex block.
                    requires_common = true
                end
            end
        end
        return referenced
    end
    visit(factory.top_floor, false)
    return requires_common
end

local function reduce_cruise_speed(player, factory, state)
    local floor = factory.top_floor
    local imports = {}
    for _, item in pairs(floor.ingredients) do imports[structures.pack_item(item)] = item.amount end

    local function meets_targets(speed)
        state.speed = speed
        update_once(player, factory, true)
        if floor.solver_error then return false end
        for _, item in pairs(floor.ingredients) do
            local initial = imports[structures.pack_item(item)] or 0
            if item.amount > initial + math.max(1, initial) * 1e-6 then return false end
        end
        return true
    end

    -- Within the cruise regime, look for the lower feasible boundary of this solution.
    local low, high = space_platform.cruise_threshold, state.speed
    if meets_targets(low) then return end
    while high - low > 0.01 do
        local middle = (low + high) / 2
        if meets_targets(middle) then high = middle else low = middle end
    end
    if state.speed ~= high then
        state.speed = high
        update_once(player, factory, true)
    end
end

-- Iterate the physical coefficients around the existing linear flow solver.
-- Preview passes measure full target demand; the final pass enforces one platform's arrivals.
function solver.update(player, factory, flush_cache)
    factory = factory or lib.context.get(player, "Factory")
    if not factory or not factory.valid then return end
    factory:migrate_asteroids(player)
    if factory.top_floor.solver == "simplex" then
        local supports_blocks = factory:supports_block_flows()
        local common = supports_blocks and clean_block_flows(player, factory)
        if (factory.adjustable_blocks == true) ~= common then factory:set_adjustable_blocks(common) end
    elseif factory.adjustable_blocks and (factory.space_context or factory:has_spatial_recipes()) then
        factory:set_adjustable_blocks(false)
    end
    local sources = {}
    local function scan(floor)
        for line in floor:iterator() do
            if line.class == "Floor" then scan(line)
            elseif line.active and line.recipe.proto.space_origin then sources[#sources+1] = line end
        end
    end
    scan(factory.top_floor)
    if #sources == 0 or not space_platform.model(factory) then
        factory._platform_solution = nil
        return update_once(player, factory, flush_cache)
    end
    factory.top_floor:set_solver("simplex", true)
    local geometry = space_platform.parameters(factory)
    local moving = false
    for _, source in ipairs(sources) do if source.recipe.proto.space_origin.kind == "route" then moving = true end end
    local state = {preview=true, width=geometry.width, length=geometry.length,
        speed=(not moving or geometry.free_axis == "speed") and 0 or geometry.speed}
    factory._platform_solution = state
    local converged = false
    for iteration=1,64 do
        update_once(player, factory, true)
        local fixed_thrust = 0
        local function thrust(floor)
            for line in floor:iterator() do
                if line.class == "Floor" then thrust(line)
                elseif line.recipe.proto.propulsion_fill and line.machine_requirement then
                    for _, item in pairs(line.products) do
                        if item.proto.name == "custom-thrust" then fixed_thrust = fixed_thrust + item.amount end
                    end
                end
            end
        end
        thrust(factory.top_floor)
        state.fixed_propulsion = fixed_thrust > 0
        local next_speed = state.speed
        if moving and fixed_thrust > 0 then
            next_speed = space_platform.speed(fixed_thrust, {mass=geometry.mass, width=state.width, length=state.length})
        end
        local next_width, next_length = state.width, state.length
        local possible = true
        for _, source in ipairs(sources) do
            local environment = asteroid_chain.environment(source.recipe.proto.space_origin)
            local required = {}
            for _, item in pairs(source.products) do
                if item.proto.spatial then required[item.proto.name] = item.amount end
            end
            local g = {width=state.width, length=state.length, mass=geometry.mass, speed=next_speed}
            local axis = geometry.free_axis
            if environment.kind == "orbit" and axis == "speed" then axis = "fixed" end
            if axis ~= "fixed" and not (axis == "speed" and fixed_thrust > 0) then
                local value = space_platform.required(environment, g, required, axis)
                if not value then possible = false; break end
                if axis == "speed" then next_speed = math.max(next_speed == state.speed and 0 or next_speed, value)
                elseif axis == "width" then next_width = math.max(1, value)
                elseif axis == "length" then next_length = math.max(1, value) end
            end
        end
        if not possible then break end
        local change = math.max(math.abs(next_speed-state.speed)/math.max(1,next_speed),
            math.abs(next_width-state.width)/math.max(1,next_width), math.abs(next_length-state.length)/math.max(1,next_length))
        if fixed_thrust == 0 and geometry.free_axis == "speed" and change >= 1e-7 then
            next_speed = (next_speed + state.speed) / 2
        end
        if geometry.free_axis ~= "speed" and math.abs(next_width-state.width)<=1 and math.abs(next_length-state.length)<=1 then
            next_width, next_length = math.max(next_width,state.width), math.max(next_length,state.length)
            if math.abs(next_speed-state.speed)<1e-7 then change=0 end
        end
        state.speed, state.width, state.length = next_speed, next_width, next_length
        if change < 1e-7 then converged = true; break end
    end
    state.preview = false
    update_once(player, factory, true)
    if converged and moving and #sources == 1 and geometry.free_axis == "speed" and not state.fixed_propulsion
            and state.speed > space_platform.cruise_threshold and not factory.top_floor.solver_error then
        reduce_cruise_speed(player, factory, state)
    end
    if not converged then factory.top_floor.solver_error = "platform_no_equilibrium"
    elseif factory.top_floor.solver_error == "spatial_target_unsatisfied"
        and (state.fixed_propulsion or geometry.free_axis == "fixed") then
        factory.top_floor.solver_error = "platform_capacity"
    end
end

-- ** EVENTS **
local listeners = {}  ---@type ListenerDefinitions

listeners.global = {
    update_solver = function(metadata)
        ---@cast metadata UpdateSolverMetadata
        local player = game.get_player(metadata.player_index)  ---@as LuaPlayer
        local factory = OBJECT_INDEX[metadata.factory_id]
        solver.update(player, factory, true)

        -- Scheduled updates run without user interaction, so the interface needs a refresh
        if lib.context.get(player, "Factory") == factory then
            local compact_view = lib.globals.ui_state(player).compact_view
            lib.gui.run_refresh(player, (compact_view) and "compact_factory" or "production")
        end
    end
}

return { listeners }
