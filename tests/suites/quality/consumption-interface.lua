---@diagnostic disable

local helpers=require("helpers")
local options=script and require("options") or {}
return {check=function(context)
    local c,player=context.classes,game.players[1]
    if not player.force.is_quality_unlocked("rare") then player.force.research_all_technologies() end
    local district=c.District.init();lib.globals.player_table(player).realm:insert(district)
    local factory=c.Factory.init("quality-consumption-interface","simplex")
    district:insert(factory);lib.context.set(player,factory)
    local rare=prototyper.util.find("qualities","rare")
    local normal=prototyper.util.find("qualities","normal")
    local target=c.FactoryItem.init(prototyper.util.find("items","cargo-wagon","item"), "product",rare)
    target.definition.amount=1;factory:insert(target)
    local function line(quality,machine)
        local result=c.Line.init(prototyper.util.find("recipes","cargo-wagon"))
        result.recipe.quality_proto=quality
        factory.top_floor:insert(result)
        result:change_machine_to_proto(player,helpers.find_machine(machine))
        return result
    end
    local producer=line(normal,"assembling-machine-2")
    local consumer=line(rare,"assembling-machine-1")
    solver.update(player,factory)
    main_dialog.rebuild(player,false);lib.gui.run_refresh(player,"all")
    local root=lib.globals.main_elements(player).main_frame
    local function find(action,id,parent)
        for _,child in pairs((parent or root).children) do
            if (child.tags.on_gui_click==action or child.tags.on_gui_elem_changed==action)
                and child.tags.line_id==id then return child end
            local found=find(action,id,child);if found then return found end
        end
    end
    assert(find("choose_recipe_quality",producer.id),"Machines supporting quality modules must retain the recipe quality selector")
    assert(not find("choose_recipe_quality",consumer.id),"Machines without quality modules must not show a direct quality selector")
    assert(find("act_on_line_recipe",consumer.id).quality.name=="rare","Consuming recipe badges must retain exact quality")
    local function open()
        lib.gui.open_dialog(player,{dialog="machine",modal_data={machine_id=consumer.machine.id}})
        local selector=lib.globals.modal_elements(player).recipe_quality_selector
        assert(selector and selector.elem_value=="rare")
        return selector
    end
    local selector=open();selector.elem_value="uncommon"
    assert(consumer.recipe.quality_proto==rare,"Changing the dialog selection must wait for confirmation")
    lib.gui.close_dialog(player,"cancel")
    assert(consumer.recipe.quality_proto==rare,"Cancelling must preserve the consuming quality")
    selector=open();selector.elem_value="uncommon"
    lib.gui.close_dialog(player,"submit")
    assert(consumer.recipe.quality_proto.name=="uncommon" and consumer.machine.quality_proto==normal,
        "Confirmation must change the recipe quality independently of the machine")
    assert(find("act_on_line_recipe",consumer.id).quality.name=="uncommon")
    for _,item in pairs(consumer.recipe.ingredients) do
        if item.type=="item" then assert(item.quality=="uncommon","The confirmed recipe must consume the new quality") end
    end
    lib.gui.open_dialog(player,{dialog="machine",modal_data={machine_id=consumer.machine.id}})
    lib.globals.modal_elements(player).recipe_quality_selector.elem_value="rare"
    lib.gui.close_dialog(player,"submit")
    lib.gui.open_dialog(player,{dialog="machine",modal_data={machine_id=producer.machine.id}})
    assert(not lib.globals.modal_elements(player).recipe_quality_selector,
        "Machines supporting quality modules already have their table selector and need no duplicate dialog control")
    lib.gui.close_dialog(player,"cancel")
    assert(consumer.recipe.quality_proto==rare and not find("choose_recipe_quality",consumer.id))
    if options.screenshots and options.filter~="" then
        root.visible=true;root.location={24,24}
        local resolution={player.display_resolution.width,player.display_resolution.height}
        script.on_nth_tick(602,function()
            script.on_nth_tick(602,nil)
            game.take_screenshot{player=player,show_gui=true,force_render=true,resolution=resolution,
                path="quality-ui/consumption-table.png"}
        end)
        script.on_nth_tick(604,function()script.on_nth_tick(604,nil);open() end)
        script.on_nth_tick(606,function()
            script.on_nth_tick(606,nil)
            game.take_screenshot{player=player,show_gui=true,force_render=true,resolution=resolution,
                path="quality-ui/consumption-settings.png"}
        end)
        script.on_nth_tick(608,function()script.on_nth_tick(608,nil);lib.gui.close_dialog(player,"cancel") end)
    end
end}
