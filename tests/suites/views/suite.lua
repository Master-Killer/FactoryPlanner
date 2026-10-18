---@diagnostic disable

local items = require("suite.items")
local defaults_cases = require("suite.defaults")
local wagons = require("suite.wagons")
local throughput = require("suite.throughput")
local rockets = require("suite.rockets")
local shortcuts = require("suite.shortcuts")
local discovery = require("suite.action-discovery")

-- Each configuration gets a fresh game; its cases share the same prototypes
return {
    {
        name = "normal",
        cases = {
            testItemViewsFormatting = items.formatting,
            testThroughputViews = throughput.case(true),
            testDefaultsLookup = defaults_cases.lookup,
            testWagonViews = wagons.case(true, true),
            testItemViewsSelection = items.selection,
            testSimultaneousUnitsWithoutCompact = require("suite.simultaneous"),
            testTimescaleSelection = require("suite.timescales"),
            testTotalQuantitiesAndComponents = require("suite.quantity-total"),
            testRestoredViewCycling = shortcuts.cycle,
            testRestoredActions = shortcuts.actions,
            testContextualActions = discovery.context,
            testDistrictNames = require("suite.district-names"),
            testDetailedActionPreferences = discovery.preferences
        }
    },
    {name="no-cargo-wagons", cases={testWagonViews=wagons.case(false, true)}},
    {name="no-fluid-wagons", cases={testWagonViews=wagons.case(true, false)}},
    {name="no-wagons", cases={testWagonViews=wagons.case(false, false)}},
    {name="no-pumps", cases={testThroughputViews=throughput.case(false)}},
    {name="no-orbital-silos", cases={testRocketViews=rockets}}
}
