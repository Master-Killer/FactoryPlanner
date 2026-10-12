local prototypes={}
for index=1,100 do
    local name="validation-item-"..index
    prototypes[#prototypes+1]={type="item",name=name,icon="__base__/graphics/icons/iron-plate.png",stack_size=100}
    prototypes[#prototypes+1]={type="recipe",name="validation-recipe-"..index,enabled=true,energy_required=1,
        ingredients={{type="item",name=index==1 and "iron-ore" or "validation-item-"..(index-1),amount=1}},
        results={{type="item",name=name,amount=1}}}
end
local machine=require("util").table.deepcopy(data.raw["assembling-machine"]["assembling-machine-2"])
machine.name="validation-machine"; machine.energy_source={type="void"}; machine.crafting_speed=1
machine.module_slots=1; machine.allowed_effects={"quality"}; machine.next_upgrade=nil; machine.fast_replaceable_group=nil
prototypes[#prototypes+1]=machine
data:extend(prototypes)
