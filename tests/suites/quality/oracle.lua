---@diagnostic disable

local cases = {
    {name="minimum", rules={quality_min="rare"}, expected="epic"},
    {name="maximum", rules={quality_max="normal"}, expected="normal"},
    {name="positive-change", rules={quality_change=1}, expected="rare"},
    {name="negative-change", rules={quality_change=-1}, expected="uncommon"},
    {name="unaffected", rules={affected_by_quality=false}, expected="normal"},
    {name="ordinary", rules={}, expected="uncommon"}
}
local entities = {}

return {
    setup=function()
        local deepcopy = require("util").table.deepcopy
        -- A guaranteed single upgrade makes the order of transformations deterministic.
        for _, quality in pairs(data.raw.quality) do quality.chain_probability=0 end
        data.raw.quality.normal.next_probability=1
        local machine=deepcopy(data.raw["assembling-machine"]["assembling-machine-2"])
        machine.name="test-quality-oracle-machine"
        machine.energy_source={type="void"}
        machine.crafting_speed=1
        machine.allowed_effects={"quality"}
        machine.module_slots=1
        machine.next_upgrade=nil
        machine.fast_replaceable_group=nil
        data:extend{machine, {
            type="module", name="test-quality-guaranteed-module", icon="__quality__/graphics/icons/quality-module.png",
            localised_name="Test quality module (+100%)",
            category="quality", tier=1, stack_size=50, effect={quality=1}
        }}
        for _, case in ipairs(cases) do
            local product={type="item", name="iron-plate", amount=1}
            for key,value in pairs(case.rules) do product[key]=value end
            data:extend{{type="recipe", name="test-quality-oracle-"..case.name, enabled=true,
                energy_required=1/60, ingredients={{type="item", name="iron-ore", amount=1}}, results={product}}}
        end
    end,
    prepare=function()
        local force=game.players[1].force
        force.research_all_technologies()
        for index,case in ipairs(cases) do
            local entity=game.surfaces[1].create_entity{name="test-quality-oracle-machine",
                position={index*5,0}, force=force}
            entity.set_recipe("test-quality-oracle-"..case.name, "normal")
            entity.get_module_inventory().insert{name="test-quality-guaranteed-module", count=1}
            entity.get_inventory(defines.inventory.crafter_input).insert{name="iron-ore", count=50}
            entities[index]=entity
        end
    end,
    check=function()
        local force=game.players[1].force
        local rolls=prototypes.quality.normal.get_roll_chances(1,force)
        assert(rolls.uncommon==1, "Oracle requires a guaranteed upgrade to uncommon; normal="
            ..tostring(rolls.normal)..", uncommon="..tostring(rolls.uncommon)..", no force="
            ..tostring(prototypes.quality.normal.get_roll_chances(1).uncommon))
        for index,case in ipairs(cases) do
            local entity=entities[index]
            local count=entity.products_finished
            local output=entity.get_output_inventory()
            assert(count>=20, case.name..": insufficient crafts for deterministic oracle")
            local quantities={}
            for _,q in ipairs{"normal","uncommon","rare","epic","legendary"} do
                quantities[#quantities+1]=q.."="..output.get_item_count{name="iron-plate",quality=q}
            end
            assert(output.get_item_count{name="iron-plate", quality=case.expected}==count,
                case.name..": crafts="..count.."; "..table.concat(quantities,", "))
            local recipe=prototypes.recipe["test-quality-oracle-"..case.name]
            local base=recipe.get_product_quality(1,"normal")
            local expected=base.name
            if case.rules.affected_by_quality~=false then
                for quality in pairs(base.get_roll_chances(1,force)) do
                    expected=quality
                    if case.rules.quality_max and prototypes.quality[quality].level>
                            prototypes.quality[case.rules.quality_max].level then
                        expected=case.rules.quality_max
                    end
                end
            end
            assert(expected==case.expected, case.name..": native base, roll and bounds disagree with crafting")
            entity.destroy()
        end
    end
}
