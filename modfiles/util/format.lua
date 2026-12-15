local _format = {}

function _format.quality_title(proto, quality_proto)
    if quality_proto and quality_proto.name ~= "normal" then
        return {"fp.tt_title_with_note", proto.localised_name, quality_proto.rich_text}
    end
    return {"fp.tt_title", proto.localised_name}
end

-- Formats given number to given number of significant digits
---@param number number Non-negative
---@param precision integer
---@return string formatted_number
function _format.number(number, precision)
    if number == 0 then return "0" end
    if number < 10 ^ -precision then
        return "≤" .. ("%." .. precision .. "g"):format(10 ^ -precision)
    end
    if number >= 1e15 then
        -- Past 2^53 doubles can't represent consecutive integers, and %d rejects them entirely
        return ("%." .. precision .. "g"):format(number)
    end
    if number >= 10 ^ precision then
        return ("%d"):format(number)  -- %g uses scientific notation here, avoid it
    end
    if number < 1 then
        -- log10 gives -(leading zero count), reducing sig figs to keep display width consistent with numbers >= 1
        precision = precision + math.floor(math.log(number, 10))
    end
    return ("%." .. precision .. "g"):format(number)
end

local prefixes = {"", "kilo", "mega", "giga", "tera", "peta", "exa", "zetta", "yotta"}
local prefix_symbols = {"", "k", "M", "G", "T", "P", "E", "Z", "Y"}
local units = {
    ["W"] = {"fp.unit_watt"},
    ["E/m"] = {"", {"fp.unit_emissions"}, "/", {"fp.unit_minute"}}
}

---@param value number
---@param precision integer
---@return string formatted_number
---@return integer scale_counter
---@return number display_value
local function format_SI_number(value, precision)
    local sign = (value >= 0) and "" or "-"
    value = math.abs(value)

    local scale_counter = 0
    if value > 0 then
        scale_counter = math.max(0, math.floor(math.log(value, 10) / 3))  -- /3 because SI prefixes are powers of 1000
        -- Values that round to 1000 would produce scientific notation in %g
        if value / (1000 ^ scale_counter) > 999 then scale_counter = scale_counter + 1 end
        -- Beyond the largest prefix, drop to the base unit, which formats as scientific notation
        if scale_counter > #prefixes - 1 then scale_counter = 0 end
    end

    local scale = 1000 ^ scale_counter
    value = value / scale
    local formatted_number = lib.format.number(value, precision)
    local display_value = (tonumber(formatted_number) or value) * scale
    if sign == "-" then display_value = -display_value end
    return sign .. formatted_number, scale_counter, display_value
end

---@param value number
---@param unit "W" | "E/m"
---@param precision integer
---@return LocalisedString formatted_number
---@return number display_value
function _format.SI_value(value, unit, precision)
    local formatted_number, scale_counter, display_value = format_SI_number(value, precision)
    local prefix = scale_counter == 0 and "" or {"fp.prefix_" .. prefixes[scale_counter + 1]}
    return {"", formatted_number .. " ", prefix, units[unit]}, display_value
end

---@param value number
---@param unit "W" | "E/m"
---@param precision integer
---@return string formatted_number
function _format.SI_string(value, unit, precision)
    local formatted_number, scale_counter = format_SI_number(value, precision)
    return formatted_number .. " " .. prefix_symbols[scale_counter + 1] .. unit
end


---@param player LuaPlayer
---@return integer
function _format.precision(player)
    return lib.globals.preferences(player).number_decimals or 2
end

-- Round half away from zero, then omit trailing zeros and the decimal separator when unused.
---@param value number
---@param precision integer?
---@return string
function _format.decimal(value, precision)
    precision = precision or 2
    if value == math.floor(value) then return ("%.0f"):format(value) end
    local magnitude = math.abs(value)
    if magnitude < 1e13 then
        local factor = 10 ^ precision
        local scaled = magnitude * factor
        -- Absorb representation noise at decimal half-way values such as 1.005.
        magnitude = math.floor(scaled + 0.5 + scaled * 2 ^ -51) / factor
    end
    local sign = value < 0 and magnitude ~= 0 and "-" or ""
    local result = ("%." .. precision .. "f"):format(magnitude)
    if precision > 0 then result = result:gsub("0+$", ""):gsub("%.$", "") end
    return sign .. result
end

