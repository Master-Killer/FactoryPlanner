local profiles = require("backend.handlers.asteroid_profiles")
local chain = {}
local harmless = {["create-explosion"]=true, ["create-particle"]=true, ["create-smoke"]=true,
    ["create-trivial-smoke"]=true, ["play-sound"]=true, ["camera-effect"]=true, ["damage"]=true,
    ["destroy-decoratives"]=true, ["create-decorative"]=true}

function chain.name(kind, name)
    return "custom-space-" .. kind .. "-" .. name
end

local function list(value)
    if not value then return {} end
    return value.type and {value} or value
end

-- Keep only immediate children; floating chunks and inventory items are distinct flows.
function chain.children(proto, catalog)
    local result = {}
    for _, effect in pairs(list(proto.dying_trigger_effect)) do
        local kind, name
        if effect.type == "create-asteroid-chunk" then
            kind, name = "chunk", effect.asteroid_name
        elseif effect.type == "create-entity" then
            local child = catalog.entity[effect.entity_name]
            if child and child.type == "asteroid" then kind, name = "asteroid", child.name
            elseif not child or (child.type ~= "explosion" and child.type ~= "corpse"
                and child.type ~= "particle-source" and child.type ~= "smoke-with-trigger") then return nil end
        elseif not harmless[effect.type] then return nil end
        if kind then
            if (effect.repeat_count_deviation or 0) ~= 0 or effect.trigger_created_entity
                or effect.only_when_visible or effect.protected or effect.check_buildability
                or effect.tile_collision_mask and next(effect.tile_collision_mask.layers or {}) then return nil end
            local key = chain.name(kind, name)
            result[key] = (result[key] or 0) + (effect.probability or 1)
                * (effect.repeat_count or 1) * (effect.offsets and #effect.offsets or 1)
        end
    end
    return next(result) and result or nil
end

-- Only direct, instantaneous hits are modelled. Area/projectile/beam attacks need their own model.
function chain.direct_damage(ammo)
    local result = {}
    for _, action in pairs(list(ammo.action)) do
        if action.type ~= "direct" or (action.repeat_count or 1) ~= 1 or (action.probability or 1) ~= 1 then return nil end
        for _, delivery in pairs(list(action.action_delivery)) do
            if delivery.type ~= "instant" then return nil end
            for _, effect in pairs(list(delivery.target_effects)) do
                if effect.type == "damage" then
                    if (effect.probability or 1) ~= 1 or (effect.repeat_count or 1) ~= 1
                        or (effect.repeat_count_deviation or 0) ~= 0
                        or (effect.lower_damage_modifier or 1) ~= 1 or (effect.upper_damage_modifier or 1) ~= 1 then return nil end
                    result[#result+1] = effect.damage
                elseif effect.type ~= "create-entity" and effect.type ~= "create-explosion" and effect.type ~= "activate-impact" then return nil end
            end
        end
    end
    return #result > 0 and result or nil
end

function chain.weapons(catalog)
    local result = {}
    for _, turret in pairs(catalog.get_entity_filtered{{filter="type", type="ammo-turret"}}) do
        local attack = turret.attack_parameters
        if not turret.hidden and attack and attack.type == "projectile" and attack.cooldown > 0 then
            for _, item in pairs(catalog.get_item_filtered{{filter="type", type="ammo"}}) do
                local ammo = item.get_ammo_type("turret")
                local category = item.ammo_category and item.ammo_category.name
                local compatible = false
                for _, name in pairs(attack.ammo_categories or {}) do if name == category then compatible = true end end
                local damage = compatible and chain.direct_damage(ammo)
                if damage and not item.hidden and (attack.ammo_consumption_modifier or 1) > 0 then
                    result[#result+1] = {turret=turret.name, ammo=item.name, category=category,
                        damage=damage, cooldown=attack.cooldown * (ammo.cooldown_modifier or 1), magazine_size=item.magazine_size,
                        consumption=attack.ammo_consumption_modifier or 1, modifier=attack.damage_modifier or 1}
                end
            end
        end
    end
    table.sort(result, function(a,b) return a.turret..a.ammo < b.turret..b.ammo end)
    return result
end

function chain.effective_damage(amount, resistance)
    local decrease = resistance and resistance.decrease or 0
    local percent = resistance and resistance.percent or 0
    local reduced = amount - decrease
    if reduced < 1 then
        reduced = amount > 1 and 1 / (decrease - amount + 2) or amount / (decrease + 1)
    end
    return math.max(0, reduced * (1 - percent))
end

function chain.shots(asteroid, weapon, force, quality)
    local modifier = weapon.modifier * quality.default_multiplier
        * (1 + force.get_ammo_damage_modifier(weapon.category))
        * (1 + force.get_turret_attack_modifier(weapon.turret))
    local damage = 0
    for _, hit in ipairs(weapon.damage) do
        damage = damage + chain.effective_damage(hit.amount * modifier, asteroid.resistances[hit.type])
    end
    if damage <= 0 then return nil end
    return math.ceil(asteroid.get_max_health() / damage - 1e-7)
end

function chain.collector_cycle(proto, quality)
    local geometry = prototypes.mod_data["fp-collector-geometry"].get(proto.name)
    local radius = geometry.radius + quality.asteroid_collector_collection_radius_bonus
    local offset = proto.collection_box_offset
    local distance, samples = 0, 0
    -- Area quadrature over the forward capture zone; no player-supplied throughput or utilization.
    for i=1,24 do
        for j=1,24 do
            local x = -radius + (i - 0.5) * 2 * radius / 24
            local y = offset - radius + (j - 0.5) * 2 * radius / 24
            if y >= proto.deposit_radius then
                distance, samples = distance + math.sqrt(x*x + y*y), samples + 1
            end
        end
    end
    local arms = proto.arm_count_base + proto.arm_count_quality_scaling * quality.level
    local speed = proto.arm_speed_base * (1 + proto.arm_speed_quality_scaling * quality.level) * 60
    return 2 * math.max(distance / math.max(samples, 1) - proto.deposit_radius, 1) / speed / arms
end

-- Reachable transformations depend on the selected orbit/route, not the recipe picker.
function chain.available(context)
    local environment = chain.environment(context)
    if not environment then return nil end
    local available = {}
    local function visit(name)
        if available[name] then return end
        available[name] = true
        local asteroid = name:match("^custom%-space%-asteroid%-(.+)$")
        if asteroid then
            for child in pairs(chain.children(prototypes.entity[asteroid], prototypes) or {}) do visit(child) end
        end
    end
    for _, product in ipairs(environment.products) do visit(product.name) end
    return available
end

function chain.recipe_available(recipe, context)
    local available = chain.available(context)
    if not available then return false end
    if recipe.asteroid_stage == "defence" then return available[chain.name("asteroid", recipe.asteroid_target)] == true end
    if recipe.asteroid_stage == "collection" then return available[recipe.ingredients[1].name] == true end
    return true
end

function chain.environments(catalog)
    local result = {}
    local function build(kind, proto)
        local weights = {}
        local function include(definitions, factor, route)
            for _, definition in pairs(definitions or {}) do
                local weight = factor * (route and profiles.integrate(definition.spawn_points) or definition.probability)
                if weight > 0 then
                    local name = chain.name(definition.type == "asteroid-chunk" and "chunk" or "asteroid", definition.asteroid)
                    weights[name] = (weights[name] or 0) + weight
                end
            end
        end
        include(proto.asteroid_spawn_definitions, 1, kind == "route")
        if kind == "route" then
            include(proto.from.asteroid_spawn_definitions, profiles.influence_area(proto.from.asteroid_spawn_influence), false)
            include(proto.to.asteroid_spawn_definitions, profiles.influence_area(proto.to.asteroid_spawn_influence), false)
        end
        local total = 0
        for _, weight in pairs(weights) do total = total + weight end
        if total == 0 then return end
        local products = {}
        for name, weight in pairs(weights) do products[#products+1] = {type="entity", name=name, amount=weight/total} end
        table.sort(products, function(a,b) return a.name < b.name end)
        result[#result+1] = {kind=kind, name=proto.name, products=products}
    end
    for _, proto in pairs(catalog.space_location) do if not proto.hidden then build("orbit", proto) end end
    for _, proto in pairs(catalog.space_connection) do if not proto.hidden then build("route", proto) end end
    table.sort(result, function(a,b) return a.kind..a.name < b.kind..b.name end)
    return result
end

function chain.environment(context)
    if not context then return nil end
    for _, entry in ipairs(storage.asteroid_environments or {}) do
        if entry.kind == context.kind and entry.name == context.name then return entry end
    end
end

-- Resolve force-dependent ammunition and the factory's common environment before all solvers.
function chain.resolve(line, factory, force)
    local recipe = line.recipe.proto
    if recipe.asteroid_stage == "arrivals" then
        local environment = chain.environment(factory.space_context)
        return environment and environment.products or {}, {}, 1
    elseif recipe.asteroid_stage == "defence" then
        local shots = chain.shots(prototypes.entity[recipe.asteroid_target], recipe.asteroid_weapon,
            force, prototypes.quality[line.machine.ammo_quality or "normal"] or prototypes.quality.normal)
        local speed_bonus = 1 + force.get_gun_speed_modifier(recipe.asteroid_weapon.category)
        line.ineffective_weapon = not shots or speed_bonus <= 0
        if line.ineffective_weapon then return {}, {}, 1 end
        local ingredients = {{type="entity", name=chain.name("asteroid", recipe.asteroid_target), amount=1},
            {type="item", name=recipe.asteroid_weapon.ammo, quality=line.machine.ammo_quality or "normal",
                amount=shots * recipe.asteroid_weapon.consumption / recipe.asteroid_weapon.magazine_size}}
        return recipe.products, ingredients, shots * recipe.asteroid_weapon.cooldown / 60 / speed_bonus
    elseif recipe.asteroid_stage == "collection" then
        local proto = prototypes.entity[line.machine.proto.name]
        local cycle = chain.collector_cycle(proto, prototypes.quality[line.machine.quality_proto.name])
        return recipe.products, recipe.ingredients, cycle
    end
end

return chain
