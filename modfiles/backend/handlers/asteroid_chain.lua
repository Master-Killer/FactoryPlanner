local profiles = require("backend.handlers.asteroid_profiles")
local platform = require("backend.handlers.space_platform")
local generator_util = require("backend.handlers.generator_util")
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

function chain.environments(catalog)
    local result = {}
    local function build(kind, proto)
        local weights, route_weights, endpoint_weights = {}, {}, {}
        local function include(definitions, factor, route)
            for _, definition in pairs(definitions or {}) do
                local weight = factor * (route and profiles.integrate(definition.spawn_points) or definition.probability)
                if weight > 0 then
                    local name = chain.name(definition.type == "asteroid-chunk" and "chunk" or "asteroid", definition.asteroid)
                    weights[name] = (weights[name] or 0) + weight
                    local component = route and route_weights or endpoint_weights
                    component[name] = (component[name] or 0) + weight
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
        result[#result+1] = {kind=kind, name=proto.name, products=products, weights=weights,
            route_weights=route_weights, endpoint_weights=endpoint_weights}
    end
    for _, proto in pairs(catalog.space_location) do if not proto.hidden then build("orbit", proto) end end
    for _, proto in pairs(catalog.space_connection) do if not proto.hidden then build("route", proto) end end
    table.sort(result, function(a,b) return a.kind..a.name < b.kind..b.name end)
    return result
end

