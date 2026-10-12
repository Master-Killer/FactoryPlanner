---@diagnostic disable

local helpers=require("helpers")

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
end}
