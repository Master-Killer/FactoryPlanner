---@diagnostic disable

return {{name="normal", ticks=600, cases={
    testQualityOracle=require("suite.oracle"),
    testQualityModels=require("suite.models")
}}}
