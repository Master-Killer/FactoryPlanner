local cases, index, collector, target, platform, start, supplied = {}, 0, nil, nil, nil, 0, false
local function next_case()
    if platform then platform.destroy() end
    index=index+1
    local case=cases[index]
    if not case then log('COLLECTOR_COMPLETE '..(index-1));return end
    platform=game.forces.player.create_space_platform{name='Collector cycle probe',planet='nauvis',starter_pack='space-platform-starter-pack'}
    platform.apply_starter_pack(true)
    local surface=platform.surface
    local tiles={}
    for x=-5,25 do for y=-5,25 do
        if y<=5 or x>=22 or y>=20 and x>=18 then tiles[#tiles+1]={name='space-platform-foundation',position={x,y}} end
    end end
    surface.set_tiles(tiles)
    local power=assert(surface.create_entity{name='electric-energy-interface',position={23,20},force='player'})
    power.power_production=1000000000;power.electric_buffer_size=1000000000;power.energy=1000000000
    surface.create_entity{name='substation',position={23,23},force='player'}
    collector=assert(surface.create_entity{name='asteroid-collector',position={20,20},direction=defines.direction.north,force='player',quality=case.quality})
    collector.set_filter(1, "metallic-asteroid-chunk")
    log("COLLECTOR_SETUP "..case.quality.." status="..collector.status.." position="..serpent.line(collector.position))
    start=game.tick;supplied=false
end
script.on_init(function()
    game.map_settings.asteroids.spawning_rate=0
    for _,distance in ipairs{5,8,10} do for _,quality in ipairs{'normal','legendary'} do
        for repetition=1,4 do cases[#cases+1]={distance=distance,quality=quality} end
    end end
    next_case()
end)
script.on_event(defines.events.on_tick,function(event)
    local case=cases[index]
    if not case then return end
    if not supplied and event.tick-start>=10 then
        target=assert(platform.surface.create_entity{name='small-metallic-asteroid',position={20,20-case.distance},force='enemy'})
        target.damage(1000,game.forces.player,"physical")
        start=event.tick;supplied=true
    end
    if supplied and collector.get_inventory(defines.inventory.asteroid_collector_output).get_item_count('metallic-asteroid-chunk')>0 then
        log('COLLECTOR_CAPTURE '..case.quality..' distance='..case.distance..' first_item_ticks='..(event.tick-start))
        next_case()
    elseif supplied and event.tick-start>3000 then error('No collection '..index..' energy='..collector.energy..' status='..collector.status) end
end)
