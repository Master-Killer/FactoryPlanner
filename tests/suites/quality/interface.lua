---@diagnostic disable

local helpers = require("helpers")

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
    local district=classes.District.init(); lib.globals.player_table(player).realm:insert(district)
    local factory=classes.Factory.init("quality-interface","simplex")
    district:insert(factory); lib.context.set(player,factory)
    local normal=prototyper.util.find("qualities","normal")
    local uncommon=prototyper.util.find("qualities","uncommon")
    local proto=prototyper.util.find("items","iron-plate","item")
    local target=classes.FactoryItem.init(proto,uncommon); target.definition.amount=1; factory:insert(target)
    local ordinary=classes.FactoryItem.init(proto,normal); ordinary.definition.amount=1; factory:insert(ordinary)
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
end}
