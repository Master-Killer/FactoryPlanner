---@diagnostic disable
local options=require("__factoryplanner-test__.options")
local Factory=require("__factoryplanner__.backend.data.Factory")
local Floor=require("__factoryplanner__.backend.data.Floor")
local Line=require("__factoryplanner__.backend.data.Line")
local FactoryItem=require("__factoryplanner__.backend.data.FactoryItem")
local District=require("__factoryplanner__.backend.data.District")
local Tableau=require("__factoryplanner__.backend.calculation.SimplexTableau")
local original=Tableau.solve
local numeric,rows,columns
function Tableau:solve(...)
    rows,columns=#self.solution,#self.matrix
    numeric=helpers.create_profiler()
    local result=original(self,...)
    numeric.stop()
    return result
end
return function()
    local player=game.players[1]
    local district=District.init();lib.globals.player_table(player).realm:insert(district)
    for _,size in ipairs{10,50,100} do
        for _,depth in ipairs{1,3,6} do
            local f=Factory.init("blocks-profile","simplex");district:insert(f);lib.context.set(player,f)
            f:set_adjustable_blocks(options.blocks)
            local floor=f.top_floor
            for i=1,size do
                if options.blocks and i<=depth then
                    local child=Floor.init(floor.level+1,"simplex");floor:insert(child);floor=child
                end
                local line=Line.init(prototyper.util.find("recipes","validation-recipe-"..i))
                floor:insert(line)
                line:change_machine_to_proto(player,prototyper.util.find("machines","validation-machine","crafting"))
            end
            local target=FactoryItem.init(prototyper.util.find("items","validation-item-"..size,"item"),"product")
            target.definition.amount=1;f:insert(target)
            for sample=-1,5 do
                f:clear_solver_cache()
                local timer=helpers.create_profiler();solver.update(player,f);timer.stop()
                assert(not f.top_floor.solver_error and math.abs(target.amount-1)<1e-6,tostring(f.top_floor.solver_error))
                if sample>0 then
                    log({"","FP_BLOCK_METRIC ",size," ",depth," ",sample," ",rows," ",columns," ",timer," ",numeric})
                end
            end
        end
    end
    log("FP_BLOCK_PERFORMANCE_PASS")
end
