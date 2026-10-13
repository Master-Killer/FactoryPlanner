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
        local function click(element)
            lib.globals.ui_state(player).last_action=nil
            script.get_event_handler(defines.events.on_gui_click){name=defines.events.on_gui_click,
                tick=game.tick,player_index=player.index,element=element,
                button=defines.mouse_button_type.left,control=false,alt=false,shift=false}
        end
        local function choose(elements, name)
            elements.technology_selector.elem_value=name
            script.get_event_handler(defines.events.on_gui_elem_changed){name=defines.events.on_gui_elem_changed,
                tick=game.tick,player_index=player.index,element=elements.technology_selector}
        end
        lib.gui.open_dialog(player,{dialog="picker",modal_data={item_category="product"}})
        local e = lib.globals.modal_elements(player)
        click(e.technology_mode)
        assert(e.technology_frame.visible and not e.picker_content_frame.visible)
        assert(e.technology_selector.elem_type == "technology")
        choose(e,"test-technology-ratio")
        e.item_amount_textfield.text="60"
        script.get_event_handler(defines.events.on_gui_text_changed){name=defines.events.on_gui_text_changed,
            tick=game.tick,player_index=player.index,element=e.item_amount_textfield}
        assert(e.dialog_submit_button.enabled)
        assert(e.technology_details.children[2].children[4].number==6,
            "The selector must show the exact pack quantity, not a generic flask")
        lib.gui.close_dialog(player,"submit")
        local itemproto = prototyper.util.find("items","custom-technology-test-technology-ratio","entity")
        local target = factory:find{proto=itemproto}
        assert(target and target.proto.technology_name == "test-technology-ratio" and not target.quality_proto)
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
        assert(e.technology_frame.visible and e.technology_selector.elem_value=="test-technology-ratio")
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

        lib.context.set(player,factory)
        lib.gui.open_dialog(player,{dialog="picker",modal_data={item_category="product"}})
        e=lib.globals.modal_elements(player);click(e.technology_mode);choose(e,"test-technology-ratio")
        assert(not e.dialog_submit_button.enabled,"A duplicate technology target must be rejected")
        choose(e,"test-technology-same")
        e.item_amount_textfield.text="60"
        script.get_event_handler(defines.events.on_gui_text_changed){name=defines.events.on_gui_text_changed,
            tick=game.tick,player_index=player.index,element=e.item_amount_textfield}
        assert(e.dialog_submit_button.enabled,"Equal costs must not merge different technology targets")
        if options.screenshots then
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
        else lib.gui.close_dialog(player,"cancel") end
    end
}