-- Keep the raw amount until the display scale is chosen to avoid double rounding.
---@param value number
---@param precision integer?
---@return string
function _format.button_caption(value, precision)
    local suffixes = {"", "k", "M", "G", "T", "P", "E", "Z", "Y"}
    local tier = 0
    while math.abs(value) >= 1000 and tier < #suffixes - 1 do
        value = value / 1000
        tier = tier + 1
    end
    if tonumber(_format.decimal(math.abs(value), precision)) >= 1000 and tier < #suffixes - 1 then
        value = value / 1000
        tier = tier + 1
    end
    return _format.decimal(value, precision) .. suffixes[tier + 1]
end

---@param value number
---@param precision integer?
---@return number button_number
---@return string tooltip_number
function _format.amount(value, precision)
    return value, _format.decimal(value, precision)
end

---@param name string
---@param amount number
---@param precision integer?
---@return number button_number
---@return LocalisedString tooltip_line
function _format.special_amount(name, amount, precision, quantity_total, timescale)
    if name:sub(1, 13) == "custom-space-" then
        local value = amount * (quantity_total and 1 or timescale or 1)
        return value, {"", _format.decimal(value, precision), quantity_total and "" or " ", quantity_total and "" or
            {"fp.per_timescale", {"fp." .. lib.gui.timescale_as_string(timescale or 1)}}}
    end
    local characteristic = name:match("^custom%-platform%-(.+)$")
    if characteristic then
        return amount, {"", _format.decimal(amount, precision), " ", {"fp.platform_unit_" .. characteristic}}
    end
    if name == "custom-thrust" then
        return amount, {"", _format.decimal(amount, precision), " ",
            {quantity_total and "fp.impulse_unit" or "fp.thrust_unit"}}
    end
    local unit = lib.is_special_power_item(name) and "W" or "E/m"
    local magnitude, tier = math.abs(amount), 0
    while magnitude >= 1000 and tier < #prefixes - 1 do
        magnitude = magnitude / 1000
        tier = tier + 1
    end
    if tonumber(_format.decimal(magnitude, precision)) >= 1000 and tier < #prefixes - 1 then
        magnitude = magnitude / 1000
        tier = tier + 1
    end
    local prefix = tier == 0 and "" or {"fp.prefix_" .. prefixes[tier + 1]}
    return amount, {"", _format.decimal(amount < 0 and -magnitude or magnitude, precision) .. " ", prefix, units[unit]}
end


---@param amount number
---@param precision integer?
---@return number? button_number
---@return LocalisedString tooltip_line
function _format.machine_amount(amount, precision)
    if amount == 0 then return nil, {""} end

    local button_number, tooltip_number = _format.amount(amount, precision)

    local plural_parameter = (tonumber(tooltip_number) == 1) and 1 or 2
    local tooltip_line = {"", "\n", tooltip_number, " ", {"fp.pl_machine", plural_parameter}}

    return button_number, tooltip_line
end


---@param ticks number
---@return LocalisedString formatted_time
function _format.time(ticks)
    if ticks == 0 then return {"fp.none"} end
    local seconds = ticks / 60

    local minutes = math.floor(seconds / 60)
    local minutes_string = (minutes > 0) and {"fp.time_minutes", minutes, minutes} or ""

    seconds = math.floor(seconds - (60 * minutes))
    local seconds_string = (seconds > 0) and {"fp.time_seconds", seconds, seconds} or ""

    return (seconds_string ~= "" and minutes_string ~= "")
        and {"", minutes_string, ", ", seconds_string}
        or {"", minutes_string, seconds_string}  -- one or none will be non-""
  end

-- Fills up the localised table in a smart way to avoid the limit of 20 strings per level
-- To make it stateless, it needs its return values passed back as arguments
-- Uses state to avoid needing to call table_size() because that function is slow
---@param string_to_insert LocalisedString
---@param current_table LocalisedString
---@param next_index integer
---@return LocalisedString, integer
function _format.build_localised_string(string_to_insert, current_table, next_index)
    current_table = current_table or {""}
    next_index = next_index or 2

    if next_index == 20 then  -- go a level deeper if this one is almost full
        local new_table = {""}
        current_table[next_index] = new_table
        current_table = new_table
        next_index = 2
    end
    current_table[next_index] = string_to_insert
    next_index = next_index + 1

    return current_table, next_index
end


return _format
