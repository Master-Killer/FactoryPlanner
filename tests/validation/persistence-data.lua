if not require("options").remove_quality and data.raw.quality.rare then
    local quality=require("util").table.deepcopy(data.raw.quality.rare)
    quality.name="test-quality-removable"
    quality.localised_name="Persistence test quality"
    quality.next=nil
    data:extend{quality}
end
