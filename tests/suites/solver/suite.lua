---@diagnostic disable

-- Runs hand-computable setups through the full solver stack.

return {{
    name = "normal",
    ticks = require("options").screenshots and 20 or nil,
    cases = {
        testSimplexIterationBudget = require("suite.iteration-budget"),
        testAdjustableBlocks = require("suite.adjustable-blocks"),
        testInputTargets = require("suite.input-targets"),
        testMachineRequirements = require("suite.machine-requirements"),
        testSequentialChain = require("suite.sequential-chain")
    }
}}
