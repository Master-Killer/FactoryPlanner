local research_packs = {}

---@class ResearchPackRow
---@field qualities FPQualityPrototype[]
---@field checkboxes table<string, LuaGuiElement>
---@field primary LuaGuiElement
---@field button LuaGuiElement
---@field options LuaGuiElement

local function refresh_row(row)
    local primary = row.qualities[row.primary.selected_index].name
    local caption = {""}
    for _, quality in ipairs(row.qualities) do
        local checkbox = row.checkboxes[quality.name]
        checkbox.visible = quality.name ~= primary
        if quality.name == primary then checkbox.state = false end
        if checkbox.state then caption[#caption + 1] = "[quality=" .. quality.name .. "] " end
    end
    row.button.caption = #caption == 1 and {"fp.research_pack_no_alternatives"} or caption
end

function research_packs.refresh(player, tags)
    local rows = lib.globals.modal_data(player).research_pack_rows
    refresh_row(rows[tags.pack])
end

function research_packs.toggle(player, tags)
    for name, row in pairs(lib.globals.modal_data(player).research_pack_rows) do
        row.options.visible = name == tags.pack and not row.options.visible
    end
end

function research_packs.add(player, data)
    local line = data.line
    local factory = lib.context.get(player, "Factory")
    local frame = data.modal_elements.content_frame.add{type="frame", direction="vertical", style="inside_shallow_frame"}
    local content = frame.add{type="flow", direction="vertical"}
    content.style.padding = 10
    content.style.vertical_spacing = 5
    local title = content.add{type="flow", direction="horizontal"}
    title.add{type="label", caption={"fp.research_packs"}, style="bold_label"}
    title.add{type="empty-widget", style="fflib_horizontal_pusher"}
    local units = 0
    for _, product in ipairs(line.products) do
        if product.proto.name == "custom-technology-" .. line.recipe.proto.technology_name then units = product.amount end
    end
    title.add{type="label", caption={"fp.research_pack_progress", lib.format.decimal(units, lib.format.precision(player))}}
    content.add{type="line"}

    local grid = content.add{type="table", column_count=4}
    grid.style.horizontal_spacing = 10
    grid.style.vertical_spacing = 4
    for _, key in ipairs{"research_pack", "research_pack_primary", "research_pack_accept", "research_pack_rate"} do
        grid.add{type="label", caption={"fp." .. key}, style="bold_label"}
    end

    local qualities = {}
    for _, quality in pairs(storage.prototypes.qualities) do qualities[#qualities + 1] = quality end
    table.sort(qualities, function(a, b) return a.level == b.level and a.name < b.name or a.level < b.level end)

    data.research_pack_rows = {}
    for _, ingredient in ipairs(line.recipe.proto.ingredients) do
        local name = ingredient.name
        local pack = prototypes.item[name]
        local preference = line.recipe.research_packs and line.recipe.research_packs[name]
        local primary = preference and preference.quality or line.recipe.quality_proto.name
        local accepted = preference and preference.accepted or {}
        local row = {qualities={}, checkboxes={}}
        data.research_pack_rows[name] = row
        local choices, selected = {}, 1
        for _, quality in ipairs(qualities) do
            if factory.quality_future_mode or player.force.is_quality_unlocked(quality.name)
                    or quality.name == primary or accepted[quality.name] then
                row.qualities[#row.qualities + 1] = quality
                choices[#choices + 1] = {"", "[quality=" .. quality.name .. "] ", quality.localised_name}
                if quality.name == primary then selected = #choices end
            end
        end

        local pack_flow = grid.add{type="flow", direction="horizontal"}
        pack_flow.style.vertical_align = "center"
        local sprite = pack_flow.add{type="sprite", sprite="item/" .. name}
        sprite.style.size = 24
        local label = pack_flow.add{type="label", caption=pack.localised_name}
        label.style.single_line = false
        label.style.maximal_width = 240
        row.primary = grid.add{type="drop-down", items=choices, selected_index=selected,
            tooltip={"fp.research_pack_primary_tt"},
            tags={mod="fp", on_gui_selection_state_changed="refresh_research_pack", pack=name}}
        row.primary.style.minimal_width = 120
        row.button = grid.add{type="button", tooltip={"fp.research_pack_accept_tt"}, enabled=#choices > 1,
            tags={mod="fp", on_gui_click="toggle_research_pack", pack=name}}
        row.button.style.minimal_width = 96
        local rate = {""}
        for _, quality in ipairs(qualities) do
            for _, item in ipairs(line.ingredients) do
                if item.proto.name == name and item.amount > 0 and (item.quality_proto and item.quality_proto.name
                        or "normal") == quality.name then
                    if #rate > 1 then rate[#rate + 1] = " + " end
                    rate[#rate + 1] = "[quality=" .. quality.name .. "] "
                        .. lib.format.decimal(item.amount, lib.format.precision(player))
                end
            end
        end
        grid.add{type="label", caption=#rate == 1 and "–" or rate}

        row.options = content.add{type="flow", direction="vertical", visible=false}
        row.options.add{type="label", style="bold_label", caption={"", {"fp.research_pack_accept"}, " · ", pack.localised_name}}
        local checkboxes = row.options.add{type="table", column_count=3}
        checkboxes.style.horizontal_spacing = 12
        for _, quality in ipairs(row.qualities) do
            row.checkboxes[quality.name] = checkboxes.add{type="checkbox", caption=quality.rich_text,
                state=accepted[quality.name] == true,
                tags={mod="fp", on_gui_checked_state_changed="refresh_research_pack_acceptance", pack=name}}
        end
        refresh_row(row)
    end
end

function research_packs.apply(data)
    local packs = {}
    for name, row in pairs(data.research_pack_rows) do
        local primary = row.qualities[row.primary.selected_index].name
        local accepted = {}
        for quality, checkbox in pairs(row.checkboxes) do
            if quality ~= primary and checkbox.state then accepted[quality] = true end
        end
        if primary ~= "normal" or next(accepted) then
            packs[name] = {quality=primary, accepted=next(accepted) and accepted or nil}
        end
    end
    data.line.recipe.quality_proto = prototyper.util.find("qualities", "normal")
    data.line.recipe.research_packs = next(packs) and packs or nil
end

return research_packs
