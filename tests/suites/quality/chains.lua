---@diagnostic disable

local helpers = require("helpers")

local function amount(items, name, quality)
    for _,item in pairs(items) do
        if item.proto.name==name and (item.quality_proto and item.quality_proto.name or "normal")==quality then
            return item.amount
        end
    end
    return 0
end

return {
    setup=function()
        data:extend{
            {type="module",name="test-quality-ten-module",icon="__quality__/graphics/icons/quality-module.png",
                localised_name="Test quality module (+10%)",
                category="quality",tier=1,stack_size=50,effect={quality=0.1}},
            {type="module",name="test-quality-quarter-module",icon="__quality__/graphics/icons/quality-module.png",
                localised_name="Test quality module (+25%)",
                category="quality",tier=1,stack_size=50,effect={quality=0.25}},
            {type="recipe",name="test-quality-plate",enabled=true,energy_required=1,
                ingredients={{type="item",name="iron-ore",amount=1}},
                results={{type="item",name="iron-plate",amount=1}}},
            {type="recipe",name="test-quality-gear",enabled=true,energy_required=1,
                ingredients={{type="item",name="iron-plate",amount=2}},
                results={{type="item",name="iron-gear-wheel",amount=1}}},
            {type="recipe",name="test-quality-recycle",enabled=true,energy_required=1,
                ingredients={{type="item",name="iron-plate",amount=1}},
                results={{type="item",name="iron-plate",amount=1,independent_probability=0.25}}}
        }
    end,
    check=function(context)
        local classes,player=context.classes,game.players[1]
        local district=classes.District.init()
        lib.globals.player_table(player).realm:insert(district)
        local factory=classes.Factory.init("quality-chain","simplex")
        district:insert(factory); lib.context.set(player,factory)
        local normal=prototyper.util.find("qualities","normal")
        local uncommon=prototyper.util.find("qualities","uncommon")
        local function line(name,quality,module)
            local result=classes.Line.init(prototyper.util.find("recipes",name))
            result.recipe.quality_proto=quality
            factory.top_floor:insert(result)
            result:change_machine_to_proto(player,helpers.find_machine("test-quality-oracle-machine"))
            if module then
                result.machine.module_set:insert(classes.Module.init(
                    prototyper.util.find("modules",module,"quality"),1,normal))
                result.machine:summarize_effects()
            end
            return result
        end
        local target=classes.FactoryItem.init(prototyper.util.find("items","iron-gear-wheel","item"), "product",uncommon)
        target.definition.amount=1; factory:insert(target)
        local consumer=line("test-quality-gear",uncommon)
        local producer=line("test-quality-plate",normal,"test-quality-ten-module")
        solver.update(player,factory)
        assert(factory.top_floor.solver_error==nil, tostring(factory.top_floor.solver_error))
        assert(helpers.approx(target.amount,1) and helpers.approx(producer.machine.amount,20)
            and helpers.approx(consumer.machine.amount,1),"Coproduct reuse must supply the exact uncommon demand")
        assert(helpers.approx(amount(factory.top_floor.products,"iron-plate","normal"),18))
        assert(amount(factory.top_floor.ingredients,"iron-plate","uncommon")==0,
            "An internally produced quality must not be imported")
        assert(helpers.approx(amount(factory.top_floor.ingredients,"iron-ore","normal"),20))

        -- Moving the producer ahead of the consumer previously enabled an intermediate import.
        factory.top_floor:move(producer,consumer,"previous")
        solver.update(player,factory)
        assert(helpers.approx(producer.machine.amount,20) and helpers.approx(target.amount,1),
            "Quality balance must be independent of the displayed order")

        local recycler=line("test-quality-recycle",normal,"test-quality-quarter-module")
        solver.update(player,factory)
        local expected_producers=2/(0.1+0.9*0.0625/0.8125)
        assert(helpers.approx(producer.machine.amount,expected_producers)
            and helpers.approx(recycler.machine.amount,expected_producers*0.9/0.8125),
            "Dissipative recycling must balance the two quality flows simultaneously")
        assert(amount(factory.top_floor.ingredients,"iron-plate","uncommon")==0
            and amount(factory.top_floor.ingredients,"iron-plate","normal")==0)

        local subfloor=classes.Floor.init(2,"simplex")
        factory.top_floor:replace(producer,subfloor)
        subfloor:insert(producer)
        solver.update(player,factory)
        assert(not factory.top_floor.solver_error and not subfloor.solver_error)
        assert(helpers.approx(producer.machine.amount,expected_producers)
            and helpers.approx(recycler.machine.amount,expected_producers*0.9/0.8125)
            and helpers.approx(target.amount,1),
            "A proportional producer subfloor must preserve qualified coefficients")

        factory.top_floor:remove(recycler)
        subfloor:insert(recycler)
        solver.update(player,factory)
        assert(not factory.top_floor.solver_error and not subfloor.solver_error)
        assert(helpers.approx(producer.machine.amount,expected_producers)
            and helpers.approx(recycler.machine.amount,expected_producers*0.9/0.8125)
            and helpers.approx(target.amount,1),
            "Recycling inside a proportional subfloor must preserve its exact quality balance")

        factory.top_floor:set_solver("gaussian",true)
        solver.update(player,factory)
        assert(factory.top_floor.solver_error=="quality_requires_simplex" and target.amount==0
            and producer.machine.amount==0,"Unsupported solvers must clear obsolete quality results")
        factory.top_floor:set_solver("simplex",true)
        solver.update(player,factory)
        assert(helpers.approx(target.amount,1))

        target.quality_proto=prototyper.util.find("qualities","legendary")
        solver.update(player,factory)
        assert(target.amount==0 and factory.top_floor.solver_error=="quality_target_unsatisfied",
            "Producing other qualities must not satisfy an impossible target")

        -- Self-recycling consumes the normal item but can supply a higher-quality target.
        main_dialog.rebuild(player, false)
        local plate = prototyper.util.find("items", "iron-plate", "item")
        local preferences = lib.globals.preferences(player)
        local ignored = preferences.ignore_recycling_recipes
        preferences.ignore_recycling_recipes = false
        lib.gui.open_dialog(player, {dialog="recipe", modal_data={production_type="produce",
            product_id=plate.id, category_id=plate.category_id, quality_name="uncommon"}})
        local found = false
        for _, recipe in pairs(lib.globals.modal_data(player).relevant_recipes) do
            if recipe.proto.name == "test-quality-recycle" then found = true end
        end
        assert(found, "The quality recipe picker must retain net-consuming self-recycling recipes")
        lib.gui.close_dialog(player, "cancel")
        preferences.ignore_recycling_recipes = ignored
    end
}
