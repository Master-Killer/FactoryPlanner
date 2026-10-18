local platforms,counts={},{}
local positions={0.1,0.3,0.5,0.7,0.9}
script.on_init(function()
    game.map_settings.asteroids.spawning_rate=300
    for i,x in ipairs(positions) do
        local p=game.forces.player.create_space_platform{name='Probe '..i,planet='test-asteroid-from',starter_pack='space-platform-starter-pack'}
        p.apply_starter_pack(true)
        p.space_connection='test-asteroid-connection';p.distance=x;p.paused=true;p.speed=0
        platforms[i]=p;counts[i]={}
    end
end)
script.on_event(defines.events.on_tick,function()
    for i,p in ipairs(platforms) do
        if not p.space_connection then p.space_connection='test-asteroid-connection' end
        p.distance=positions[i];p.speed=0
        for _,chunk in pairs(p.find_asteroid_chunks_filtered{}) do
            if game.tick>2000 then counts[i][chunk.name]=(counts[i][chunk.name] or 0)+1 end
        end
        p.destroy_asteroid_chunks{}
    end
    if game.tick==24000 then
        for _,p in ipairs(platforms) do log('CALIBRATION_STATE '..tostring(p.distance)..' '..tostring(p.speed)..' '..tostring(p.space_location and p.space_location.name)) end
        for i,c in ipairs(counts) do
            log(string.format('ASTEROID_SAMPLE %.2f %d %d %d',positions[i],c['metallic-asteroid-chunk'] or 0,
                c['carbonic-asteroid-chunk'] or 0,c['oxide-asteroid-chunk'] or 0))
        end
        script.on_event(defines.events.on_tick,nil)
    end
end)
