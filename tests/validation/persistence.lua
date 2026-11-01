---@diagnostic disable

local options=require("__factoryplanner-test__.options")
local techutil=not options.legacy and require("__factoryplanner__.util.technology") or nil
local Factory=require("__factoryplanner__.backend.data.Factory")
local FactoryItem=require("__factoryplanner__.backend.data.FactoryItem")
local District=require("__factoryplanner__.backend.data.District")
local Line=require("__factoryplanner__.backend.data.Line")
local Floor=not options.legacy and require("__factoryplanner__.backend.data.Floor") or nil
local Module=require("__factoryplanner__.backend.data.Module")

local function approximately(a,b)
    return math.abs(a-b)<=1e-8*math.max(1,math.abs(a),math.abs(b))
end

local function find_factory(player,name)
    for district in lib.globals.player_table(player).realm:iterator() do
        for factory in district:iterator() do if factory.name==name then return factory end end
    end
end

local function snapshot(factory)
    local result={amount=factory.first.amount,machines=factory.top_floor.first.machine.amount,ingredients={}}
    for _,item in pairs(factory.top_floor.ingredients) do
        local key=item.proto.type.."/"..item.proto.name
        result.ingredients[key]=item.amount
    end
    return result
end

local function add_factory(player,district,name,engine,item_quality,recipe_quality)
    local factory=Factory.init(name,engine)
    district:insert(factory); lib.context.set(player,factory)
    local target=FactoryItem.init(prototyper.util.find("items","iron-plate","item"), "product",item_quality)
    target.definition.amount=5; factory:insert(target)
    local line=Line.init(prototyper.util.find("recipes","iron-plate"))
    if recipe_quality then line.recipe.quality_proto=recipe_quality end
    factory.top_floor:insert(line)
    line:change_machine_to_proto(player,prototyper.util.find("machines","electric-furnace","smelting"))
    return factory
end

local function verify_ordinary(player,state)
    for name,baseline in pairs(state.ordinary) do
        local factory=find_factory(player,name)
        assert(factory and factory.valid, "The old factory must survive migration")
        assert(not factory.adjustable_blocks and factory:get_simplex_compatibility()=="pending",
            "A pre-existing plan must retain its calculation until explicit conversion")
        assert(factory.first.quality_proto.name=="normal" and factory.top_floor.first.recipe.quality_proto.name=="normal")
        solver.update(player,factory)
        local actual=snapshot(factory)
        assert(approximately(actual.amount,baseline.amount) and approximately(actual.machines,baseline.machines))
        for key,value in pairs(baseline.ingredients) do assert(actual.ingredients[key] and approximately(actual.ingredients[key],value)) end
        for key in pairs(actual.ingredients) do assert(baseline.ingredients[key]) end
    end
end

local function create_blocks(player,district)
    local f=Factory.init("persistent-blocks","gaussian");district:insert(f)
    f:set_adjustable_blocks(true)
    local block=Floor.init(2,"sequential");f.top_floor:insert(block)
    for _,name in ipairs{"iron-plate","copper-plate"} do
        local line=Line.init(prototyper.util.find("recipes",name));block:insert(line)
        line:change_machine_to_proto(player,prototyper.util.find("machines","electric-furnace","smelting"))
        line.active=name=="copper-plate"
    end
    local target=FactoryItem.init(prototyper.util.find("items","copper-plate","item"),"product")
    target.definition.amount=5;f:insert(target)
    f:set_flow_constraint("item/copper-plate","balance")
    block:set_flow_constraint("item/copper-plate","output")
    block.simplex_item_weights={{proto=prototyper.util.find("items","copper-plate","item"),weight=5}}
    local disabled=Floor.init(3,"simplex");block:insert(disabled)
    local inactive=Line.init(prototyper.util.find("recipes","iron-plate"));disabled:insert(inactive)
    inactive:change_machine_to_proto(player,prototyper.util.find("machines","electric-furnace","smelting"))
    disabled.active=false
    solver.update(player,f)
    assert(not f.top_floor.solver_error and approximately(target.amount,5))
end

