---@diagnostic disable

local items = require("suite.items")

local function menu(player, handler, flags)
    modal_dialog.open_context_menu(player,{mod="fp",on_gui_click=handler,flags=flags},
        handler,GUI_HANDLERS[handler].actions,{x=100,y=100})
    local result = {}
    local context_menu = lib.globals.ui_state(player).context_menu
    if not context_menu then return result end
    for _, button in pairs(context_menu.children[1].children) do
        result[button.tags.action] = button.enabled
    end
    modal_dialog.close_context_menu(player)
    return result
end

local function contains(tooltip, name)
    return serpent.line(tooltip):find("fp.action_"..name,1,true)~=nil
end

local function find(parent, predicate)
    for _, child in pairs(parent.children) do
        if predicate(child.tags) then return child end
        local found = find(child,predicate)
        if found then return found end
    end
end

return {
    context = {check=function()
        items.with_player(function(player)
            for _, solver_name in ipairs{"sequential","simplex","matrix"} do
                local flags={product=true,sequential=solver_name=="sequential",cursor=true,factoriopedia=true}
                local choices=menu(player,"act_on_line_item",flags)
                assert(choices.prioritize==(solver_name=="sequential" and true or nil),
                    "Prioritize must be hidden for solvers that cannot run it")
                local tooltip=lib.actions.generate_tooltip(GUI_HANDLERS.act_on_line_item.actions,flags,true)
                assert(contains(tooltip,"prioritize")== (solver_name=="sequential"))
            end
            for name, handler in pairs(GUI_HANDLERS) do
                if handler.actions then
                    for _, action in pairs(handler.actions) do
                        if action.enable==lib.actions.can_pipette or action.enable==lib.actions.can_put_into_combinator
                                or action.enable==lib.actions.can_open_factoriopedia then
                            local absent={cursor=false,factoriopedia=false}
                            local available={cursor=true,factoriopedia=true}
                            assert(not lib.actions.is_visible(action,absent),name..": unavailable action must be hidden")
                            assert(lib.actions.is_visible(action,available),name..": available action must remain visible")
                            local hidden=menu(player,name,absent)
                            local shown=menu(player,name,available)
                            assert(hidden[action.name]==nil and shown[action.name]==true,
                                name..": target-dependent menu actions must match availability")
                        end
                    end
                end
            end
            local choices=menu(player,"act_on_item_box",{top_level=true,move_left=false,move_right=true})
            assert(choices.move_left==false and choices.move_right==true,
                "Both directions must remain visible at the left edge")
            choices=menu(player,"act_on_item_box",{top_level=true,move_left=true,move_right=false})
            assert(choices.move_left==true and choices.move_right==false,
                "Both directions must remain visible at the right edge")
            assert(menu(player,"act_on_line_fuel",{}).edit_fuel==true)
            assert(menu(player,"act_on_line_item",{}).edit_fuel==nil)

            local flags={ingredient=true,fluid=true,multiple_temperatures=true,cursor=true}
            local actions=GUI_HANDLERS.act_on_line_item.actions
            local concise=lib.actions.generate_tooltip(actions,flags,false)
            local detailed=lib.actions.generate_tooltip(actions,flags,true)
            assert(not contains(concise,"copy") and contains(detailed,"copy"))
            assert(contains(detailed,"edit_temperature") and contains(detailed,"context_menu"),
                "Detailed help must include menu-only actions without inventing a shortcut")
            flags.archived=true
            detailed=lib.actions.generate_tooltip(actions,flags,true)
            assert(not contains(detailed,"edit_temperature"),"Detailed help must not advertise blocked actions")
        end)
    end},
    preferences = {check=function(context)
        items.with_player(function(player,player_table)
            local district=context.classes.District.init()
            player_table.realm:insert(district)
            local factory=context.classes.Factory.init("detailed-action-tooltips","sequential")
            district:insert(factory)
            lib.context.set(player,factory)
            player_table.preferences.show_all_actions=true
            main_dialog.rebuild(player,false)
            local function factory_tooltip()
                local button=find(player_table.ui_state.main_elements.main_frame,
                    function(tags) return tags.on_gui_click=="act_on_factory" end)
                assert(button)
                main_dialog.set_tooltip(player,button,button.tags)
                return button.tooltip
            end
            assert(contains(factory_tooltip(),"edit"))
            lib.gui.open_dialog(player,{dialog="preferences"})
            local option=find(lib.globals.modal_elements(player).modal_frame,
                function(tags) return tags.name=="show_all_actions" end)
            assert(option and option.state)
            option.state=false
            script.get_event_handler(defines.events.on_gui_checked_state_changed){
                name=defines.events.on_gui_checked_state_changed,tick=game.tick,player_index=player.index,element=option}
            assert(not player_table.preferences.show_all_actions)
            assert(not contains(factory_tooltip(),"edit"),"Changing the option must invalidate consumed tooltip caches")
            lib.gui.close_dialog(player,"cancel")
            local exported=lib.preferences.export(player)
            player_table.preferences.show_all_actions=true
            assert(lib.preferences.import(player,exported)==nil and not player_table.preferences.show_all_actions)
            local old=lib.porter.unpack_export_string(exported)
            old.version=8;old.show_all_actions=nil
            assert(lib.preferences.import(player,lib.porter.pack_export_string(old))==nil
                and player_table.preferences.show_all_actions)
            player_table.preferences.show_all_actions=false
            lib.preferences.reload(player_table)
            assert(not player_table.preferences.show_all_actions)
            player_table.preferences.show_all_actions=nil
            lib.preferences.reload(player_table)
            assert(player_table.preferences.show_all_actions,"Detailed action help defaults to enabled")
            local invalid=lib.porter.unpack_export_string(exported)
            invalid.show_all_actions="true"
            assert(lib.preferences.import(player,lib.porter.pack_export_string(invalid))=="unpacking_failure")
            player_table.realm:remove(district)
        end)
    end}
}
