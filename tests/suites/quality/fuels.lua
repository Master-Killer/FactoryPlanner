---@diagnostic disable

local entity
local helpers=require("helpers")
return {
    setup=function()
        local deepcopy=require("util").table.deepcopy
        local fuel=deepcopy(data.raw.item.coal)
        fuel.name="test-quality-fuel"
        fuel.localised_name="Test quality fuel"
        fuel.fuel_value="100kJ"
        fuel.burnt_result="iron-plate"
        local furnace=deepcopy(data.raw.furnace["steel-furnace"])
        furnace.name="test-quality-furnace"
        furnace.localised_name="Test quality furnace"
        furnace.energy_source.burnt_inventory_size=1
        furnace.next_upgrade=nil
        furnace.fast_replaceable_group=nil
        data:extend{fuel,furnace,{type="recipe",name="test-quality-fuel-production",
            localised_name="Test quality fuel production",enabled=true,energy_required=1,
            ingredients={{type="item",name="coal",amount=1}},
            results={{type="item",name=fuel.name,amount=1}}}}
    end,
    prepare=function()
        local player=game.players[1]
        entity=player.surface.create_entity{name="test-quality-furnace",position={60,0},force=player.force}
        entity.get_fuel_inventory().insert{name="test-quality-fuel",quality="rare",count=50}
        entity.get_inventory(defines.inventory.crafter_input).insert{name="iron-ore",count=50}
    end,
    check=function(context)
        assert(entity.products_finished>0, "The burner fixture must complete real crafts")
        local result=entity.get_burnt_result_inventory()
        assert(result.get_item_count{name="iron-plate",quality="rare"}>0,
            "Fuel residue must preserve rare quality; normal="
            ..result.get_item_count{name="iron-plate",quality="normal"})
        assert(result.get_item_count{name="iron-plate",quality="normal"}==0)

        local classes,player=context.classes,game.players[1]
        local district=classes.District.init()
        lib.globals.player_table(player).realm:insert(district)
        local factory=classes.Factory.init("quality-fuel","simplex")
        district:insert(factory); lib.context.set(player,factory)
        local target=classes.FactoryItem.init(prototyper.util.find("items","iron-plate","item"))
        target.definition.amount=1; factory:insert(target)
        local line=classes.Line.init(prototyper.util.find("recipes","iron-plate"))
        factory.top_floor:insert(line)
        line:change_machine_to_proto(player,helpers.find_machine("test-quality-furnace"))
        local machine=line.machine
        local proto=prototyper.util.find("fuels","test-quality-fuel",machine.proto.burner.combined_category)
        machine.fuel:set_proto(proto,player)
        machine.fuel.quality_proto=prototyper.util.find("qualities","rare")
        assert(machine.fuel:get_fuel_value()==prototypes.item[proto.name].fuel_value)
        solver.update(player,factory)
        assert(not factory.top_floor.solver_error and helpers.approx(target.amount,1))
        local fuel_amount,residue=0,0
        for _,item in pairs(factory.top_floor.ingredients) do
            if item.proto.name==proto.name then
                assert(item.quality_proto.name=="rare"); fuel_amount=item.amount
            end
        end
        for _,item in pairs(factory.top_floor.products) do
            if item.proto.name=="iron-plate" and item.quality_proto.name=="rare" then residue=item.amount end
        end
        assert(fuel_amount>0 and helpers.approx(residue,fuel_amount),
            "The qualified fuel input and its residue must have equal quantities")
        local packed=machine.fuel:pack(false)
        local restored=classes.Fuel.unpack(packed,machine)
        assert(restored:validate(player) and restored.quality_proto.name=="rare")
        packed.quality_proto=nil
        restored=classes.Fuel.unpack(packed,machine)
        assert(restored:validate(player) and restored.quality_proto.name=="normal")
        packed.quality_proto={name="removed-quality",data_type="qualities",simplified=true}
        restored=classes.Fuel.unpack(packed,machine)
        assert(not restored:validate(player))
        local copied=classes.FactoryItem.init(prototyper.util.find("items",proto.name,"item"), "product",
            prototyper.util.find("qualities","rare"))
        assert(machine.fuel:paste(copied,player) and machine.fuel.quality_proto.name=="rare")

        main_dialog.rebuild(player,false)
        factory.last_recipe_line_id=line.id
        lib.gui.run_refresh(player,"production")
        local function find_recent_fuel(parent)
            local recent=false
            for _,child in ipairs(parent.children) do
                if child.type=="label" and type(child.caption)=="table" then
                    recent=child.caption[1]=="fp.flow_recent"
                end
                if recent and child.tags.on_gui_click=="switch_simplex_flow"
                    and child.tags.item_key=="item@4:rare/test-quality-fuel" then return child end
                local found=find_recent_fuel(child);if found then return found end
            end
        end
        assert(find_recent_fuel(lib.globals.main_elements(player).main_frame),
            "The last recipe group must include the machine fuel with its exact quality")
        lib.gui.open_dialog(player,{dialog="machine",modal_data={machine_id=machine.id}})
        local elements=lib.globals.modal_elements(player)
        local button=elements.fuel_button_flow.children[1]
        assert(button.elem_type=="item-with-quality" and button.elem_value.quality=="rare")
        button.elem_value={name=proto.name,quality="epic"}
        lib.globals.ui_state(player).last_action=nil
        script.get_event_handler(defines.events.on_gui_elem_changed){name=defines.events.on_gui_elem_changed,
            tick=game.tick,player_index=player.index,element=button}
        assert(machine.fuel.quality_proto.name=="epic" and machine.quality_proto.name=="normal")
        local default=defaults.get(player,"fuels",machine.proto.burner.combined_category)
        local old_proto,old_quality=default.proto,default.quality
        lib.globals.ui_state(player).last_action=nil
        script.get_event_handler(defines.events.on_gui_click){name=defines.events.on_gui_click,tick=game.tick,
            player_index=player.index,element=elements.fuel,button=defines.mouse_button_type.left,
            control=false,alt=false,shift=false}
        assert(default.proto==proto and default.quality.name=="epic")
        default.proto,default.quality=old_proto,old_quality
        lib.gui.close_dialog(player,"submit")
        assert(machine.fuel.quality_proto.name=="epic")
        local function find_fuel(parent)
            for _,child in pairs(parent.children) do
                if child.tags.on_gui_click=="act_on_line_fuel" and child.tags.fuel_id==machine.fuel.id then return child end
                local found=find_fuel(child); if found then return found end
            end
        end
        local fuel_button=find_fuel(lib.globals.main_elements(player).main_frame)
        assert(fuel_button and fuel_button.quality.name=="epic")
        lib.globals.ui_state(player).last_action=nil
        script.get_event_handler(defines.events.on_gui_click){name=defines.events.on_gui_click,tick=game.tick,
            player_index=player.index,element=fuel_button,button=defines.mouse_button_type.left,
            control=false,alt=false,shift=false}
        local producer=factory.top_floor:find_last()
        assert(producer~=line and producer.recipe.proto.name=="test-quality-fuel-production"
            and producer.recipe.quality_proto.name=="epic",
            "Adding production from a fuel button must preserve its exact quality")
        solver.update(player,factory)
        assert(not factory.top_floor.solver_error)
        for _,item in pairs(factory.top_floor.ingredients) do
            assert(item.proto.name~="test-quality-fuel", "The internal fuel producer must satisfy the burner")
        end
        context.quality_fuel={factory=factory,line=line}
    end
}
