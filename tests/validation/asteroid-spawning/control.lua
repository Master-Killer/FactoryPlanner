local platforms, counts, cases = {}, {}, {}
local duration, warmup = 24000, 2000
script.on_init(function()
    game.forces.player.research_all_technologies()
    game.forces.player.unlock_space_location('test-asteroid-from')
    game.forces.player.unlock_space_location('test-asteroid-to')
    game.map_settings.asteroids.spawning_rate=25
    for _,shape in ipairs{{20,20},{80,20},{20,80}} do
        for _,mode in ipairs{{'orbit',0},{'route',0},{'route',6},{'route',12},{'route',120}} do
            local p=game.forces.player.create_space_platform{name='Spawn rate probe',planet='test-asteroid-from',starter_pack='space-platform-starter-pack'}
            p.apply_starter_pack(true)
            local tiles={}
            for x=-shape[1]/2,shape[1]/2-1 do for y=-shape[2]/2,shape[2]/2-1 do
                tiles[#tiles+1]={name='space-platform-foundation',position={x,y}}
            end end
            p.surface.set_tiles(tiles)
            if mode[1]=='route' then p.space_connection='test-asteroid-connection';p.distance=0.5 end
            p.schedule={current=1,records={{station='test-asteroid-to',wait_conditions={{type='time',compare_type='and',ticks=600}}}}}
            p.paused=mode[2]==0;p.speed=mode[2]/60
            platforms[#platforms+1]=p;counts[#counts+1]={}
            cases[#cases+1]={width=shape[1],height=shape[2],kind=mode[1],speed=mode[2]}
        end
    end
end)
script.on_event(defines.events.on_tick,function()
    for i,p in ipairs(platforms) do
        local case=cases[i]
        if case.kind=='route' then
            if not p.space_connection then p.space_connection='test-asteroid-connection' end
            p.distance=0.5
        end
        p.speed=case.speed/60
        if game.tick==warmup+1 then
            for key,value in pairs(defines.space_platform_state) do if value==p.state then log('PROBE_STATE_NAME '..i..' '..key) end end
            log('PROBE_STATE '..i..' '..p.state..' '..tostring(p.space_location and p.space_location.name)..' '..tostring(p.space_connection and p.space_connection.name)..' '..p.speed..' '..tostring(p.paused)..' '..helpers.table_to_json(p.schedule)) end
        for _,chunk in pairs(p.find_asteroid_chunks_filtered{}) do
            if game.tick>warmup then counts[i][chunk.name]=(counts[i][chunk.name] or 0)+1 end
        end
        p.destroy_asteroid_chunks{}
    end
    if game.tick==duration then
        for i,c in ipairs(counts) do
            local case=cases[i]
            log(string.format('SPAWN_ABSOLUTE %s %d %d %g %d %d %d %d',case.kind,case.width,case.height,case.speed,
                c['metallic-asteroid-chunk'] or 0,c['carbonic-asteroid-chunk'] or 0,c['oxide-asteroid-chunk'] or 0,duration-warmup))
        end
        script.on_event(defines.events.on_tick,nil)
    end
end)
