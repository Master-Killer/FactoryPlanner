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
    local imported,err=lib.porter.process_export_string(player,export);assert(imported,err)
    local factory=imported.factories[1];attach(c,player,factory);assert(factory:validate(player))
    local original={}
    for line in factory.top_floor:iterator() do original[line.id]={quality=line.machine.quality_proto.name,modules=line.machine.module_set:count()} end
    local old=add(c,player,factory,'impostor-asteroid-orbit-nauvis');old.comment='Original collection comment'
    solver.update(player,factory)
    assert(not factory.space_context)
    assert(not factory.top_floor.solver_error,tostring(factory.top_floor.solver_error))
    assert(helpers.approx(factory.first.amount,100),'Science target '..factory.first.amount)
    fragment_inputs(factory)
    local collector,source,count=nil,nil,0
    for line in factory.top_floor:iterator() do
        if original[line.id] then
            assert(line.machine.quality_proto.name==original[line.id].quality)
            assert(line.machine.module_set:count()==original[line.id].modules)
        elseif line.recipe.proto.shared_collection then count=count+1;collector=line
        elseif line.recipe.proto.asteroid_stage=='source' then source=line end
    end
    assert(count==1 and collector.machine.amount>0)
    assert(collector.comment=='Original collection comment')
    local total=0
    for _,item in pairs(collector.products) do total=total+item.amount end
    assert(total>0)
    assert(collector.machine.amount>total*chain.collector_cycle(
        prototypes.entity['asteroid-collector'],prototypes.quality[collector.machine.quality_proto.name]))
    local before=collector.machine.amount
    collector.machine.collector_distance=100;collector.machine.collector_rate=0.001
    solver.update(player,factory);assert(helpers.approx(collector.machine.amount,before))
    -- Inventory fragments offer the same multi-material collection recipe.
    for _,name in ipairs{'oxide','metallic','carbonic'} do
        local item=prototyper.util.find('items',name..'-asteroid-chunk','item')
        lib.gui.open_dialog(player,{dialog='recipe',modal_data={production_type='produce',product_id=item.id,
            category_id=item.category_id,quality_name='normal'}})
        local found=false
        for _,entry in ipairs(lib.globals.modal_data(player).relevant_recipes) do
            if entry.proto.shared_collection then found=true end
            assert(not (entry.proto.asteroid_stage=='collection' and not entry.proto.shared_collection))
        end
        assert(found);lib.gui.close_dialog(player,'cancel')
    end
    -- Floating fragments expose both orbital origins and small-asteroid destruction.
    local floating=prototyper.util.find('items',chain.name('chunk','oxide-asteroid-chunk'),'entity')
    local function open_picker(item)
        lib.gui.open_dialog(player,{dialog='recipe',modal_data={production_type='produce',product_id=item.id,
            category_id=item.category_id,quality_name='normal'}})
    end
    local function select_origin(kind, name)
        open_picker(floating)
        local choice = assert(prototyper.util.find('recipes', 'impostor-space-' .. kind .. '-' .. name .. '-chunks'))
        local button = helpers.gui.require(lib.globals.modal_elements(player).content_frame,
            {on_gui_click='pick_recipe', recipe_proto_id=choice.id})
        helpers.gui.click(player, button)
        assert(not button.valid, 'The recipe picker should close after selection')
        for line in factory.top_floor:iterator() do
            local selected = line.recipe.proto.space_origin
            if selected and selected.kind == kind and selected.name == name then return line end
        end
        error('The selected provenance was not added')
    end
    main_dialog.rebuild(player, false)
    factory.top_floor:remove(source, true)
    source = select_origin('orbit', 'nauvis')
    assert(not factory.top_floor.solver_error, tostring(factory.top_floor.solver_error))
    assert(helpers.approx(factory.first.amount, 100)); fragment_inputs(factory)
    factory.top_floor:remove(source, true)
    select_origin('route', 'nauvis-fulgora')
    local small
    for line in factory.top_floor:iterator() do
        if line.recipe.proto.asteroid_target == 'small-oxide-asteroid' then small = line end
    end
    assert(small, 'Selecting a route should add the asteroid destruction recipe')
    for line in factory.top_floor:iterator() do if line.recipe.proto.platform_model then line.machine.platform_free_axis='speed' end end
    solver.update(player,factory)
    assert(not factory.top_floor.solver_error,'USER REPRO: '..tostring(factory.top_floor.solver_error))
    assert(helpers.approx(factory.first.amount,100));fragment_inputs(factory)
    assert(small.machine.amount>0)
    -- A medium-asteroid recipe can be selected for the next size in the same picker.
    local small_item=prototyper.util.find('items',chain.name('asteroid','small-oxide-asteroid'),'entity')
    open_picker(small_item);local medium=false
    for _,entry in ipairs(lib.globals.modal_data(player).relevant_recipes) do
        medium=medium or entry.proto.asteroid_target=='medium-oxide-asteroid'
    end
    assert(medium);lib.gui.close_dialog(player,'cancel')
    local restored=assert(lib.porter.process_export_string(player,lib.porter.generate_export_string({factory}))).factories[1]
    attach(c,player,restored);assert(restored:validate(player));solver.update(player,restored)
    assert(not restored.top_floor.solver_error and helpers.approx(restored.first.amount,100))
    fragment_inputs(restored)
    -- Every ordinary crushing recipe is available in the existing utility overrides.
    for _,name in ipairs{'metallic-asteroid-crushing','carbonic-asteroid-crushing','oxide-asteroid-crushing'} do
        assert(PRODUCTIVITY_RECIPES[name],name)
    end
    lib.gui.open_dialog(player,{dialog='utility'})
    local bonus_table=lib.globals.modal_elements(player).productivity_boni_table
    local field
    for _,element in pairs(bonus_table.children) do
        if element.tags.recipe_name=='oxide-asteroid-crushing' then field=element end
    end
    assert(field,'Crushing bonus missing from utilities')
    local before_collector
    for line in restored.top_floor:iterator() do if line.recipe.proto.shared_collection then before_collector=line.machine.amount end end
    field.text='100'
    GUI_HANDLERS.productivity_bonus.handler(player,field.tags,{element=field})
    lib.gui.close_dialog(player,'cancel')
    assert(not restored.top_floor.solver_error and helpers.approx(restored.first.amount,100))
    for line in restored.top_floor:iterator() do
        if line.recipe.proto.shared_collection then assert(line.machine.amount<before_collector) end
    end
    restored.productivity_boni['oxide-asteroid-crushing']=nil;solver.update(player,restored)
    -- Three independently requested materials share one collector with unequal rates.
    for _,engine in ipairs{'sequential','gaussian','simplex'} do
        local other=c.Factory.init('Shared collection '..engine,engine);attach(c,player,other)
        for index,name in ipairs{'metallic','carbonic','oxide'} do
            local target=c.FactoryItem.init(prototyper.util.find('items',name..'-asteroid-chunk','item'))
            target.definition.amount=index;other:insert(target)
        end
        local line=add(c,player,other,'impostor-collect-asteroids')
        add(c,player,other,'impostor-space-orbit-nauvis-chunks');solver.update(player,other)
        assert(not other.top_floor.solver_error,engine..' '..tostring(other.top_floor.solver_error))
        for target in other:iterator() do assert(target.amount>=target.definition.amount-1e-6,engine..' shared mixture target') end
        assert(line.machine.amount>6*chain.collector_cycle(prototypes.entity['asteroid-collector'],
            prototypes.quality[line.machine.quality_proto.name]),engine..' arrival-limited capacity')
        fragment_inputs(other)
    end
    factory=restored;attach(c,player,factory)
    for line in factory.top_floor:iterator() do if line.recipe.proto.shared_collection then collector=line end end
    -- Reported click path: opening a destruction subfloor must calculate without crashing.
    local defence
    for line in factory.top_floor:iterator() do if line.recipe.proto.asteroid_target then defence=line;break end end
    GUI_HANDLERS.act_on_line_recipe.handler(player,{line_id=defence.id},'open_subfloor')
    assert(defence.parent.class=='Floor' and defence.parent.level==2)
    lib.context.set(player,factory.top_floor);solver.update(player,factory)
    assert(not factory.top_floor.solver_error,tostring(factory.top_floor.solver_error))
    factory.name='Science spatiale — collecte partagée'
    lib.globals.preferences(player).timescale=1
    main_dialog.rebuild(player,true);compact_dialog.rebuild(player,false);lib.gui.run_refresh(player,'all')
    assert(not lib.globals.main_elements(player).production_bar.space_context)
    if options.screenshots then
        lib.globals.preferences(player).pause_on_interface=false;game.tick_paused=false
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
            elseif tick==34 then lib.gui.close_dialog(player,'cancel');open_picker(floating)
            elseif tick==42 then capture('picker')
            elseif tick==48 then
                lib.gui.close_dialog(player,'cancel')
                local model
                for line in factory.top_floor:iterator() do if line.class=="Line" and line.recipe.proto.platform_model then model=line end end
                lib.gui.open_dialog(player,{dialog='machine',modal_data={machine_id=model.machine.id}})
            elseif tick==56 then capture('context')
            elseif tick==62 then lib.gui.close_dialog(player,'cancel') end
        end)
    end
end}
