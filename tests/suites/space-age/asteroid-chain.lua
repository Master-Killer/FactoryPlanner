---@diagnostic disable
local helpers = require('helpers')
local options = require('options')
local chain = require('__factoryplanner__.backend.handlers.asteroid_chain')
local function attach(c, player, factory)
    local district = c.District.init()
    district.location_proto = prototyper.util.find('locations','space-platform')
    lib.globals.player_table(player).realm:insert(district)
    district:insert(factory);lib.context.set(player,factory)
end
local function add(c, player, factory, name)
    local line = c.Line.init(assert(prototyper.util.find('recipes',name),name))
    factory.top_floor:insert(line)
    assert(line:change_machine_to_default(player))
    return line
end
local function amount(items, name)
    local total=0
    for _,item in pairs(items) do if item.proto.name==name then total=total+item.amount end end
    return total
end
return {check=function(context)
    local c,player=context.classes,game.players[1]
    player.force.research_all_technologies()
    player.force.set_ammo_damage_modifier('bullet',0)
    player.force.set_turret_attack_modifier('gun-turret',0)
    player.force.set_gun_speed_modifier('bullet',0)
    local weapons=chain.weapons(prototypes)
    assert(#weapons>=3,'Missing direct-hit weapon profiles: '..#weapons)
    local found
    for _,weapon in ipairs(weapons) do if weapon.ammo=='firearm-magazine' and weapon.turret=='gun-turret' then found=weapon end end
    assert(found)
    assert(chain.shots(prototypes.entity['small-metallic-asteroid'],found,player.force,prototypes.quality.normal)==20)
    assert(chain.shots(prototypes.entity['medium-metallic-asteroid'],found,player.force,prototypes.quality.normal)==89)
    local last, collector, small, medium
    for _,engine in ipairs{'sequential','gaussian','simplex'} do
        local factory=c.Factory.init('Defence and recovery '..engine,engine);attach(c,player,factory)
        local target=c.FactoryItem.init(prototyper.util.find('items','metallic-asteroid-chunk','item'))
        target.definition.amount=6;factory:insert(target)
        collector=add(c,player,factory,'impostor-collect-metallic-asteroid-chunk')
        small=add(c,player,factory,'impostor-destroy-small-metallic-asteroid-gun-turret-firearm-magazine')
        medium=add(c,player,factory,'impostor-destroy-medium-metallic-asteroid-gun-turret-firearm-magazine')
        solver.update(player,factory)
        assert(not factory.top_floor.solver_error,engine..': '..tostring(factory.top_floor.solver_error))
        assert(helpers.approx(target.amount,6),engine..' target '..target.amount)
        assert(helpers.approx(amount(factory.top_floor.ingredients,'firearm-magazine'),14.9),engine..' ammunition '..amount(factory.top_floor.ingredients,'firearm-magazine'))
        assert(helpers.approx(amount(factory.top_floor.ingredients,chain.name('asteroid','medium-metallic-asteroid')),1),engine..' medium input '..amount(factory.top_floor.ingredients,chain.name('asteroid','medium-metallic-asteroid'))..' ratio '..medium.production_ratio..' machines '..medium.machine.amount)
        assert(helpers.approx(small.machine.amount,6) and helpers.approx(medium.machine.amount,8.9))
        local cycle=chain.collector_cycle(prototypes.entity['asteroid-collector'],prototypes.quality.normal,10)
        assert(helpers.approx(collector.machine.amount,6*cycle))
        local components=factory.top_floor:get_component_data()
        assert(components.machines['asteroid-collector-normal'] and components.machines['gun-turret-normal'])
        collector.machine.collector_distance=5;solver.update(player,factory)
        assert(collector.machine.amount<6*cycle)
        collector.machine.quality_proto=prototyper.util.find('qualities','legendary');solver.update(player,factory)
        assert(collector.machine.amount<6*chain.collector_cycle(prototypes.entity['asteroid-collector'],prototypes.quality.normal,5))
        collector.machine.quality_proto=prototyper.util.find('qualities','normal')
        collector.machine.collector_distance=10
        factory.space_context={kind='route',name='nauvis-vulcanus'}
        local encoded=lib.porter.generate_export_string({factory})
        local imported,err=lib.porter.process_export_string(player,encoded);assert(imported,err)
        local restored=imported.factories[1];attach(c,player,restored)
        assert(restored:validate(player));solver.update(player,restored)
        assert(restored.space_context.kind=='route' and restored.space_context.name=='nauvis-vulcanus')
        assert(restored.top_floor.first.machine.collector_distance==10)
        assert(helpers.approx(amount(restored.top_floor.ingredients,'firearm-magazine'),14.9))
        small.active=false;solver.update(player,factory)
        assert(small.machine.amount==0)
        last=factory
    end
    attach(c,player,last);small.active=true
    player.force.set_ammo_damage_modifier('bullet',1)
    player.force.set_gun_speed_modifier('bullet',1)
    solver.update(player,last)
    assert(amount(last.top_floor.ingredients,'firearm-magazine')<14.9)
    assert(small.machine.amount<6)
    player.force.set_ammo_damage_modifier('bullet',0)
    player.force.set_gun_speed_modifier('bullet',0)
    small.machine.ammo_quality='legendary';solver.update(player,last)
    assert(not last.top_floor.solver_error,tostring(last.top_floor.solver_error))
    assert(amount(last.top_floor.ingredients,'firearm-magazine')<14.9)
    local has_quality=false
    for _,item in pairs(small.ingredients) do
        if item.proto.name=='firearm-magazine' then has_quality=item.quality_proto.name=='legendary' end
    end
    assert(has_quality)
    small.machine.ammo_quality=nil
    solver.update(player,last)
    -- Orbit-only direct fragments remain distinct from inventory items.
    local orbital=c.Factory.init('Orbit encounters','simplex');attach(c,player,orbital)
    local target=c.FactoryItem.init(prototyper.util.find('items','metallic-asteroid-chunk','item'))
    target.definition.amount=0.5;orbital:insert(target)
    add(c,player,orbital,'impostor-collect-metallic-asteroid-chunk')
    local arrivals=add(c,player,orbital,'impostor-asteroid-arrivals')
    assert(arrivals:get_blocker()=='unconfigured_environment')
    orbital.space_context={kind='orbit',name='nauvis'}
    assert(not arrivals:get_blocker())
    solver.update(player,orbital)
    assert(not orbital.top_floor.solver_error,tostring(orbital.top_floor.solver_error))
    assert(helpers.approx(target.amount,0.5))
    assert(not next(orbital.top_floor.ingredients) or amount(orbital.top_floor.ingredients,chain.name('chunk','metallic-asteroid-chunk'))==0)
    -- Exercise the actual factory and machine dialogs, including cancellation.
    lib.gui.open_dialog(player,{dialog='factory',modal_data={factory_id=orbital.id}})
    assert(lib.globals.modal_elements(player).space_context.selected_index>1)
    lib.gui.close_dialog(player,'submit')
    assert(orbital.space_context.name=='nauvis')
    attach(c,player,last)
    lib.gui.open_dialog(player,{dialog='machine',modal_data={machine_id=collector.machine.id}})
    assert(lib.globals.modal_elements(player).collector_distance.text=='10')
    lib.globals.modal_elements(player).collector_distance.text='4'
    lib.gui.close_dialog(player,'submit')
    assert(collector.machine.collector_distance==4)
    lib.gui.open_dialog(player,{dialog='machine',modal_data={machine_id=small.machine.id}})
    assert(lib.globals.modal_elements(player).ammo_quality.elem_value=='normal')
    lib.gui.close_dialog(player,'cancel')
    main_dialog.rebuild(player,true);compact_dialog.rebuild(player,false);lib.gui.run_refresh(player,'all')
    if options.screenshots then
        lib.globals.preferences(player).pause_on_interface=false;game.tick_paused=false
        local root=lib.globals.main_elements(player).main_frame
        root.visible=true;root.location={24,24}
        local start=game.tick
        local function capture(name)
            game.take_screenshot{player=player,force_render=true,path='asteroid-chain/'..name..'.png',
                resolution={player.display_resolution.width,player.display_resolution.height},show_gui=true}
        end
        script.on_event(defines.events.on_tick,function(event)
            local tick=event.tick-start
            if tick==6 then
                local main=lib.globals.main_elements(player).main_frame
                main.visible=true;main.location={24,24};player.opened=main
            elseif tick==12 then capture('chain')
            elseif tick==20 then lib.gui.open_dialog(player,{dialog='machine',modal_data={machine_id=collector.machine.id}})
            elseif tick==30 then capture('collector')
            elseif tick==40 then
                lib.gui.close_dialog(player,'cancel')
                lib.gui.open_dialog(player,{dialog='factory',modal_data={factory_id=last.id}})
            elseif tick==50 then capture('environment')
            elseif tick==60 then lib.gui.close_dialog(player,'cancel')
            end
        end)
    end
end}
