---@diagnostic disable

local propulsion=require("suite.propulsion")
local asteroids=require('suite.asteroids')
return {{name="normal", cases={
    testPlatformWorkflow=require("suite.platform-workflow"),
    testSpacePlatformPhysics=require("suite.space-platform-physics"),
    testAsteroidCapacity=require("suite.asteroid-capacity"),
    testAsteroidWorkflow=require("suite.asteroid-workflow"),
    testAsteroidChain=require("suite.asteroid-chain"),
    testPropulsionCoefficients=propulsion.coefficients,
    testPropulsionFactories=propulsion.factories,
    testCollectorEstimates=propulsion.collectors,
    testAsteroidCatalog=asteroids.catalog,
    testAsteroidBalance=asteroids.balance,
    testAsteroidFactory=asteroids.factory,
    testRareFactorySavedTableau=require("suite.rare-factory-tableau"),
    testRareFactory=require("suite.rare-factory"),
    testResearchPackSupply=require("suite.research-pack-supply"),
    testTungstenMining=require("suite.tungsten"),
    testUnboundedSimplex=require("suite.unbounded")
}}}
