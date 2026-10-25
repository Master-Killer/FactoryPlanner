---@diagnostic disable
local helpers = require('helpers')
local options = require('options')
local export = require('suite.asteroid-export')
local profiles = require('__factoryplanner__.backend.handlers.asteroid_profiles')

local function amount(items, name)
    local sum = 0
    for _, item in pairs(items) do if item.proto.name == name then sum = sum + item.amount end end
    return sum
end
local function attach(c, player, factory)
    local district = c.District.init()
    district.location_proto = prototyper.util.find("locations", "space-platform")
        or prototyper.util.find("locations", "universal")
    lib.globals.player_table(player).realm:insert(district)
    district:insert(factory)
    lib.context.set(player,factory)
end
local function line(c, player, factory, name)
    local recipe = assert(prototyper.util.find('recipes',name), name)
    local l = c.Line.init(recipe)
    factory.top_floor:insert(l)
    assert(l:change_machine_to_default(player))
    return l
end

return {
    catalog={check=function()
        local generated, errors = profiles.generate(prototypes)
        assert(#errors==0, errors[1] and errors[1].reason)
        local count=0
        for _, profile in ipairs(generated) do
            local recipe = prototyper.util.find('recipes','impostor-asteroid-'..profile.kind..'-'..profile.name)
            assert(recipe and not recipe.can_set_quality)
            if profile.kind == 'route' then
                assert(recipe.group.sprite == 'entity/thruster' and recipe.sprite == 'entity/thruster',
                    'Route collection uses the thruster icon')
            end
            local total=0
            local row={'ASTEROID_PROFILE',profile.kind,profile.name}
            for _,product in ipairs(recipe.products) do
                total=total+product.amount
                row[#row+1]=product.name..'='..string.format('%.6f',product.amount*100)..'%'
            end
            assert(helpers.approx(total,1))
            log(table.concat(row,' | '));count=count+1
        end
        assert(count>=15,'Official orbit/route catalog incomplete: '..count)
        local resolve=profiles.resolver(prototypes)
        assert(helpers.approx(resolve('entity','small-metallic-asteroid')['metallic-asteroid-chunk'],2))
        assert(helpers.approx(resolve('entity','medium-metallic-asteroid')['metallic-asteroid-chunk'],6))
        assert(helpers.approx(resolve('entity','big-metallic-asteroid')['metallic-asteroid-chunk'],18))
        assert(helpers.approx(resolve('entity','huge-metallic-asteroid')['metallic-asteroid-chunk'],54))
        assert(helpers.approx(profiles.integrate{{distance=1,probability=0},{distance=0,probability=0},
            {distance=0.3,probability=10}},5))
        assert(helpers.approx(profiles.influence_area(0.2),0.1))
        assert(helpers.approx(profiles.influence_area(2),0.75))
        local catalog={item={a={}},asteroid_chunk={a={mineable_properties={products={{type='item',name='a',amount=1}}}}},entity={}}
        catalog.entity.x={type='asteroid',dying_trigger_effect={{type='create-asteroid-chunk',asteroid_name='a',probability=0.5,
            repeat_count=2,offsets={{0,0},{1,1},{2,2}}}}}
        assert(profiles.resolver(catalog)('entity','x').a==3)
        catalog.entity.x.dying_trigger_effect={{type='create-entity',entity_name='x'}}
        assert(not profiles.resolver(catalog)('entity','x'))
        catalog.entity.x.dying_trigger_effect={{type='script',effect_id='custom-fragments'}}
        assert(not profiles.resolver(catalog)('entity','x'))
        catalog.space_location={missing={name='missing',asteroid_spawn_definitions={{type='entity',asteroid='x',probability=1}}}}
        local generated, errors=profiles.generate(catalog)
        assert(#generated==0 and #errors==1 and errors[1].name=='missing')
        catalog.asteroid_chunk.a.mineable_properties.products={{type='item',name='a',amount_min=2,amount_max=4,
            extra_count_fraction=0.5,independent_probability=0.5,shared_probability={min=0.2,max=0.6}}}
        assert(helpers.approx(profiles.resolver(catalog)('asteroid-chunk','a').a,0.7))
        catalog.space_location={empty={name='empty',asteroid_spawn_definitions={{type='entity',asteroid='x',probability=0}}}}
        generated, errors=profiles.generate(catalog)
        assert(#generated==0 and #errors==0)

    end},
    factory={check=function(context)
        local c,player=context.classes,game.players[1]
        player.force.research_all_technologies()
        local imported,err=lib.porter.process_export_string(player,export);assert(imported,err)
        local factory=imported.factories[1];attach(c,player,factory)
        assert(factory:validate(player))
        line(c,player,factory,'impostor-asteroid-orbit-nauvis')
        solver.update(player,factory)
        assert(not factory.top_floor.solver_error,tostring(factory.top_floor.solver_error))
        assert(helpers.approx(factory.first.amount,100))
        for _,item in pairs(factory.top_floor.ingredients) do assert(not item.proto.spatial and not item.proto.name:find('asteroid%-chunk')) end
        local collector
        for l in factory.top_floor:iterator() do
            if l.recipe.proto.asteroid_stage=='collection' then collector=l
            elseif not l.recipe.proto.asteroid_stage then
                assert(l.machine.quality_proto.name=='rare')
                assert(l.machine.module_set:count()==1)
            end
        end
        assert(collector and collector.machine.amount>0)
        assert(lib.availability.is_recipe_unlocked(player.force,collector.recipe.proto))
        local packed=collector:pack(false)
        local copied=c.Line.unpack(packed);factory.top_floor:insert(copied)
        assert(copied:validate(player) and copied.machine.proto.asteroid_collector)
        factory.top_floor:remove(copied)
        packed.recipe.proto.name='impostor-collect-removed'
        local missing=c.Line.unpack(packed);factory.top_floor:insert(missing)
        assert(not missing:validate(player));factory.top_floor:remove(missing)
        factory.space_context={kind='route',name='nauvis-vulcanus'};solver.update(player,factory)
        assert(not factory.top_floor.solver_error and helpers.approx(factory.first.amount,100))
        factory.space_context={kind='orbit',name='nauvis'};solver.update(player,factory)
        main_dialog.rebuild(player,false);compact_dialog.rebuild(player,false);lib.gui.run_refresh(player,'all')
    end},
    balance={check=function(context)
        local c,player=context.classes,game.players[1]
        player.force.research_all_technologies()
        local factory=c.Factory.init('Asteroid collection','simplex');attach(c,player,factory)
        local targets={}
        for _,entry in ipairs{{'metallic',0.5},{'carbonic',0.5},{'oxide',1/6}} do
            local target=c.FactoryItem.init(prototyper.util.find('items',entry[1]..'-asteroid-chunk','item'))
            target.definition.amount=entry[2];factory:insert(target);targets[#targets+1]=target
        end
        line(c,player,factory,'impostor-asteroid-orbit-nauvis');solver.update(player,factory)
        assert(not factory.top_floor.solver_error,tostring(factory.top_floor.solver_error))
        for _,target in ipairs(targets) do assert(target.amount>=target.definition.amount-1e-6) end
        for _,item in pairs(factory.top_floor.ingredients) do assert(not item.proto.spatial) end
        assert(next(factory.top_floor:get_component_data().machines))
        for _,engine in ipairs{'sequential','gaussian','simplex'} do
            local other=c.Factory.init('One fragment',engine);attach(c,player,other)
            local t=c.FactoryItem.init(targets[1].proto);t.definition.amount=0.5;other:insert(t)
            line(c,player,other,'impostor-asteroid-orbit-nauvis');solver.update(player,other)
            assert(not other.top_floor.solver_error,engine..': '..tostring(other.top_floor.solver_error))
            local productive=false
            for l in other.top_floor:iterator() do productive=productive or l.machine.amount>0 end
            assert(helpers.approx(t.amount,0.5) and productive)
        end
        attach(c,player,factory)
        local encoded=lib.porter.generate_export_string({factory})
        local imported,err=lib.porter.process_export_string(player,encoded);assert(imported,err)
        local restored=imported.factories[1];attach(c,player,restored)
        assert(restored:validate(player));solver.update(player,restored)
        for product in restored:iterator() do assert(product.amount>=product.definition.amount-1e-6) end
        assert(restored.top_floor.first.machine.proto.asteroid_collector)
        local collection=factory.top_floor.first
        collection.active=false;solver.update(player,factory);assert(collection.machine.amount==0)
        collection.active=true;solver.update(player,factory);assert(collection.machine.amount>0)
        lib.context.set(player,factory)
        main_dialog.rebuild(player,false);compact_dialog.rebuild(player,false);lib.gui.run_refresh(player,'all')
    end}
}
