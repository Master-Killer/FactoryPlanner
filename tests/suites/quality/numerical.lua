---@diagnostic disable

local helpers=require("helpers")

local function close(actual,expected)
    return actual>0 and math.abs(actual-expected)<=math.abs(expected)*1e-6
end

local function factory(context,name,item,quality,amount)
    local classes,player=context.classes,game.players[1]
    player.force.research_all_technologies()
    local district=classes.District.init(); lib.globals.player_table(player).realm:insert(district)
    local result=classes.Factory.init(name,"simplex"); district:insert(result); lib.context.set(player,result)
    local target=classes.FactoryItem.init(prototyper.util.find("items",item,"item"), "product",prototyper.util.find("qualities",quality))
    target.definition.amount=amount; result:insert(target)
    return result,target,player
end

local function line(context,player,factory,name,quality,module)
    local result=context.classes.Line.init(prototyper.util.find("recipes",name))
    result.recipe.quality_proto=prototyper.util.find("qualities",quality)
    factory.top_floor:insert(result)
    result:change_machine_to_proto(player,helpers.find_machine("test-quality-numerical-machine"))
    if module then
        result.machine.module_set:insert(context.classes.Module.init(
            prototyper.util.find("modules","test-quality-small-module","quality"),1,
            prototyper.util.find("qualities","normal")))
        result.machine:summarize_effects()
    end
    return result
end

local cases={}
cases.small={
    setup=function()
        local machine=require("util").table.deepcopy(data.raw["assembling-machine"]["assembling-machine-2"])
        machine.name="test-quality-numerical-machine"; machine.energy_source={type="void"}
        machine.crafting_speed=1; machine.module_slots=1; machine.allowed_effects={"quality"}
        machine.next_upgrade=nil; machine.fast_replaceable_group=nil
        data:extend{machine,{type="module",name="test-quality-small-module",category="quality",tier=1,
            icon="__quality__/graphics/icons/quality-module.png",stack_size=50,effect={quality=0.0001}},
            {type="recipe",name="test-quality-numerical-plate",enabled=true,energy_required=1,
                ingredients={{type="item",name="iron-ore",amount=1}},results={{type="item",name="iron-plate",amount=1}}},
            {type="recipe",name="test-quality-numerical-gear",enabled=true,energy_required=1,
                ingredients={{type="item",name="iron-plate",amount=2}},results={{type="item",name="iron-gear-wheel",amount=1}}},
            {type="recipe",name="test-quality-numerical-recycle",enabled=true,energy_required=1,
                ingredients={{type="item",name="iron-plate",amount=1}},
                results={{type="item",name="iron-plate",amount=1,independent_probability=0.9999}}}}
    end,
    check=function(context)
        local result,target,player=factory(context,"tiny-quality-flow","iron-plate","uncommon",1e-10)
        local producer=line(context,player,result,"test-quality-numerical-plate","uncommon")
        solver.update(player,result)
        assert(not result.top_floor.solver_error, tostring(result.top_floor.solver_error))
        assert(close(target.amount,1e-10) and close(producer.machine.amount,1e-10),
            "A positive flow below display precision must remain in the solved model")
    end
}
cases.large={check=function(context)
    local result,target,player=factory(context,"rare-large-demand","iron-plate","legendary",10000)
    local producer=line(context,player,result,"test-quality-numerical-plate","normal",true)
    solver.update(player,result)
    local chance=prototypes.quality.normal.get_roll_chances(0.0001,player.force).legendary
    assert(chance>0 and chance<MAGIC_NUMBERS.margin_of_error)
    assert(not result.top_floor.solver_error, tostring(result.top_floor.solver_error))
    assert(close(target.amount,10000) and close(producer.machine.amount,10000/chance),
        "Low-probability output must survive a large machine requirement")
    assert(producer.machine.amount<math.huge)
    local rolls=prototypes.quality.normal.get_roll_chances(0.0001,player.force)
    local surplus={}
    for _,item in pairs(result.top_floor.products) do
        if item.proto.name=="iron-plate" then surplus[item.quality_proto.name]=item.amount end
    end
    for name,chance in pairs(rolls) do
        if name~="legendary" and chance>0 then
            assert(surplus[name] and close(surplus[name],producer.machine.amount*chance),
                "Every unused quality output must remain in the reported surplus")
        end
    end
end}
cases.recycle={check=function(context)
    local result,target,player=factory(context,"nearly-lossless-recycle","iron-gear-wheel","uncommon",1)
    line(context,player,result,"test-quality-numerical-gear","uncommon")
    local producer=line(context,player,result,"test-quality-numerical-plate","normal",true)
    local recycler=line(context,player,result,"test-quality-numerical-recycle","normal",true)
    solver.update(player,result)
    local rolls=prototypes.quality.normal.get_roll_chances(0.0001,player.force)
    local yield=prototypes.recipe["test-quality-numerical-recycle"].get_product_amount(1,0)
    local net=1-yield*rolls.normal
    local expected=2/(rolls.uncommon+rolls.normal*yield*rolls.uncommon/net)
    assert(not result.top_floor.solver_error, tostring(result.top_floor.solver_error))
    assert(close(target.amount,1) and close(producer.machine.amount,expected)
        and close(recycler.machine.amount,expected*rolls.normal/net))
    for _,item in pairs(result.top_floor.ingredients) do assert(item.proto.name~="iron-plate") end
end}

return cases
