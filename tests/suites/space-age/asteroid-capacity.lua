---@diagnostic disable
local helpers=require('helpers')
local chain=require('__factoryplanner__.backend.handlers.asteroid_chain')
return {check=function(context)
    local c,player=context.classes,game.players[1]
    player.force.research_all_technologies()
    local district=c.District.init()
    lib.globals.player_table(player).realm:insert(district)
    local function factory(name)
        local f=c.Factory.init(name,'simplex');district:insert(f);lib.context.set(player,f);return f
    end
    local function add(f,name)
        local line=c.Line.init(assert(prototyper.util.find('recipes',name),name));f.top_floor:insert(line)
        assert(line:change_machine_to_default(player));return line
    end
    local function target(f,name,amount)
        local t=c.FactoryItem.init(prototyper.util.find('items',name..'-asteroid-chunk','item'))
        t.definition.amount=amount;f:insert(t);return t
    end
    local f=factory('Capacity requirement')
    local t=target(f,'metallic',1);t.definition={type='machines',machine_count=3}
    local collector=add(f,'impostor-collect-asteroids')
    add(f,'impostor-space-orbit-nauvis-chunks');solver.update(player,f)
    assert(not f.top_floor.solver_error,tostring(f.top_floor.solver_error))
    assert(helpers.approx(collector.machine.amount,3),'Shared machine limit '..collector.machine.amount)
    local rate=1/chain.collector_cycle(prototypes.entity['asteroid-collector'],
        prototypes.quality[collector.machine.quality_proto.name])
    assert(helpers.approx(t.amount,3*rate))
    assert(collector.machine_requirement.count==3)
    -- An incomplete branch does not invalidate unrelated, fully supplied collection.
    local unsupported=add(f,'impostor-destroy-small-oxide-asteroid-gun-turret-firearm-magazine')
    solver.update(player,f)
    assert(not f.top_floor.solver_error and helpers.approx(t.amount,3*rate))
    assert(unsupported.machine.amount==0 and unsupported:get_status()=="missing_spatial_source")
    -- Actual 2.2.33 plans consolidate their three old material rows on load/update.
    local legacy=factory('Three old collectors');target(legacy,'metallic',1)
    legacy.space_context={kind='orbit',name='nauvis'}
    for _,name in ipairs{'carbonic','metallic','oxide'} do add(legacy,'impostor-collect-'..name..'-asteroid-chunk') end
    solver.update(player,legacy)
    assert(not legacy.space_context and not legacy.top_floor.solver_error)
    local count=0
    for line in legacy.top_floor:iterator() do if line.recipe.proto.shared_collection then count=count+1 end end
    assert(count==1)
    local nested=factory('Old collection subfloor');target(nested,'metallic',1)
    local subfloor=c.Floor.init(2,'simplex');nested.top_floor:insert(subfloor)
    local old=c.Line.init(prototyper.util.find('recipes','impostor-asteroid-orbit-nauvis'))
    subfloor:insert(old);old:change_machine_to_default(player)
    solver.update(player,nested)
    assert(not nested.top_floor.solver_error and helpers.approx(nested.first.amount,1))
    assert(nested.top_floor.first.class=='Line' and nested.top_floor.first.recipe.proto.shared_collection)
    -- Shared collection can supply an ordinary defining recipe inside a subfloor.
    local grouped=factory('Crushing subfloor')
    local ore=c.FactoryItem.init(prototyper.util.find('items','iron-ore','item'))
    ore.definition.amount=1;grouped:insert(ore)
    local production=c.Floor.init(2,'simplex');grouped.top_floor:insert(production)
    for _,name in ipairs{'metallic-asteroid-crushing','impostor-collect-asteroids','impostor-space-orbit-nauvis-chunks'} do
        local line=c.Line.init(prototyper.util.find('recipes',name));production:insert(line)
        assert(line:change_machine_to_default(player))
    end
    solver.update(player,grouped)
    assert(not grouped.top_floor.solver_error and helpers.approx(ore.amount,1))
    assert(grouped.top_floor.first.class=='Floor')
    for _,item in pairs(grouped.top_floor.ingredients) do assert(not item.proto.name:find('asteroid%-chunk')) end
    -- A missing provenance cannot silently become an imported inventory fragment.
    local missing=factory('Missing provenance');local missing_target=target(missing,'metallic',1)
    add(missing,'impostor-collect-asteroids');solver.update(player,missing)
    assert(missing.top_floor.solver_error and missing_target.amount==0)
    for _,item in pairs(missing.top_floor.ingredients) do assert(not item.proto.name:find('asteroid%-chunk')) end
end}
