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
        local factory=c.Factory.init('Automatic collectors','simplex');attach(c,player,factory)
        local target=c.FactoryItem.init(prototyper.util.find('items','metallic-asteroid-chunk','item'))
        target.definition.amount=0.5;factory:insert(target)
        add_line(c,player,factory,'impostor-asteroid-orbit-nauvis');solver.update(player,factory)
        local line=factory.top_floor.first
        assert(line.machine.proto.asteroid_collector and line.machine.amount>0)
        local original=line.machine.amount
        line.machine.collector_rate=0.001;line.machine.collector_distance=100;line.machine.collector_utilization=1
        solver.update(player,factory);assert(helpers.approx(line.machine.amount,original))
        line.machine.quality_proto=prototyper.util.find('qualities','legendary');solver.update(player,factory)
        assert(line.machine.amount<original)
        local encoded=lib.porter.generate_export_string({factory})
        local imported,err=lib.porter.process_export_string(player,encoded);assert(imported,err)
        local restored=imported.factories[1];attach(c,player,restored)
        assert(restored:validate(player));solver.update(player,restored)
        assert(helpers.approx(restored.top_floor.first.machine.amount,line.machine.amount))
        main_dialog.rebuild(player,true);compact_dialog.rebuild(player,false);lib.gui.run_refresh(player,'all')
        lib.gui.open_dialog(player,{dialog='machine',modal_data={machine_id=restored.top_floor.first.machine.id}})
        local elements=lib.globals.modal_elements(player)
        assert(not elements.collector_rate and not elements.collector_distance and not elements.collector_utilization)
        lib.gui.close_dialog(player,'cancel')
        line.active=false;solver.update(player,factory);assert(line.machine.amount==0)
    end}
}
