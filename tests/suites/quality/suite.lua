---@diagnostic disable

local numerical=require("suite.numerical")
return {{name="normal", ticks=600, cases={
    testAdjustableNativeBlocks=require("suite.blocks"),
    testQualityOracle=require("suite.oracle"),
    testQualifiedInputTargets=require("suite.input-targets"),
    testQualityModels=require("suite.models"),
    testQualityWeights=require("suite.weights"),
    testQualityNumberFormatting=require("suite.number-formatting"),
    testQualityMining=require("suite.mining"),
    testQualityCoefficients=require("suite.coefficients"),
    testQualityChains=require("suite.chains"),
    testQualityFlowConstraints=require("suite.flows"),
    testQualityInterface=require("suite.interface"),
    testQualityPicker=require("suite.picker-quality"),
    testQualityConsumptionInterface=require("suite.consumption-interface"),
    testQualityActions=require("suite.actions"),
    testQualityTotalQuantities=require("suite.quantity-total"),
    testQualityResearch=require("suite.research"),
    testQualityResearchPacks=require("suite.research-packs"),
    testTechnologySelector=require("suite.technology"),
    testQualityExchanges=require("suite.exchanges"),
    testQualitySatisfaction=require("suite.satisfaction"),
    testQualityFuels=require("suite.fuels"),
    testQualityFurnaceInputs=require("suite.furnace-inputs"),
    testQualityCoalPower=require("suite.coal-power"),
    testQualitySynthetic=require("suite.synthetic")
}}, {name="numerical",cases={
    testSmallQualityFlow=numerical.small,
    testRareLargeDemand=numerical.large,
    testNearlyLosslessRecycle=numerical.recycle
}}}
