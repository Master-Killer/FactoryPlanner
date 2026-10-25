---@diagnostic disable
local helpers = require('helpers')
local options = require('options')
local propulsion = require('__factoryplanner__.backend.handlers.propulsion')

local function attach(c, player, factory)
    local district = c.District.init()
    district.location_proto = prototyper.util.find('locations','space-platform')
    lib.globals.player_table(player).realm:insert(district)
    district:insert(factory)
    lib.context.set(player,factory)
end
local function add_line(c, player, factory, name)
    local line = c.Line.init(assert(prototyper.util.find('recipes',name),name))
    factory.top_floor:insert(line)
    line.recipe:apply_temperature_defaults(player)
    assert(line:change_machine_to_default(player))
    return line
end
local function ingredient_amount(line,name)
    for _, item in pairs(line.ingredients) do
        if item.proto.name == name or item.proto.base_name == name then return item.amount end
    end
    return 0
end

return {
    coefficients={check=function()
        local thrust=assert(prototyper.util.find('items','custom-thrust','entity'))
        assert(thrust.sprite=='tooltip-category-thrust' and _G.helpers.is_valid_sprite_path(thrust.sprite))
        local profiles=propulsion.profiles(prototypes)
        local expected={ [10]={6,600}, [25]={30.4285714286,2723.357142857},
            [50]={71.1428571429,5122.285714286}, [80]={120,6120} }
        local found=0
        for _,profile in ipairs(profiles) do
            if profile.proto.name=='thruster' then
                found=found+1
                assert(helpers.approx(profile.consumption,expected[profile.fill][1]))
                assert(helpers.approx(profile.thrust,expected[profile.fill][2]))
                local recipe=assert(prototyper.util.find('recipes','impostor-propulsion-thruster-'..profile.fill))
                assert(not recipe.can_set_quality and recipe.maximum_productivity==0)
                assert(helpers.approx(recipe.products[1].amount,expected[profile.fill][2]))
            end
        end
        assert(found==4)
        local fluid={name='test',fuel_value=25000}
        local catalog={get_entity_filtered=function() return {
            {name='unfiltered',fluidbox_prototypes={{},{}}},
            {name='custom',fluidbox_prototypes={{filter=fluid},{filter=fluid}},
                min_performance={fluid_volume=0.1,fluid_usage=0.2,effectivity=0.8},
                max_performance={fluid_volume=0.8,fluid_usage=4,effectivity=0.4}}
        } end}
        profiles=propulsion.profiles(catalog)
        assert(#profiles==4 and profiles[4].proto.name=='custom')
        assert(helpers.approx(profiles[4].consumption,240) and helpers.approx(profiles[4].thrust,4800))
    end},
    factories={check=function(context)
        local c,player=context.classes,game.players[1]
        player.force.research_all_technologies()
        local last
        for _, engine in ipairs{'sequential','gaussian','simplex'} do
            for _, quality in ipairs{'normal','legendary'} do
                local factory=c.Factory.init('Propulsion '..engine..' '..quality,engine)
                attach(c,player,factory)
                local target=c.FactoryItem.init(assert(prototyper.util.find('items','custom-thrust','entity')))
                target.definition.amount=6120;factory:insert(target)
                local line=add_line(c,player,factory,'impostor-propulsion-thruster-80')
                line.machine.quality_proto=prototyper.util.find('qualities',quality)
                solver.update(player,factory)
                assert(not factory.top_floor.solver_error,tostring(factory.top_floor.solver_error))
                assert(helpers.approx(target.amount,6120),engine.." "..quality.." target="..tostring(target.amount).." machines="..tostring(line.machine.amount).." blocker="..tostring(line:get_blocker()))
                assert(helpers.approx(line.machine.amount,quality=='normal' and 1 or 0.4))
                assert(helpers.approx(ingredient_amount(line,'thruster-fuel'),120))
                assert(helpers.approx(ingredient_amount(line,'thruster-oxidizer'),120))
                assert(not line.machine:uses_effects() and not line:uses_beacon_effects())
                local components=factory.top_floor:get_component_data()
                assert(components.machines['thruster-'..quality])
                local encoded=lib.porter.generate_export_string({factory})
                local imported,err=lib.porter.process_export_string(player,encoded);assert(imported,err)
                local restored=imported.factories[1];attach(c,player,restored)
                assert(restored:validate(player));solver.update(player,restored)
                assert(helpers.approx(restored.first.amount,6120))
                assert(restored.top_floor.first.machine.quality_proto.name==quality)
                restored.quantity_total=true;solver.update(player,restored)
                assert(helpers.approx(restored.first.amount,6120))
                line.active=false;solver.update(player,factory)
                assert(line.machine.amount==0)
                last=restored
            end
        end
        attach(c,player,last)
        last.quantity_total=false
        local preferences=lib.globals.preferences(player)
        local old_scale=preferences.timescale
        preferences.timescale=60
        for _, total in ipairs{false,true} do
            last.quantity_total=total
            lib.gui.open_dialog(player,{dialog='picker',modal_data={item_id=last.first.id,item_category='product'}})
            local elements=lib.globals.modal_elements(player)
            assert(elements.item_amount_textfield.text=='6120')
            assert(elements.amount_label.caption[1]=='fp.thrust_target')
            assert(elements.amount_label.caption[2][1]==(total and 'fp.impulse_unit' or 'fp.thrust_unit'))
            lib.gui.close_dialog(player,'submit')
            assert(last.first.definition.amount==6120)
        end
        local blank=c.Factory.init('New thrust target','simplex');attach(c,player,blank)
        lib.gui.open_dialog(player,{dialog='picker',modal_data={item_category='product'}})
        local thrust=prototyper.util.find('items','custom-thrust','entity')
        GUI_HANDLERS.select_picker_item.handler(player,{item_id=thrust.id,category_id=thrust.category_id,enabled=true},'select')
        assert(lib.globals.modal_elements(player).amount_label.caption[1]=='fp.thrust_target')
        lib.gui.close_dialog(player,'cancel')
        attach(c,player,last)
        preferences.timescale=old_scale
        last.quantity_total=false
        main_dialog.rebuild(player,true);compact_dialog.rebuild(player,false);lib.gui.run_refresh(player,'all')
    end},
    collectors={check=function(context)
        local c,player=context.classes,game.players[1]
        local factory=c.Factory.init('Estimation des collecteurs','simplex');attach(c,player,factory)
        local target=c.FactoryItem.init(prototyper.util.find('items','metallic-asteroid-chunk','item'))
        target.definition.amount=0.5;factory:insert(target)
        local line=add_line(c,player,factory,'impostor-asteroid-orbit-nauvis')
        solver.update(player,factory)
        assert(helpers.approx(line.production_ratio,1))
        assert(line.machine:get_collection_estimate()==nil)
        line.machine.collector_rate=0.4
        assert(line.machine:get_collection_estimate()==3)
        assert(not next(factory.top_floor:get_component_data().machines))
        local encoded=lib.porter.generate_export_string({factory})
        local imported,err=lib.porter.process_export_string(player,encoded);assert(imported,err)
        local restored=imported.factories[1];attach(c,player,restored)
        assert(restored:validate(player));solver.update(player,restored)
        assert(restored.top_floor.first.machine.collector_rate==0.4)
        assert(restored.top_floor.first.machine:get_collection_estimate()==3)
        local packed=line.machine:pack(false)
        for _, invalid in ipairs{0,-1,math.huge,'invalid'} do
            packed.collector_rate=invalid
            assert(c.Machine.unpack(packed,line).collector_rate==nil)
        end
        line.active=false;solver.update(player,factory)
        assert(line.machine:get_collection_estimate()==0)
        line.active=true;solver.update(player,factory)
        attach(c,player,factory)
        main_dialog.rebuild(player,true);compact_dialog.rebuild(player,false);lib.gui.run_refresh(player,'all')
        lib.gui.open_dialog(player,{dialog='machine',modal_data={machine_id=line.machine.id}})
        local elements=lib.globals.modal_elements(player)
        assert(elements.collector_rate.text=='0.4')
        for _, invalid in ipairs{'0','-1','1/0','bad'} do
            elements.collector_rate.text=invalid
            GUI_HANDLERS.collector_rate_changed.handler(player,{}, {})
            assert(not elements.dialog_submit_button.enabled)
        end
        elements.collector_rate.text='0.25'
        GUI_HANDLERS.collector_rate_changed.handler(player,{}, {})
        assert(elements.dialog_submit_button.enabled)
        lib.gui.close_dialog(player,'submit')
        assert(line.machine:get_collection_estimate()==4)
        lib.gui.open_dialog(player,{dialog='machine',modal_data={machine_id=line.machine.id}})
        lib.globals.modal_elements(player).collector_rate.text='2'
        lib.gui.close_dialog(player,'cancel')
        assert(line.machine.collector_rate==0.25)
        if options.screenshots then
            lib.globals.preferences(player).pause_on_interface=false;game.tick_paused=false
            local root=lib.globals.main_elements(player).main_frame
            root.visible=true;root.location={24,24}
            local start=game.tick
            local function capture(name)
                game.take_screenshot{player=player,force_render=true,path='propulsion-ui/'..name..'.png',
                    resolution={player.display_resolution.width,player.display_resolution.height},show_gui=true}
            end
            script.on_event(defines.events.on_tick,function(event)
                local elapsed=event.tick-start
                if elapsed==6 then
                    local main=lib.globals.main_elements(player).main_frame
                    main.visible=true;main.location={24,24};player.opened=main
                elseif elapsed==12 then capture('collectors')
                elseif elapsed==20 then
                    lib.gui.open_dialog(player,{dialog='machine',modal_data={machine_id=line.machine.id}})
                    lib.globals.modal_elements(player).modal_frame.force_auto_center()
                elseif elapsed==30 then capture('collector-settings')
                elseif elapsed==36 then
                    lib.gui.close_dialog(player,'cancel');lib.globals.main_elements(player).main_frame.visible=false
                    local frame=lib.globals.ui_state(player).compact_elements.compact_frame
                    frame.visible=true;frame.location={24,24};lib.gui.run_refresh(player,'all')
                elseif elapsed==48 then capture('compact')
                elseif elapsed==52 then
                    lib.globals.ui_state(player).compact_elements.compact_frame.visible=false
                    local propulsion_factory=c.Factory.init('Propulsion','simplex');attach(c,player,propulsion_factory)
                    local goal=c.FactoryItem.init(prototyper.util.find('items','custom-thrust','entity'))
                    goal.definition.amount=6120;propulsion_factory:insert(goal)
                    add_line(c,player,propulsion_factory,'impostor-propulsion-thruster-80')
                    solver.update(player,propulsion_factory)
                    main_dialog.rebuild(player,true);lib.gui.run_refresh(player,'all')
                    local main=lib.globals.main_elements(player).main_frame
                    main.visible=true;main.location={24,24}
                elseif elapsed==64 then capture('thrust')
                elseif elapsed==66 then
                    local current=lib.context.get(player,'Factory')
                    lib.gui.open_dialog(player,{dialog='picker',modal_data={item_id=current.first.id,item_category='product'}})
                    lib.globals.modal_elements(player).modal_frame.force_auto_center()
                elseif elapsed==70 then capture('target')
                elseif elapsed==71 then
                    lib.gui.close_dialog(player,'cancel')
                    local current=lib.context.get(player,'Factory')
                    current.quantity_total=true;solver.update(player,current);lib.gui.run_refresh(player,'all')
                elseif elapsed==74 then capture('impulse')
                elseif elapsed==75 then player.open_factoriopedia_gui(prototypes.entity.thruster)
                elseif elapsed==78 then capture('factoriopedia')
                end
            end)
        end
    end}
}
