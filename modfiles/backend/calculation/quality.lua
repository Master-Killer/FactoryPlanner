local structures = require("backend.calculation.structures")
local generator_util = require("backend.handlers.generator_util")

local quality = {}

function quality.science_capacity(pack, quality_proto)
    return pack.get_durability(quality_proto) or pack.science_capacity * quality_proto.science_capacity_multiplier
end

local function quality_name(value)
    return type(value) == "string" and value or value and value.name
end

local function bound_quality(proto, product)
    local minimum = prototypes.quality[quality_name(product.quality_min) or ""]
    local maximum = prototypes.quality[quality_name(product.quality_max) or ""]
    if minimum and proto.level < minimum.level then return minimum end
    if maximum and proto.level > maximum.level then return maximum end
    return proto
end

function quality.custom_base(product, configured)
    local base = configured
    local change = product.quality_change or 0
    if product.quality_min and quality_name(product.quality_min) == quality_name(product.quality_max) then change = 0 end
    for _ = 1, math.abs(change) do
        base = (change > 0 and base.next or change < 0 and base.previous) or base
    end
    return bound_quality(base, product)
end

-- Resolve a recipe's complete coefficients before cancelling equal input/output flows.
-- Native product rules apply to the base quality before rolling, then bound each result.
function quality.build(recipe, force, effects, future_mode)
    local native = not recipe.proto.custom and prototypes.recipe[recipe.proto.name] or nil
    local configured = prototypes.quality[recipe.quality_proto.name]
    local productivity = math.max(0, effects.productivity / MAGIC_NUMBERS.effect_precision)
    local effect = effects.quality / MAGIC_NUMBERS.effect_precision
    local roll_force = force
    if future_mode then roll_force = nil end
    local products, ingredients = {}, {}
    local product_map = {}

    local function add_product(item)
        local key = structures.pack_item(item)
        local existing = product_map[key]
        if existing then existing.amount = existing.amount + item.amount
        elseif item.amount > 0 then
            product_map[key] = item
            products[#products + 1] = item
        end
    end

    local source_products = native and native.products or recipe.proto.raw_products or recipe.proto.products
    for index, product in ipairs(source_products) do
        local formatted = not native and recipe.proto.raw_products and generator_util.format_product(product) or product
        local amount = native and native.get_product_amount(index, productivity)
            or solver.util.determine_prodded_amount(formatted, effects)
        local name = formatted.name
        local temperature = formatted.temperature
        if native and product.type == "fluid" then
            temperature = temperature or prototypes.fluid[name].default_temperature
            name = lib.temperature.name_with(name, temperature)
        end
        if product.type ~= "item" then
            add_product{type=product.type, name=name, amount=amount,
                proddable_amount=0, temperature=temperature,
                base_name=(native and product.type == "fluid") and product.name or formatted.base_name}
        else
            local base = native and native.get_product_quality(index, configured) or quality.custom_base(product, configured)
            local rolls = product.affected_by_quality == false and {[base.name]=1}
                or base.get_roll_chances(effect, roll_force)
            for rolled_name, chance in pairs(rolls) do
                local resolved = bound_quality(prototypes.quality[rolled_name], product)
                add_product{type="item", name=name, amount=amount * chance,
                    proddable_amount=0, quality=resolved.name}
            end
        end
    end

    local source_ingredients = native and native.ingredients or recipe.proto.ingredients
    for index, ingredient in ipairs(source_ingredients) do
        local item = lib.flib.shallow_copy(ingredient)
        if item.type == "item" then
            item.quality = (native and native.get_ingredient_quality(index, configured) or configured).name
            if recipe.proto.quality_kind == "research" then
                local preference = recipe.research_packs and recipe.research_packs[item.name]
                local base = preference and prototypes.quality[preference.quality] or configured
                local pack = prototypes.item[item.name]
                item.quality = base.name
                item.amount = item.amount * quality.science_capacity(pack, prototypes.quality.normal)
                    / quality.science_capacity(pack, base)
            end
        end
        ingredients[#ingredients + 1] = item
    end
    return products, ingredients
end

return quality
