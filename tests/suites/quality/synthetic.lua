---@diagnostic disable

local quality=script and require("__factoryplanner__.backend.calculation.quality")
local Recipe=script and require("__factoryplanner__.backend.data.Recipe")
local helpers=require("helpers")
local chest

return {
    setup=function()
        local item=require("util").table.deepcopy(data.raw.item["iron-plate"])
        item.name="test-quality-spoiler"
        item.spoil_ticks=120
        item.spoil_result="iron-plate"
        item.spoil_quality_min="uncommon"
        item.spoil_quality_change=1
        data:extend{item,{type="technology",name="test-quality-science",icon="__base__/graphics/icons/lab.png",
            effects={},unit={count=10,time=2,ingredients={{"automation-science-pack",1}}}}}
    end,
    prepare=function()
        local player=game.players[1]
        chest=player.surface.create_entity{name="steel-chest",position={45,0},force=player.force}
        local inventory=chest.get_inventory(defines.inventory.chest)
        inventory.insert{name="test-quality-spoiler",quality="normal",count=50}
        inventory.insert{name="test-quality-spoiler",quality="rare",count=50}
    end,
    check=function(context)
        local force=game.players[1].force
        local effects={quality=0,productivity=0}
        local spoil=Recipe.init({},prototyper.util.find("recipes","impostor-spoiling-test-quality-spoiler"))
        local products=quality.build(spoil,force,effects)
        local normal_output=products[1].quality
        spoil.quality_proto=prototyper.util.find("qualities","rare")
        products=quality.build(spoil,force,effects)
        local rare_output=products[1].quality
        local inventory=chest.get_inventory(defines.inventory.chest)
        local expected={}
        expected[normal_output]=(expected[normal_output] or 0)+50
        expected[rare_output]=(expected[rare_output] or 0)+50
        for name,count in pairs(expected) do
            assert(inventory.get_item_count{name="iron-plate",quality=name}==count,
                "Spoiling must match actual items; expected "..name.."="..count..", got "
                ..inventory.get_item_count{name="iron-plate",quality=name})
        end
        assert(inventory.get_item_count("test-quality-spoiler")==0)
        chest.destroy()

        local proto
        for _,candidate in ipairs(storage.prototypes.recipes) do
            if candidate.quality_kind=="research" and candidate.energy==2 then proto=candidate; break end
        end
        assert(proto,"Missing two-second research fixture")
        local recipe=Recipe.init({},proto)
        local _,ordinary=quality.build(recipe,force,effects)
        recipe.quality_proto=prototyper.util.find("qualities","rare")
        local result,ingredients=quality.build(recipe,force,effects)
        assert(result[1].type=="entity" and result[1].quality==nil)
        for index,item in ipairs(ingredients) do
            local pack=prototypes.item[item.name]
            local normal_capacity=pack.get_durability("normal")
                or pack.science_capacity*prototypes.quality.normal.science_capacity_multiplier
            local capacity=pack.get_durability("rare")
                or pack.science_capacity*prototypes.quality.rare.science_capacity_multiplier
            assert(item.quality=="rare" and helpers.approx(item.amount,ordinary[index].amount*normal_capacity/capacity),
                "Research must consume the selected science quality at its native capacity")
        end

        local mining=prototyper.util.find("recipes","impostor-iron-ore")
        assert(mining and mining.quality_kind=="mining" and not mining.can_set_quality)
        local miner=Recipe.init({},mining)
        products=quality.build(miner,force,{quality=MAGIC_NUMBERS.effect_precision/10,productivity=0})
        local total,improved=0,0
        for _,product in ipairs(products) do
            total=total+product.amount
            if product.quality~="normal" then improved=improved+product.amount end
        end
        assert(helpers.approx(total,1) and helpers.approx(improved,0.1),
            "Mining quality modules must split the ordinary resource output without creating a quality resource input")
    end
}
