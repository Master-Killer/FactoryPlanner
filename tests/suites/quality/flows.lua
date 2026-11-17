---@diagnostic disable

local helpers = require("helpers")
local options = script and require("options") or {}
local structures = script and require("__factoryplanner__.backend.calculation.structures")

local function amount(items, name, quality)
    for _, item in pairs(items) do
        if item.proto.name == name and (item.quality_proto and item.quality_proto.name or "normal") == quality then
            return item:get_remaining_amount()
        end
    end
    return 0
end

return {
    setup=function()
        data:extend{
            {type="recipe", name="test-flow-pair", enabled=true, energy_required=1,
                icon="__base__/graphics/icons/iron-plate.png",
                ingredients={{type="item", name="iron-ore", amount=1}},
                results={{type="item", name="iron-plate", amount=1, quality_min="rare", quality_max="rare"},
                    {type="item", name="copper-plate", amount=1, quality_min="rare", quality_max="rare"}}},
            {type="recipe", name="test-flow-consumer", enabled=true, energy_required=1,
                ingredients={{type="item", name="iron-plate", amount=1},
                    {type="item", name="copper-plate", amount=2}},
                results={{type="item", name="iron-gear-wheel", amount=1}}}
        }
    end,
    check=function(context)
        local c, player = context.classes, game.players[1]
        if not player.force.is_quality_unlocked("rare") then player.force.research_all_technologies() end
        local district = c.District.init(); lib.globals.player_table(player).realm:insert(district)
        local factory = c.Factory.init("explicit-quality-flows", "simplex")
        factory:set_adjustable_blocks(false)
        factory.simplex_compatibility="legacy"
        district:insert(factory); lib.context.set(player, factory)
        local rare = prototyper.util.find("qualities", "rare")
        local target = c.FactoryItem.init(prototyper.util.find("items", "iron-gear-wheel", "item"), "product", rare)
        target.definition.amount=1; factory:insert(target)
        local producer = c.Line.init(prototyper.util.find("recipes", "test-flow-pair"))
        local consumer = c.Line.init(prototyper.util.find("recipes", "test-flow-consumer"))
        consumer.recipe.quality_proto=rare
        for _, line in ipairs{producer, consumer} do
            factory.top_floor:insert(line)
            line:change_machine_to_proto(player, helpers.find_machine("assembling-machine-2"))
        end
        local iron = structures.pack_item{type="item", name="iron-plate", quality="rare"}
        local copper = structures.pack_item{type="item", name="copper-plate", quality="rare"}
        solver.update(player, factory)
        assert(helpers.approx(target.amount,1) and helpers.approx(amount(factory.top_floor.products,"iron-plate","rare"),1))
        assert(amount(factory.top_floor.ingredients,"copper-plate","rare")==0,
            "The default optimum must use local qualified production in this case")

        factory:set_flow_constraint(copper,"output")
        factory:set_flow_constraint(iron,"balance")
        solver.update(player, factory)
        assert((factory.top_floor.solver_error=="flow_target_unsatisfied" or factory.top_floor.solver_error=="no_solution") and target.amount==0, "Closed status="..tostring(factory.top_floor.solver_error).."; target="..target.amount)
        assert(factory.simplex_flow_constraints[iron]=="balance", "An impossible plan must preserve the choice")
        factory:set_flow_constraint(copper,"input")
        solver.update(player, factory)
        assert(not factory.top_floor.solver_error and helpers.approx(target.amount,1))
        assert(amount(factory.top_floor.products,"iron-plate","rare")==0
            and helpers.approx(amount(factory.top_floor.ingredients,"copper-plate","rare"),1),
            "An explicit copper input must replace the iron surplus")

        factory:set_flow_constraint(copper,"output")
        solver.update(player, factory)
        assert((factory.top_floor.solver_error=="flow_target_unsatisfied" or factory.top_floor.solver_error=="no_solution") and target.amount==0,
            "Output-only must not silently authorize an import")
        factory:set_flow_constraint(copper,"free")
        solver.update(player, factory)
        assert(not factory.top_floor.solver_error and helpers.approx(target.amount,1))
        assert(helpers.approx(amount(factory.top_floor.ingredients,"copper-plate","rare"),1))
        assert(amount(factory.top_floor.products,"copper-plate","rare")==0,
            "A free flow must not create a simultaneous artificial import and export")

        local inactive = "item@8:uncommon/copper-plate"
        factory:set_flow_constraint(inactive,"balance")
        solver.update(player, factory)
        assert(helpers.approx(target.amount,1), "A setting for another quality must not constrain rare copper")
        local clone = factory:clone(player)
        assert(clone.simplex_flow_constraints[iron]=="balance" and clone.simplex_flow_constraints[inactive]=="balance")
        clone:set_flow_constraint(copper,nil)
        assert(factory.simplex_flow_constraints[copper]=="free", "Cloning must not share the settings table")
        local imported, err=lib.porter.process_export_string(player,lib.porter.generate_export_string({factory}))
        assert(lib.porter.unpack_export_string(lib.porter.generate_export_string({factory})).quality_schema==3,
            "Earlier quality builds must reject explicit flow choices instead of silently discarding them")
        assert(imported and not err and imported.factories[1].simplex_flow_constraints[copper]=="free",
            "Export and import must preserve the policies")

        local subfloor = c.Floor.init(2,"simplex")
        factory.top_floor:replace(producer,subfloor); subfloor:insert(producer)
        solver.update(player,factory)
        assert(not factory.top_floor.solver_error and helpers.approx(target.amount,1))
        assert(helpers.approx(amount(factory.top_floor.ingredients,"copper-plate","rare"),1),
            "Plan policies must also apply to the external balance of a proportional subfloor")
        factory.top_floor:set_solver("gaussian",true); solver.update(player,factory)
        assert(factory.top_floor.solver_error and target.amount==0)
        factory.top_floor:set_solver("simplex",true); solver.update(player,factory)
        assert(helpers.approx(target.amount,1))
        factory:set_flow_constraint(iron,nil); factory:set_flow_constraint(copper,nil)
        factory:set_flow_constraint(inactive,nil); solver.update(player,factory)
        assert(helpers.approx(amount(factory.top_floor.products,"iron-plate","rare"),1),
            "Returning to defaults must restore the original balance")
        context.quality_flows={factory=factory,producer=producer,consumer=consumer,iron=iron,copper=copper}

        factory.last_recipe_line_id=producer.id
        main_dialog.rebuild(player,false); lib.gui.run_refresh(player,"all")
        local root=lib.globals.main_elements(player).main_frame
        local function find(action,key,parent)
            for _,child in pairs((parent or root).children) do
                if (child.tags.on_gui_click==action or child.tags.on_gui_selection_state_changed==action
                    or child.tags.on_gui_text_changed==action)
                    and (not key or child.tags.item_key==key) then return child end
                local found=find(action,key,child); if found then return found end
            end
        end
        local function dispatch(element,event_name,button)
            assert(element,"Missing flow control")
            lib.globals.ui_state(player).last_action=nil
            script.get_event_handler(event_name){name=event_name,tick=game.tick,player_index=player.index,
                element=element,button=button or defines.mouse_button_type.left,control=false,alt=false,shift=false}
        end
        local function click(key,button)
            dispatch(find("switch_simplex_flow",key),defines.events.on_gui_click,button)
        end
        factory:set_flow_constraint(copper,"output"); solver.update(player,factory)
        lib.gui.run_refresh(player,"production")
        local copper_button=find("switch_simplex_flow",copper)
        assert(copper_button and copper_button.quality.name=="rare", "Flow buttons must preserve the quality badge")
        local previous_error=factory.top_floor.solver_error
        click(iron)
        assert(factory.simplex_flow_constraints[iron]==nil and find("choose_simplex_flow_mode",iron),
            "Selecting a flow opens its editor without changing its rule")
        assert(factory.top_floor.solver_error==previous_error, "Selecting a flow must not recalculate the plan")
        local iron_mode=find("choose_simplex_flow_mode",iron)
        iron_mode.selected_index=1
        dispatch(iron_mode,defines.events.on_gui_selection_state_changed)
        assert(factory.top_floor.solver_error and find("switch_simplex_flow",iron))
        click(copper)
        local dropdown=find("choose_simplex_flow_mode",copper)
        assert(dropdown and dropdown.selected_index==4, "Selection exposes the current direction")
        dropdown.selected_index=2
        dispatch(dropdown,defines.events.on_gui_selection_state_changed)
        assert(factory.simplex_flow_constraints[copper]=="free" and helpers.approx(target.amount,1),
            "An explicit rule change restores production")
        dropdown=find("choose_simplex_flow_mode",copper)
        dropdown.selected_index=4
        dispatch(dropdown,defines.events.on_gui_selection_state_changed)
        assert(factory.simplex_flow_constraints[copper]=="output" and factory.top_floor.solver_error,
            "Direction changes must recalculate immediately and preserve an impossible choice")
        dropdown=find("choose_simplex_flow_mode",copper); dropdown.selected_index=3
        dispatch(dropdown,defines.events.on_gui_selection_state_changed)
        assert(factory.simplex_flow_constraints[copper]=="input" and helpers.approx(target.amount,1))
        dropdown=find("choose_simplex_flow_mode",copper); dropdown.selected_index=5
        dispatch(dropdown,defines.events.on_gui_selection_state_changed)
        assert(factory.simplex_flow_constraints[copper]==nil and not factory.top_floor.solver_error,
            "Restoring defaults must remove only this override")
        dropdown=find("choose_simplex_flow_mode",copper); dropdown.selected_index=2
        dispatch(dropdown,defines.events.on_gui_selection_state_changed)
        local copper_control=find("switch_simplex_flow",copper)
        local row=copper_control.parent
        local configured_index, recent_index
        for index,child in ipairs(row.children) do
            if child.type=="label" and type(child.caption)=="table" then
                if child.caption[1]=="fp.flow_selected" then configured_index=index end
                if child.caption[1]=="fp.flow_recent" then recent_index=index end
            end
        end
        assert(configured_index and recent_index and configured_index<recent_index,
            "Configured items must precede unconfigured items from the last recipe")
        local copper_controls=0
        for _,child in ipairs(row.children) do
            if child.tags.item_key==copper then copper_controls=copper_controls+1 end
        end
        assert(copper_controls==1,"A configured recent item must not appear twice in the compact row")
        factory:set_flow_constraint(inactive,"balance"); lib.gui.run_refresh(player,"production")
        assert(find("switch_simplex_flow",inactive), "An inactive quality choice must remain editable")
        click(inactive,defines.mouse_button_type.right)
        dropdown=find("choose_simplex_flow_mode",inactive); dropdown.selected_index=5
        dispatch(dropdown,defines.events.on_gui_selection_state_changed)
        assert(factory.simplex_flow_constraints[inactive]==nil)
        assert(not find("choose_simplex_flow_mode",inactive), "The inactive setting disappears only after explicit reset")

        dispatch(find("toggle_flow_browser"),defines.events.on_gui_click)
        local elements=lib.globals.main_elements(player).solver_bar
        local search=find("search_flow_objects")
        local filter=find("filter_flow_objects")
        local machines=producer.machine.amount
        search.text="copper"
        dispatch(search,defines.events.on_gui_text_changed)
        assert(search.valid and helpers.approx(producer.machine.amount,machines),
            "Searching must keep the text field alive and must not recalculate production")
        assert(#elements.browser_items.children>0)
        for _,button in pairs(elements.browser_items.children) do
            assert(string.find(button.tags.item_key,"copper",1,true), "Search must filter the list")
        end
        filter.selected_index=2; dispatch(filter,defines.events.on_gui_selection_state_changed)
        assert(#elements.browser_items.children==1 and elements.browser_items.children[1].tags.item_key==copper,
            "The external-input filter must show the actual qualified copper deficit")
        filter.selected_index=3; dispatch(filter,defines.events.on_gui_selection_state_changed)
        assert(elements.browser_empty.visible and find("switch_simplex_flow",iron),
            "An empty result must not hide existing choices")
        search.text=""; dispatch(search,defines.events.on_gui_text_changed)
        filter.selected_index=4; dispatch(filter,defines.events.on_gui_selection_state_changed)
        assert(#elements.browser_items.children==2, "The configured filter must retain both explicit choices")
        local player_table=lib.globals.player_table(player)
        local original_translations=player_table.translation_tables
        player_table.translation_tables={item={["copper-plate"]="Cuivre traduit"},quality={rare="Qualité spéciale"}}
        search.text="CUIVRE"; dispatch(search,defines.events.on_gui_text_changed)
        assert(#elements.browser_items.children==1, "Search must use translated object names without case sensitivity")
        search.text="spéciale"; dispatch(search,defines.events.on_gui_text_changed)
        assert(#elements.browser_items.children==2, "Search must distinguish qualities by translated names")
        player_table.translation_tables=original_translations
        search.text=""; dispatch(search,defines.events.on_gui_text_changed)
        filter.selected_index=1; dispatch(filter,defines.events.on_gui_selection_state_changed)
        click(copper,defines.mouse_button_type.right)
        if not find("choose_simplex_flow_mode",copper) then click(copper,defines.mouse_button_type.right) end
        local balance_label
        for _,child in pairs(lib.globals.main_elements(player).solver_bar.flow.children) do
            for _,element in pairs(child.children) do
                if element.tags.flow_balance then balance_label=element end
            end
        end
        assert(balance_label and balance_label.caption[1]=="fp.flow_result_input", "The selected flow must display its actual balance")
        factory:set_flow_constraint(copper,"output"); solver.update(player,factory); lib.gui.run_refresh(player,"production")
        for _,child in pairs(lib.globals.main_elements(player).solver_bar.flow.children) do
            for _,element in pairs(child.children) do
                if element.tags.flow_balance then
                    assert(element.caption[1]=="fp.flow_result_unavailable", "An impossible plan must not display a zero balance")
                end
            end
        end
        factory:set_flow_constraint(copper,"free"); solver.update(player,factory); lib.gui.run_refresh(player,"production")
        assert(lib.globals.ui_state(player).simplex_flow_browser.open,
            "Recalculating must preserve the open list and its filters")
        dispatch(find("toggle_flow_browser"),defines.events.on_gui_click)

        local extra_count=0
        for _,proto in pairs(prototyper.util.find("items",nil,"item").members) do
            local extra=c.FactoryItem.init(proto)
            extra.definition.amount=0; factory:insert(extra)
            extra_count=extra_count+1
            if extra_count==60 then break end
        end
        assert(extra_count==60, "The large-list fixture needs sixty distinct ordinary objects")
        solver.update(player,factory); lib.gui.run_refresh(player,"production")
        assert(helpers.approx(target.amount,1), "Opening a larger catalogue must not alter the qualified balance")
        dispatch(find("toggle_flow_browser"),defines.events.on_gui_click)
        local grid=lib.globals.main_elements(player).solver_bar.browser_items
        assert(#grid.children>=60 and #grid.children>grid.column_count,
            "A large list must wrap into multiple rows instead of a single horizontal strip")
        assert(grid.parent.style.maximal_height==120)
        assert(grid.parent.style.minimal_height>0,
            "The open browser must reserve visible space when the production table fills the window")
        local browser_only
        for _,button in ipairs(grid.children) do
            local key=button.tags.item_key
            if not factory.simplex_flow_constraints[key] and find("switch_simplex_flow",key)==button then
                browser_only=key; break
            end
        end
        assert(browser_only, "The fixture must include an unconfigured flow absent from the compact row")
        click(browser_only,defines.mouse_button_type.right)
        assert(find("choose_simplex_flow_mode",browser_only),
            "Right-clicking a browser-only flow must open its editor without configuring it first")
        assert(factory.simplex_flow_constraints[browser_only]==nil,
            "Opening the editor must not change the flow policy")
        click(browser_only,defines.mouse_button_type.right)
        assert(not find("choose_simplex_flow_mode",browser_only), "Right-clicking again must close the editor")
        dispatch(find("toggle_flow_browser"),defines.events.on_gui_click)

        if options.screenshots and options.filter~="" then
            lib.globals.ui_state(player).simplex_flow_selection=nil
            lib.gui.run_refresh(player,"production")
            root.visible=true; root.location={24,24}
            local resolution={player.display_resolution.width,player.display_resolution.height}
            script.on_nth_tick(602,function()
                script.on_nth_tick(602,nil)
                game.take_screenshot{player=player,show_gui=true,force_render=true,resolution=resolution,
                    path="quality-ui/flows.png"}
            end)
            script.on_nth_tick(604,function()
                script.on_nth_tick(604,nil)
                click(copper,defines.mouse_button_type.right)
            end)
            script.on_nth_tick(606,function()
                script.on_nth_tick(606,nil)
                game.take_screenshot{player=player,show_gui=true,force_render=true,resolution=resolution,
                    path="quality-ui/flow-direction.png"}
            end)
            script.on_nth_tick(608,function()
                script.on_nth_tick(608,nil)
                dispatch(find("toggle_flow_browser"),defines.events.on_gui_click)
            end)
            script.on_nth_tick(610,function()
                script.on_nth_tick(610,nil)
                game.take_screenshot{player=player,show_gui=true,force_render=true,resolution=resolution,
                    path="quality-ui/flow-browser.png"}
            end)
        end

    end
}
