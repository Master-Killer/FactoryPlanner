---@diagnostic disable

local helpers=require("helpers")
local options=script and require("options") or {}
return {check=function(context)
    local c,player=context.classes,game.players[1]
    if not player.force.is_quality_unlocked("rare") then player.force.research_all_technologies() end
    local old_bonus=player.force.mining_drill_productivity_bonus
    player.force.mining_drill_productivity_bonus=0
    local district=c.District.init();lib.globals.player_table(player).realm:insert(district)
    local factory=c.Factory.init("quality-coal-electricity","simplex")
    district:insert(factory);lib.context.set(player,factory)
    local normal=prototyper.util.find("qualities","normal")
    local uncommon=prototyper.util.find("qualities","uncommon")
    local rare=prototyper.util.find("qualities","rare")
    local target=c.FactoryItem.init(prototyper.util.find("items","custom-electric-power","entity"))
    target.definition.amount=1e6;factory:insert(target)
    local function line(recipe,machine)
        local result=c.Line.init(prototyper.util.find("recipes",recipe))
        factory.top_floor:insert(result)
        result:change_machine_to_proto(player,helpers.find_machine(machine))
        return result
    end
    local mining=line("impostor-coal","electric-mining-drill")
    mining.machine.module_set:insert(c.Module.init(prototyper.util.find("modules","quality-module","quality"),3,rare))
    mining.machine:summarize_effects()
    local electricity=line("impostor-electricity","steam-engine")
    electricity.machine.fuel.temperature=165
    local boiler=line("impostor-boil-water-15-100-steam-165","boiler")
    boiler.machine.fuel:set_proto(prototyper.util.find("fuels","coal",boiler.machine.proto.burner.combined_category),player)
    boiler.machine.fuel.quality_proto=uncommon
    boiler.recipe.temperatures.water=15
    factory:set_flow_constraint("item/coal","free")
    factory:set_flow_constraint("item@8:uncommon/coal","balance")
    solver.update(player,factory)
    assert(factory.top_floor.solver_error,
        "Uncommon coal alone must not power its own quality mining when its energy is insufficient")
    local normal_boiler=c.Line.unpack(boiler:pack(false))
    normal_boiler.machine.fuel.quality_proto=normal;factory.top_floor:insert(normal_boiler);normal_boiler:validate(player)
    factory:set_flow_constraint("item/coal","balance")
    solver.update(player,factory)
    assert(not factory.top_floor.solver_error and helpers.approx(target.amount,1e6),
        "Burning both coal qualities must satisfy the net electricity goal")
    assert(boiler.machine.fuel.amount>0 and normal_boiler.machine.fuel.amount>0)
    for _,item in pairs(factory.top_floor.ingredients) do
        assert(item.proto.name~="coal","Balanced coal must be mined on site, never imported")
    end
    for _,item in pairs(factory.top_floor.byproducts) do
        assert(item.proto.name~="coal" or item.quality_proto.name~="normal" and item.quality_proto.name~="uncommon",
            "Both balanced coal qualities must be consumed without a surplus")
    end
    if options.screenshots and options.filter~="" then
        factory:set_flow_constraint("item@8:uncommon/coal",nil)
        solver.update(player,factory)
        factory.last_recipe_line_id=boiler.id
        main_dialog.rebuild(player,false);lib.gui.run_refresh(player,"all")
        local root=lib.globals.main_elements(player).main_frame
        root.visible=true;root.location={24,24}
        game.take_screenshot{player=player,show_gui=true,force_render=true,
            resolution={player.display_resolution.width,player.display_resolution.height},path="quality-ui/coal-power.png"}
    end
    player.force.mining_drill_productivity_bonus=old_bonus
end}
