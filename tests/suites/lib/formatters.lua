---@diagnostic disable

-- Unit tests for the lib formatters, one case per function, none of which need
-- prototypes of their own. Small related cases like these share a file, with the
-- suite manifest naming each of them

local helpers = require("helpers")

return {
    number = {
        check = function()
            local c = helpers.collector()
            local function run(number, precision, expected, label)
                local result = lib.format.number(number, precision)
                c.check(result == expected, string.format("[%s]: number(%g, %d) -> expected %q, got %q",
                    label, number, precision, expected, result))
            end

            -- Large numbers use %d to avoid %g's scientific notation
            run(1000,  3, "1000",  "1k threshold")
            run(9999,  3, "9999",  "4 digit")
            run(12345, 3, "12345", "5 digit")

            -- Past 1e15, %d can't represent the value, so scientific notation takes over
            run(999999999999999, 3, "999999999999999", "just under scientific threshold")
            run(1e15,   3, "1e+15",   "scientific threshold")
            run(1.5e27, 3, "1.5e+27", "sig figs in scientific notation")
            run(1e27,   3, "1e+27",   "past the largest SI prefix")

            -- Normal range: 3 sig figs via %g
            run(999,  3, "999",  "just under 1k")
            run(123,  3, "123",  "3 digit")
            run(12.3, 3, "12.3", "1 decimal")
            run(1.23, 3, "1.23", "2 decimal")
            run(1,    3, "1",    "1")

            -- Numbers < 1: precision reduced by leading zero count
            run(0.5,   3, "0.5",  "0.5")
            run(0.567, 3, "0.57", "0.567 -> 2 sig figs")
            run(0.123, 3, "0.12", "0.123 -> 2 sig figs")
            run(0.05,  3, "0.05", "0.05")

            -- Tiny positive numbers show ≤ threshold; zero stays "0"
            run(0.001,  3, "0.001",   "threshold boundary")
            run(0.0009, 3, "≤0.001",  "tiny positive")
            run(0,      3, "0",       "zero")

            -- Precision 4
            run(10000,  4, "10000",   "10k threshold at precision 4")
            run(9999,   4, "9999",    "4 digit at precision 4")
            run(1.234,  4, "1.234",   "4 sig figs")
            run(0.00009, 4, "≤0.0001", "tiny at precision 4")
            run(1.23e27, 4, "1.23e+27", "scientific at precision 4")

            c.done()
        end
    },

    SI_value = {
        check = function()
            local c = helpers.collector()
            local function run(value, unit, precision, expected_num, expected_prefix, label, expected_amount)
                local result, display_amount = lib.format.SI_value(value, unit, precision)
                local num_str, prefix = result[2], result[3]
                local prefix_key = (type(prefix) == "table") and prefix[1] or prefix

                c.check(num_str == expected_num,
                    string.format("[%s] number: expected %q, got %q", label, expected_num, num_str))
                c.check(prefix_key == expected_prefix,
                    string.format("[%s] prefix: expected %q, got %q", label, expected_prefix, prefix_key))
                if expected_amount then
                    c.check(display_amount == expected_amount, label .. ": rounded base-unit amount")
                end
            end

            -- Base scale (no prefix)
            run(0,   "W", 3, "0 ",   "", "zero")
            run(1,   "W", 3, "1 ",   "", "1W")
            run(500, "W", 3, "500 ", "", "500W")
            run(999, "W", 3, "999 ", "", "999W")

            -- Round-up bump: values above 999 bump to next tier to avoid %g scientific notation
            run(999.5, "W", 3, "1 ",   "fp.prefix_kilo", "999.5W -> 1kW")

            -- Kilo
            run(1000,  "W", 3, "1 ",   "fp.prefix_kilo", "1kW")
            run(1500,  "W", 3, "1.5 ", "fp.prefix_kilo", "1.5kW")
            run(12000, "W", 3, "12 ",  "fp.prefix_kilo", "12kW")

            -- Mega, Giga
            run(1e6,   "W", 3, "1 ",   "fp.prefix_mega", "1MW")
            run(1.5e6, "W", 3, "1.5 ", "fp.prefix_mega", "1.5MW")
            run(1e9,   "W", 3, "1 ",   "fp.prefix_giga", "1GW")

            -- Yotta is the last prefix, past it the base unit is used with scientific notation
            run(1e24,     "W", 3, "1 ",         "fp.prefix_yotta", "1YW")
            run(9.99e26,  "W", 3, "999 ",       "fp.prefix_yotta", "999YW")
            run(9.993e26, "W", 3, "9.99e+26 ",  "",                "would-be 1000YW -> scientific")
            run(1e27,     "W", 3, "1e+27 ",     "",                "1e27W")
            run(1e45,     "W", 3, "1e+45 ",     "",                "1e45W")
            run(-1e27,    "W", 3, "-1e+27 ",    "",                "negative scientific")

            -- Negative values
            run(-500,  "W", 3, "-500 ", "",               "-500W")
            run(-1500, "W", 3, "-1.5 ", "fp.prefix_kilo", "-1.5kW")

            -- Emissions unit
            run(1500, "E/m", 3, "1.5 ", "fp.prefix_kilo", "1.5k E/m")

            -- Reuse the displayed precision in buttons, including after SI scaling
            run(32.00001, "W", 4, "32 ", "", "near integer", 32)
            run(32.00001e3, "W", 4, "32 ", "fp.prefix_kilo", "near integer kW", 32e3)
            run(32.00001e6, "W", 4, "32 ", "fp.prefix_mega", "near integer MW", 32e6)
            run(32.04e6, "W", 4, "32.04 ", "fp.prefix_mega", "fractional MW", 32.04e6)
            run(999.999e3, "W", 4, "1 ", "fp.prefix_mega", "prefix crossing", 1e6)
            run(1.23456e27, "W", 4, "1.235e+27 ", "", "scientific rounding", 1.235e27)
            run(-32.00001e3, "W", 4, "-32 ", "fp.prefix_kilo", "negative rounding", -32e3)
            run(0.00001, "W", 4, "≤0.0001 ", "", "tiny amount", 0.00001)
            run(0, "W", 4, "0 ", "", "zero amount", 0)
            run(32.00001e3, "E/m", 4, "32 ", "fp.prefix_kilo", "near integer emissions", 32e3)

            c.done()
        end
    },

    special_amount = {check=function()
        for _, name in ipairs{"custom-electric-power", "custom-heat-power", "custom-heating-power", "custom-pollution"} do
            for _, case in ipairs{
                {32.00001, "32 ", ""}, {32.04e6, "32.04 ", "fp.prefix_mega"},
                {0.00001, "0 ", ""}, {999.994, "999.99 ", ""},
                {999.995, "1 ", "fp.prefix_kilo"}, {-1500, "-1.5 ", "fp.prefix_kilo"}
            } do
                local button, tooltip = lib.format.special_amount(name, case[1])
                local prefix = type(tooltip[3]) == "table" and tooltip[3][1] or tooltip[3]
                assert(button == case[1] and tooltip[2] == case[2] and prefix == case[3])
            end
        end
    end},
    machine_amount = {check=function()
        for _, case in ipairs{
            {32, "32", 2}, {32.006, "32.01", 2}, {32.04, "32.04", 2},
            {1.00001, "1", 1}, {0.00001, "0", 2}
        } do
            local button, tooltip = lib.format.machine_amount(case[1])
            assert(button == case[1] and tooltip[3] == case[2] and tooltip[5][2] == case[3])
        end
        local button = lib.format.machine_amount(0)
        assert(button == nil)
    end},
    button_number = {check=function()
        for _, case in ipairs{
            {0, "0"}, {1, "1"}, {1.999999999, "2"}, {2.004, "2"}, {1.996, "2"}, {2.006, "2.01"}, {0.701, "0.7"}, {0.705, "0.71"},
            {1.005, "1.01"}, {-1.005, "-1.01"}, {0.004, "0"}, {0.005, "0.01"}, {23.456, "23.46"}, {234.561, "234.56"},
            {999.994, "999.99"}, {999.995, "1k"}, {1001, "1k"},
            {999994, "999.99k"}, {999995, "1M"}, {32.04e6, "32.04M"},
            {2.345e9, "2.35G"}, {-0.705, "-0.71"}, {-0.001, "0"}
        } do
            assert(lib.format.button_caption(case[1]) == case[2],
                tostring(case[1]) .. ": " .. lib.format.button_caption(case[1]))
            assert(lib.format.amount(case[1]) == case[1])
        end
        for precision, expected in ipairs{"1.2", "1.23"} do
            assert(lib.format.decimal(1.23456, precision) == expected)
        end
        assert(lib.format.decimal(1.999, 2) == "2")
        assert(lib.format.button_caption(999950, 1) == "1M")
        assert(lib.format.button_caption(999950, 2) == "999.95k")
        -- Both overlays must keep their order and allow clicks to reach the button.
        local player = game.players[1]
        local button = lib.gui.add_amount_button(player.gui.screen,
            {type="sprite-button", sprite="item/iron-plate", style="fflib_slot_button_default",
                number=0.701, secondary_number=32.04e6})
        assert(button.number == nil and button.secondary_number == nil)
        local labels = button.children[1].children
        assert(labels[1].caption == "32.04M" and labels[2].caption == "0.7")
        assert(labels[1].ignored_by_interaction and labels[2].ignored_by_interaction)
        button.destroy()
    end}
}
