-- Reproduces narrow probability defects in the public experimental branch.
-- This diagnostic uses synthetic prototypes and does not run Factorio.
local source = assert(arg[1], "Pass the original solver_util.lua file as the first argument")
package.loaded["backend.calculation.structures"] = {}
QUALITY_ENABLED = true
MAGIC_NUMBERS = {effect_precision = 10000}

local normal = {name = "normal", next_probability = 1, next_quality = "uncommon"}
local uncommon = {name = "uncommon", next_probability = 0, next_chain_probability = 0}
local qualities = {normal = normal, uncommon = uncommon}
defaults = {get_fallback = function() return {proto = normal} end}
prototyper = {util = {find = function(_, name) return qualities[name] end}}
local original = assert(loadfile(source))()

for _, case in ipairs({
    {name = "zero effect", effect = 0},
    {name = "positive effect", effect = 1000},
    {name = "negative effect", effect = -1000},
    {name = "effect above one", effect = 20000},
}) do
    local probabilities = original.determine_quality_ditribuiton({quality = case.effect}, normal)
    local sum, negative, entries = 0, false, 0
    for _, value in pairs(probabilities) do
        sum = sum + value
        negative = negative or value < 0
        entries = entries + 1
    end
    print(string.format("%s: sum=%g, negative=%s, entries=%d", case.name, sum, tostring(negative), entries))
end
