---@diagnostic disable

local options=require("__factoryplanner-test__.options")
require("__factoryplanner__.backend.handlers.prototyper")
local Factory=require("__factoryplanner__.backend.data.Factory")
local FactoryItem=require("__factoryplanner__.backend.data.FactoryItem")
local District=require("__factoryplanner__.backend.data.District")
local Line=require("__factoryplanner__.backend.data.Line")
local Module=require("__factoryplanner__.backend.data.Module")

local original=prototyper.build
local generation_index=0
prototyper.build=function()
    local timer=helpers.create_profiler()
    original()
    timer.stop()
    generation_index=generation_index+1
    log({"","FP_H_METRIC generation ",options.mode," 0 ",generation_index," ",timer})
end

return function()
    local player=game.players[1]
    player.force.research_all_technologies()
    local district=District.init(); lib.globals.player_table(player).realm:insert(district)
    for _,size in ipairs{10,50,100} do
        local factory=Factory.init("performance-"..size,"simplex")
        district:insert(factory); lib.context.set(player,factory)
        factory.quality_future_mode=options.quality
        local target=FactoryItem.init(prototyper.util.find("items","validation-item-"..size,"item"), "product",
            options.quality and prototyper.util.find("qualities","uncommon") or nil)
        target.definition.amount=1; factory:insert(target)
        for index=1,size do
            local line=Line.init(prototyper.util.find("recipes","validation-recipe-"..index))
            factory.top_floor:insert(line)
            line:change_machine_to_proto(player,prototyper.util.find("machines","validation-machine","crafting"))
            if options.quality then
                line.machine.module_set:insert(Module.init(prototyper.util.find("modules","quality-module","quality"),1,
                    prototyper.util.find("qualities","normal")))
                line.machine:summarize_effects()
            end
        end
        for sample=-2,5 do
            factory:clear_solver_cache()
            local timer=helpers.create_profiler()
            solver.update(player,factory)
            timer.stop()
            assert(not factory.top_floor.solver_error and math.abs(target.amount-1)<1e-6)
            if sample>0 then log({"","FP_H_METRIC solve ",options.mode," ",size," ",sample," ",timer}) end
            local ui=helpers.create_profiler()
            main_dialog.rebuild(player,true); compact_dialog.rebuild(player,false)
            lib.gui.run_refresh(player,"all")
            ui.stop()
            if sample>0 then log({"","FP_H_METRIC ui ",options.mode," ",size," ",sample," ",ui}) end
        end
    end
    log("FP_H_PERFORMANCE_PASS")
end
