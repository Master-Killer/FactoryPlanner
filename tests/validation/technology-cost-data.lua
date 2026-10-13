---@diagnostic disable
-- Import a local pYanodon cost corpus without importing its gameplay or graphics.
local copy = require("util").table.deepcopy
local packs = {}
local imported = 0
science_pack_order = function() end
fix_tech = function(name, changes)
    local unit = changes.unit or changes
    if not unit.ingredients or not unit.time then return end
    local tech = copy(data.raw.technology.automation)
    tech.name = "validation-py-cost-" .. name
    tech.localised_name = {"", name}
    tech.effects = nil
    tech.prerequisites = nil
    tech.unit = {ingredients=copy(unit.ingredients), time=unit.time,
        count=unit.count, count_formula=unit.count_formula}
    if not tech.unit.count and not tech.unit.count_formula then tech.unit.count = 1 end
    for _, ingredient in pairs(tech.unit.ingredients) do
        packs[ingredient[1]] = true
        if not data.raw.item[ingredient[1]] and not (data.raw.tool or {})[ingredient[1]] then
            local pack = copy(data.raw.item["automation-science-pack"])
            pack.name = ingredient[1]
            data:extend{pack}
        end
    end
    data:extend{tech}
    imported = imported + 1
end
local result = require("cost-cache")
if type(result) == "string" then
    local decoder = require("cache-decoder")
    local ok, decoded = serpent.load(decoder.lzw_decompress(result))
    assert(ok, decoded)
    for name, changes in pairs(decoded) do fix_tech(name, changes) end
end
assert(imported > 0, "The supplied cost cache must actually import technology costs")
local lab = copy(data.raw.lab.lab)
lab.name = "validation-py-cost-lab"
lab.inputs = {}
lab.next_upgrade = nil
for name in pairs(packs) do lab.inputs[#lab.inputs + 1] = name end
data:extend{lab}
