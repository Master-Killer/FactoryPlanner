local index, cases, target, turret, ready, completed = 0, {}, nil, nil, nil, 0
local surface
local function next_case()
    if target and target.valid then target.destroy() end
    if turret and turret.valid then turret.destroy() end
    index=index+1
    local case=cases[index]
    if not case then log('WEAPON_COMPLETE '..completed);return end
    local force=game.forces.player
    force.set_ammo_damage_modifier('bullet',case.bonus)
    force.set_turret_attack_modifier('gun-turret',case.bonus)
    turret=assert(surface.create_entity{name='gun-turret',position={20,20},force=force,quality=case.turret_quality})
    assert(turret.insert{name=case.ammo,count=1,quality=case.quality}==1)
    target=assert(surface.create_entity{name='medium-metallic-asteroid',position={20,12},force='enemy'})
    turret.shooting_target=target
    ready=game.tick
end
script.on_init(function()
    game.map_settings.asteroids.spawning_rate=0
    local platform=game.forces.player.create_space_platform{name='Weapons probe',planet='nauvis',starter_pack='space-platform-starter-pack'}
    platform.apply_starter_pack(true);surface=platform.surface
    local tiles={}
    for x=15,25 do for y=15,25 do tiles[#tiles+1]={name='space-platform-foundation',position={x,y}} end end
    surface.set_tiles(tiles)
    for _,ammo in ipairs{'firearm-magazine','piercing-rounds-magazine','uranium-rounds-magazine'} do
        for _,quality in ipairs{'normal','legendary'} do
            for _,bonus in ipairs{0,1} do
                cases[#cases+1]={ammo=ammo,quality=quality,bonus=bonus,turret_quality='normal'}
            end
        end
    end
    cases[#cases+1]={ammo='firearm-magazine',quality='normal',bonus=0,turret_quality='legendary'}
    next_case()
end)
script.on_event(defines.events.on_entity_damaged,function(event)
    if event.entity~=target then return end
    local case=cases[index]
    local raw=({['firearm-magazine']=5,['piercing-rounds-magazine']=8,['uranium-rounds-magazine']=24})[case.ammo]
        * prototypes.quality[case.quality].default_multiplier * (1+case.bonus)^2
    local expected=raw*0.9
    assert(math.abs(event.final_damage_amount-expected)<0.0001,
        case.ammo..' '..case.quality..' damage '..event.final_damage_amount..' expected '..expected)
    log('WEAPON_HIT '..case.ammo..' '..case.quality..' bonuses='..case.bonus..' turret='..case.turret_quality..' damage='..event.final_damage_amount)
    completed=completed+1;ready=nil
end)
script.on_event(defines.events.on_tick,function(event)
    if not cases[index] then return end
    if not ready then next_case()
    elseif event.tick-ready>120 then error('No turret hit: '..index) end
end)
