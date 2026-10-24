---@diagnostic disable

local structures = script and require("__factoryplanner__.backend.calculation.structures")
local Recipe = script and require("__factoryplanner__.backend.data.Recipe")
local SimpleItem = script and require("__factoryplanner__.backend.data.SimpleItem")
local DistrictItemSet = script and require("__factoryplanner__.backend.data.DistrictItemSet")

return {check=function(context)
    local player=game.players[1]
    local proto=prototyper.util.find("items","iron-plate","item")
    local rare=prototyper.util.find("qualities","rare")
    local qualities=storage.prototypes.qualities
    local first=qualities[1]
    qualities[1]=rare
    assert(defaults.get_fallback("qualities").proto.name=="normal",
        "An old plan must default to normal independently of prototype ordering")
    qualities[1]=first
    local normal=context.classes.FactoryItem.init(proto)
    local target=context.classes.FactoryItem.init(proto, "product",rare)
    assert(structures.pack_item(normal)=="item/iron-plate")
    local key=structures.pack_item(target)
    assert(key~=structures.pack_item(normal))
    local unpacked=structures.unpack_item(key,7)
    assert(unpacked.name==proto.name and unpacked.quality=="rare" and unpacked.amount==7)
    assert(structures.pack_item(unpacked)==key)
    local unusual={type="item",name="name/with:separators",quality="quality/with:separators"}
    assert(structures.pack_item(structures.unpack_item(structures.pack_item(unusual)))==structures.pack_item(unusual))
    local map={}
    structures.map.add(map,normal,5)
    structures.map.add(map,target,8)
    local demand={}; structures.map.add(demand,target,3)
    structures.map.reduce_items(map,demand)
    assert(map[key]==5 and map[structures.pack_item(normal)]==5 and next(demand)==nil)

    local packed=target:pack(false)
    local restored=context.classes.FactoryItem.unpack(packed)
    assert(restored:validate(player) and restored.quality_proto==rare)
    packed.quality_proto=nil
    restored=context.classes.FactoryItem.unpack(packed)
    assert(restored:validate(player) and restored.quality_proto.name=="normal")
    packed.quality_proto={name="removed-quality",data_type="qualities",simplified=true}
    restored=context.classes.FactoryItem.unpack(packed)
    assert(not restored:validate(player), "A missing explicit quality must not silently become normal")

    local recipe=Recipe.init({},prototyper.util.find("recipes","iron-gear-wheel"),rare)
    local restored_recipe=Recipe.unpack(recipe:pack(false),{})
    assert(restored_recipe:validate(player) and restored_recipe.quality_proto==rare)
    local simple=SimpleItem.init(nil,proto,11,rare)
    assert(simple:pack().quality_proto.name=="rare")

    local set=DistrictItemSet.init()
    normal.amount=5; target.amount=8
    set:add_items({normal,target},"production")
    set:add_items({SimpleItem.init(nil,proto,3,rare)},"consumption")
    set:diff()
    local count=0; for _ in set:iterator() do count=count+1 end
    assert(count==2 and set.map[key].abs_diff==5,
        "District balances must never offset different qualities")
end}
