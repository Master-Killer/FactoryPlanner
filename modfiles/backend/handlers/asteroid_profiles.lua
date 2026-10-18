local generator_util = require("backend.handlers.generator_util")
-- Theoretical spatial composition, not a prediction of platform collection capacity.
local profiles = {}

local function add(target, source, factor)
    for name, amount in pairs(source) do target[name] = (target[name] or 0) + amount * factor end
end

-- Runtime connection definitions include the engine's zero-probability endpoints.
-- Integrate raw weights first; averaging normalized ratios would bias sparse regions.
function profiles.integrate(points)
    local sorted = {}
    for _, point in pairs(points) do sorted[#sorted+1] = point end
    table.sort(sorted, function(a,b) return a.distance < b.distance end)
    local total = 0
    for i=2,#sorted do
        local a,b = sorted[i-1],sorted[i]
        total = total + (b.distance-a.distance) * (a.probability+b.probability) / 2
    end
    return total
end

-- A location's influence decreases to zero at the specified fraction of the route.
function profiles.influence_area(influence)
    if influence <= 0 then return 0 end
    if influence <= 1 then return influence / 2 end
    return 1 - 1 / (2 * influence)
end

local harmless = {['create-explosion']=true, ['create-particle']=true, ['create-smoke']=true,
    ['create-trivial-smoke']=true, ['play-sound']=true, ['camera-effect']=true,
    ['damage']=true, ['destroy-decoratives']=true, ['create-decorative']=true}

-- Returns expected item yields after complete destruction, including every child size.
-- Unknown resource-producing effects invalidate the profile instead of dropping resources.
function profiles.resolver(catalog)
    local cache, pending = {}, {}
    local resolve
    resolve = function(kind, name)
        local key = kind .. '/' .. name
        if cache[key] then return cache[key] end
        if pending[key] then return nil, 'cycle: ' .. key end
        local proto = (kind == 'asteroid-chunk' and catalog.asteroid_chunk or catalog.entity)[name]
        if not proto then return nil, 'missing: ' .. key end
        pending[key] = true
        local result, reason = {}, nil
        if kind == 'asteroid-chunk' then
            for _, product in pairs(proto.mineable_properties and proto.mineable_properties.products or {}) do
                if product.type ~= 'item' or not catalog.item[product.name] then
                    reason = 'unsupported product: ' .. product.name; break
                end
                if product.quality_change and product.quality_change ~= 0
                    or product.quality_min and product.quality_min.name ~= 'normal'
                    or product.quality_max and product.quality_max.name ~= 'normal' then
                    reason = 'unsupported product quality: ' .. product.name; break
                end
                local amount = generator_util.format_product(product).amount
                result[product.name] = (result[product.name] or 0) + amount
            end
        else
            local effects = proto.dying_trigger_effect or {}
            if effects.type then effects = {effects} end
            for _, effect in pairs(effects) do
                local child_kind, child_name
                if effect.type == 'create-asteroid-chunk' then
                    child_kind, child_name = 'asteroid-chunk', effect.asteroid_name
                elseif effect.type == 'create-entity' then
                    local child = catalog.entity[effect.entity_name]
                    if child and child.type == 'asteroid' then
                        child_kind, child_name = 'entity', effect.entity_name
                    elseif not child or (child.type ~= 'explosion' and child.type ~= 'corpse'
                        and child.type ~= 'particle-source' and child.type ~= 'smoke-with-trigger') then
                        reason = 'unsupported entity: ' .. effect.entity_name; break
                    end
                elseif not harmless[effect.type] then
                    reason = 'unsupported effect: ' .. effect.type; break
                end
                if child_kind then
                    if (effect.repeat_count_deviation or 0) ~= 0 or effect.trigger_created_entity
                        or effect.only_when_visible or effect.protected or effect.check_buildability
                        or effect.tile_collision_mask and next(effect.tile_collision_mask.layers or {}) then
                        reason = 'conditional fragmentation: ' .. name; break
                    end
                    local child, err = resolve(child_kind, child_name)
                    if not child then reason = err; break end
                    local factor = (effect.probability or 1) * (effect.repeat_count or 1)
                        * (effect.offsets and #effect.offsets or 1)
                    add(result, child, factor)
                end
            end
        end
        pending[key] = nil
        if reason then return nil, reason end
        if not next(result) then return nil, 'no recoverable items: ' .. key end
        cache[key] = result
        return result
    end
    return resolve
end

function profiles.generate(catalog)
    local result, errors, resolve = {}, {}, profiles.resolver(catalog)
    local function build(kind, proto)
        local weights, reason, speed = {}, nil, nil
        local function include(definitions, factor, route)
            for _, definition in pairs(definitions or {}) do
                local probability = route and profiles.integrate(definition.spawn_points) or definition.probability
                if probability * factor > 0 then
                    local points = route and definition.spawn_points or {definition}
                    for _, point in pairs(points) do
                        if point.probability > 0 then
                            if speed and math.abs((point.speed or 0) - speed) > 1e-9 then
                                reason = 'different asteroid speeds require a platform model'; return
                            end
                            speed = point.speed or 0
                        end
                    end
                    local products, err = resolve(definition.type, definition.asteroid)
                    if not products then reason = err; return end
                    add(weights, products, probability * factor)
                end
            end
        end
        include(proto.asteroid_spawn_definitions, 1, kind == 'route')
        if kind == 'route' then
            include(proto.from.asteroid_spawn_definitions, profiles.influence_area(proto.from.asteroid_spawn_influence), false)
            include(proto.to.asteroid_spawn_definitions, profiles.influence_area(proto.to.asteroid_spawn_influence), false)
        end
        if reason then
            errors[#errors+1] = {kind=kind, name=proto.name, reason=reason}
            return
        end
        local total = 0
        for _, amount in pairs(weights) do total = total + amount end
        if total <= 0 then return end
        local products = {}
        for name, amount in pairs(weights) do
            products[#products+1] = {type='item', name=name, amount=amount/total, ignored_by_productivity=amount/total,
                affected_by_quality=false, quality_min='normal', quality_max='normal'}
        end
        table.sort(products, function(a,b) return a.name < b.name end)
        result[#result+1] = {kind=kind, name=proto.name, proto=proto, products=products}
    end
    for _, proto in pairs(catalog.space_location or {}) do if not proto.hidden then build('orbit', proto) end end
    for _, proto in pairs(catalog.space_connection or {}) do if not proto.hidden then build('route', proto) end end
    table.sort(result, function(a,b) return a.kind..'/'..a.name < b.kind..'/'..b.name end)
    return result, errors
end

return profiles