local function verify_blocks(player)
    local retained=find_factory(player,"persistent-legacy-choice")
    if retained then
        assert(not retained.adjustable_blocks and retained:get_simplex_compatibility()=="legacy")
        solver.update(player,retained)
        assert(approximately(retained.first.amount,5),"Keeping the old calculation survives a fresh process")
    end
    local f=find_factory(player,"persistent-blocks")
    if not f then return end -- Older development saves have no adjustable blocks.
    local block=f.top_floor.first
    assert(f.adjustable_blocks and block.active and block.first.active==false)
    assert(block.first.next.active and block.first.next.next.active==false)
    assert(block.first.next.next.first.active,"Suspending a block preserves its recipe states")
    assert(f.top_floor.solver=="gaussian" and block.solver=="sequential")
    assert(block.simplex_item_weights[1].weight==5)
    assert(block.simplex_flow_constraints["item/copper-plate"]=="output")
    assert(approximately(f.first.amount,5),"Saved block output survives a fresh process")
    solver.update(player,f)
    assert(not f.top_floor.solver_error and approximately(f.first.amount,5))
    local imported,err=lib.porter.process_export_string(player,lib.porter.generate_export_string({f}))
    assert(imported and not err and imported.factories[1].adjustable_blocks)
    f:set_adjustable_blocks(false)
    assert(not block.first.active and block.first.next.next.active==false)
    f:set_adjustable_blocks(true);solver.update(player,f)
    assert(not f.top_floor.solver_error and approximately(f.first.amount,5))
end

local function verify_quality(player)
    verify_blocks(player)
    local research=find_factory(player,"persistent-technology")
    if research then
        assert(research.valid and research.first.proto.name=="custom-technology-automation")
        assert(research.laboratory_speed_bonus==10000,
            "The per-factory laboratory speed override must survive a real save reload")
        assert(research.top_floor.first.recipe.proto.technology_name=="automation")
        assert(research.top_floor.first.comment=="Explicit technology conversion")
        assert(research.top_floor.first.machine.module_set.first.proto.name=="productivity-module")
        solver.update(player,research)
        assert(approximately(research.first.amount,5))
    end
    local factory=find_factory(player,"persistent-quality")
    assert(factory and factory.valid and factory.quality_future_mode)
    assert(factory.first.quality_proto.name=="uncommon")
    assert(factory.top_floor.first.recipe.quality_proto.name=="uncommon")
    assert(factory.simplex_flow_constraints["item@8:uncommon/iron-plate"]=="balance")
    assert(factory.simplex_flow_constraints["item@4:rare/copper-plate"]=="free")
    assert(approximately(factory.first.amount,5), "The saved computed output must survive a fresh process")
    solver.update(player,factory)
    assert(not factory.top_floor.solver_error and approximately(factory.first.amount,5))
    local imported,error=lib.porter.process_export_string(player,lib.porter.generate_export_string({factory}))
    assert(imported and not error and imported.factories[1].first.quality_proto.name=="uncommon")
    local mining=find_factory(player,"persistent-mining")
    if mining then
        assert(mining.valid and mining.first.quality_proto.name=="uncommon")
        assert(mining.top_floor.first.recipe.quality_proto.name=="normal")
        local module=mining.top_floor.first.machine.module_set.first
        assert(module.proto.name=="quality-module" and module.quality_proto.name=="normal")
        local baseline=storage.fp_quality_validation.mining
        assert(approximately(mining.first.amount,baseline.amount)
            and approximately(mining.top_floor.first.machine.amount,baseline.machines))
        solver.update(player,mining)
        assert(not mining.top_floor.solver_error and approximately(mining.first.amount,5)
            and approximately(mining.top_floor.first.machine.amount,baseline.machines))
    end
end

