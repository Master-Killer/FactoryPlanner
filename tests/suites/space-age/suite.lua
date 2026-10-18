---@diagnostic disable

local asteroids=require('suite.asteroids')
return {{name="normal", cases={
    testAsteroidCatalog=asteroids.catalog,
    testAsteroidBalance=asteroids.balance,
    testAsteroidFactory=asteroids.factory,
    testRareFactorySavedTableau=require("suite.rare-factory-tableau"),
    testRareFactory=require("suite.rare-factory"),
    testTungstenMining=require("suite.tungsten"),
    testUnboundedSimplex=require("suite.unbounded")
}}}
