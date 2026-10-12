---@diagnostic disable

return {{name="normal", ticks=600, cases={
    testQualityOracle=require("suite.oracle"),
    testQualityModels=require("suite.models"),
    testQualityCoefficients=require("suite.coefficients"),
    testQualityChains=require("suite.chains"),
    testQualityInterface=require("suite.interface"),
    testQualityActions=require("suite.actions"),
    testQualityResearch=require("suite.research"),
    testQualityExchanges=require("suite.exchanges"),
    testQualitySatisfaction=require("suite.satisfaction"),
    testQualityFuels=require("suite.fuels"),
    testQualitySynthetic=require("suite.synthetic")
}}}
