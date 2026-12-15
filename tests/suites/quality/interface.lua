---@diagnostic disable

local helpers = require("helpers")
local options = script and require("options") or {}

local function dispatch(player, element, event_name)
    lib.globals.ui_state(player).last_action=nil
    script.get_event_handler(event_name){name=event_name,tick=game.tick,player_index=player.index,
        element=element,button=defines.mouse_button_type.left,control=false,alt=false,shift=false}
end

local function find(parent, action, predicate)
    for _,child in pairs(parent.children) do
        if child.tags.on_gui_click==action or child.tags.on_gui_elem_changed==action then
            if not predicate or predicate(child) then return child end
        end
        local found=find(child,action,predicate); if found then return found end
    end
end

return {check=function(context)
    local classes,player=context.classes,game.players[1]
    if options.filter ~= "" then player.force.research_all_technologies() end
    local district=classes.District.init(); lib.globals.player_table(player).realm:insert(district)
    local factory=classes.Factory.init("quality-interface","simplex")
    district:insert(factory); lib.context.set(player,factory)
    local normal=prototyper.util.find("qualities","normal")
    local uncommon=prototyper.util.find("qualities","uncommon")
    local proto=prototyper.util.find("items","iron-plate","item")
    local target=classes.FactoryItem.init(proto, "product",uncommon); target.definition.amount=1; factory:insert(target)
    local ordinary=classes.FactoryItem.init(proto, "product",normal); ordinary.definition.amount=1; factory:insert(ordinary)
    local line=classes.Line.init(prototyper.util.find("recipes","test-quality-plate"))
    factory.top_floor:insert(line)
    line:change_machine_to_proto(player,helpers.find_machine("test-quality-oracle-machine"))
    line.machine.module_set:insert(classes.Module.init(
        prototyper.util.find("modules","test-quality-ten-module","quality"),1,normal))
    line.machine:summarize_effects(); solver.update(player,factory)
    main_dialog.rebuild(player,false); compact_dialog.rebuild(player,false)
    lib.gui.run_refresh(player,"all")
    local root=lib.globals.main_elements(player).main_frame
    local button=find(root,"act_on_item_box",function(element) return element.tags.item_id==target.id end)
    assert(button and button.quality.name=="uncommon", "Product buttons must show their exact quality")
    local selector=find(root,"choose_recipe_quality")
    assert(selector and selector.elem_value=="normal", "Missing recipe quality selector; can set="
        ..tostring(line.recipe.proto.can_set_quality).."; native="
        ..tostring(prototypes.recipe[line.recipe.proto.name].can_set_quality).."; selector="
        ..tostring(selector).."; value="..tostring(selector and selector.elem_value)
        .."; qualities="..#storage.prototypes.qualities)
    selector.elem_value="uncommon"; dispatch(player,selector,defines.events.on_gui_elem_changed)
    assert(line.recipe.quality_proto==uncommon and line.machine.quality_proto==normal,
        "Recipe quality must change independently of machine quality")
    line.recipe.quality_proto=normal; solver.update(player,factory)

    lib.gui.open_dialog(player,{dialog="picker",modal_data={item_id=target.id,item_category="product"}})
    local elements=lib.globals.modal_elements(player)
    assert(elements.quality_selector.elem_value=="uncommon")
    elements.quality_selector.elem_value="normal"
    dispatch(player,elements.quality_selector,defines.events.on_gui_elem_changed)
    assert(not elements.dialog_submit_button.enabled, "Duplicate quality targets must be blocked")
    elements.quality_selector.elem_value="rare"
    dispatch(player,elements.quality_selector,defines.events.on_gui_elem_changed)
    assert(elements.dialog_submit_button.enabled)
    lib.gui.close_dialog(player,"submit")
    assert(target.quality_proto.name=="rare")
    target.quality_proto=uncommon; solver.update(player,factory)

    lib.gui.open_dialog(player,{dialog="picker",modal_data={item_id=nil,item_category="product"}})
    elements=lib.globals.modal_elements(player)
    elements.quality_selector.elem_value="rare"
    dispatch(player,elements.quality_selector,defines.events.on_gui_elem_changed)
    assert(find(elements.picker_content_frame,"select_picker_item",function(element)
        return element.tags.item_id==proto.id and element.tags.enabled
    end), "Adding another quality of an existing product must remain possible")
    lib.gui.close_dialog(player,"cancel")

    factory.top_floor:set_solver("sequential",true); solver.update(player,factory)
    lib.gui.run_refresh(player,"production")
    button=find(root,"quality_use_simplex")
    assert(button, "The diagnostic must offer an explicit Simplex conversion")
    dispatch(player,button,defines.events.on_gui_click)
    assert(factory.top_floor.solver=="simplex" and factory.top_floor.solver_error==nil)
    assert(helpers.approx(target.amount,1) and helpers.approx(ordinary.amount,9),
        "Satisfaction must exclude exported excess of a requested quality")
    local surplus=0
    for _,item in pairs(factory.top_floor.products) do
        if item.proto.name=="iron-plate" and item.quality_proto.name=="normal" then surplus=item:get_remaining_amount() end
    end
    assert(helpers.approx(surplus,8), "Excess requested items must remain visible as surplus")
    local module=line.machine.module_set.first
    line.machine.module_set:remove(module)
    line.machine:summarize_effects()
    solver.update(player,factory)
    assert(target.amount==0 and helpers.approx(ordinary.amount,1),
        "A normal recipe without a quality effect must not generate uncommon plates")
    assert(factory.top_floor.solver_error=="quality_target_unsatisfied")
    for _,item in pairs(line.products) do
        assert(item.quality_proto.name=="normal" or item.amount==0,
            "No higher quality output may survive removing the quality module")
    end
    line.machine.module_set:insert(module)
    line.machine:summarize_effects()
    solver.update(player,factory)
    assert(helpers.approx(target.amount,1), "Restoring the module must restore quality production")
    compact_dialog.toggle(player)
    local compact=lib.globals.ui_state(player).compact_elements
    local ordinary_buttons=compact.item_highlights.groups.compact_dialog["item/iron-plate"]
    local qualified_key="item@8:uncommon/iron-plate"
    local qualified_buttons=compact.item_highlights.groups.compact_dialog[qualified_key]
    assert(ordinary_buttons and qualified_buttons,
        "Compact hover groups must distinguish normal and uncommon plates")
    local hovered=qualified_buttons.buttons[1].button
    dispatch(player,hovered,defines.events.on_gui_hover)
    assert(hovered.style.name==qualified_buttons.buttons[1].proper_style .. "_outlined")
    for _,entry in pairs(ordinary_buttons.buttons) do
        assert(entry.button.style.name==entry.proper_style,
            "Hovering an uncommon plate must not highlight a normal plate")
    end
    dispatch(player,hovered,defines.events.on_gui_leave)
    compact_dialog.toggle(player)

    lib.gui.open_dialog(player,{dialog="export"})
    local export_elements=lib.globals.modal_elements(player)
    local checkbox=export_elements.factory_checkboxes[factory.id]
    checkbox.state=true
    dispatch(player,checkbox,defines.events.on_gui_checked_state_changed)
    dispatch(player,export_elements.export_button,defines.events.on_gui_click)
    assert(export_elements.quality_export_warning.visible,
        "A quality export must explain incompatibility with older versions")
    lib.gui.close_dialog(player,"cancel")
    if options.screenshots then
        root.visible=true
        root.location={24,24}
        local resolution={player.display_resolution.width,player.display_resolution.height}
        game.take_screenshot{player=player,show_gui=true,force_render=true,resolution=resolution,
            path="quality-ui/main.png"}
        script.on_nth_tick(610,function()
            script.on_nth_tick(610,nil)
            lib.context.set(player,factory)
            lib.gui.open_dialog(player,{dialog="picker",modal_data={item_id=target.id,item_category="product"}})
            game.take_screenshot{player=player,show_gui=true,force_render=true,resolution=resolution,
                path="quality-ui/picker.png"}
        end)
        script.on_nth_tick(620,function()
            script.on_nth_tick(620,nil)
            lib.gui.close_dialog(player,"cancel")
            root.visible=false
            compact_dialog.toggle(player)
            game.take_screenshot{player=player,show_gui=true,force_render=true,resolution=resolution,
                path="quality-ui/compact.png"}
        end)
        script.on_nth_tick(630,function()
            script.on_nth_tick(630,nil)
            compact_dialog.toggle(player)
            local entity=player.surface.create_entity{name="assembling-machine-2",
                position={player.position.x+5,player.position.y+5},force=player.force}
            entity.set_recipe("iron-gear-wheel","uncommon")
            player.opened=entity
            script.on_nth_tick(632,function()
                script.on_nth_tick(632,nil)
                assert(player.opened==entity, "Native reference must show the opened machine")
                game.take_screenshot{player=player,show_gui=true,force_render=true,resolution=resolution,
                    path="quality-ui/native.png"}
            end)
            script.on_nth_tick(640,function()
                script.on_nth_tick(640,nil)
                player.opened=nil
                entity.destroy()
            end)
            script.on_nth_tick(642,function()
                script.on_nth_tick(642,nil)
                lib.context.set(player,factory)
                root.visible=true
                lib.gui.open_dialog(player,{dialog="export"})
                local export=lib.globals.modal_elements(player)
                assert(export.factory_checkboxes[factory.id], "The capture must export the interface fixture")
                export.factory_checkboxes[factory.id].state=true
                dispatch(player,export.factory_checkboxes[factory.id],defines.events.on_gui_checked_state_changed)
                dispatch(player,export.export_button,defines.events.on_gui_click)
                game.take_screenshot{player=player,show_gui=true,force_render=true,resolution=resolution,
                    path="quality-ui/export.png"}
            end)
            script.on_nth_tick(644,function()
                script.on_nth_tick(644,nil)
                if not context.quality_fuel then return end
                lib.gui.close_dialog(player,"cancel")
                lib.context.set(player,context.quality_fuel.factory)
                main_dialog.rebuild(player,false)
                lib.gui.open_dialog(player,{dialog="machine",
                    modal_data={machine_id=context.quality_fuel.line.machine.id}})
            end)
            script.on_nth_tick(646,function()
                script.on_nth_tick(646,nil)
                if not context.quality_fuel then return end
                game.take_screenshot{player=player,show_gui=true,force_render=true,resolution=resolution,
                    path="quality-ui/fuel.png"}
            end)
            script.on_nth_tick(648,function()
                script.on_nth_tick(648,nil)
                if not context.quality_mining then return end
                lib.gui.close_dialog(player,"cancel")
                lib.context.set(player,context.quality_mining.factory)
                main_dialog.rebuild(player,false)
                local mining_root=lib.globals.main_elements(player).main_frame
                mining_root.visible=true
                mining_root.location={24,24}
            end)
            script.on_nth_tick(650,function()
                script.on_nth_tick(650,nil)
                if not context.quality_mining then return end
                game.take_screenshot{player=player,show_gui=true,force_render=true,resolution=resolution,
                    path="quality-ui/mining.png"}
            end)
        end)
    end
end}
