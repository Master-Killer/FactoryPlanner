local targets = require("backend.migrations.migration_2_1_20")
local migration = {}

function migration.player_table(player_table, player)
    targets.player_table(player_table)
    local preferences = player_table.preferences or {}
    if preferences.factory_list_rows == 0 then preferences.main_height_percentage = 100 end
    if player and preferences.products_per_row and not preferences.main_width_percentage then
        local width = preferences.products_per_row * 4 * MAGIC_NUMBERS.item_button_size
            + MAGIC_NUMBERS.list_width + 9 * MAGIC_NUMBERS.frame_spacing
        preferences.main_width_percentage = math.max(50, math.min(100,
            math.floor(width * player.display_scale / player.display_resolution.width * 20 + 0.5) * 5))
    end
end

migration.packed_factory = targets.packed_factory
return migration
