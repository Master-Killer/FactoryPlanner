-- Fixed operating points keep propulsion coefficients linear in the production solver.
local propulsion = {}
propulsion.fills = {10, 25, 50, 80}

function propulsion.performance(proto, fill)
    local minimum, maximum = proto.min_performance, proto.max_performance
    local span = maximum.fluid_volume - minimum.fluid_volume
    local fraction = span > 0 and math.max(0, math.min(1,
        (fill / 100 - minimum.fluid_volume) / span)) or 0
    return minimum.fluid_usage + (maximum.fluid_usage - minimum.fluid_usage) * fraction,
        minimum.effectivity + (maximum.effectivity - minimum.effectivity) * fraction
end

function propulsion.profiles(catalog)
    local result = {}
    for _, proto in pairs(catalog.get_entity_filtered{{filter="type", type="thruster"}}) do
        local fuel_box, oxidizer_box = proto.fluidbox_prototypes[1], proto.fluidbox_prototypes[2]
        local fuel, oxidizer = fuel_box and fuel_box.filter, oxidizer_box and oxidizer_box.filter
        -- Unfiltered propellants need an explicit fluid-pair choice; never guess one.
        if not proto.hidden and fuel and oxidizer and fuel.fuel_value > 0 and oxidizer.fuel_value > 0 then
            for _, fill in ipairs(propulsion.fills) do
                local consumption, effectivity = propulsion.performance(proto, fill)
                if consumption > 0 and effectivity > 0 then
                    result[#result + 1] = {proto=proto, fill=fill, consumption=consumption * 60,
                        -- The engine uses per-tick energy as thrust; the 2.1 tooltip multiplies
                        -- by 60,000 to display newtons. Store the solver's impulse rate in MN.
                        thrust=consumption * (fuel.fuel_value + oxidizer.fuel_value) * effectivity * 0.06,
                        fuel=fuel, oxidizer=oxidizer}
                end
            end
        end
    end
    table.sort(result, function(a, b)
        return a.proto.name == b.proto.name and a.fill < b.fill or a.proto.name < b.proto.name
    end)
    return result
end

return propulsion
