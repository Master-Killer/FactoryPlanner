---@diagnostic disable

local helpers = require("helpers")
local structures = script and require("__factoryplanner__.backend.calculation.structures")

local function amount(items, name, quality)
    for _, item in pairs(items) do
        if item.proto.name == name and (item.quality_proto and item.quality_proto.name or "normal") == quality then
            return item.amount
        end
    end
    return 0
end

return {
    setup=function()
        data:extend{
            {type="recipe", name="test-flow-pair", enabled=true, energy_required=1,
                icon="__base__/graphics/icons/iron-plate.png",
                ingredients={{type="item", name="iron-ore", amount=1}},
                results={{type="item", name="iron-plate", amount=1, quality_min="rare", quality_max="rare"},
                    {type="item", name="copper-plate", amount=1, quality_min="rare", quality_max="rare"}}},
            {type="recipe", name="test-flow-consumer", enabled=true, energy_required=1,
                ingredients={{type="item", name="iron-plate", amount=1},
                    {type="item", name="copper-plate", amount=2}},
                results={{type="item", name="iron-gear-wheel", amount=1}}}
        }
    end,
    check=function(context)
        local c, player = context.classes, game.players[1]
        player.force.research_all_technologies()
        local district = c.District.init(); lib.globals.player_table(player).realm:insert(district)
        local factory = c.Factory.init("explicit-quality-flows", "simplex")
        district:insert(factory); lib.context.set(player, factory)
        local rare = prototyper.util.find("qualities", "rare")
        local target = c.FactoryItem.init(prototyper.util.find("items", "iron-gear-wheel", "item"), rare)
        target.definition.amount=1; factory:insert(target)
        local producer = c.Line.init(prototyper.util.find("recipes", "test-flow-pair"))
        local consumer = c.Line.init(prototyper.util.find("recipes", "test-flow-consumer"))
        consumer.recipe.quality_proto=rare
        for _, line in ipairs{producer, consumer} do
            factory.top_floor:insert(line)
            line:change_machine_to_proto(player, helpers.find_machine("assembling-machine-2"))
        end
        local iron = structures.pack_item{type="item", name="iron-plate", quality="rare"}
        local copper = structures.pack_item{type="item", name="copper-plate", quality="rare"}
        solver.update(player, factory)
        assert(helpers.approx(target.amount,1) and helpers.approx(amount(factory.top_floor.byproducts,"iron-plate","rare"),1))
        assert(amount(factory.top_floor.ingredients,"copper-plate","rare")==0,
            "The default must keep internally produced qualified flows closed to imports")

        factory:set_flow_constraint(iron,"balance")
        solver.update(player, factory)
        assert((factory.top_floor.solver_error=="flow_target_unsatisfied" or factory.top_floor.solver_error=="no_solution") and target.amount==0, "Closed status="..tostring(factory.top_floor.solver_error).."; target="..target.amount)
        assert(factory.simplex_flow_constraints[iron]=="balance", "An impossible plan must preserve the choice")
        factory:set_flow_constraint(copper,"input")
        solver.update(player, factory)
        assert(not factory.top_floor.solver_error and helpers.approx(target.amount,1))
        assert(amount(factory.top_floor.byproducts,"iron-plate","rare")==0
            and helpers.approx(amount(factory.top_floor.ingredients,"copper-plate","rare"),1),
            "An explicit copper input must replace the iron surplus")

        factory:set_flow_constraint(copper,"output")
        solver.update(player, factory)
        assert((factory.top_floor.solver_error=="flow_target_unsatisfied" or factory.top_floor.solver_error=="no_solution") and target.amount==0,
            "Output-only must not silently authorize an import")
        factory:set_flow_constraint(copper,"free")
        solver.update(player, factory)
        assert(not factory.top_floor.solver_error and helpers.approx(target.amount,1))
        assert(helpers.approx(amount(factory.top_floor.ingredients,"copper-plate","rare"),1))
        assert(amount(factory.top_floor.byproducts,"copper-plate","rare")==0,
            "A free flow must not create a simultaneous artificial import and export")

        local inactive = "item@8:uncommon/copper-plate"
        factory:set_flow_constraint(inactive,"balance")
        solver.update(player, factory)
        assert(helpers.approx(target.amount,1), "A setting for another quality must not constrain rare copper")
        local clone = factory:clone(player)
        assert(clone.simplex_flow_constraints[iron]=="balance" and clone.simplex_flow_constraints[inactive]=="balance")
        clone:set_flow_constraint(copper,nil)
        assert(factory.simplex_flow_constraints[copper]=="free", "Cloning must not share the settings table")
        local imported, err=lib.porter.process_export_string(player,lib.porter.generate_export_string({factory}))
        assert(imported and not err and imported.factories[1].simplex_flow_constraints[copper]=="free",
            "Export and import must preserve the policies")

        local subfloor = c.Floor.init(2,"simplex")
        factory.top_floor:replace(producer,subfloor); subfloor:insert(producer)
        solver.update(player,factory)
        assert(not factory.top_floor.solver_error and helpers.approx(target.amount,1))
        assert(helpers.approx(amount(factory.top_floor.ingredients,"copper-plate","rare"),1),
            "Plan policies must also apply to the external balance of a proportional subfloor")
        factory.top_floor:set_solver("gaussian",true); solver.update(player,factory)
        assert(factory.top_floor.solver_error and target.amount==0)
        factory.top_floor:set_solver("simplex",true); solver.update(player,factory)
        assert(helpers.approx(target.amount,1))
        factory:set_flow_constraint(iron,nil); factory:set_flow_constraint(copper,nil)
        factory:set_flow_constraint(inactive,nil); solver.update(player,factory)
        assert(helpers.approx(amount(factory.top_floor.byproducts,"iron-plate","rare"),1),
            "Returning to defaults must restore the original balance")
        context.quality_flows={factory=factory,producer=producer,consumer=consumer,iron=iron,copper=copper}
    end
}
