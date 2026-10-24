---@diagnostic disable

local helpers=require("helpers")
local furnaces={}
local fixtures={
    {machine="stone-furnace",recipe="iron-plate",input="iron-ore",product="iron-plate"},
    {machine="steel-furnace",recipe="iron-plate",input="iron-ore",product="iron-plate"}
}
return {
    prepare=function()
        local player=game.players[1]
        if not player.force.is_quality_unlocked("rare") then player.force.research_all_technologies() end
        for index,fixture in ipairs(fixtures) do
            local furnace=player.surface.create_entity{name=fixture.machine,position={250+index*5,0},force=player.force}
            furnace.get_fuel_inventory().insert{name="coal",count=50}
            furnace.get_inventory(defines.inventory.crafter_input).insert{name=fixture.input,quality="rare",count=50}
            furnaces[index]=furnace
        end
    end,
    check=function(context)
        local c,player=context.classes,game.players[1]
        local district=c.District.init();lib.globals.player_table(player).realm:insert(district)
        local rare=prototyper.util.find("qualities","rare")
        for index,fixture in ipairs(fixtures) do
            local actual=furnaces[index]
            assert(actual.prototype.module_inventory_size==0 and not actual.prototype.allowed_effects.quality)
            assert(actual.products_finished>0,"The module-free furnace must have completed a real craft: "..fixture.machine.." status="..actual.status.." progress="..actual.crafting_progress)
            local output=actual.get_output_inventory()
            assert(output.get_item_count{name=fixture.product,quality="rare"}>0)
            assert(output.get_item_count{name=fixture.product,quality="normal"}==0,
                "Rare ingredients must remain rare without quality modules")
            local factory=c.Factory.init("rare-input-"..fixture.machine,"simplex")
            district:insert(factory);lib.context.set(player,factory)
            local target=c.FactoryItem.init(prototyper.util.find("items",fixture.product,"item"), "product",rare)
            target.definition.amount=1;factory:insert(target)
            local line=c.Line.init(prototyper.util.find("recipes",fixture.recipe))
            line.recipe.quality_proto=rare;factory.top_floor:insert(line)
            line:change_machine_to_proto(player,helpers.find_machine(fixture.machine))
            solver.update(player,factory)
            assert(not factory.top_floor.solver_error and helpers.approx(target.amount,1),
                tostring(factory.top_floor.solver_error).."; amount="..target.amount)
            assert(line.total_effects.quality==0,"The model must not assume a quality effect")
            for _,item in pairs(line.recipe.ingredients) do
                if item.type=="item" then assert(item.quality=="rare") end
            end
            main_dialog.rebuild(player,false)
            local function find(parent)
                for _,child in pairs(parent.children) do
                    if child.tags.on_gui_elem_changed=="choose_recipe_quality" and child.tags.line_id==line.id then return child end
                    local found=find(child);if found then return found end
                end
            end
            assert(not find(lib.globals.main_elements(player).main_frame),
                "A module-free furnace must keep its input quality setting out of the main table")
            lib.gui.open_dialog(player,{dialog="machine",modal_data={machine_id=line.machine.id}})
            local selector=lib.globals.modal_elements(player).recipe_quality_selector
            assert(selector and selector.elem_value=="rare",
                "Rare input quality must remain editable in the machine configuration")
            lib.gui.close_dialog(player,"cancel")
            actual.destroy()
        end
    end
}
