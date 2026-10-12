---@diagnostic disable

local helpers=require("helpers")

return {check=function(context)
    local classes,player=context.classes,game.players[1]
    local preferences=lib.globals.preferences(player)
    local previous=preferences.ingredient_satisfaction
    preferences.ingredient_satisfaction=true
    local district=classes.District.init()
    lib.globals.player_table(player).realm:insert(district)
    local factory=classes.Factory.init("quality-satisfaction","simplex")
    district:insert(factory); lib.context.set(player,factory)
    local lines={}
    for _,name in ipairs{"normal","uncommon"} do
        local quality=prototyper.util.find("qualities",name)
        local target=classes.FactoryItem.init(prototyper.util.find("items","iron-plate","item"),quality)
        target.definition.amount=1; factory:insert(target)
        local line=classes.Line.init(prototyper.util.find("recipes","test-quality-plate"))
        line.recipe.quality_proto=quality
        line:change_machine_to_proto(player,helpers.find_machine("test-quality-oracle-machine"))
        factory.top_floor:insert(line); lines[#lines+1]=line
    end
    solver.update(player,factory)
    assert(not factory.top_floor.solver_error)
    for _,line in ipairs(lines) do
        for _,item in pairs(line.ingredients) do
            if item.proto.name=="iron-ore" then
                assert(helpers.approx(item.amount,1) and item.satisfied_amount==0,
                    "An external ore deficit must not be consumed by a different quality: "
                    ..item.quality_proto.name..", amount="..item.amount..", satisfied="..tostring(item.satisfied_amount))
            end
        end
    end
    preferences.ingredient_satisfaction=previous
end}
