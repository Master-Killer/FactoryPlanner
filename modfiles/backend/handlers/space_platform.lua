local platform = {}
platform.cruise_threshold = 12
platform.capacity_item = "custom-platform-capacity"
platform.characteristics = {"speed", "width", "length"}

function platform.model(factory)
    local function find(floor)
        for line in floor:iterator() do
            if line.class == "Floor" then
                local result = find(line)
                if result then return result end
            elseif line.recipe.proto.platform_model and line.active then return line end
        end
    end
    return find(factory.top_floor)
end

function platform.parameters(factory)
    local line = platform.model(factory)
    local machine = line and line.machine or {}
    return {width=machine.platform_width or 20, length=machine.platform_length or 20,
        mass=machine.platform_mass or 1000, speed=machine.platform_speed or 100,
        free_axis=machine.platform_free_axis or "speed"}
end

function platform.measured_collection(factory)
    local model = platform.model(factory)
    local state = factory._platform_solution
    if not model or not state or model.machine.platform_free_axis ~= "fixed" then return nil end
    local configured_speed = model.machine.platform_speed or 100
    if math.abs(state.speed - configured_speed) > 1e-6 then return nil end
    return model.machine.platform_collection
end

-- Native spawning formula published by Rseding91; speed is supplied in km/s.
-- https://gist.github.com/Rseding91/aecc426adc32039844f6d43bf3f3c63f
function platform.rates(environment, geometry, speed, multiplier)
    local offsets = prototypes.utility_constants.asteroid_spawning_offset
    local width = geometry.width + offsets.right_bottom.x - offsets.left_top.x
    local height = geometry.length + offsets.right_bottom.y - offsets.left_top.y
    local span = width + height
    local moving = span + width * speed / 6
    local main = environment.kind == "orbit" and span or (speed < platform.cruise_threshold and span * 0.1 or moving)
    local endpoint = speed > 0 and moving or span * 0.1
    local result = {}
    for name, probability in pairs(environment.weights) do
        local rate = environment.kind == "orbit" and probability * main
            or (environment.route_weights[name] or 0) * main + (environment.endpoint_weights[name] or 0) * endpoint
        result[name] = rate * 60 * (multiplier or game.map_settings.asteroids.spawning_rate) / 1024
    end
    return result
end

local function enough(available, required)
    for name, amount in pairs(required) do
        if amount > (available[name] or 0) + 1e-10 then return false end
    end
    return true
end

function platform.required(environment, geometry, required, axis)
    local function supplies(value)
        local g = {width=geometry.width, length=geometry.length}
        local speed = geometry.speed
        if axis == "speed" then speed = value else g[axis] = value end
        return enough(platform.rates(environment, g, speed), required)
    end
    local low, high = axis == "speed" and 0 or 1, 1
    if supplies(low) then return low end
    while not supplies(high) and high < 1000000 do high = high * 2 end
    if not supplies(high) then return nil end
    for _=1,64 do
        local middle = (low + high) / 2
        if supplies(middle) then high = middle else low = middle end
    end
    return axis == "speed" and high or math.ceil(high - 1e-8)
end

-- Evaluate the loaded game expression, rather than assuming the 2.0 drag formula.
local function acceleration(thrust, speed, geometry)
    return helpers.evaluate_expression(prototypes.utility_constants.space_platform_acceleration_expression,
        {thrust=thrust, speed=speed / 60, weight=geometry.mass * 1000,
            width=geometry.width, height=geometry.length})
end

function platform.thrust(speed, geometry)
    if speed <= 0 then return 0 end
    local low, high = 0, 1
    while acceleration(high, speed, geometry) < 0 and high < 1e20 do high = high * 2 end
    if high >= 1e20 then return nil end
    for _=1,64 do
        local middle = (low + high) / 2
        if acceleration(middle, speed, geometry) >= 0 then high = middle else low = middle end
    end
    -- The existing propulsion product uses the native 2.1 displayed MN convention.
    return high * 0.06
end

function platform.speed(thrust, geometry)
    local low, high = 0, 1
    if thrust <= 0 then return 0 end
    while acceleration(thrust / 0.06, high, geometry) > 0 and high < 1000000 do high = high * 2 end
    for _=1,64 do
        local middle = (low + high) / 2
        if acceleration(thrust / 0.06, middle, geometry) > 0 then low = middle else high = middle end
    end
    return low * (1 - 1e-10)
end

return platform
