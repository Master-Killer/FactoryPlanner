---@diagnostic disable

-- Exact technologies must stay distinct, even with the same duration or pack set.
local helpers = require("helpers")

return {
    setup = function()
        local deepcopy = require("util").table.deepcopy

        -- ** SCIENCE PACKS **

        -- Item orders deliberately disagree with the name order (pack-2 sorts last),
        -- so the order-based ingredient sorting and sprite pick are provably not
        -- falling back to name order
        local packs = {}
        for suffix, order in pairs({["1"] = "test-a-1", ["2"] = "test-a-9",
                ["3"] = "test-a-3", ["none"] = "test-a-4", ["unused"] = "test-a-5"}) do
            local pack = deepcopy(data.raw.item["automation-science-pack"])
            pack.name = "test-research-pack-" .. suffix
            pack.order = order
            table.insert(packs, pack)
        end
        data:extend(packs)

        -- Non-neutral normal modifiers expose baselines that already include quality.
        -- Other machine calculations use a synthetic FP-quality object at runtime,
        -- since Factorio rejects additional qualities with the feature flag disabled.
        data.raw.quality.normal.science_pack_drain_multiplier = 0.5
        data.raw.quality.normal.lab_research_speed_multiplier = 1.5
        data.raw.quality.normal.lab_module_slots_bonus = 2

        -- ** LABS **

        local function test_lab(name, overrides)
            local lab = deepcopy(data.raw.lab.lab)
            lab.name = name
            lab.fast_replaceable_group = nil
            lab.next_upgrade = nil
            lab.inputs = {"test-research-pack-1", "test-research-pack-2", "test-research-pack-3"}
            for key, value in pairs(overrides) do lab[key] = value end
            return lab
        end

        data:extend{
            test_lab("test-research-lab-a", {researching_speed = 2}),
            test_lab("test-research-lab-b", {researching_speed = 1, science_pack_drain_rate_percent = 70}),
            test_lab("test-research-lab-quality-drain", {science_pack_drain_rate_percent = 70,
                uses_quality_drain_modifier = true, quality_affects_module_slots = true}),
            test_lab("test-research-lab-clamped-drain", {science_pack_drain_rate_percent = 1,
                uses_quality_drain_modifier = true}),
            test_lab("test-research-lab-restricted", {inputs = {"test-research-pack-1"}}),
            -- Visible, but no technology uses its only pack, so its set is dropped
            test_lab("test-research-lab-unused", {inputs = {"test-research-pack-unused"}}),
            -- One set shared by two labs whose entity order disagrees with their name
            -- order, so the recipe icon provably follows the order
            test_lab("test-research-lab-pair-a", {order = "b",
                inputs = {"test-research-pack-1", "test-research-pack-2"}}),
            test_lab("test-research-lab-pair-z", {order = "a",
                inputs = {"test-research-pack-1", "test-research-pack-2"}}),
            -- The game refuses to load a technology no lab at all accepts, so the
            -- unaccepted-pack scenario means acceptance by a hidden lab only
            test_lab("test-research-lab-hidden", {inputs = {"test-research-pack-none"}, hidden = true})
        }

        -- ** TECHNOLOGIES **

        local function test_tech(name, overrides)
            local tech = deepcopy(data.raw.technology["automation"])
            tech.name = name
            tech.prerequisites = nil
            tech.effects = nil
            tech.unit = {count = 10, time = 17,
                ingredients = {{"test-research-pack-1", 1}}}
            for key, value in pairs(overrides) do tech[key] = value end
            return tech
        end

        data:extend{
            test_tech("test-research-tech-a", {
                effects = {{type = "laboratory-productivity", modifier = 0.1}},
                unit = {count = 10, time = 17, ingredients = {
                    {"test-research-pack-1", 1}, {"test-research-pack-2", 1},
                    {"test-research-pack-3", 1}}}
            }),
            test_tech("test-research-tech-b", {}),
            test_tech("test-research-tech-amount2", {unit = {count = 10, time = 17, ingredients = {
                {"test-research-pack-1", 2}}}}),
            test_tech("test-research-tech-c", {unit = {count = 10, time = 31, ingredients = {
                {"test-research-pack-1", 1}}}}),
            test_tech("test-research-tech-union12", {unit = {count = 10, time = 23, ingredients = {
                {"test-research-pack-1", 1}, {"test-research-pack-2", 1}}}}),
            test_tech("test-research-tech-union13", {unit = {count = 10, time = 23, ingredients = {
                {"test-research-pack-1", 1}, {"test-research-pack-3", 1}}}}),
            test_tech("test-research-tech-hidden", {hidden = true,
                unit = {count = 10, time = 19, ingredients = {{"test-research-pack-1", 1}}}}),
            test_tech("test-research-tech-none", {unit = {count = 10, time = 47, ingredients = {
                {"test-research-pack-none", 1}}}}),
            test_tech("test-research-tech-minutes", {unit = {count = 10, time = 150,
                ingredients = {{"test-research-pack-1", 1}}}}),
            test_tech("test-research-tech-trigger", {unit = nil,
                research_trigger = {type = "craft-item", item = "iron-plate", count = 1}})
        }
    end,

    check = function(context)
        local c = helpers.collector()
        local find = prototyper.util.find

        local function recipe(name)
            return find("recipes", "impostor-technology-test-research-tech-" .. name)
        end
        local single, multi = recipe("b"), recipe("a")
        local single_category = next(single.categories)
        local multi_category = next(multi.categories)
        local pair = recipe("union12")
        local union13 = recipe("union13")
        c.check(single.name ~= multi.name and single.products[1].name ~= multi.products[1].name,
            "Different technologies must never share their credited output")
        c.check(#single.ingredients == 1 and #multi.ingredients == 3,
            "A compatible lab must not add extra science packs")
        c.check(#pair.ingredients == 2 and #union13.ingredients == 2,
            "Two technologies with overlapping packs must not become their union")
        c.check(pair.products[1].name ~= union13.products[1].name,
            "Same-time technologies must remain distinct")
        c.check(recipe("amount2").ingredients[1].amount == 2, "Keep each technology's quantity")
        c.check(multi.energy == 17 and recipe("c").energy == 31 and recipe("minutes").energy == 150,
            "Keep each technology's exact duration in seconds")
        c.check(multi.sprite == "technology/test-research-tech-a", "Use the technology icon")
        c.check(recipe("hidden") == nil and recipe("trigger") == nil and recipe("none") == nil,
            "Do not create usable research recipes for hidden, trigger or incompatible technologies")
        for _, suffix in ipairs{"a", "b", "amount2", "c", "union12", "union13", "minutes"} do
            local result = recipe(suffix)
            local item = find("items", result.products[1].name, "entity")
            c.check(item and item.technology_name == "test-research-tech-" .. suffix,
                "Technology output needs a stable identity")
        end

        -- Labs join every category whose pack set is a subset of their inputs
        local function lab_categories(name)
            local categories = {}
            for _, category in pairs(storage.prototypes.machines) do
                for _, member in pairs(category.members) do
                    if member.name == name then categories[member.category] = member end
                end
            end
            return categories
        end

        for _, lab_name in ipairs({"test-research-lab-a", "test-research-lab-b"}) do
            local categories = lab_categories(lab_name)
            c.check(categories[single_category] ~= nil and categories[multi_category] ~= nil,
                lab_name .. ": expected membership in both research categories")
        end
        local restricted = lab_categories("test-research-lab-restricted")
        c.check(restricted[single_category] ~= nil, "restricted lab: missing its single-pack category")
        c.check(restricted[multi_category] == nil, "restricted lab: joined a category it can't research")
        c.check(next(lab_categories("test-research-lab-unused")) == nil,
            "unused lab: generated despite its set matching no technologies")

        local lab_a = lab_categories("test-research-lab-a")[single_category]
        if lab_a then
            c.check(lab_a.prototype_category == "lab", "lab-a: expected prototype_category lab")
            c.check(helpers.approx(lab_a.speed, 2), "lab-a: expected researching speed 2")
            c.check(helpers.approx(lab_a.resource_drain_rate, 1), "lab-a: expected drain rate 1")
        end
        local lab_b = lab_categories("test-research-lab-b")[single_category]
        if lab_b then
            c.check(helpers.approx(lab_b.speed, 1), "lab-b: expected researching speed 1")
            c.check(helpers.approx(lab_b.resource_drain_rate, 0.7), "lab-b: expected drain rate 0.7")
        end

        -- Exercise the runtime Machine calculations without involving any solver.
        local normal_quality = find("qualities", "normal")
        c.check(helpers.approx(normal_quality.science_pack_drain_multiplier, 0.5),
            "quality: science-pack drain multiplier was not preserved")
        local test_quality = {
            name = "synthetic-research-quality",
            lab_research_speed_multiplier = 1.6,
            science_pack_drain_multiplier = 0.5,
            lab_module_slots_bonus = 3
        }

        local function calculated_lab(name)
            local proto = lab_categories(name)[multi_category]
            if not proto then c.check(false, name .. ": missing machine"); return nil end
            local machine = context.classes.Machine.init({}, proto)
            c.check(helpers.approx(machine:get_speed(),
                    prototypes.entity[name].get_researching_speed("normal")),
                name .. ": normal research multiplier was counted twice")
            c.check(machine.proto.module_limit == 2,
                name .. ": expected two raw module slots")
            c.check(machine:get_module_limit() == prototypes.entity[name].module_inventory_size,
                name .. ": normal module slot bonus was counted twice")
            machine.quality_proto = test_quality
            return machine
        end
        local lab_b_calculated = calculated_lab("test-research-lab-b")
        local quality_lab_calculated = calculated_lab("test-research-lab-quality-drain")
        local clamped_lab_calculated = calculated_lab("test-research-lab-clamped-drain")

        if lab_b_calculated then
            c.check(helpers.approx(lab_b_calculated:get_speed(), 1.6),
                "lab-b: expected quality to multiply researching speed")
            c.check(helpers.approx(lab_b_calculated:get_resource_drain_rate(), 0.7),
                "lab-b: quality drain modifier should be ignored")
            c.check(lab_b_calculated:get_module_limit() == lab_b_calculated.proto.module_limit,
                "lab-b: quality added slots without the opt-in flag")
            c.check(helpers.approx(lab_b_calculated:get_energy_usage(),
                    lab_b_calculated.proto.energy_usage),
                "lab-b: quality unexpectedly changed lab energy usage")
        end
        if quality_lab_calculated then
            c.check(helpers.approx(quality_lab_calculated:get_resource_drain_rate(), 0.35),
                "quality-drain lab: expected an above-floor drain rate of 0.35")
            c.check(quality_lab_calculated:get_module_limit() == 5,
                "quality-drain lab: expected three quality module slots")
        end
        if clamped_lab_calculated then
            c.check(helpers.approx(clamped_lab_calculated:get_resource_drain_rate(), 0.01),
                "clamped-drain lab: expected the minimum drain rate of 0.01")
        end

        c.check(PRODUCTIVITY_RECIPES["custom-research"] == true,
            "custom-research missing from PRODUCTIVITY_RECIPES")

        -- The utility dialog and factory calculations consume this helper, so verify
        -- that it reads and converts the game's force-wide lab bonus.
        local force = game.players[1].force
        local previous_bonus = force.laboratory_productivity_bonus
        force.laboratory_productivity_bonus = 0.125
        c.check(lib.effects.get_recipe_productivity(force, "custom-research") == 1250,
            "expected the 12.5% lab bonus at effect precision")
        force.laboratory_productivity_bonus = previous_bonus

        c.done()
    end
}
