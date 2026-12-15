require("prototypes.research_icons")
require("prototypes.resource_icons")

-- Runtime entity prototypes do not expose the collector's capture radius.
local collectors = {}
for name, proto in pairs(data.raw["asteroid-collector"] or {}) do
    collectors[name] = {radius=proto.collection_radius}
end
data:extend{{type="mod-data", name="fp-collector-geometry", data=collectors}}
