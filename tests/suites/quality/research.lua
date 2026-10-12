---@diagnostic disable

return {check=function()
    local player=game.players[1]
    local realm=lib.globals.player_table(player).realm
    local technology
    for _,candidate in pairs(player.force.technologies) do
        for _,effect in pairs(candidate.prototype.effects) do
            if effect.type=="unlock-quality" then technology=candidate; break end
        end
        if technology then break end
    end
    assert(technology, "The fixture needs a technology that unlocks quality")
    local original=realm.schedule_solver_updates
    local calls=0
    realm.schedule_solver_updates=function(_,tick,target_player)
        assert(tick>game.tick and target_player==player)
        calls=calls+1
    end
    for _,event_name in ipairs{defines.events.on_research_finished,defines.events.on_research_reversed} do
        local handler=script.get_event_handler(event_name)
        assert(handler, "Research reversal must have a registered handler")
        handler{name=event_name,tick=game.tick,research=technology,by_script=true}
    end
    realm.schedule_solver_updates=nil
    assert(realm.schedule_solver_updates==original)
    assert(calls==2, "Both quality unlock and reversal must schedule a recalculation")
end}
