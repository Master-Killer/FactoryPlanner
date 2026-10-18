local District = require('__factoryplanner__.backend.data.District')
local Line = require('__factoryplanner__.backend.data.Line')
local options = require('options')
local export = require('asteroid-export')

local function close(a,b)
    return math.abs(a-b)<=1e-6*math.max(1,math.abs(b))
end

local function check()
    local player=game.players[1]
    local realm=lib.globals.player_table(player).realm
    local state=storage.asteroid_persistence
    local phase=state and 'reloaded' or 'seed'
    if not state then
        player.force.research_all_technologies()
        state={};storage.asteroid_persistence=state
        local district=District.init()
        district.location_proto=prototyper.util.find('locations','space-platform')
        realm:insert(district)
        for _,kind in ipairs{'orbit-nauvis','route-nauvis-vulcanus'} do
            local imported,err=lib.porter.process_export_string(player,export);assert(imported,err)
            local factory=imported.factories[1]
            factory.name='persistent-asteroid-'..kind
            district:insert(factory)
            assert(factory:validate(player))
            local recipe=prototyper.util.find('recipes','impostor-asteroid-'..kind)
            local source=Line.init(recipe);factory.top_floor:insert(source)
            source:change_machine_to_default(player)
            solver.update(player,factory)
            assert(not factory.top_floor.solver_error and close(factory.first.amount,100))
            state[factory.name]={recipe=recipe.name,amount=source.production_ratio}
        end
    else
        local seen=0
        for district in realm:iterator() do
            for factory in district:iterator() do
                local expected=state[factory.name]
                if expected then
                    seen=seen+1
                    assert(factory.valid and factory.parent.location_proto.name=='space-platform')
                    local source=factory.top_floor:find_last()
                    assert(source.recipe.proto.name==expected.recipe and source.machine.proto.virtual_source)
                    assert(close(source.production_ratio,expected.amount),'Saved collection flow must survive reload')
                    solver.update(player,factory)
                    assert(not factory.top_floor.solver_error and close(factory.first.amount,100))
                    assert(close(source.production_ratio,expected.amount),'Recalculation must preserve the saved balance')
                    for line in factory.top_floor:iterator() do
                        if line~=source then assert(line.machine.quality_proto.name=='rare') end
                    end
                end
            end
        end
        assert(seen==2,'Both orbit and route factories must survive the native reload')
    end
    game.server_save(options.run_id..'-'..phase)
    log('FP_H_PERSISTENCE_PASS '..phase)
end

script.on_nth_tick(20,function()
    script.on_nth_tick(20,nil)
    local ok,err=xpcall(check,debug.traceback)
    if not ok then log('FP_H_PERSISTENCE_FAILED '..err);error(err) end
end)
return function() end