local function check()
    local player=game.players[1]
    local state=storage.fp_quality_validation
    local phase
    if options.legacy then
        assert(script.active_mods.factoryplanner=="2.1.19" and not state)
        state={ordinary={}}; storage.fp_quality_validation=state
        local district=District.init(); lib.globals.player_table(player).realm:insert(district)
        for _,engine in ipairs{"sequential","gaussian","simplex"} do
            local name="persistent-"..engine
            local factory=add_factory(player,district,name,engine)
            solver.update(player,factory)
            assert(approximately(factory.first.amount,5))
            assert(factory.first.quality_proto==nil and factory.top_floor.first.recipe.quality_proto==nil)
            state.ordinary[name]=snapshot(factory)
        end
        local research=Factory.init("persistent-technology","simplex")
        district:insert(research)
        local recipe
        for _, candidate in pairs(storage.prototypes.recipes) do
            if candidate.name:find("^impostor%-research%-") then recipe=candidate;break end
        end
        assert(recipe, "The reference must expose its historical research recipes")
        local target=FactoryItem.init(prototyper.util.find("items",recipe.products[1].name,"entity"))
        target.definition.amount=5;research:insert(target)
        local line=Line.init(recipe);research.top_floor:insert(line)
        line:change_machine_to_default(player)
        line.comment="Explicit technology conversion"
        line.machine.module_set:insert(Module.init(prototyper.util.find("modules","productivity-module","productivity"),1,
            prototyper.util.find("qualities","normal")))
        line.machine:summarize_effects();solver.update(player,research)
        assert(research.valid and approximately(target.amount,5))
        phase="legacy"
    else
        assert(state, "Migration must preserve the validation state")
        verify_ordinary(player,state)
        if options.development_upgrade then
            verify_quality(player)
            assert(storage.installed_mods.factoryplanner==script.active_mods.factoryplanner)
            phase="reloaded"
        elseif state.phase=="legacy" then
            local research=find_factory(player,"persistent-technology")
            assert(research and not research.valid and #techutil.pending(research)==2,
                "A real old save must retain its ambiguous research for explicit conversion")
            local oldname=research.first.proto.name
            techutil.convert(player,research,{item_id=research.first.id,product_name=oldname},
                prototyper.util.find("items","custom-technology-automation","entity"))
            assert(research.valid and #techutil.pending(research)==0)
            research.laboratory_speed_bonus=10000
            assert(storage.installed_mods.factoryplanner==script.active_mods.factoryplanner)
            local district=District.init(); lib.globals.player_table(player).realm:insert(district)
            local uncommon=prototyper.util.find("qualities","uncommon")
            local factory=add_factory(player,district,"persistent-quality","simplex",uncommon,uncommon)
            factory:set_flow_constraint("item@8:uncommon/iron-plate","balance")
            factory:set_flow_constraint("item@4:rare/copper-plate","free")
            factory.quality_future_mode=true; solver.update(player,factory)
            local mining=Factory.init("persistent-mining","simplex")
            district:insert(mining); mining.quality_future_mode=true
            local ore=FactoryItem.init(prototyper.util.find("items","iron-ore","item"), "product",uncommon)
            ore.definition.amount=5; mining:insert(ore)
            local drill=Line.init(prototyper.util.find("recipes","impostor-iron-ore"))
            mining.top_floor:insert(drill)
            drill:change_machine_to_proto(player,prototyper.util.find("machines","electric-mining-drill","basic-solid"))
            drill.machine.module_set:insert(Module.init(prototyper.util.find("modules","quality-module","quality"),1,
                prototyper.util.find("qualities","normal")))
            drill.machine:summarize_effects(); solver.update(player,mining)
            assert(not mining.top_floor.solver_error and approximately(mining.first.amount,5))
            state.mining=snapshot(mining)
            create_blocks(player,district)
            local retained=add_factory(player,district,"persistent-legacy-choice","simplex")
            retained:set_adjustable_blocks(false);retained.simplex_compatibility="legacy"
            solver.update(player,retained)
            verify_quality(player)
            local removed=prototyper.util.find("qualities","test-quality-removable")
            local other=add_factory(player,district,"persistent-removed","simplex",removed,removed)
            other.quality_future_mode=true; solver.update(player,other)
            assert(other.valid and approximately(other.first.amount,5))
            phase="quality"
        elseif state.phase=="quality" then
            verify_quality(player)
            local other=find_factory(player,"persistent-removed")
            assert(other.valid and other.first.quality_proto.name=="test-quality-removable")
            phase="reloaded"
        elseif state.phase=="reloaded" and not prototypes.quality["test-quality-removable"] then
            verify_quality(player)
            local other=find_factory(player,"persistent-removed")
            assert(other and not other.valid)
            assert(other.first.quality_proto.name=="test-quality-removable" and other.first.quality_proto.simplified)
            phase="removed"
        else error("Unexpected persistence phase: "..tostring(state.phase)) end
    end
    state.phase=phase
    game.server_save(options.run_id.."-"..phase)
    log("FP_H_PERSISTENCE_PASS "..phase)
end

script.on_nth_tick(20,function()
    script.on_nth_tick(20,nil)
    local ok,message=xpcall(check,debug.traceback)
    if not ok then log("FP_H_PERSISTENCE_FAILED "..message); error(message) end
end)

return function() end
