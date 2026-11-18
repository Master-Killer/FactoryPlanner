---@diagnostic disable
local helpers = require("helpers")
local options = script and require("options") or {}
local structures = script and require("__factoryplanner__.backend.calculation.structures")
return {
    setup=function()
        local machine = require("util").table.deepcopy(data.raw["assembling-machine"]["assembling-machine-2"])
        machine.name="test-block-machine"
        machine.crafting_speed=1
        machine.module_slots=0
        machine.allowed_effects=nil
        machine.effect_receiver=nil
        machine.next_upgrade=nil
        data:extend{machine}
        local function recipe(name, inputs, outputs)
            data:extend{{type="recipe", name="test-block-"..name, enabled=true, energy_required=1,
                ingredients=inputs, results=outputs, icon="__base__/graphics/icons/electronic-circuit.png",
                auto_recycle=false, allow_productivity=false}}
        end
        local function item(name,n) return {type="item",name=name,amount=n} end
        recipe("green", {item("iron-plate",1)}, {item("electronic-circuit",1)})
        recipe("red", {item("electronic-circuit",2)}, {item("advanced-circuit",1)})
        recipe("copper", {item("copper-ore",1)}, {item("copper-plate",1)})
        recipe("science", {item("electronic-circuit",1)}, {item("automation-science-pack",1)})
        recipe("consumer", {item("copper-plate",1)}, {item("iron-gear-wheel",1)})
        recipe("iron", {item("copper-plate",1)}, {item("iron-plate",1)})
        recipe("recycle", {item("electronic-circuit",2)}, {item("iron-plate",1)})
        data:extend{
            {type="recipe",name="test-block-steam",enabled=true,energy_required=1,categories={"crafting-with-fluid"},
                ingredients={item("iron-ore",1)},results={{type="fluid",name="steam",amount=2,temperature=500}},
                icon="__base__/graphics/icons/iron-plate.png",auto_recycle=false},
            {type="recipe",name="test-block-steam-consumer",enabled=true,energy_required=1,categories={"crafting-with-fluid"},
                ingredients={{type="fluid",name="steam",amount=2,minimum_temperature=100}},results={item("iron-gear-wheel",1)},
                icon="__base__/graphics/icons/iron-plate.png",auto_recycle=false}
        }
    end,
    check=function(context)
        local classes, player = context.classes, game.players[1]
        local district=classes.District.init()
        lib.globals.player_table(player).realm:insert(district)
        local f=classes.Factory.init("Adjustable circuit block", "sequential")
        district:insert(f);lib.context.set(player,f)
        assert(not classes.Factory.init("New Simplex", "simplex").adjustable_blocks,
            "New Simplex plans use independent blocks by default")
        f:set_adjustable_blocks(true)
        local function line(floor,name)
            local l=classes.Line.init(prototyper.util.find("recipes","test-block-"..name))
            floor:insert(l);l:change_machine_to_proto(player,helpers.find_machine("test-block-machine"))
            return l
        end
        local function target(name,n)
            local t=classes.FactoryItem.init(prototyper.util.find("items",name,"item"),"product")
            t.definition={type="amount",amount=n};f:insert(t);return t
        end
        local function key(name) return structures.pack_item{type="item",name=name} end
        local function close(actual,expected,message)
            assert(helpers.approx(actual,expected),message..": "..tostring(actual).." / "..expected)
        end
        local function amount(items,name)
            for _,i in pairs(items) do if i.proto.name==name then return i.amount end end
            return 0
        end
        local block=classes.Floor.init(2,"gaussian");f.top_floor:insert(block)
        local red=line(block,"red")
        local green=line(block,"green")
        local copper=line(block,"copper")
        line(f.top_floor,"science");line(f.top_floor,"consumer")
        local rt,gt,ct=target("advanced-circuit",3),target("automation-science-pack",5),target("iron-gear-wheel",4)
        for _,name in ipairs{"electronic-circuit","advanced-circuit","copper-plate"} do
            f:set_flow_constraint(key(name),"balance");block:set_flow_constraint(key(name),"output")
        end
        local function solve()
            solver.update(player,f)
            assert(not f.top_floor.solver_error,"Unexpected solver error: "..tostring(f.top_floor.solver_error))
        end
        solve()
        close(green.machine.amount,11,"Green production covers red and science")
        close(red.machine.amount,3,"Red production")
        close(copper.machine.amount,4,"Independent copper demand")
        close(amount(block.products,"electronic-circuit"),5,"Net green block output")
        close(amount(f.top_floor.ingredients,"electronic-circuit"),0,"No external green import")
        close(rt.amount,3,"Constrained final output remains allowed")
        block:set_flow_constraint(key("electronic-circuit"),nil)
        solver.update(player,f)
        assert(gt.amount==0, "A secondary circuit recipe does not supply a sibling by default")
        block:set_flow_constraint(key("electronic-circuit"),"output")
        gt.definition.amount=8;solve()
        close(green.machine.amount,14,"Green demand adjusts independently")
        close(red.machine.amount,3,"Red output unchanged")
        ct.definition.amount=7;solve();close(copper.machine.amount,7,"Copper output adjusts")
        rt.definition={type="machines",machine_count=2};solve()
        close(red.machine.amount,2,"Machine target applies to the actual defining recipe")
        close(rt.amount,2,"Constrained machine-defined final output remains allowed")
        rt.definition={type="amount",amount=3};solve()
        red.active=false;rt.active=false;solve()
        close(green.machine.amount,8,"Disabled defining recipe leaves other recipes available")
        close(copper.machine.amount,7,"Copper remains available")
        red.active=true;red.recipe.available=false;solve()
        close(green.machine.amount,8,"Unavailable defining recipe leaves other recipes available")
        red.recipe.available=true;red.active=false
        block.active=false;solver.update(player,f)
        assert(f.top_floor.solver_error,"Suspending required block must fail its targets")
        close(green.machine.amount,0,"Suspended recipe has no production")
        block.active=true;solve()
        assert(red.active==false,"Individual activation survives block suspension")
        local alternative=line(block,"green");solve()
        close(green.machine.amount+alternative.machine.amount,8,"Equivalent suppliers cover exactly the same demand")
        block:remove(alternative,true);solve()
        local crossed=line(f.top_floor,"iron")
        f:set_flow_constraint(key("iron-plate"),"balance");solve()
        close(copper.machine.amount,15,"Crossed exchanges cover copper demand and internal iron demand")
        local recycled=line(f.top_floor,"recycle");solve()
        close(copper.machine.amount,15,"A lossy cycle does not create additional material")
        f.top_floor:remove(crossed,true);solver.update(player,f)
        assert(f.top_floor.solver_error,"A closed lossy cycle cannot supply a positive external demand")
        f.top_floor:remove(recycled,true);f:set_flow_constraint(key("iron-plate"),nil);solve()
        local inactive_quality="item@7:removed/electronic-circuit"
        block:set_flow_constraint(inactive_quality,"balance")
        local clone=f:clone(player)
        assert(clone.top_floor.first.simplex_flow_constraints[inactive_quality]=="balance")
        block:set_flow_constraint(inactive_quality,nil)
        assert(clone.adjustable_blocks and clone.top_floor.first.active and clone.top_floor.first.first.active==false)
        assert(clone.top_floor.first.simplex_flow_constraints[key("electronic-circuit")]=="output")
        assert(clone.top_floor.first.solver=="gaussian" and clone.top_floor.solver=="sequential")
        clone:set_adjustable_blocks(false)
        assert(clone.top_floor.first.first.active==false,"Mode switch preserves recipe activation")
        block:set_flow_constraint(key("electronic-circuit"),"balance")
        solver.update(player,f)
        assert(f.top_floor.solver_error,"Closed boundary prevents delivery")
        block:set_flow_constraint(key("electronic-circuit"),"output");solve()
        -- An enclosing boundary must be crossed as well.
        local wrapper=classes.Floor.init(2,"sequential")
        f.top_floor:replace(block,wrapper);block.next=nil;block.previous=nil
        line(wrapper,"red").active=false
        wrapper:insert(block);block.level=3
        wrapper:set_flow_constraint(key("electronic-circuit"),"balance")
        solver.update(player,f);assert(f.top_floor.solver_error,"Enclosing closed boundary prevents delivery")
        wrapper:set_flow_constraint(key("electronic-circuit"),"output");solve()
        close(green.machine.amount,8,"Nested block has absolute rates")
        close(amount(wrapper.products,"electronic-circuit"),8,"Nested net output")
        local single=classes.Floor.init(2,"simplex");f.top_floor:insert(single)
        line(single,"copper").active=false
        single:set_flow_constraint(key("copper-plate"),"balance")
        lib.context.set(player,single);assert(lib.context.ascend_floors(player,"up"))
        assert(single.parent==f.top_floor and single.class=="Floor","Navigating preserves single-recipe block boundaries")
        -- Fluid identity includes temperature at every block boundary.
        local fluid_factory=classes.Factory.init("Temperature boundaries","simplex");district:insert(fluid_factory)
        fluid_factory:set_adjustable_blocks(true)
        local fluid_block=classes.Floor.init(2,"simplex");fluid_factory.top_floor:insert(fluid_block)
        line(fluid_block,"steam")
        local fluid_consumer=line(fluid_factory.top_floor,"steam-consumer")
        fluid_consumer.recipe:set_temperature("steam",500)
        local fluid_target=classes.FactoryItem.init(prototyper.util.find("items","iron-gear-wheel","item"),"product")
        fluid_target.definition.amount=1;fluid_factory:insert(fluid_target)
        local hot_key=structures.pack_item{type="fluid",name=lib.temperature.name_with("steam",500)}
        local cold_key=structures.pack_item{type="fluid",name=lib.temperature.name_with("steam",165)}
        fluid_factory:set_flow_constraint(hot_key,"balance");fluid_factory:set_flow_constraint(cold_key,"balance")
        fluid_block:set_flow_constraint(hot_key,"output")
        solver.update(player,fluid_factory)
        assert(not fluid_factory.top_floor.solver_error and helpers.approx(fluid_target.amount,1))
        fluid_consumer.recipe:set_temperature("steam",165);solver.update(player,fluid_factory)
        assert(fluid_factory.top_floor.solver_error,"Different temperatures cannot satisfy each other")
        fluid_consumer.recipe:set_temperature("steam",500)
        fluid_block:set_flow_constraint(hot_key,"balance");solver.update(player,fluid_factory)
        assert(fluid_factory.top_floor.solver_error,"A closed fluid boundary prevents delivery")
        -- Empty blocks do not affect other active recipes.
        local empty=classes.Floor.init(2,"simplex");f.top_floor:insert(empty)
        solve();f.top_floor:remove(empty,true)
        -- Exercise the actual GUI dispatcher and preserve state independently per scope.
        lib.context.set(player,block)
        main_dialog.rebuild(player,false);lib.gui.run_refresh(player,"all")
        assert(lib.globals.main_elements(player).solver_bar.frame.visible,"Common Simplex flow controls remain visible without the mode selector")
        local root=lib.globals.main_elements(player).main_frame
        local function find(action, id, parent)
            for _,child in pairs((parent or lib.globals.main_elements(player).main_frame).children) do
                local tags=child.tags
                if (tags.on_gui_click==action or tags.on_gui_selection_state_changed==action
                    or tags.on_gui_text_changed==action) and (not id or tags.item_key==id or tags.line_id==id or tags.solver==id) then return child end
                local found=find(action,id,child);if found then return found end
            end
        end
        local function dispatch(element,event_name,control,button)
            assert(element,"Missing block control")
            lib.globals.ui_state(player).last_action=nil
            script.get_event_handler(event_name){name=event_name,tick=game.tick,player_index=player.index,
                element=element,button=button or defines.mouse_button_type.left,control=control or false,alt=false,shift=false}
        end
        local function choose(action,index)
            local element=find(action);element.selected_index=index
            dispatch(element,defines.events.on_gui_selection_state_changed)
        end
        assert(find("choose_block_flow_scope").selected_index==1,"Current block is the default scope")
        dispatch(find("switch_simplex_flow",key("electronic-circuit")),defines.events.on_gui_click,false,defines.mouse_button_type.right)
        local direction=find("choose_simplex_flow_mode",key("electronic-circuit"))
        assert(direction and direction.selected_index==4,"Local output policy is editable")
        direction.selected_index=1;dispatch(direction,defines.events.on_gui_selection_state_changed)
        assert(block.simplex_flow_constraints[key("electronic-circuit")]=="balance" and f.top_floor.solver_error)
        assert(f.simplex_flow_constraints[key("electronic-circuit")]=="balance","Local edits preserve global rules")
        choose("choose_block_flow_scope",2)
        assert(not find("choose_simplex_flow_mode",key("electronic-circuit")),"Selections are independent per scope")
        choose("choose_block_flow_scope",1)
        direction=find("choose_simplex_flow_mode",key("electronic-circuit"))
        assert(direction and direction.selected_index==1,"Local selection survives scope switching")
        direction.selected_index=4;dispatch(direction,defines.events.on_gui_selection_state_changed)
        assert(not f.top_floor.solver_error)
        dispatch(find("act_on_line_recipe",red.id),defines.events.on_gui_click,true)
        assert(red.active and green.active,"Recipe activation changes only that recipe")
        dispatch(find("act_on_line_recipe",red.id),defines.events.on_gui_click,true)
        assert(not red.active and green.active)
        lib.context.set(player,wrapper);lib.gui.run_refresh(player,"production")
        dispatch(find("act_on_line_recipe",block.id),defines.events.on_gui_click,true)
        assert(block.active==false and green.active and red.active==false,"Block command preserves recipe states")
        assert(green:get_status()=="block_suspended" and red:get_status()=="disabled")
        dispatch(find("act_on_line_recipe",block.id),defines.events.on_gui_click,true)
        assert(block.active and green.active and red.active==false and not f.top_floor.solver_error)
        assert(not find("choose_block_calculation"),"The technical calculation selector is removed")
        dispatch(find("change_solver","sequential"),defines.events.on_gui_click)
        assert(not f.adjustable_blocks and not red.active)
        dispatch(find("change_solver","simplex"),defines.events.on_gui_click)
        assert(f.adjustable_blocks and not red.active and not f.top_floor.solver_error)
        f.top_floor:set_solver("sequential",false)
        lib.context.set(player,block)
        local preferences=lib.globals.preferences(player)
        local per_floor=preferences.per_floor_solver;preferences.per_floor_solver=true
        lib.gui.run_refresh(player,"production")
        dispatch(find("change_solver","simplex"),defines.events.on_gui_click)
        assert(f.adjustable_blocks and f.top_floor.solver=="simplex",
            "Choosing Simplex applies configured block exchanges")
        preferences.per_floor_solver=per_floor
        -- An existing proportional plan uses common calculation while it has local rules.
        local packed=f:pack(false)
        packed.adjustable_blocks=nil;packed.simplex_compatibility=nil
        local old=classes.Factory.unpack(packed);district:insert(old);old:validate(player)
        local old_block=old.top_floor.first
        local function clear_rules(floor)
            floor.simplex_flow_constraints={}
            for child in floor:iterator({class="Floor"}) do clear_rules(child) end
        end
        clear_rules(old.top_floor)
        lib.context.set(player,old);lib.context.set(player,old_block)
        solver.update(player,old);lib.gui.run_refresh(player,"production")
        assert(not old.adjustable_blocks and not find("convert_simplex_plan") and not find("keep_legacy_simplex"))
        old_block:set_flow_constraint(key("electronic-circuit"),"output")
        solver.update(player,old);assert(old.adjustable_blocks)
        old_block:set_flow_constraint(key("electronic-circuit"),nil)
        solver.update(player,old);assert(not old.adjustable_blocks)
        lib.context.set(player,f)
        lib.context.set(player,block);lib.gui.run_refresh(player,"production")
        if options.screenshots then
            if options.screenshot_scope == "conversion" then
                local pending=classes.Factory.init("Plan existant", "simplex")
                district:insert(pending)
                pending:set_adjustable_blocks(false);pending.simplex_compatibility=nil
                line(pending.top_floor,"copper")
                local target=classes.FactoryItem.init(prototyper.util.find("items","copper-plate","item"),"product")
                target.definition.amount=7;pending:insert(target)
                lib.context.set(player,pending);solver.update(player,pending)
                lib.gui.run_refresh(player,"production")
                root=lib.globals.main_elements(player).main_frame
                root.visible=true;root.location={24,24}
                script.on_nth_tick(24,function()
                    script.on_nth_tick(24,nil)
                    assert(not find("convert_simplex_plan") and not find("keep_legacy_simplex"))
                    assert(not pending.adjustable_blocks and helpers.approx(target.amount,7))
                    game.take_screenshot{player=player,show_gui=true,force_render=true,
                        resolution={player.display_resolution.width,player.display_resolution.height},path="quality-ui/adjustable-block-conversion.png"}
                end)
                return true
            end
            root.visible=true;root.location={24,24}
            local scope=options.screenshot_scope or "local"
            choose("choose_block_flow_scope",scope=="global" and 2 or 1)
            if not find("choose_simplex_flow_mode",key("electronic-circuit")) then
                dispatch(find("switch_simplex_flow",key("electronic-circuit")),defines.events.on_gui_click,false,defines.mouse_button_type.right)
            end
            script.on_nth_tick(24,function()
                script.on_nth_tick(24,nil)
                assert(find("choose_block_flow_scope").selected_index==(scope=="global" and 2 or 1))
                game.take_screenshot{player=player,show_gui=true,force_render=true,
                    resolution={player.display_resolution.width,player.display_resolution.height},path="quality-ui/adjustable-block-"..scope..".png"}
            end)
        end
        return true
    end
}
