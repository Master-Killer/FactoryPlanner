---@diagnostic disable
local helpers = require("helpers")
local options = script and require("options") or {}
local techutil = script and require("__factoryplanner__.util.technology")

return {
    setup=function()
        local copy = require("util").table.deepcopy
        for _, suffix in ipairs{"ratio", "same", "slow"} do
            local tech = copy(data.raw.technology.automation)
            tech.name = "test-technology-" .. suffix
            tech.localised_name = {"", "Research ratios 1 / 2 / 3 / 6", suffix=="slow" and " · 45 s" or ""}
            tech.prerequisites = nil
            tech.effects = nil
            tech.unit = {count=100, time=suffix == "slow" and 45 or 30,
                ingredients={{"automation-science-pack",1},{"logistic-science-pack",2},
                    {"chemical-science-pack",3},{"space-science-pack",6}}}
            data:extend{tech}
        end
    end,
    check=function(context)
        local c, player = context.classes, game.players[1]
        local district = c.District.init()
        lib.globals.player_table(player).realm:insert(district)
        local factory = c.Factory.init("technology-selector", "simplex")
        district:insert(factory); lib.context.set(player, factory)
        main_dialog.rebuild(player, false)
        local function click(element, alt)
            lib.globals.ui_state(player).last_action=nil
            script.get_event_handler(defines.events.on_gui_click){name=defines.events.on_gui_click,
                tick=game.tick,player_index=player.index,element=element,
                button=defines.mouse_button_type.left,control=false,alt=alt or false,shift=false}
        end
        local function choose(elements, name)
            elements.technology_selector.elem_value=name
            script.get_event_handler(defines.events.on_gui_elem_changed){name=defines.events.on_gui_elem_changed,
                tick=game.tick,player_index=player.index,element=elements.technology_selector}
        end
        lib.gui.open_dialog(player,{dialog="picker",modal_data={item_category="ingredient"}})
        local e = lib.globals.modal_elements(player)
        assert(e.mode_buttons.ingredient.toggled and e.picker_content_frame.visible)
        e.search_textfield.text = "iron"
        e.item_amount_textfield.text = "42"
        click(e.mode_buttons.technology)
        assert(e.mode_buttons.technology.toggled and not e.mode_buttons.ingredient.toggled)
        assert(e.technology_frame.visible and not e.picker_content_frame.visible and not e.search_textfield.visible)
        assert(not e.belt_flow.visible and not e.quality_selector.parent.visible)
        assert(e.item_amount_textfield.text == "")
        assert(e.technology_selector.elem_type == "technology")
        choose(e,"test-technology-ratio")
        assert(e.amount_label.caption[1] == "fp.technology_rate")
        e.item_amount_textfield.text = "17"
        click(e.mode_buttons.product)
        assert(e.mode_buttons.product.toggled and e.picker_content_frame.visible and e.search_textfield.visible)
        assert(e.search_textfield.text == "iron" and e.amount_label.caption[1] == "fp.amount_per")
        assert(e.item_amount_textfield.text == "" and not e.dialog_submit_button.enabled)
        click(e.mode_buttons.technology)
        e.item_amount_textfield.text="60"
        script.get_event_handler(defines.events.on_gui_text_changed){name=defines.events.on_gui_text_changed,
            tick=game.tick,player_index=player.index,element=e.item_amount_textfield}
        assert(e.dialog_submit_button.enabled)
        assert(e.technology_details.children[2].children[4].number==6,
            "The selector must show the exact pack quantity, not a generic flask")
        lib.gui.close_dialog(player,"submit")
        local itemproto = prototyper.util.find("items","custom-technology-test-technology-ratio","entity")
        local target = factory:find{proto=itemproto}
        assert(target and target.proto.technology_name == "test-technology-ratio" and not target.quality_proto
            and target.category == "product")
        target.definition.amount=1
        local recipe = prototyper.util.find("recipes","impostor-technology-test-technology-ratio")
        local line = c.Line.init(recipe)
        factory.top_floor:insert(line)
        line:change_machine_to_proto(player,prototyper.util.find("machines","lab",recipe.combined_category))
        local force=player.force
        local speed,productivity=force.laboratory_speed_modifier,force.laboratory_productivity_bonus
        force.laboratory_speed_modifier=0;force.laboratory_productivity_bonus=0
        solver.update(player,factory)
        for _, engine in ipairs{"sequential", "gaussian", "simplex"} do
            factory.top_floor.solver=engine;factory:clear_solver_cache();solver.update(player,factory)
            assert(helpers.approx(line.machine.amount,30) and helpers.approx(target.amount,1),
                engine .. ": one credited unit/s needs 30 speed-1 labs")
        end
        if script.active_mods["space-age"] then
            local logistic = prototyper.util.find("recipes","impostor-technology-logistic-system")
            assert(logistic and #logistic.ingredients==4)
            local expected={['automation-science-pack']=true,['logistic-science-pack']=true,
                ['chemical-science-pack']=true,['space-science-pack']=true}
            for _, ingredient in ipairs(logistic.ingredients) do
                assert(expected[ingredient.name] and ingredient.amount==1,
                    "Robot logistics must use its exact red/green/blue/white set")
            end
        end
        local ratios={['automation-science-pack']=1,['logistic-science-pack']=2,
            ['chemical-science-pack']=3,['space-science-pack']=6}
        for _,ingredient in ipairs(line.ingredients) do
            if ratios[ingredient.proto.name] then
                assert(helpers.approx(ingredient.amount,ratios[ingredient.proto.name]))
            end
        end
        -- Factory-specific research speed replaces the force bonus, independently of productivity.
        force.laboratory_speed_modifier=0.5
        lib.gui.open_dialog(player,{dialog="utility"})
        local utility=lib.globals.modal_elements(player)
        local function set_speed(text)
            utility.laboratory_speed_field.text=text
            script.get_event_handler(defines.events.on_gui_text_changed){name=defines.events.on_gui_text_changed,
                tick=game.tick,player_index=player.index,element=utility.laboratory_speed_field}
            solver.update(player,factory)
        end
        assert(utility.laboratory_speed_field.text=="")
        set_speed("100")
        assert(factory.laboratory_speed_bonus==10000 and helpers.approx(line.machine.amount,15),
            "A +100% custom research bonus replaces +50% force speed instead of adding to it")
        local with_speed=c.Factory.unpack(factory:pack(false))
        assert(with_speed.laboratory_speed_bonus==10000 and with_speed:get_laboratory_speed_modifier(force)==1)
        set_speed("0")
        assert(helpers.approx(line.machine.amount,30),"An explicit zero must override the force bonus")
        set_speed("")
        assert(factory.laboratory_speed_bonus==nil and helpers.approx(line.machine.amount,20),
            "Clearing the override must restore the current force speed")
        lib.gui.close_dialog(player,"cancel")
        force.laboratory_speed_modifier=0
        solver.update(player,factory)
        lib.gui.run_refresh(player,"production")
        local function find(parent, handler, ordinary)
            for _, child in pairs(parent.children) do
                if child.tags.on_gui_click==handler and child.tags.flags and
                    (ordinary and not child.tags.flags.technology or not ordinary and child.tags.flags.technology) then return child end
                local result=find(child,handler,ordinary)
                if result then return result end
            end
        end
        local function activate_shortcut(button, handler, expected)
            local registered=GUI_HANDLERS[handler]
            local original=registered.handler
            local selected
            registered.handler=function(p,tags,action)
                selected=action
                original(p,tags,action)
            end
            click(button,true)
            registered.handler=original
            assert(selected==expected,"Alt-left must select " .. expected .. " for " .. handler)
        end
        local root=lib.globals.main_elements(player).main_frame
        for _, handler in ipairs{"act_on_line_recipe","act_on_line_item","act_on_item_box"} do
            local button=find(root,handler)
            assert(button,"Technology action flags must be carried by " .. handler)
            modal_dialog.open_context_menu(player,button.tags,handler,GUI_HANDLERS[handler].actions,{x=100,y=100})
            local menu=lib.globals.ui_state(player).context_menu
            local technology_button
            for _, child in pairs(menu.children[1].children) do
                if child.tags.action=="open_technology" then technology_button=child end
            end
            assert(technology_button and technology_button.enabled,"The technology tree must be reachable from " .. handler)
            assert(serpent.line(technology_button.children[1].children[3].caption)==
                serpent.line(lib.actions.shortcut_string("alt-left")),
                "The technology menu must display its shortcut")
            if not options.screenshots then activate_shortcut(button,handler,"open_technology") end
            modal_dialog.close_context_menu(player)
            player.opened=nil
            game.tick_paused=false
        end
        if not options.screenshots then
            local ingredient=find(root,"act_on_line_item",true)
            assert(ingredient)
            activate_shortcut(ingredient,"act_on_line_item","factoriopedia")
            player.opened=nil;game.tick_paused=false
        end
        compact_dialog.rebuild(player,false)
        local compact=lib.globals.ui_state(player).compact_elements.compact_frame
        for _,handler in ipairs{"act_on_compact_recipe","act_on_compact_item"} do
            local button=find(compact,handler)
            assert(button,"Compact technology action flags must be carried by " .. handler)
            modal_dialog.open_context_menu(player,button.tags,handler,GUI_HANDLERS[handler].actions,{x=100,y=100})
            local technology_button
            for _,child in pairs(lib.globals.ui_state(player).context_menu.children[1].children) do
                if child.tags.action=="open_technology" then technology_button=child end
            end
            assert(technology_button and technology_button.enabled)
            assert(serpent.line(technology_button.children[1].children[3].caption)==
                serpent.line(lib.actions.shortcut_string("alt-left")),
                "The technology menu must display its shortcut")
            if not options.screenshots then activate_shortcut(button,handler,"open_technology") end
            modal_dialog.close_context_menu(player)
            player.opened=nil;game.tick_paused=false
        end
        if not options.screenshots then
            local ingredient=find(compact,"act_on_compact_item",true)
            assert(ingredient)
            activate_shortcut(ingredient,"act_on_compact_item","factoriopedia")
            player.opened=nil;game.tick_paused=false
        end
        assert(not lib.actions.can_open_factoriopedia({technology=true,factoriopedia=true}),
            "Technology targets must select the tree when both native entries exist")
        assert(lib.actions.can_open_factoriopedia({factoriopedia=true}),
            "Ordinary objects must keep their Factoriopedia action")
        assert(not lib.actions.can_open_technology({technology=false}),"Regular items must not expose the technology action")
        force.laboratory_productivity_bonus=1
        solver.update(player,factory)
        assert(helpers.approx(line.machine.amount,15),"Productivity must reduce lab and pack needs exactly once")
        force.laboratory_speed_modifier=speed;force.laboratory_productivity_bonus=productivity
        local restored=c.Factory.unpack(factory:pack(false))
        district:insert(restored);restored:index()
        assert(restored:validate(player) and restored.first.proto.name==itemproto.name)
        local exported,error=lib.porter.process_export_string(player,lib.porter.generate_export_string({factory}))
        assert(exported and not error and exported.factories[1].first.proto.name==itemproto.name)
        lib.context.set(player,factory)
        lib.gui.open_dialog(player,{dialog="picker",modal_data={item_category="product",item_id=target.id}})
        e=lib.globals.modal_elements(player)
        assert(not e.mode_buttons and e.technology_frame.visible and e.technology_selector.elem_value=="test-technology-ratio")
        choose(e,"test-technology-slow")
        lib.gui.close_dialog(player,"submit")
        assert(target.proto.name=="custom-technology-test-technology-slow" and line.recipe.proto.energy==45,
            "Editing must replace the target and matching research lines together")
        techutil.convert(player,factory,{item_id=target.id,product_name=target.proto.name},itemproto)
        line.recipe:validate(player)

        -- Historical references survive validation/import and require an explicit selection.
        local oldproduct="custom-research-1800"
        target.proto={name=oldproduct,category="entity",data_type="items",simplified=true}
        line.recipe.proto={name="impostor-research-old-1800",data_type="recipes",
            simplified=true,research_product=oldproduct}
        line.comment="preserve this comment"
        factory.simplex_flow_constraints['entity/'..oldproduct]="output"
        factory:validate(player)
        assert(not factory.valid and #techutil.pending(factory)==2)
        local imported=c.Factory.unpack(factory:pack(false))
        district:insert(imported);imported:index();imported:validate(player)
        assert(imported.top_floor.first.recipe.proto.research_product==oldproduct,
            "Imports must retain the historical relationship when available")
        lib.context.set(player,factory)
        lib.gui.open_dialog(player,{dialog="picker",modal_data={item_category="product",technology_mode=true,
            technology_conversion={item_id=target.id,product_name=oldproduct}}})
        e=lib.globals.modal_elements(player)
        assert(e.item_amount_textfield.text==tostring(target.definition.amount * lib.globals.preferences(player).timescale))
        choose(e,"test-technology-ratio")
        lib.gui.close_dialog(player,"submit")
        assert(factory.valid and target.definition.amount==1 and line.comment=="preserve this comment")
        assert(line.recipe.proto==recipe and line.machine.proto.name=="lab")
        assert(factory.simplex_flow_constraints['entity/'..itemproto.name]=="output")
        assert(#techutil.pending(factory)==0)

        lib.gui.open_dialog(player,{dialog="picker",modal_data={item_category="product",create_factory=true}})
        e = lib.globals.modal_elements(player)
        click(e.mode_buttons.technology)
        choose(e,"test-technology-ratio")
        e.item_amount_textfield.text="60"
        script.get_event_handler(defines.events.on_gui_text_changed){name=defines.events.on_gui_text_changed,
            tick=game.tick,player_index=player.index,element=e.item_amount_textfield}
        assert(e.dialog_submit_button.enabled, "A new factory must accept a technology already used in the current factory")
        lib.gui.close_dialog(player,"submit")
        local new_factory = lib.context.get(player,"Factory")
        assert(new_factory ~= factory and new_factory:find{proto=itemproto})

        lib.context.set(player,factory)
        lib.gui.open_dialog(player,{dialog="picker",modal_data={item_category="product"}})
        e=lib.globals.modal_elements(player);click(e.mode_buttons.technology);choose(e,"test-technology-ratio")
        assert(not e.dialog_submit_button.enabled,"A duplicate technology target must be rejected")
        choose(e,"test-technology-same")
        e.item_amount_textfield.text="60"
        script.get_event_handler(defines.events.on_gui_text_changed){name=defines.events.on_gui_text_changed,
            tick=game.tick,player_index=player.index,element=e.item_amount_textfield}
        assert(e.dialog_submit_button.enabled,"Equal costs must not merge different technology targets")
        if options.screenshots then
            lib.globals.preferences(player).pause_on_interface=false
            game.tick_paused=false
            if script.active_mods["space-age"] then choose(e,"logistic-system") end
            script.on_nth_tick(610,function()
                script.on_nth_tick(610,nil)
                local root=lib.globals.main_elements(player).main_frame
                root.visible=true;root.location={24,24}
                lib.globals.modal_elements(player).modal_frame.force_auto_center()
                game.take_screenshot{player=player,show_gui=true,force_render=true,
                    resolution={player.display_resolution.width,player.display_resolution.height},
                    path=script.active_mods["space-age"] and "quality-ui/technology-selector-space-age.png"
                        or "quality-ui/technology-selector.png"}
            end)
            script.on_nth_tick(620,function()
                script.on_nth_tick(620,nil)
                lib.gui.close_dialog(player,"cancel")
                lib.context.set(player,factory)
                player.force.recipes["steel-plate"].enabled=true
                player.force.recipes["plastic-bar"].enabled=true
                lib.gui.open_dialog(player,{dialog="utility"})
                local controls=lib.globals.modal_elements(player)
                controls.laboratory_speed_field.text="100"
                script.get_event_handler(defines.events.on_gui_text_changed){name=defines.events.on_gui_text_changed,
                    tick=game.tick,player_index=player.index,element=controls.laboratory_speed_field}
                game.take_screenshot{player=player,show_gui=true,force_render=true,
                    resolution={player.display_resolution.width,player.display_resolution.height},
                    path="quality-ui/laboratory-speed.png"}
            end)
            script.on_nth_tick(630,function()
                script.on_nth_tick(630,nil)
                lib.gui.close_dialog(player,"cancel")
                lib.gui.run_refresh(player,"production")
                local button=find(lib.globals.main_elements(player).main_frame,"act_on_line_recipe")
                modal_dialog.open_context_menu(player,button.tags,"act_on_line_recipe",
                    GUI_HANDLERS.act_on_line_recipe.actions,{x=900,y=450})
                game.take_screenshot{player=player,show_gui=true,force_render=true,
                    resolution={player.display_resolution.width,player.display_resolution.height},
                    path="quality-ui/technology-context-menu.png"}
            end)
            script.on_nth_tick(640,function()
                script.on_nth_tick(640,nil)
                local menu=lib.globals.ui_state(player).context_menu
                for _,child in pairs(menu.children[1].children) do
                    if child.tags.action=="open_technology" then click(child);break end
                end
                game.take_screenshot{player=player,show_gui=true,force_render=true,
                    resolution={player.display_resolution.width,player.display_resolution.height},
                    path="quality-ui/technology-tree.png"}
            end)
        else lib.gui.close_dialog(player,"cancel") end
    end
}
