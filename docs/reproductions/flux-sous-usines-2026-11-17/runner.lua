---@diagnostic disable
local options=require('__factoryplanner-test__.options')
local exchange=require('__factoryplanner-test__.exchange')
local production_handlers=require('__factoryplanner__.ui.main.production_handler')
local District=require('__factoryplanner__.backend.data.District')
local structures=require('__factoryplanner__.backend.calculation.structures')
local function find(root,action,predicate)
    if not root or not root.valid then return nil end
    for _,child in pairs(root.children) do
        local tags=child.tags
        if (tags.on_gui_click==action or tags.on_gui_selection_state_changed==action)
                and (not predicate or predicate(tags,child)) then return child end
        local found=find(child,action,predicate);if found then return found end
    end
end
local function dispatch(player,element,event,button)
    assert(element,'Required UI control was not found')
    lib.globals.ui_state(player).last_action=nil
    script.get_event_handler(event){name=event,tick=game.tick,player_index=player.index,element=element,
        button=button or defines.mouse_button_type.left,control=false,shift=false,alt=false}
end
local function fresh(player)
    local data,err=lib.porter.process_export_string(player,exchange);assert(data,err)
    local factory=data.factories[1]
    local district=District.init();lib.globals.player_table(player).realm:insert(district);district:insert(factory)
    local logistic
    local function scan(floor)
        if floor.first and floor.first.class=='Line' and floor.first.recipe.proto.name=='logistic-science-pack' then logistic=floor end
        for line in floor:iterator() do if line.class=='Floor' then scan(line) end end
    end
    scan(factory.top_floor);assert(factory.valid and logistic)
    lib.context.set(player,factory);lib.context.set(player,logistic);solver.update(player,factory)
    main_dialog.rebuild(player,false);lib.gui.run_refresh(player,'all')
    return factory,logistic
