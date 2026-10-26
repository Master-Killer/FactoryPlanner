---@diagnostic disable
local helpers=require('helpers')
local chain=require('__factoryplanner__.backend.handlers.asteroid_chain')
local function attach(c,player,factory)
    local district=c.District.init();district.location_proto=prototyper.util.find('locations','space-platform')
    lib.globals.player_table(player).realm:insert(district);district:insert(factory);lib.context.set(player,factory)
end
local function add(c,player,factory,name)
    local line=c.Line.init(assert(prototyper.util.find('recipes',name),name));factory.top_floor:insert(line)
    line.recipe:apply_temperature_defaults(player);assert(line:change_machine_to_default(player));return line
end
local function amount(items,name)
    local value=0
    for _,item in pairs(items) do if item.proto.name==name then value=value+item.amount end end
    return value
end
return {check=function(context)
    local c,player=context.classes,game.players[1]
    player.force.research_all_technologies()
    player.force.set_ammo_damage_modifier('bullet',0)
    player.force.set_turret_attack_modifier('gun-turret',0)
    player.force.set_gun_speed_modifier('bullet',0)
    local found
    for _,weapon in ipairs(chain.weapons(prototypes)) do
        if weapon.ammo=='firearm-magazine' and weapon.turret=='gun-turret' then found=weapon end
    end
    assert(found)
    assert(chain.shots(prototypes.entity['small-metallic-asteroid'],found,player.force,prototypes.quality.normal)==20)
    assert(chain.shots(prototypes.entity['medium-metallic-asteroid'],found,player.force,prototypes.quality.normal)==89)
    -- Controlled encounter input isolates the military chain from orbital spawn proportions.
    local environment=assert(prototyper.util.find('recipes','impostor-space-route-nauvis-vulcanus-medium'))
    local native=chain.environment{kind='route',name='nauvis-vulcanus'}
    local weights,main,ends=native.weights,native.route_weights,native.endpoint_weights
    native.weights={[chain.name('asteroid','medium-metallic-asteroid')]=0.01}
    native.route_weights=native.weights;native.endpoint_weights={}
    local ok,err=xpcall(function()
        local last,collector,small
        for _,engine in ipairs{'sequential','gaussian','simplex'} do
            local factory=c.Factory.init('Controlled defence '..engine,engine);attach(c,player,factory)

            local target=c.FactoryItem.init(prototyper.util.find('items','metallic-asteroid-chunk','item'))
            target.definition.amount=6;factory:insert(target)
            collector=add(c,player,factory,'impostor-collect-asteroids')
            small=add(c,player,factory,'impostor-destroy-small-metallic-asteroid-gun-turret-firearm-magazine')
            local medium=add(c,player,factory,'impostor-destroy-medium-metallic-asteroid-gun-turret-firearm-magazine')
            add(c,player,factory,'impostor-space-route-nauvis-vulcanus-medium')
            solver.update(player,factory)
            assert(not factory.top_floor.solver_error,engine..' '..tostring(factory.top_floor.solver_error))
            assert(helpers.approx(target.amount,6))
            assert(helpers.approx(amount(factory.top_floor.ingredients,'firearm-magazine'),14.9))
            assert(helpers.approx(small.machine.amount,6) and helpers.approx(medium.machine.amount,8.9))
            assert(collector.machine.amount>=6*chain.collector_cycle(prototypes.entity['asteroid-collector'],prototypes.quality.normal))
            local components=factory.top_floor:get_component_data()
            assert(components.machines['asteroid-collector-normal'] and components.machines['gun-turret-normal'])
            collector.machine.quality_proto=prototyper.util.find('qualities','legendary');solver.update(player,factory)
            assert(collector.machine.amount>0)
            local imported=assert(lib.porter.process_export_string(player,lib.porter.generate_export_string({factory})))
            local restored=imported.factories[1];attach(c,player,restored);assert(restored:validate(player));solver.update(player,restored)
            assert(helpers.approx(restored.first.amount,6))
            small.active=false;solver.update(player,factory);assert(small.machine.amount==0)
            small.active=true;last=factory
        end
        attach(c,player,last)
        player.force.set_ammo_damage_modifier('bullet',1);player.force.set_gun_speed_modifier('bullet',1)
        solver.update(player,last);assert(amount(last.top_floor.ingredients,'firearm-magazine')<14.9)
        assert(small.machine.amount<6)
        player.force.set_ammo_damage_modifier('bullet',0);player.force.set_gun_speed_modifier('bullet',0)
        small.machine.ammo_quality='legendary';solver.update(player,last)
        assert(not last.top_floor.solver_error,tostring(last.top_floor.solver_error))
        assert(amount(last.top_floor.ingredients,'firearm-magazine')<14.9)
        small.machine.ammo_quality=nil
        player.force.set_ammo_damage_modifier('bullet',-1);solver.update(player,last)
        assert(small:get_status()=='ineffective_weapon')
        player.force.set_ammo_damage_modifier('bullet',0);solver.update(player,last)
        assert(not small.ineffective_weapon)
        local ammo=add(c,player,last,'firearm-magazine')
        ammo:change_machine_to_proto(player,prototyper.util.find('machines','assembling-machine-1',ammo.recipe.proto.combined_category))
        ammo.machine.quality_proto=prototyper.util.find('qualities','normal')
        local thrust=c.FactoryItem.init(prototyper.util.find('items','custom-thrust','entity'))
        thrust.definition.amount=6120;last:insert(thrust)
        add(c,player,last,'impostor-propulsion-thruster-80');solver.update(player,last)
        assert(not last.top_floor.solver_error and helpers.approx(thrust.amount,6120))
        assert(helpers.approx(amount(last.top_floor.ingredients,'firearm-magazine'),0))
        assert(helpers.approx(amount(last.top_floor.ingredients,'iron-plate'),59.6))
        lib.gui.open_dialog(player,{dialog='machine',modal_data={machine_id=small.machine.id}})
        assert(lib.globals.modal_elements(player).ammo_quality.elem_value=='normal')
        lib.gui.close_dialog(player,'cancel')
    end,debug.traceback)
    native.weights,native.route_weights,native.endpoint_weights=weights,main,ends
    assert(ok,err)
end}
