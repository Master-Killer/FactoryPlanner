---@diagnostic disable
local helpers = require('helpers')
local options = require('options')
local export = require('suite.asteroid-export')
local chain = require('__factoryplanner__.backend.handlers.asteroid_chain')
local function attach(c,player,factory)
    local district=c.District.init()
    district.location_proto=prototyper.util.find('locations','nauvis')
    lib.globals.player_table(player).realm:insert(district)
    district:insert(factory);lib.context.set(player,factory)
end
local function add(c,player,factory,name)
    local line=c.Line.init(assert(prototyper.util.find('recipes',name),name))
    factory.top_floor:insert(line);line.recipe:apply_temperature_defaults(player)
    assert(line:change_machine_to_default(player));return line
end
local function fragment_inputs(factory)
    for _,item in pairs(factory.top_floor.ingredients) do
        assert(not item.proto.name:find('asteroid%-chunk') and not item.proto.spatial,
            'Unexpected external fragment: '..item.proto.name)
    end
end
return {check=function(context)
    local c,player=context.classes,game.players[1]
    player.force.research_all_technologies()
    -- The user's actual export, retaining rare machines/modules and the 100 science/s target.
    local imported,err=lib.porter.process_export_string(player,export);assert(imported,err)
    local factory=imported.factories[1];attach(c,player,factory)
    assert(factory:validate(player))
    local original={}
    for line in factory.top_floor:iterator() do original[line.id]={quality=line.machine.quality_proto.name,modules=line.machine.module_set:count()} end
    local old=add(c,player,factory,'impostor-asteroid-orbit-nauvis')
    old.comment='Original collection comment'
    local legacy_export=lib.porter.generate_export_string({factory})
    local legacy_import=assert(lib.porter.process_export_string(player,legacy_export)).factories[1]
    attach(c,player,legacy_import);assert(legacy_import:validate(player));solver.update(player,legacy_import)
    assert(legacy_import.space_context.name=='nauvis' and helpers.approx(legacy_import.first.amount,100))
    for l in legacy_import.top_floor:iterator() do assert(not l.machine.proto.virtual_source) end
    attach(c,player,factory)
    solver.update(player,factory)
    assert(factory.space_context.kind=='orbit' and factory.space_context.name=='nauvis')
    assert(not factory.top_floor.solver_error,tostring(factory.top_floor.solver_error))
    assert(helpers.approx(factory.first.amount,100),'Science target '..factory.first.amount)
    fragment_inputs(factory)
    local collector, count
    count=0
    for line in factory.top_floor:iterator() do
        assert(not line.recipe.proto.asteroid_collection and line.recipe.proto.asteroid_stage~='arrivals')
        if original[line.id] then
            assert(line.machine.quality_proto.name==original[line.id].quality)
            assert(line.machine.module_set:count()==original[line.id].modules)
        elseif line.recipe.proto.asteroid_stage=='collection' then
            count=count+1;collector=line
            assert(line.machine.amount>0)
        end
    end
    assert(count==3)
    local comment_preserved=false
    for l in factory.top_floor:iterator() do comment_preserved=comment_preserved or l.comment=='Original collection comment' end
    assert(comment_preserved)
    -- The obsolete source from 2.2.32 is removed even in an already assembled chain.
    add(c,player,factory,'impostor-asteroid-arrivals')
    solver.update(player,factory)
    for line in factory.top_floor:iterator() do assert(not line.machine.proto.virtual_source) end
    assert(helpers.approx(factory.first.amount,100))
    -- No manual estimate is present and old calibration fields cannot change the result.
    local before=collector.machine.amount
    collector.machine.collector_distance=100;collector.machine.collector_utilization=0.1;collector.machine.collector_rate=0.001
    solver.update(player,factory);assert(helpers.approx(collector.machine.amount,before))
    lib.gui.open_dialog(player,{dialog='machine',modal_data={machine_id=collector.machine.id}})
    local elements=lib.globals.modal_elements(player)
    assert(not elements.collector_rate and not elements.collector_distance and not elements.collector_utilization)
    lib.gui.close_dialog(player,'cancel')
    -- The actual fragment picker must offer recovery, not the old global sources.
    local item=prototyper.util.find('items','oxide-asteroid-chunk','item')
    lib.gui.open_dialog(player,{dialog='recipe',modal_data={production_type='produce',product_id=item.id,
        category_id=item.category_id,quality_name='normal'}})
    local relevant=lib.globals.modal_data(player).relevant_recipes
    local recovery=false
    for _,entry in ipairs(relevant) do
        assert(not entry.proto.asteroid_collection and entry.proto.asteroid_stage~='arrivals')
        if entry.proto.name=='impostor-collect-oxide-asteroid-chunk' then recovery=true end
    end
    assert(recovery,'Fragment recovery missing from the real picker')
    lib.gui.close_dialog(player,'cancel')
    -- Context selection through the visible header controls the calculation directly.
    main_dialog.rebuild(player,true);lib.gui.run_refresh(player,'all')
    local header=lib.globals.main_elements(player).production_bar.space_context
    assert(header.visible)
    GUI_HANDLERS.choose_factory_space_context.handler(player,{}, {})
    elements=lib.globals.modal_elements(player)
    local choices=lib.globals.modal_data(player).space_contexts
    for index,choice in pairs(choices) do
        if choice.kind=='route' and choice.name=='nauvis-vulcanus' then elements.space_context.selected_index=index end
    end
    lib.gui.close_dialog(player,'submit')
    assert(factory.space_context.kind=='route' and factory.space_context.name=='nauvis-vulcanus')
    assert(not factory.top_floor.solver_error,tostring(factory.top_floor.solver_error))
    assert(helpers.approx(factory.first.amount,100))
    fragment_inputs(factory)
    -- Switching back restores the orbit without adding or changing any recipe.
    factory.space_context={kind='orbit',name='nauvis'};solver.update(player,factory)
    assert(helpers.approx(factory.first.amount,100))
    local encoded=lib.porter.generate_export_string({factory})
    local restored=assert(lib.porter.process_export_string(player,encoded)).factories[1]
    attach(c,player,restored);assert(restored:validate(player));solver.update(player,restored)
    assert(restored.space_context.name=='nauvis' and helpers.approx(restored.first.amount,100))
    fragment_inputs(restored)
    factory=restored
    -- Existing flow policies cannot silently import unavailable space resources.
    local impossible=add(c,player,factory,'impostor-destroy-huge-oxide-asteroid-gun-turret-firearm-magazine')
    solver.update(player,factory)
    assert(impossible:get_blocker()=='incompatible_environment' and impossible.machine.amount==0)
    factory.top_floor:remove(impossible)
    solver.update(player,factory)
    local nested=c.Factory.init('Nested orbit collection','simplex');attach(c,player,nested)
    local nested_target=c.FactoryItem.init(prototyper.util.find('items','metallic-asteroid-chunk','item'))
    nested_target.definition.amount=0.5;nested:insert(nested_target)
    local subfloor=c.Floor.init(2,'simplex');nested.top_floor:insert(subfloor)
    local nested_source=c.Line.init(prototyper.util.find('recipes','impostor-asteroid-orbit-nauvis'))
    subfloor:insert(nested_source);nested_source:change_machine_to_default(player)
    assert(nested:validate(player));solver.update(player,nested)
    assert(not nested.top_floor.solver_error,tostring(nested.top_floor.solver_error))
    assert(helpers.approx(nested.first.amount,0.5),'Nested source migration '..nested.first.amount)
    fragment_inputs(nested)
    -- New factories use the same workflow; choosing a context is the only setup required.
    for _,engine in ipairs{'sequential','gaussian','simplex'} do
        local other=c.Factory.init('Automatic collection '..engine,engine);attach(c,player,other)
        local target=c.FactoryItem.init(prototyper.util.find('items','metallic-asteroid-chunk','item'))
        target.definition.amount=0.5;other:insert(target)
        local line=add(c,player,other,'impostor-collect-metallic-asteroid-chunk')
        solver.update(player,other);assert(line:get_blocker()=='unconfigured_environment')
        other.space_context={kind='orbit',name='nauvis'};solver.update(player,other)
        assert(not other.top_floor.solver_error,engine..' '..tostring(other.top_floor.solver_error))
        assert(helpers.approx(target.amount,0.5) and line.machine.amount>0)
        fragment_inputs(other)
    end
    attach(c,player,factory)
    factory.name='Science spatiale — collecte automatique'
    lib.globals.preferences(player).timescale=1
    main_dialog.rebuild(player,true);compact_dialog.rebuild(player,false);lib.gui.run_refresh(player,'all')
    if options.screenshots then
        lib.globals.preferences(player).pause_on_interface=false;game.tick_paused=false
        for line in factory.top_floor:iterator() do if line.recipe.proto.asteroid_stage=='collection' then collector=line;break end end
        local start=game.tick
        local function capture(name)
            game.take_screenshot{player=player,force_render=true,path='asteroid-workflow/'..name..'.png',
                resolution={player.display_resolution.width,player.display_resolution.height},show_gui=true}
        end
        script.on_event(defines.events.on_tick,function(event)
            local tick=event.tick-start
            if tick==6 then
                local frame=lib.globals.main_elements(player).main_frame
                frame.visible=true;frame.location={24,24};player.opened=frame
            elseif tick==12 then capture('science')
            elseif tick==20 then lib.gui.open_dialog(player,{dialog='machine',modal_data={machine_id=collector.machine.id}})
            elseif tick==28 then capture('collector')
            elseif tick==34 then
                lib.gui.close_dialog(player,'cancel')
                local item=prototyper.util.find('items','oxide-asteroid-chunk','item')
                lib.gui.open_dialog(player,{dialog='recipe',modal_data={production_type='produce',product_id=item.id,
                    category_id=item.category_id,quality_name='normal'}})
            elseif tick==42 then capture('picker')
            elseif tick==48 then lib.gui.close_dialog(player,'cancel');GUI_HANDLERS.choose_factory_space_context.handler(player,{}, {})
            elseif tick==56 then capture('context')
            elseif tick==62 then lib.gui.close_dialog(player,'cancel')
            end
        end)
    end
end}
