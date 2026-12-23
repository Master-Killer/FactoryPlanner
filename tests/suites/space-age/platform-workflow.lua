---@diagnostic disable
local h=require('helpers')
local provenance=script and require('__factoryplanner__.backend.handlers.asteroid_provenance')
local physics=require('__factoryplanner__.backend.handlers.space_platform')
local function add(c,p,f,name)
    local line=c.Line.init(assert(prototyper.util.find('recipes',name),name))
    f.top_floor:insert(line);line.recipe:apply_temperature_defaults(p);line:change_machine_to_default(p);return line
end
return {check=function(context)
    local c,p=context.classes,game.players[1]
    p.force.research_all_technologies()
    local f=c.Factory.init('Physical platform','simplex')
    local d=c.District.init();d.location_proto=prototyper.util.find('locations','space-platform')
    lib.globals.player_table(p).realm:insert(d);d:insert(f);lib.context.set(p,f)
    local t=c.FactoryItem.init(prototyper.util.find('items','oxide-asteroid-chunk','item'))
    t.definition.amount=1;f:insert(t)
    local collector=add(c,p,f,'impostor-collect-asteroids')
    local choice=assert(prototyper.util.find('recipes','impostor-space-route-nauvis-fulgora-chunks'))
    provenance.add(p,f.top_floor,choice)
    local thruster=add(c,p,f,'impostor-propulsion-thruster-80')
    thruster.machine.quality_proto=prototyper.util.find('qualities','normal')
    solver.update(p,f)
    log('PLATFORM_TEST '..tostring(f.top_floor.solver_error)..' target='..t.amount..' speed='..f._platform_solution.speed..' engine='..thruster.machine.amount..' collectors='..collector.machine.amount)
    assert(not f.top_floor.solver_error,tostring(f.top_floor.solver_error))
    assert(h.approx(t.amount,1));assert(f._platform_solution.speed>0 and thruster.machine.amount>0)
    local required_speed=f._platform_solution.speed
    local measured_model=physics.model(f)
    measured_model.machine.platform_free_axis='fixed'
    measured_model.machine.platform_speed=required_speed
    measured_model.machine.platform_collection={oxide=0.25}
    solver.update(p,f)
    assert(h.approx(t.amount,0.25), 'Measured collection ceiling '..t.amount)
    assert(f.top_floor.solver_error=='platform_capacity')
    for _, item in pairs(f.top_floor.ingredients) do
        assert(item.proto.name~='oxide-asteroid-chunk','Measured collection must not be completed by imports')
    end
    measured_model.machine.platform_collection=nil
    measured_model.machine.platform_free_axis='speed'
    solver.update(p,f)
    local thrust=c.FactoryItem.init(prototyper.util.find('items','custom-thrust','entity'))
    thrust.definition={type='machines',machine_count=3};f:insert(thrust)
    solver.update(p,f)
    log('PLATFORM_FIXED '..tostring(f.top_floor.solver_error)..' target='..t.amount..' speed='..f._platform_solution.speed..' engine='..thruster.machine.amount)
    assert(not f.top_floor.solver_error,tostring(f.top_floor.solver_error))
    assert(h.approx(thruster.machine.amount,3))
    assert(h.approx(f._platform_solution.speed,physics.speed(3*6120,physics.parameters(f))))
    assert(f._platform_solution.speed>required_speed)
    local speed=f._platform_solution.speed
    t.definition.amount=100;solver.update(p,f)
    assert(t.amount>0 and t.amount<100,'Finite actual throughput '..t.amount)
    assert(h.approx(thruster.machine.amount,3))
    assert(h.approx(f._platform_solution.speed,speed))
    local model=physics.model(f)
    model.machine.platform_mass=2000;solver.update(p,f)
    assert(f._platform_solution.speed<speed,'More mass must reduce speed at fixed thrust')
    model.machine.platform_mass=1000;model.machine.platform_free_axis='width'
    t.definition.amount=5;solver.update(p,f)
    assert(not f.top_floor.solver_error,tostring(f.top_floor.solver_error))
    assert(h.approx(t.amount,5) and f._platform_solution.width>20)
    assert(h.approx(thruster.machine.amount,3))
    local restored=assert(lib.porter.process_export_string(p,lib.porter.generate_export_string({f}))).factories[1]
    d:insert(restored);assert(restored:validate(p));lib.context.set(p,restored);solver.update(p,restored)
    assert(not restored.top_floor.solver_error,tostring(restored.top_floor.solver_error))
    local settings=physics.parameters(restored)
    assert(settings.mass==1000 and settings.free_axis=='width')
    main_dialog.rebuild(p,true);compact_dialog.rebuild(p,false);lib.gui.run_refresh(p,'all')
    lib.gui.open_dialog(p,{dialog='machine',modal_data={machine_id=physics.model(restored).machine.id}})
    assert(lib.globals.modal_elements(p).platform_axis.selected_index==2)
    lib.gui.close_dialog(p,'cancel')

    -- The ice crusher draws 50 chunks/min from collection with no external chunk supply.
    local orbit=c.Factory.init('Orbital consumption target','simplex')
    d:insert(orbit);lib.context.set(p,orbit)
    local draw=c.FactoryItem.init(t.proto,'ingredient')
    draw.definition.amount=50/60;orbit:insert(draw)
    local recovery=add(c,p,orbit,'impostor-collect-asteroids')
    add(c,p,orbit,'oxide-asteroid-crushing')
    provenance.add(p,orbit.top_floor,assert(prototyper.util.find('recipes','impostor-space-orbit-nauvis-chunks')))
    physics.model(orbit).machine.platform_width=1200
    local previous_rate=game.map_settings.asteroids.spawning_rate
    game.map_settings.asteroids.spawning_rate=1
    solver.update(p,orbit)
    game.map_settings.asteroids.spawning_rate=previous_rate
    assert(not orbit.top_floor.solver_error,tostring(orbit.top_floor.solver_error))
    assert(h.approx(draw.amount,50/60),'Internal consumption '..draw.amount)
    assert(orbit._platform_solution.length==1998,'Orbital length '..orbit._platform_solution.length)
    assert(recovery.machine.amount>0)
    for _, item in pairs(orbit.top_floor.ingredients) do
        assert(item.proto.name~='oxide-asteroid-chunk','The target must be supplied by collection')
    end
end}