end
local function snapshot(factory,floor,variant,sample,stage)
    local inputs={}
    for _,item in pairs(floor.ingredients) do inputs[item.proto.name]=item.amount end
    local provider_output=0
    local function scan_provider(current)
        if current.first and current.first.class=='Line' and current.first.recipe.proto.name=='engine-unit' then
            for _,item in pairs(current.products) do if item.proto.name=='iron-gear-wheel' then provider_output=provider_output+item.amount end end
        end
        for line in current:iterator() do if line.class=='Floor' then scan_provider(line) end end
    end
    scan_provider(factory.top_floor)
    local global_gear_input=0
    for _,item in pairs(factory.top_floor.ingredients) do if item.proto.name=='iron-gear-wheel' then global_gear_input=item.amount end end
    local recipes, machines = {}, {}
    for line in floor:iterator() do
        if line.class=='Line' then
            local name=line.recipe.proto.name
            recipes[#recipes+1]=name
            machines[name]=line.machine.amount
        end
    end
    local result={variant=variant,sample=sample,stage=stage,status=factory.top_floor.solver_error or 'solved',
        target=factory.first.amount,expected=factory.first:get_defined_amount(),inputs=inputs,recipes=recipes,machines=machines,
        provider_gear_output=provider_output,global_gear_input=global_gear_input,common=factory.adjustable_blocks,
        policies=lib.flib.shallow_copy(floor.simplex_flow_constraints or {})}
    log('FP_FLOW_REPRO '..helpers.table_to_json(result))
    return result
end
local function add_recipe(player,floor,name)
    local root=lib.globals.main_elements(player).main_frame
    local item_button=find(root,'act_on_line_item',function(tags)
        local line=OBJECT_INDEX[tags.line_id]
        local item=line and tags.item_category=='ingredient' and line.ingredients[tags.item_index]
        return item and item.proto.name==name
    end)
    if not item_button then
        item_button=find(root,'act_on_item_box',function(tags)
            local item=tags.item_category=='ingredient' and floor.ingredients[tags.item_index]
            return item and item.proto.name==name
        end)
    end
    dispatch(player,item_button,defines.events.on_gui_click)
    local present=false
    for line in floor:iterator() do
        if line.class=='Line' and line.recipe.proto.name==name then present=true end
    end
    if not present then
        local prototype=prototyper.util.find('recipes',name)
        local picker=find(player.gui.screen,'pick_recipe',function(tags) return tags.recipe_proto_id==prototype.id end)
        dispatch(player,picker,defines.events.on_gui_click)
    end
    for line in floor:iterator() do
        if line.class=='Line' and line.recipe.proto.name==name then return line end
    end
    error('Recipe was not added by the UI: '..name)
end
local function set_gear_mode(player,mode)
    local root=lib.globals.main_elements(player).main_frame
    local key='item/iron-gear-wheel'
    local editor=find(root,'choose_simplex_flow_mode',function(tags) return tags.item_key==key end)
    if not editor then
        dispatch(player,find(root,'switch_simplex_flow',function(tags) return tags.item_key==key end),
            defines.events.on_gui_click,defines.mouse_button_type.right)
        editor=find(root,'choose_simplex_flow_mode',function(tags) return tags.item_key==key end)
    end
    editor.selected_index=({balance=1,free=2,input=3,output=4,default=5})[mode]
    dispatch(player,editor,defines.events.on_gui_selection_state_changed)
end
local function run_case(player,variant,sample)
    local factory,floor=fresh(player)
    if variant == 'green-build' then
        local remove={}
        for line in floor:iterator() do
            if line.class=='Line' and line~=floor.first then remove[#remove+1]=line end
        end
        for _,line in ipairs(remove) do floor:remove(line,true) end
        solver.update(player,factory)
        lib.gui.run_refresh(player,'production')
    end
    snapshot(factory,floor,variant,sample,'before')
    if variant == 'green-build' then
        for _, name in ipairs{'transport-belt','inserter','iron-gear-wheel'} do
            add_recipe(player,floor,name)
            snapshot(factory,floor,variant,sample,name)
        end
    elseif variant:find('delete%-gear') then
        local belt=add_recipe(player,floor,'transport-belt')
        set_gear_mode(player,'input')
        local gear=add_recipe(player,floor,'iron-gear-wheel')
        set_gear_mode(player,'balance')
        snapshot(factory,floor,variant,sample,'gear-present-constrained')
        local function delete(line)
            for _,listener in pairs(production_handlers) do
                for _,entry in pairs(listener.gui.on_gui_click) do
                    if entry.name=='act_on_line_recipe' then entry.handler(player,{line_id=line.id},'delete');return end
                end
            end
            error('Delete handler missing')
        end
        if variant=='delete-gear-unreferenced' then delete(belt) end
        delete(gear)
        snapshot(factory,floor,variant,sample,'gear-deleted')
        if variant=='delete-gear-unreferenced' then add_recipe(player,floor,'transport-belt') end
    elseif variant=='right-belt'  or variant=='left-belt' or variant=='right-inserter' or variant=='left-inserter' then
        local name=variant:find('belt') and 'transport-belt' or 'inserter'
        local control=find(lib.globals.main_elements(player).main_frame,'switch_simplex_flow',
            function(tags) return tags.item_key=='item/'..name end)
        dispatch(player,control,defines.events.on_gui_click,variant:find('right') and defines.mouse_button_type.right or defines.mouse_button_type.left)
    elseif variant:find('add%-') then
        local name=variant:find('belt') and 'transport-belt' or 'inserter'
        add_recipe(player,floor,name)
        snapshot(factory,floor,variant,sample,'after-add')
        if variant:find('gear%-input') or variant:find('provider') then set_gear_mode(player,'input') end
        if variant:find('provider') then
            factory:set_flow_constraint('item/iron-gear-wheel','balance');solver.update(player,factory)
            snapshot(factory,floor,variant,sample,'no-external-gear')
            local provider
            local function scan(current)
                if current.first and current.first.class=='Line' and current.first.recipe.proto.name=='engine-unit' then provider=current end
                for line in current:iterator() do if line.class=='Floor' then scan(line) end end
            end
            scan(factory.top_floor);assert(provider)
            lib.context.set(player,provider);lib.gui.run_refresh(player,'production')
            set_gear_mode(player,'balance')
            snapshot(factory,floor,variant,sample,'provider-closed')
            set_gear_mode(player,'output')
            lib.context.set(player,floor);lib.gui.run_refresh(player,'production')
        end
        if variant:find('local%-gear') then
            set_gear_mode(player,'input')
            add_recipe(player,floor,'iron-gear-wheel')
            set_gear_mode(player,'balance')
        end
    end
    snapshot(factory,floor,variant,sample,'after')
    return factory,floor
end
return function()
    local function execute()
        local player=game.players[1]
        player.force.research_all_technologies()
        local variants={'delete-gear-unreferenced','delete-gear-consumed','baseline','right-belt','right-inserter','left-belt','left-inserter',
            'add-belt','add-inserter','add-belt-gear-input','add-inserter-gear-input','add-belt-local-gear','add-inserter-local-gear','add-belt-provider','add-inserter-provider'}
        if options.custom_plan then variants={'baseline','green-build'} end
        if options.graphics then variants={options.variant} end
        for _,variant in ipairs(variants) do
            for sample=1,(options.graphics and 1 or 3) do run_case(player,variant,sample) end
        end
        if options.graphics then
            local root=lib.globals.main_elements(player).main_frame
            local key='item/iron-gear-wheel'
            if not find(root,'choose_simplex_flow_mode',function(tags) return tags.item_key==key end) then
                dispatch(player,find(root,'switch_simplex_flow',function(tags) return tags.item_key==key end),
                    defines.events.on_gui_click,defines.mouse_button_type.right)
            end
            local frame=lib.globals.main_elements(player).main_frame;frame.visible=true;frame.location={24,24}
            script.on_nth_tick(24,function()
                script.on_nth_tick(24,nil)
                game.take_screenshot{player=player,show_gui=true,force_render=true,
                    resolution={player.display_resolution.width,player.display_resolution.height},path='flux-reproduction/'..options.variant..'.png'}
            end)
        end
        log('FP_FLOW_REPRO_PASS')
    end
    if options.graphics then
        script.on_nth_tick(20,function() script.on_nth_tick(20,nil);execute() end)
    else execute() end
end
