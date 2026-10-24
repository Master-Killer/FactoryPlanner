---@diagnostic disable

local items = require("suite.items")

local function find(parent, handler, district_id)
    for _, child in pairs(parent.children) do
        if (child.tags.on_gui_selection_state_changed == handler or child.tags.on_gui_click == handler) and child.tags.district_id == district_id then
            return child
        end
        local found = find(child, handler, district_id)
        if found then return found end
    end
end

return {check=function(context)
    local locations, multiple_planets = storage.prototypes.locations, MULTIPLE_PLANETS
    local original_count = #locations
    local source = defaults.get_fallback("locations").proto
    for _, name in ipairs{"Aquilo", "Gleba"} do
        local proto = lib.flib.deep_copy(source)
        proto.id, proto.name, proto.localised_name = #locations + 1, "test-" .. name, {"", name}
        locations[proto.id] = proto
    end
    MULTIPLE_PLANETS = true
    local ok, message = xpcall(function()
        items.with_player(function(player, player_table)
            local district = context.classes.District.init()
            player_table.realm:insert(district)
            lib.context.set(player, district)
            player_table.ui_state.districts_view = true
            main_dialog.rebuild(player, false)
            local function elements() return player_table.ui_state.main_elements.districts_box[district.id] end
            local function change_location(index)
                local dropdown = find(player_table.ui_state.main_elements.main_frame,
                    "change_district_location", district.id)
                assert(dropdown)
                dropdown.selected_index = index
                script.get_event_handler(defines.events.on_gui_selection_state_changed){
                    name=defines.events.on_gui_selection_state_changed, tick=game.tick,
                    player_index=player.index, element=dropdown}
            end
            local function rename(name)
                local field = elements().name_textfield
                field.text = name
                script.get_event_handler(defines.events.on_gui_confirmed){
                    name=defines.events.on_gui_confirmed, tick=game.tick,
                    player_index=player.index, element=field}
            end
            local function expect_name(name)
                assert(serpent.line(district:get_name()) == serpent.line(name))
                assert(serpent.line(elements().name_label.caption) == serpent.line(name))
                local row = find(player_table.ui_state.main_elements.district_list.frame, "select_district", district.id)
                assert(row and serpent.line(row.children[1].children[1].caption) == serpent.line(district:tostring()))
                assert(serpent.line(district:tostring()[3]) == serpent.line(name))
            end
            change_location(original_count + 1)
            expect_name({"", "Aquilo"})
            assert(elements().name_textfield.text == "")
            rename("Usine polaire")
            change_location(original_count + 2)
            expect_name("Usine polaire")
            rename("Nauvis")
            change_location(original_count + 1)
            expect_name("Nauvis") -- An explicitly entered name remains custom, even if it is the old default.
            rename("")
            expect_name({"", "Aquilo"})
            change_location(original_count + 2)
            expect_name({"", "Gleba"})

            district.name_is_custom, district.name = nil, "Nauvis"
            assert(not district:has_custom_name() and district:get_name() == district.location_proto.localised_name)
            district.name = "Ancien nom personnalisé"
            assert(district:has_custom_name() and district:get_name() == district.name)
            assert(context.classes.District.init("Nauvis"):has_custom_name())
            player_table.realm:remove(district)
        end)
    end, debug.traceback)
    MULTIPLE_PLANETS = multiple_planets
    for index=original_count+1,#locations do locations[index]=nil end
    assert(ok, message)
end}
