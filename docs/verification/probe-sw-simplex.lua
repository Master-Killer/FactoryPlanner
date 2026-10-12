-- Checks two hand-computable flow models using the public sw-rates solver.
-- The coefficients are synthetic and do not validate Factorio's quality rules.
local source = assert(arg[1], "Pass the original sw-rates simplex.lua file")
log = function() end
local Simplex = assert(loadfile(source))()

local function check(name, recycler)
    local s = Simplex.new()
    local producer = s:make_variable("producer", 0, nil)
    local consumer = s:make_variable("consumer", 0, nil)
    local loop = recycler and s:make_variable("recycler", 0, nil) or nil
    local quality = s:make_constraint("uncommon material", 0, 0)
    quality:set_coefficient(producer, 0.1)
    quality:set_coefficient(consumer, -2)
    local target = s:make_constraint("target product", 1, 1)
    target:set_coefficient(consumer, 1)
    s.objective:set_coefficient(producer, 1)
    s.objective:set_coefficient(consumer, 1)
    if loop then
        quality:set_coefficient(loop, 0.05)
        local normal = s:make_constraint("normal material", 0, 0)
        normal:set_coefficient(producer, 0.9)
        normal:set_coefficient(loop, -0.8)
        s.objective:set_coefficient(loop, 1)
    end
    local result = s:solve()
    assert(result.result == "success", name .. ": unexpected solver status")
    local a = result.variable_values[producer] or 0
    local b = result.variable_values[consumer] or 0
    local c = loop and (result.variable_values[loop] or 0) or 0
    local expected_producer = recycler and 12.8 or 20
    local expected_recycler = recycler and 14.4 or 0
    assert(math.abs(a - expected_producer) < 1e-9, name .. ": unexpected producer amount")
    assert(math.abs(b - 1) < 1e-9, name .. ": unexpected consumer amount")
    assert(math.abs(c - expected_recycler) < 1e-9, name .. ": unexpected recycler amount")
    print(string.format("%s: producer=%g consumer=%g recycler=%g", name, a, b, c))
end

check("quality coproduct reuse", false)
check("dissipative recycling loop", true)
