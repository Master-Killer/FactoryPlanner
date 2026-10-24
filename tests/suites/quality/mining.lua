---@diagnostic disable

local helpers=require("helpers")
local quality=script and require("__factoryplanner__.backend.calculation.quality")
local fixtures={
    {quality="normal",module=nil,output="normal"},
    {quality="normal",module="test-quality-mining-module",output="uncommon"},
    {quality="rare",module=nil,output="normal"},
    {quality="normal",module="test-quality-mining-productive-module",output="uncommon"},
    {quality="normal",module="quality-module"}
}
local miners={}
local start_tick

local function count(inventory)
    local total=0
    for _,name in ipairs{"normal","uncommon","rare","epic","legendary"} do
        total=total+inventory.get_item_count{name="iron-ore",quality=name}
    end
    return total
end

return {
    setup=function()
        local deepcopy=require("util").table.deepcopy
        local miner=deepcopy(data.raw["mining-drill"]["electric-mining-drill"])
        miner.name="test-quality-miner"
        miner.localised_name="Test quality miner"
        miner.energy_source={type="void"}
        miner.mining_speed=6
        miner.allowed_effects={"quality","productivity","speed"}
        miner.module_slots=1
        miner.next_upgrade=nil
        miner.fast_replaceable_group=nil
        data:extend{miner,
            {type="module",name="test-quality-mining-module",localised_name="Test mining quality (+100%)",
                icon="__quality__/graphics/icons/quality-module.png",category="quality",tier=1,
                stack_size=50,effect={quality=1}},
            {type="module",name="test-quality-mining-productive-module",
                localised_name="Test mining quality (+100%) and productivity (+50%)",
                icon="__quality__/graphics/icons/quality-module.png",category="quality",tier=1,
                stack_size=50,effect={quality=1,productivity=0.5}}}
    end,
    prepare=function()
        start_tick=game.tick
        local player=game.players[1]
        player.force.research_all_technologies()
        for index,fixture in ipairs(fixtures) do
            local position={x=80+index*10,y=0}
            player.surface.create_entity{name="iron-ore",position=position,amount=100000}
            local entity=player.surface.create_entity{name="test-quality-miner",position=position,
                quality=fixture.quality,force=player.force}
            local chest=player.surface.create_entity{name="steel-chest",position=entity.drop_position,force=player.force}
            assert(chest, "The mining oracle needs a chest at the drill's native drop position")
            if fixture.module then entity.get_module_inventory().insert{name=fixture.module,count=1} end
            miners[index]={entity=entity,inventory=chest.get_inventory(defines.inventory.chest)}
        end
    end,
    check=function(context)
        local classes,player=context.classes,game.players[1]
        local district=classes.District.init()
        lib.globals.player_table(player).realm:insert(district)
        local normal=prototyper.util.find("qualities","normal")
        for index,fixture in ipairs(fixtures) do
            local actual=miners[index]
            local total=count(actual.inventory)
            assert(total>0, "A real mining drill must have extracted ore")
            if fixture.output then
                assert(actual.inventory.get_item_count{name="iron-ore",quality=fixture.output}==total,
                    "Mining must produce the expected exact quality: fixture "..index)
            end

            local factory=classes.Factory.init("mining-oracle-"..index,"simplex")
            district:insert(factory); lib.context.set(player,factory)
            local target=classes.FactoryItem.init(prototyper.util.find("items","iron-ore","item"), "product",
                prototyper.util.find("qualities",fixture.output or "normal"))
            target.definition.amount=1; factory:insert(target)
            local line=classes.Line.init(prototyper.util.find("recipes","impostor-iron-ore"))
            factory.top_floor:insert(line)
            line:change_machine_to_proto(player,helpers.find_machine("test-quality-miner"))
            line.machine.quality_proto=prototyper.util.find("qualities",fixture.quality)
            if fixture.module then
                line.machine.module_set:insert(classes.Module.init(
                    prototyper.util.find("modules",fixture.module,"quality"),1,normal))
                line.machine:summarize_effects()
            end
            solver.update(player,factory)
            local effects=actual.entity.effects or {}
            assert(helpers.approx(line.total_effects.quality/MAGIC_NUMBERS.effect_precision,
                effects.quality or 0))
            assert(helpers.approx(line.total_effects.productivity/MAGIC_NUMBERS.effect_precision,
                actual.entity.productivity_bonus), "Mining productivity must match the actual drill")
            local products,ingredients=quality.build(line.recipe,player.force,line.total_effects)
            local expected=0
            for _,item in ipairs(products) do expected=expected+item.amount end
            assert(helpers.approx(expected,1+actual.entity.productivity_bonus))
            for _,item in ipairs(ingredients) do
                assert(item.type~="item" and item.quality==nil,
                    "A mineral deposit must not become a qualified item input")
            end
            local speed=6*(1+(effects.speed or 0))
            local predicted=(game.tick-start_tick)/60*speed/prototypes.entity["iron-ore"].mineable_properties.mining_time*expected
            assert(math.abs(total-predicted)<=2*expected,
                "Real mining output must match the planned rate within two mining operations: "
                ..total.." versus "..predicted..", fixture="..index..", productivity="
                ..actual.entity.productivity_bonus..", status="..tostring(actual.entity.status))
            assert(not line.recipe.proto.can_set_quality and line.recipe.quality_proto.name=="normal")
            if fixture.output then
                assert(not factory.top_floor.solver_error and helpers.approx(target.amount,1))
                for _,item in ipairs(products) do assert(item.quality==fixture.output) end
            end
        end
        assert(count(miners[1].inventory)==count(miners[2].inventory)
            and count(miners[1].inventory)==count(miners[3].inventory),
            "Quality alone must redistribute ore without changing total output")

        local uncommon=prototyper.util.find("qualities","uncommon")
        local factory=classes.Factory.init("quality-mining-chain","simplex")
        district:insert(factory); lib.context.set(player,factory)
        local target=classes.FactoryItem.init(prototyper.util.find("items","iron-plate","item"), "product",uncommon)
        target.definition.amount=1; factory:insert(target)
        local consumer=classes.Line.init(prototyper.util.find("recipes","iron-plate"))
        consumer.recipe.quality_proto=uncommon
        factory.top_floor:insert(consumer)
        consumer:change_machine_to_proto(player,helpers.find_machine("electric-furnace"))
        local producer=classes.Line.init(prototyper.util.find("recipes","impostor-iron-ore"))
        factory.top_floor:insert(producer)
        producer:change_machine_to_proto(player,helpers.find_machine("electric-mining-drill"))
        local module=classes.Module.init(prototyper.util.find("modules","quality-module","quality"),1,normal)
        producer.machine.module_set:insert(module)
        producer.machine:summarize_effects()
        solver.update(player,factory)
        local rolls=prototypes.quality.normal.get_roll_chances(
            producer.total_effects.quality/MAGIC_NUMBERS.effect_precision,player.force)
        local rate=producer.machine:get_speed()/producer.recipe.proto.energy
            *(1+producer.total_effects.speed/MAGIC_NUMBERS.effect_precision)
            *(1+producer.total_effects.productivity/MAGIC_NUMBERS.effect_precision)
        local expected_machines=1/(rate*rolls.uncommon)
        local function check_chain()
            assert(not factory.top_floor.solver_error and helpers.approx(target.amount,1))
            assert(helpers.approx(producer.machine.amount,expected_machines))
            local surplus=0
            for _,item in pairs(factory.top_floor.products) do
                if item.proto.name=="iron-ore" and item.quality_proto.name=="normal" then surplus=item.amount end
            end
            assert(helpers.approx(surplus,rolls.normal/rolls.uncommon))
            local supplied=0
            for _,item in pairs(consumer.ingredients) do
                if item.proto.name=="iron-ore" then
                    assert(item.quality_proto.name=="uncommon"); supplied=supplied+item.amount
                end
            end
            assert(helpers.approx(supplied,1))
            for _,item in pairs(factory.top_floor.ingredients) do
                assert(item.proto.name~="iron-ore", "The smelter must use mined ore without an external ore import")
                if item.proto.type=="entity" then assert(item.quality_proto==nil) end
            end
        end
        check_chain()
        factory.top_floor:move(producer,consumer,"previous")
        solver.update(player,factory); check_chain()

        factory:remove(target)
        factory.top_floor:remove(consumer)
        local ore_target=classes.FactoryItem.init(prototyper.util.find("items","iron-ore","item"), "product",uncommon)
        ore_target.definition.amount=1; factory:insert(ore_target)
        producer.machine.module_set:remove(module); producer.machine:summarize_effects()
        solver.update(player,factory)
        assert(ore_target.amount==0 and factory.top_floor.solver_error=="quality_target_unsatisfied",
            "A normal mining drill without quality modules must not meet an improved ore target")
        factory:remove(ore_target); factory:insert(target)
        factory.top_floor:insert(consumer)
        producer.machine.module_set:insert(module); producer.machine:summarize_effects()
        solver.update(player,factory); check_chain()
        context.quality_mining={factory=factory,producer=producer}
    end
}
