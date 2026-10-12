---@diagnostic disable

local quality = script and require("__factoryplanner__.backend.calculation.quality")
local structures = script and require("__factoryplanner__.backend.calculation.structures")
local Recipe = script and require("__factoryplanner__.backend.data.Recipe")
local helpers = require("helpers")

return {
    setup=function()
        data:extend{{type="recipe",name="test-quality-coefficients",enabled=true,energy_required=1,
            categories={"crafting-with-fluid"},icon="__base__/graphics/icons/iron-plate.png",
            ingredients={{type="item",name="iron-plate",amount=4,quality_change=-1}},
            results={
                {type="item",name="iron-plate",amount=3,ignored_by_productivity=1},
                {type="item",name="iron-plate",amount=2,quality_min="rare",quality_max="rare"},
                {type="item",name="copper-plate",amount=1,affected_by_quality=false},
                {type="fluid",name="water",amount=5}
            }}}
    end,
    check=function()
        local force=game.players[1].force
        local recipe=Recipe.init({},prototyper.util.find("recipes","test-quality-coefficients"))
        local function build(effect)
            return quality.build(recipe,force,{quality=effect*MAGIC_NUMBERS.effect_precision,
                productivity=MAGIC_NUMBERS.effect_precision})
        end
        local products, ingredients=build(1)
        local map={}; for _,product in pairs(products) do structures.map.add(map,product) end
        assert(helpers.approx(map[structures.pack_item{type="item",name="iron-plate",quality="uncommon"}],5),
            "Productivity must apply before distributing the first product")
        assert(helpers.approx(map[structures.pack_item{type="item",name="iron-plate",quality="rare"}],4),
            "A duplicate product with a fixed quality must remain separate")
        assert(map["item/copper-plate"]==2, "Unaffected products must not roll")
        assert(ingredients[1].quality=="normal")
        local water=0
        for _,product in ipairs(products) do
            if product.type=="fluid" then
                water=product.amount
                assert(product.quality==nil and product.base_name=="water")
            end
        end
        assert(water==10, "Fluid productivity must be preserved without a quality")
        recipe.quality_proto=prototyper.util.find("qualities","rare")
        products,ingredients=build(0)
        assert(ingredients[1].quality=="uncommon", "Native ingredient shifts must be respected")
        recipe:build_items(products,ingredients)
        assert(#recipe.ingredients==1 and recipe.ingredients[1].amount==4,
            "Different quality inputs and outputs must not cancel as catalysts")
        local amount=0
        for _,product in ipairs(recipe.products) do if product.type=="item" and product.name=="iron-plate" then
            assert(product.quality=="rare"); amount=amount+product.amount
        end end
        assert(amount==9, "Products must merge only after resolving their rules")
    end
}
