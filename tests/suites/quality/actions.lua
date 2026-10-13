---@diagnostic disable

local helpers=require("helpers")
local options=script and require("options") or {}

local function blueprint(player)
    local cursor=player.cursor_record or player.cursor_stack
    return cursor.get_blueprint_entities()[1]
end

return {check=function(context)
    local player=game.players[1]
    local proto=prototyper.util.find("items","iron-plate","item")
    local uncommon=prototyper.util.find("qualities","uncommon")
    local rare=prototyper.util.find("qualities","rare")
    player.clear_cursor()
    lib.cursor.put_into_combinator(player,proto,2,uncommon)
    local first=blueprint(player).control_behavior.sections.sections[1].filters
    assert(#first==1 and first[1].quality=="uncommon")
    lib.cursor.put_into_combinator(player,proto,3,rare)
    local filters=blueprint(player).control_behavior.sections.sections[1].filters
    assert(#filters==2, "Combinator signals of different qualities must remain separate")
    assert(filters[1].quality~=filters[2].quality)

    local line=context.classes.Line.init(prototyper.util.find("recipes","iron-gear-wheel"))
    line:change_machine_to_proto(player,helpers.find_machine("assembling-machine-2"))
    line.recipe.quality_proto=rare
    line.machine.quality_proto=uncommon
    assert(lib.cursor.set_entity(player,line,line.machine))
    local entity=blueprint(player)
    assert(entity.quality=="uncommon" and entity.recipe_quality=="rare",
        "Blueprint recipe and machine qualities must remain independent")

    player.clear_cursor()
    lib.cursor.pipette_item(player,proto,rare)
    local quality=player.cursor_stack.valid_for_read and player.cursor_stack.quality
        or player.cursor_ghost and player.cursor_ghost.quality
    assert(quality and quality.name=="rare", "Pipette must preserve item quality")
    player.clear_cursor()

    local c=context.classes
    local floor=c.Floor.init(1,"simplex")
    floor:insert(line)
    local item={proto=proto,amount=1,quality_proto=rare}
    line.products={item}
    floor.ingredients={item}
    local module=c.Module.init(prototyper.util.find("modules","speed-module","speed"),1,rare)
    line.machine.module_set:insert(module)
    local beacon=c.Beacon.init(line,prototyper.util.find("beacons","beacon"))
    beacon.quality_proto=rare
    line:set_beacon(beacon)

    local function invoke(handler,tags,input)
        tags.mod="fp";tags.on_gui_click=handler;tags.flags={cursor=true}
        local button=player.gui.screen.add{type="sprite-button",tags=tags}
        player.clear_cursor()
        lib.globals.ui_state(player).last_action=nil
        local event_name=input and "fp_pipette" or defines.events.on_gui_click
        script.get_event_handler(event_name){name=event_name,tick=game.tick,player_index=player.index,
            element=button,input_name=input and "fp_pipette" or nil,
            button=defines.mouse_button_type.left,control=false,alt=false,shift=false}
        button.destroy()
    end

    for _,input in ipairs{false,true} do
        invoke("act_on_compact_machine",{line_id=line.id},input)
        entity=blueprint(player)
        assert(entity.quality=="uncommon" and entity.recipe_quality=="rare")
        invoke("act_on_compact_beacon",{line_id=line.id},input)
        assert(player.cursor_ghost and player.cursor_ghost.quality.name=="rare")
        for _,case in ipairs{
            {"act_on_compact_module",{module_id=module.id},"speed-module"},
            {"act_on_compact_item",{line_id=line.id,item_category="products",item_index=1},"iron-plate"},
            {"act_on_compact_ingredient",{floor_id=floor.id,item_index=1},"iron-plate"}
        } do
            invoke(case[1],case[2],input)
            local name=player.cursor_stack.valid_for_read and player.cursor_stack.name or player.cursor_ghost.name
            if type(name)~="string" then name=name.name end
            local selected_quality=player.cursor_stack.valid_for_read and player.cursor_stack.quality
                or player.cursor_ghost.quality
            assert(name==case[3] and selected_quality.name=="rare",
                "Both pipette invocations must preserve quality: "..case[1].." input="..tostring(input)
                    .." selected="..tostring(name).."/"..tostring(selected_quality.name))
        end
    end
    for _,handler in ipairs{"act_on_compact_ingredient","act_on_compact_item"} do
        assert(GUI_HANDLERS[handler].shortcuts.left==GUI_HANDLERS[handler].inputs.fp_pipette)
        local filter
        for _,action in pairs(GUI_HANDLERS[handler].actions) do
            if action.name=="filter_entity" then filter=action end
        end
        assert(filter and filter.binding_string==nil,"Entity filters remain accessible from the menu")
    end
    player.clear_cursor()
    if options.screenshots and options.filter=="Actions" then
        script.on_nth_tick(630,function()
            script.on_nth_tick(630,nil)
            local tags={mod="fp",on_gui_click="act_on_line_machine",machine_id=line.machine.id,
                flags={archived=false,cursor=true,factoriopedia=true}}
            modal_dialog.open_context_menu(player,tags,"act_on_line_machine",
                GUI_HANDLERS.act_on_line_machine.actions,{x=80,y=80})
            tags={mod="fp",on_gui_click="act_on_compact_machine",line_id=line.id,
                flags={cursor=true,factoriopedia=true}}
            modal_dialog.open_context_menu(player,tags,"act_on_compact_machine",
                GUI_HANDLERS.act_on_compact_machine.actions,{x=440,y=80})
        end)
        script.on_nth_tick(640,function()
            script.on_nth_tick(640,nil)
            game.take_screenshot{player=player,show_gui=true,force_render=true,
                resolution={player.display_resolution.width,player.display_resolution.height},
                path="quality-ui/restored-actions-menu.png"}
        end)
    end
end}
