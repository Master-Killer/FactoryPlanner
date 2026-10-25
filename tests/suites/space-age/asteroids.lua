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
        local collection=line(c,player,factory,'impostor-asteroid-orbit-nauvis')
        solver.update(player,factory)
        assert(not factory.top_floor.solver_error,tostring(factory.top_floor.solver_error))
        assert(helpers.approx(factory.first.amount,100) and collection.production_ratio>0, 'Target='..factory.first.amount..'; collection='..collection.production_ratio..'; location='..factory.parent.location_proto.name)
        for _,item in pairs(factory.top_floor.ingredients) do
            assert(not item.proto.name:find('asteroid%-chunk'),'External fragments must be replaced by collection')
        end
        for l in factory.top_floor:iterator() do
            if l~=collection then
                assert(l.machine.quality_proto.name=='rare','Original machines must keep their quality')
                assert(l.machine.module_set:count()==1,'Original modules must remain')
            end
        end
        assert(lib.availability.is_recipe_unlocked(player.force,collection.recipe.proto))
        assert(lib.get_factoriopedia_proto(collection.recipe.proto)==prototypes.space_location.nauvis)
        local packed=collection:pack(false)
        local copied=c.Line.unpack(packed);factory.top_floor:insert(copied)
        assert(copied:validate(player) and copied.machine.proto.virtual_source)
        factory.top_floor:remove(copied)
        -- Removing the source prototype must invalidate, not select another orbit.
        packed.recipe.proto.name='impostor-asteroid-orbit-removed'
        local missing=c.Line.unpack(packed);factory.top_floor:insert(missing)
        assert(not missing:validate(player))
        factory.top_floor:remove(missing)
        local old=collection.recipe.proto
        collection.recipe.proto=prototyper.util.find('recipes','impostor-asteroid-route-nauvis-vulcanus')
        collection.recipe:build_items();solver.update(player,factory)
        assert(not factory.top_floor.solver_error and helpers.approx(factory.first.amount,100))
        collection.recipe.proto=old;collection.recipe:build_items();solver.update(player,factory)
        main_dialog.rebuild(player,false);compact_dialog.rebuild(player,false);lib.gui.run_refresh(player,'all')
        if options.screenshots then
            lib.globals.preferences(player).pause_on_interface=false;game.tick_paused=false
            local root=lib.globals.main_elements(player).main_frame
            root.visible=true;root.location={24,24}
            local start_tick=game.tick
            local steps={}
            local function capture(name)
                game.take_screenshot{player=player,force_render=true,path='asteroid-ui/'..name..'.png',
                    resolution={player.display_resolution.width,player.display_resolution.height},show_gui=true}
            end
            steps[12]=function()
                capture('main')
            end
            steps[24]=function()
                local item=prototyper.util.find('items','metallic-asteroid-chunk','item')
                lib.gui.open_dialog(player,{dialog='recipe',modal_data={production_type='produce',product_id=item.id,
                    category_id=item.category_id,quality_name='normal'}})
                lib.globals.modal_elements(player).modal_frame.force_auto_center()
            end
            steps[36]=function()
                capture('picker')
            end
            steps[48]=function()
                lib.gui.close_dialog(player,'cancel')
                main_dialog.rebuild(player,false)
                root=lib.globals.main_elements(player).main_frame
                root.visible=true;root.location={24,24}
            end
            steps[60]=function()
                capture('table')
            end
            steps[64]=function()
                root.visible=false
                local frame=lib.globals.ui_state(player).compact_elements.compact_frame
                frame.visible=true;frame.location={24,24}
                lib.gui.run_refresh(player,'all')
            end
            steps[72]=function() capture('compact') end
            script.on_event(defines.events.on_tick,function(event)
                local step=steps[event.tick-start_tick]
                if step then step() end
                if event.tick-start_tick>=75 then script.on_event(defines.events.on_tick,nil) end
            end)
        end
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
        local collection=line(c,player,factory,'impostor-asteroid-orbit-nauvis')
        solver.update(player,factory)
        assert(not factory.top_floor.solver_error,tostring(factory.top_floor.solver_error))
        for _,target in ipairs(targets) do assert(target.amount >= target.definition.amount - 1e-6,target.proto.name.." got="..tostring(target.amount).." expected="..target.definition.amount.." collection="..collection.production_ratio) end
        assert(helpers.approx(collection.production_ratio,1.5),'Expected 90 fragments/min: '..collection.production_ratio)
        assert(helpers.approx(amount(factory.top_floor.products,'metallic-asteroid-chunk'),0.75))
        assert(helpers.approx(amount(factory.top_floor.products,'oxide-asteroid-chunk'),0.25))
        assert(not next(factory.top_floor:get_component_data().machines),'Virtual source must not be built')
        assert(not collection.machine:uses_effects() and not collection:uses_beacon_effects())
        for _,engine in ipairs{'sequential','gaussian','simplex'} do
            -- One target is an unambiguous compatible case for all three engines.
            local other=c.Factory.init('One fragment',engine);attach(c,player,other)
            local t=c.FactoryItem.init(targets[1].proto);t.definition.amount=0.5;other:insert(t)
            local l=line(c,player,other,'impostor-asteroid-orbit-nauvis')
            solver.update(player,other)
            assert(not other.top_floor.solver_error,engine..': '..tostring(other.top_floor.solver_error))
            assert(helpers.approx(t.amount,0.5) and helpers.approx(l.production_ratio,1))
        end
        attach(c,player,factory)
        local encoded=lib.porter.generate_export_string({factory})
        local imported,err=lib.porter.process_export_string(player,encoded);assert(imported,err)
        local restored=imported.factories[1];attach(c,player,restored)
        assert(restored:validate(player))
        solver.update(player,restored)
        assert(helpers.approx(restored.top_floor.first.production_ratio,1.5))
        assert(restored.top_floor.first.machine.proto.virtual_source)
        collection.active=false;solver.update(player,factory)
        assert(collection.production_ratio==0)
        collection.active=true;solver.update(player,factory)
        assert(helpers.approx(collection.production_ratio,1.5))
        lib.context.set(player,factory)
        main_dialog.rebuild(player,false);compact_dialog.rebuild(player,false)
        lib.gui.run_refresh(player,'all')

    end}
}
