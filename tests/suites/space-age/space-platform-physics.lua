---@diagnostic disable
local helpers_test=require('helpers')
local physics=require('__factoryplanner__.backend.handlers.space_platform')
local chain=require('__factoryplanner__.backend.handlers.asteroid_chain')
return {check=function()
    local orbit=assert(chain.environment{kind='orbit',name='nauvis'})
    local route=assert(chain.environment{kind='route',name='nauvis-fulgora'})
    local geometry={width=20,length=40,mass=1000,speed=100}
    local rates=physics.rates(orbit,geometry,0,1)
    local expected=orbit.weights[chain.name('chunk','metallic-asteroid-chunk')]*60*(20+40+216)/1024
    assert(helpers_test.approx(rates[chain.name('chunk','metallic-asteroid-chunk')],expected))
    for _,speed in ipairs{1,6,12,50,100,300,1000} do
        local thrust=assert(physics.thrust(speed,geometry))
        assert(helpers_test.approx(physics.speed(thrust,geometry),speed),'Native acceleration inverse '..speed)
    end
    local target=physics.rates(route,geometry,100,1)
    local actual=physics.required(route,geometry,target,'speed')
    assert(helpers_test.approx(actual,100),'Spawn rate inverse '..tostring(actual))
end}
