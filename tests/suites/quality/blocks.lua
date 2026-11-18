---@diagnostic disable
local helpers=require("helpers")
local options=script and require("options") or {}
local structures=script and require("__factoryplanner__.backend.calculation.structures")
return {check=function(context)
    local c,player=context.classes,game.players[1]
    local district=c.District.init();lib.globals.player_table(player).realm:insert(district)
    local f=c.Factory.init("Native quality blocks","gaussian");district:insert(f);lib.context.set(player,f)
    f:set_adjustable_blocks(true)
    f.quality_future_mode=true
    local quality=prototyper.util.find("qualities","uncommon")
    local circuits=c.Floor.init(2,"sequential");f.top_floor:insert(circuits)
    local science=c.Floor.init(2,"gaussian");f.top_floor:insert(science)
    local function line(floor,name,furnace)
        local l=c.Line.init(prototyper.util.find("recipes",name));floor:insert(l)
        l.recipe.quality_proto=quality
        l:change_machine_to_proto(player,helpers.find_machine(furnace and "electric-furnace" or "assembling-machine-2"))
        return l
    end
    local red=line(circuits,"advanced-circuit")
    local green=line(circuits,"electronic-circuit")
    line(circuits,"copper-cable");line(circuits,"copper-plate",true)
    line(science,"logistic-science-pack");line(science,"automation-science-pack")
    line(science,"inserter");line(science,"transport-belt");line(science,"iron-gear-wheel")
    local function target(name,n)
        local t=c.FactoryItem.init(prototyper.util.find("items",name,"item"),"product",quality)
        t.definition={type="amount",amount=n};f:insert(t);return t
    end
    local logistic,automation,red_target=target("logistic-science-pack",1),target("automation-science-pack",1),target("advanced-circuit",1)
    for _,name in ipairs{"electronic-circuit","advanced-circuit","copper-plate","copper-cable"} do
        local key=structures.pack_item{type="item",name=name,quality="uncommon"}
        f:set_flow_constraint(key,"balance");circuits:set_flow_constraint(key,"output")
    end
    science:set_flow_constraint(structures.pack_item{type="item",name="automation-science-pack",quality="uncommon"},"output")
    local function solve()
        solver.update(player,f)
        assert(not f.top_floor.solver_error,tostring(f.top_floor.solver_error))
    end
    solve()
    assert(helpers.approx(logistic.amount,1) and helpers.approx(automation.amount,1) and helpers.approx(red_target.amount,1))
    local previous_green,previous_red=green.machine.amount,red.machine.amount
    logistic.definition.amount=2;solve()
    assert(green.machine.amount>previous_green and helpers.approx(red.machine.amount,previous_red))
    -- Independent quality identities must not satisfy each other's demand.
    green.recipe.quality_proto=prototyper.util.find("qualities","normal")
    solver.update(player,f);assert(f.top_floor.solver_error)
    green.recipe.quality_proto=quality;solve()
    local imported,err=lib.porter.process_export_string(player,lib.porter.generate_export_string({f}))
    assert(imported and not err)
    local copy=imported.factories[1]
    assert(copy.adjustable_blocks and copy.top_floor.first.simplex_flow_constraints[structures.pack_item{
        type="item",name="electronic-circuit",quality="uncommon"}]=="output")
    -- Weights remain stored and have no effect in the common calculation.
    circuits.simplex_item_weights={{proto=prototyper.util.find("items","copper-plate","item"),weight=5}}
    local baseline=green.machine.amount;solve();assert(helpers.approx(green.machine.amount,baseline))
    f:set_quantity_total(true,60);solve()
    assert(helpers.approx(logistic.amount,120) and f.quantity_total)
    f:set_quantity_total(false,60);solve();assert(helpers.approx(logistic.amount,2))
    lib.context.set(player,f);main_dialog.rebuild(player,false);lib.gui.run_refresh(player,"all")
    assert(circuits.simplex_item_weights[1].weight==5)
    if options.screenshots then
        lib.context.set(player,circuits)
        local state=lib.globals.ui_state(player)
        state.block_flow_selections=state.block_flow_selections or {}
        state.block_flow_selections[circuits.id]={factory_id=f.id,item_key=structures.pack_item{
            type="item",name="electronic-circuit",quality="uncommon"}}
        lib.gui.run_refresh(player,"all")
        local frame=lib.globals.main_elements(player).main_frame
        frame.visible=true;frame.location={24,24}
        script.on_nth_tick(604,function()
            script.on_nth_tick(604,nil)
            game.take_screenshot{player=player,show_gui=true,force_render=true,
                resolution={player.display_resolution.width,player.display_resolution.height},path="quality-ui/adjustable-native-quality.png"}
        end)
    end
end}