-- Project immediate arrivals only as far as the size selected in the picker.
-- The returned transformations are inserted as real production rows, not hidden yields.
function chain.project(environment, size)
    local products, targets, seen = {}, {}, {}
    local function visit(name, amount)
        local chunk = name:match("^custom%-space%-chunk%-(.+)$")
        local asteroid = name:match("^custom%-space%-asteroid%-(.+)$")
        local matches = chunk and size == "chunks" or asteroid and asteroid:match("^(%w+)%-") == size
        if matches then
            products[name] = (products[name] or 0) + amount
        elseif asteroid then
            local children = chain.children(prototypes.entity[asteroid], prototypes)
            if children then
                local relevant = false
                for child, count in pairs(children) do relevant = visit(child, amount * count) or relevant end
                if relevant and not seen[asteroid] then targets[#targets+1] = asteroid; seen[asteroid] = true end
                return relevant
            end
        end
        return matches or false
    end
    for _, product in ipairs(environment.products) do visit(product.name, product.amount) end
    local list = {}
    for name, amount in pairs(products) do list[#list+1] = {type="entity", name=name, amount=amount} end
    table.sort(list, function(a,b) return a.name < b.name end)
    return list, targets
end

function chain.environment(context)
    if not context then return nil end
    for _, entry in ipairs(storage.asteroid_environments or {}) do
        if entry.kind == context.kind and entry.name == context.name then return entry end
    end
end

function chain.collection_profile(factory)
    local inputs, defenses, origins = {}, {}, {}
    local function scan(floor)
        for line in floor:iterator() do
            if line.class == "Floor" then scan(line)
            elseif line.active then
                if line.recipe.proto.asteroid_target then defenses[line.recipe.proto.asteroid_target] = true end
                if line.recipe.proto.space_origin then origins[#origins+1] = line.recipe.proto.space_origin end
            end
        end
    end
    scan(factory.top_floor)
    local geometry = platform.parameters(factory)
    local state = factory._platform_solution or {}
    geometry.width, geometry.length = state.width or geometry.width, state.length or geometry.length
    local speed = state.speed or 0
    local total_rate, incident = 0, 0
    local function visit(name, rate)
        local chunk = name:match("^custom%-space%-chunk%-(.+)$")
        local asteroid = name:match("^custom%-space%-asteroid%-(.+)$")
        if chunk then inputs[chunk] = (inputs[chunk] or 0) + rate
        elseif asteroid and defenses[asteroid] then
            for child, amount in pairs(chain.children(prototypes.entity[asteroid], prototypes) or {}) do visit(child, rate * amount) end
        end
    end
    for _, origin in ipairs(origins) do
        local environment = chain.environment(origin)
        if environment then
            for name, rate in pairs(platform.rates(environment, geometry, origin.kind == "orbit" and 0 or speed)) do visit(name, rate) end
            local offsets = prototypes.utility_constants.asteroid_spawning_offset
            local width = geometry.width + offsets.right_bottom.x - offsets.left_top.x
            local length = geometry.length + offsets.right_bottom.y - offsets.left_top.y
            incident = math.max(incident, (origin.kind == "orbit" or speed < 12) and 2*(width+length) or width)
        end
    end
    local measured = platform.measured_collection(factory)
    if measured then
        for name, rate in pairs(inputs) do
            local material = name:match("^(.*)%-asteroid%-chunk$")
            local cap = measured[material]
            if cap then inputs[name] = math.min(rate, cap) end
        end
    end
    for _, rate in pairs(inputs) do total_rate = total_rate + rate end
    if total_rate <= 0 then
        if measured then return {}, {}, 0, incident, 0 end
        return nil
    end
    local products, ingredients = {}, {}
    for name, rate in pairs(inputs) do
        if rate > 0 then
            ingredients[#ingredients+1] = {type="entity", name=chain.name("chunk", name), amount=rate/total_rate}
            for _, product in pairs(prototypes.asteroid_chunk[name].mineable_properties.products or {}) do
                local formatted = generator_util.format_product(product)
                products[#products+1] = {type=product.type, name=product.name, amount=formatted.amount*rate/total_rate,
                    affected_by_quality=false, quality_min="normal", quality_max="normal"}
            end
        end
    end
    return products, ingredients, total_rate, incident, measured and total_rate
end

-- Resolve native arrival rates and the physical characteristics required by each source.
function chain.resolve(line, factory, force)
    local recipe = line.recipe.proto
    if recipe.platform_model then
        local geometry, state = platform.parameters(factory), factory._platform_solution or {}
        local speed, width, length = state.speed or 0, state.width or geometry.width, state.length or geometry.length
        geometry.width, geometry.length = width, length
        local ingredients = {{type="entity", name="custom-thrust", amount=platform.thrust(speed, geometry) or 0}}
        local measured = platform.measured_collection(factory)
        local ammo = measured and measured["firearm-magazine"]
        if ammo and ammo > 0 then ingredients[#ingredients+1] = {type="item", name="firearm-magazine", amount=ammo} end
        return {{type="entity", name="custom-platform-speed", amount=speed},
            {type="entity", name="custom-platform-width", amount=width},
            {type="entity", name="custom-platform-length", amount=length}},
            ingredients, 1
    elseif recipe.asteroid_stage == "source" then
        local geometry, state = platform.parameters(factory), factory._platform_solution or {}
        geometry.width, geometry.length = state.width or geometry.width, state.length or geometry.length
        local speed = recipe.space_origin.kind == "orbit" and 0 or state.speed or 0
        local environment = chain.environment(recipe.space_origin)
        local products = {}
        for name, amount in pairs(platform.rates(environment, geometry, speed)) do
            products[#products+1] = {type="entity", name=name, amount=amount}
        end
        return products, {{type="entity", name="custom-platform-speed", amount=speed},
            {type="entity", name="custom-platform-width", amount=geometry.width},
            {type="entity", name="custom-platform-length", amount=geometry.length},
            {type="entity", name=platform.capacity_item, amount=1}}, 1
    elseif recipe.asteroid_stage == "arrivals" then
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
        local measured = platform.measured_collection(factory)
        if measured and measured["firearm-magazine"] and recipe.asteroid_weapon.ammo == "firearm-magazine"
                and (line.machine.ammo_quality or "normal") == "normal" then table.remove(ingredients) end
        return recipe.products, ingredients, shots * recipe.asteroid_weapon.cooldown / 60 / speed_bonus
    elseif recipe.asteroid_stage == "collection" then
        local proto = prototypes.entity[line.machine.proto.name]
        local cycle = chain.collector_cycle(proto, prototypes.quality[line.machine.quality_proto.name])
        if recipe.shared_collection then
            local products, ingredients, arrival_rate, incident, measured_limit = chain.collection_profile(factory)
            if measured_limit == 0 then return products, ingredients, cycle, 0 end
            if products then
                local radius = prototypes.mod_data["fp-collector-geometry"].get(proto.name).radius
                    + prototypes.quality[line.machine.quality_proto.name].asteroid_collector_collection_radius_bonus
                local arrival_capacity = arrival_rate * math.min(1, 2*radius/incident)
                cycle = math.max(cycle, 1/arrival_capacity)
                return products, ingredients, cycle, measured_limit and measured_limit * cycle / line.machine:get_speed()
            end
        end
        return recipe.products, recipe.ingredients, cycle
    end
end

return chain
