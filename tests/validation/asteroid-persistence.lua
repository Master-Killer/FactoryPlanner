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
                    local kind=expected.recipe:find('impostor%-asteroid%-orbit%-') and 'orbit' or 'route'
                    local name=kind=='orbit' and 'nauvis' or 'nauvis-vulcanus'
                    assert(not factory.space_context, 'Origins must be recipes after the actual load')
                    local collectors, origins = 0, 0
                    for line in factory.top_floor:iterator() do
                        local recipe = line.recipe.proto
                        assert(not recipe.asteroid_collection and recipe.asteroid_stage~='arrivals')
                        if recipe.shared_collection then collectors=collectors+1 end
                        if recipe.space_origin then
                            assert(recipe.space_origin.kind==kind and recipe.space_origin.name==name)
                            origins=origins+1
                        end
                    end
                    assert(collectors==1 and origins>0, 'One shared collector and explicit origins must survive loading')
                    solver.update(player,factory)
                    assert(not factory.top_floor.solver_error and close(factory.first.amount,100))
                    local counts={}
                    for line in factory.top_floor:iterator() do
                        if line.recipe.proto.asteroid_stage then counts[line.recipe.proto.name]=line.machine.amount
                        else assert(line.machine.quality_proto.name=='rare') end
                    end
                    solver.update(player,factory)
                    for line in factory.top_floor:iterator() do
                        local amount=counts[line.recipe.proto.name]
                        if amount then assert(close(line.machine.amount,amount),'Repeated solve must preserve automatic collector counts') end
                    end
                    for _,item in pairs(factory.top_floor.ingredients) do
                        assert(not item.proto.spatial and not item.proto.name:find('asteroid%-chunk'), 'No external asteroid fragments')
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
