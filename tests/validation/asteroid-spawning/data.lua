local a=table.deepcopy(data.raw.planet.nauvis)
a.name='test-asteroid-from';a.asteroid_spawn_influence=0.6
a.asteroid_spawn_definitions={{type='asteroid-chunk',asteroid='metallic-asteroid-chunk',probability=0.01,speed=1/60}}
local b=table.deepcopy(a)
b.name='test-asteroid-to';b.asteroid_spawn_influence=0.4
b.asteroid_spawn_definitions={{type='asteroid-chunk',asteroid='oxide-asteroid-chunk',probability=0.01,speed=1/60}}
data:extend{a,b,{type='space-connection',name='test-asteroid-connection',from=a.name,to=b.name,length=10000,
    asteroid_spawn_definitions={{type='asteroid-chunk',asteroid='carbonic-asteroid-chunk',spawn_points={
        {distance=0,probability=0,speed=1/60},{distance=0.4,probability=0.01,speed=1/60},
        {distance=1,probability=0,speed=1/60}}}}}}
