local structures = require("backend.calculation.structures")
local flow_modes = {"balance", "free", "input", "output", "default"}
local flow_colors = {balance="default", free="green", input="blue", output="red", default="default"}

local function flow_scope(player, factory)
    local floor = lib.context.get(player, "Floor")
    if not factory.adjustable_blocks or floor.level == 1 then return factory end
    local state = lib.globals.ui_state(player)
    local key = factory.id .. ":" .. floor.id
    return (state.block_flow_scopes or {})[key] == "global" and factory or floor
end

local function selected_flow(player, factory, value, write)
    local state = lib.globals.ui_state(player)
    if not factory.adjustable_blocks then
        if write then state.simplex_flow_selection = value end
        return state.simplex_flow_selection
    end
    state.block_flow_selections = state.block_flow_selections or {}
    local id = flow_scope(player, factory).id
    if write then state.block_flow_selections[id] = value end
    return state.block_flow_selections[id]
end

local function get_flow_items(factory, floor, scope)
    local items = {}
    local recent = OBJECT_INDEX[factory.last_recipe_line_id or 0] or floor:find_last()
    if recent and recent.class == "Floor" then recent = recent.first end
    local function add(item, is_recent, active)
        local proto = item.proto or prototyper.util.find("items", item.name, item.type)
        if not proto or (proto.type ~= "item" and proto.type ~= "fluid") then return end
        local name = item.proto and proto.name or item.name
        local key = structures.pack_item{type=proto.type, name=name,
            quality=item.quality_proto and item.quality_proto.name or item.quality}
        local quality_name = structures.unpack_item(key).quality
        items[key] = items[key] or {key=key, proto=proto,
            quality=quality_name and prototyper.util.find("qualities", quality_name), active=false}
        items[key].active = items[key].active or active ~= false
        items[key].recent = items[key].recent or is_recent
    end
    local function scan(current)
        for line in current:iterator() do
            if line.class == "Floor" then scan(line)
            elseif factory.adjustable_blocks or not line:get_blocker() then
                local active = not line:get_blocker()
                for _, item in pairs(line.recipe.products or {}) do add(item, line == recent, active) end
                for _, item in pairs(line.recipe.ingredients or {}) do
                    add({type=item.type, name=line.recipe:get_name_with_temperature(item), quality=item.quality}, line == recent, active)
                end
                if line.machine.fuel then
                    local fuel = line.machine.fuel
                    add({type=fuel.proto.type, name=fuel:get_name_with_temperature(), quality_proto=fuel.quality_proto}, line == recent, active)
                end
            end
        end
    end
    scope = scope or factory
    scan(scope.class == "Floor" and scope or factory.top_floor)
    if scope.class == "Factory" then for product in factory:iterator() do add(product, false) end end
    for key in pairs(scope.simplex_flow_constraints or {}) do
        if not items[key] then
            local item = structures.unpack_item(key)
            items[key] = {key=key, proto=prototyper.util.find("items", item.name, item.type),
                quality=item.quality and prototyper.util.find("qualities", item.quality), active=false}
        end
    end
    local sorted = {}
    for _, item in pairs(items) do sorted[#sorted+1] = item end
    table.sort(sorted, function(a,b)
        local a_name, b_name = a.proto and a.proto.name or a.key, b.proto and b.proto.name or b.key
        if a_name ~= b_name then return a_name < b_name end
        local a_level, b_level = a.quality and a.quality.level or 0, b.quality and b.quality.level or 0
        if a_level ~= b_level then return a_level < b_level end
        return a.key < b.key
    end)
    return sorted
end

local function flow_title(item)
    local quality_name = structures.unpack_item(item.key).quality
    if item.proto and quality_name and not item.quality then
        return {"", item.proto.localised_name, " (", quality_name, ")"}
    end
    return item.proto and lib.format.quality_title(item.proto, item.quality) or item.key
end

local flow_filters = {"all", "input", "output", "configured"}

local function browser_state(player, factory)
    local state = lib.globals.ui_state(player)
    if factory.adjustable_blocks then
        state.block_flow_browsers = state.block_flow_browsers or {}
        local id = flow_scope(player, factory).id
        state.block_flow_browsers[id] = state.block_flow_browsers[id] or {factory_id=factory.id, open=false, search="", filter=1}
        return state.block_flow_browsers[id]
    end
    local browser = state.simplex_flow_browser
    if not browser or browser.factory_id ~= factory.id then
        browser = {factory_id=factory.id, open=false, search="", filter=1}
        state.simplex_flow_browser = browser
    end
    return browser
end

local function external_balance(scope, key)
    local floor = scope.class == "Factory" and scope.top_floor or scope
    local input, output = 0, 0
    for _, item in pairs(floor.ingredients) do
        if structures.pack_item(item) == key then input=input+item.amount end
    end
    for _, item in pairs(floor.products) do
        if structures.pack_item(item) == key then output=output+(scope.class == "Factory" and item:get_remaining_amount() or item.amount) end
    end
    return input, output
end

local function add_flow_button(parent, item, policies, local_scope)
    local mode = policies[item.key] or "default"
    local prefix = local_scope and "fp.block_flow_mode_" or "fp.flow_mode_"
    local tooltip = {"", flow_title(item), "\n", {prefix .. mode}, "\n",
        {prefix .. mode .. "_tt"}, "\n", {"fp.flow_click_tt"}}
    if not item.active then tooltip[#tooltip+1] = {"fp.flow_inactive_tt"} end
    local button = parent.add{type="sprite-button", sprite=item.proto and item.proto.sprite or "utility/questionmark",
        tooltip=tooltip, style="fflib_slot_button_" .. flow_colors[mode], mouse_button_filter={"left-and-right"},
        tags={mod="fp", on_gui_click="switch_simplex_flow", item_key=item.key}}
    button.quality = item.quality and item.quality.name or nil
    return button
end

local function refresh_flow_browser(player, factory, floor)
    local elements = lib.globals.main_elements(player).solver_bar
    local container = elements.browser_items
    if not container or not container.valid then return end
    container.clear()
    local state = browser_state(player, factory)
    local filter = flow_filters[state.filter]
    local term = helpers.multilingual_to_lower(state.search)
    local translations = lib.globals.player_table(player).translation_tables or {}
    local scope = flow_scope(player, factory)
    local policies = scope.simplex_flow_constraints or {}
    local inputs, outputs = {}, {}
    local balance_floor = scope.class == "Floor" and scope or factory.top_floor
    for _, item in pairs(balance_floor.ingredients) do structures.map.add(inputs,item) end
    for _, item in pairs(balance_floor.products) do structures.map.add(outputs,item,scope.class == "Floor" and item.amount or item:get_remaining_amount()) end
    local count = 0
    for _, item in ipairs(get_flow_items(factory, floor, scope)) do
        local proto = item.proto
        local name = proto and proto.name or item.key
        local translated = proto and translations[proto.type] and translations[proto.type][name] or name
        local quality_name = structures.unpack_item(item.key).quality or ""
        local translated_quality = translations.quality and translations.quality[quality_name] or quality_name
        local search = helpers.multilingual_to_lower(translated .. " " .. name .. " " .. translated_quality .. " " .. quality_name)
        local input, output = inputs[item.key] or 0, outputs[item.key] or 0
        local matches_filter = filter == "all" or filter == "configured" and policies[item.key]
            or not factory.top_floor.solver_error and (filter == "input" and input > 0 or filter == "output" and output > 0)
        if matches_filter and string.find(search, term, 1, true) then
            add_flow_button(container, item, policies, scope.class == "Floor")
            count=count+1
        end
    end
    container.parent.style.minimal_height = math.min(120,
        math.ceil(count / container.column_count) * MAGIC_NUMBERS.item_button_size)
    elements.browser_empty.visible = count == 0
end

local function refresh_simplex_flows(player, factory, floor, parent)
    local ui_state = lib.globals.ui_state(player)
    local selected = selected_flow(player, factory)
    if selected and selected.factory_id ~= factory.id then selected = nil end
    local scope = flow_scope(player, factory)
    local policies = scope.simplex_flow_constraints or {}
    local items = get_flow_items(factory, floor, scope)
    local row = parent.add{type="flow", direction="horizontal"}
    row.style.vertical_align = "center"
    row.add{type="label", caption={"fp.flow_choices"}, tooltip={scope.class == "Floor" and "fp.block_flow_choices_tt" or "fp.flow_choices_tt"}, style="bold_label"}
    if factory.adjustable_blocks and floor.level > 1 then
        local names, current = {}, floor
        while current and current.class == "Floor" and current.level > 1 do
            local representative = current.first
            while representative and representative.class == "Floor" do representative = representative.first end
            table.insert(names, 1, representative and representative.recipe.proto.localised_name or "?")
            current = current.parent
        end
        local path = {"", factory.name or ""}
        for _, name in ipairs(names) do
            path[#path+1] = " / "
            path[#path+1] = name
        end
        if scope.class == "Factory" then path = {"", factory.name or ""} end
        row.add{type="drop-down", items={{"fp.blocks_scope_current"},{"fp.blocks_scope_global"}},
            selected_index=scope.class == "Floor" and 1 or 2, tooltip=path,
            tags={mod="fp", on_gui_selection_state_changed="choose_block_flow_scope"}}
        local path_label = row.add{type="label", caption=path, tooltip=path}
        path_label.style.maximal_width=220
        path_label.style.single_line=true
    end
    local browser = browser_state(player, factory)
    row.add{type="button", caption={"fp.flow_browse"}, tooltip={"fp.flow_browse_tt"}, style="fp_button_push",
        toggled=browser.open, tags={mod="fp", on_gui_click="toggle_flow_browser"}, mouse_button_filter={"left"}}

    local selected_item
    if selected then
        for _, item in ipairs(items) do
            if selected.item_key == item.key then selected_item = item; break end
        end
    end
    local function group(caption, predicate)
        local added = false
        for _, item in ipairs(items) do
            if predicate(item) then
                if not added then row.add{type="label", caption={caption}}; added=true end
                add_flow_button(row, item, policies, scope.class == "Floor")
            end
        end
    end
    group("fp.flow_selected", function(item) return policies[item.key] end)
    group("fp.flow_recent", function(item) return item.recent and item.active and not policies[item.key] end)
    local others_shown = 0
    group("fp.flow_other", function(item)
        if item.recent or not item.active or policies[item.key] then return false end
        others_shown=others_shown+1
        return others_shown <= 8
    end)
    if selected_item then
        local editor = parent.add{type="flow", direction="horizontal"}
        editor.style.vertical_align = "center"
        local title = editor.add{type="label", caption=flow_title(selected_item), tooltip=flow_title(selected_item)}
        title.style.maximal_width=250; title.style.single_line=true
        local labels, index = {}, 5
        for i, mode in ipairs(flow_modes) do
            labels[i] = {(scope.class == "Floor" and "fp.block_flow_mode_" or "fp.flow_mode_") .. mode}
            if policies[selected_item.key] == mode then index=i end
        end
        editor.add{type="drop-down", items=labels, selected_index=index,
            tooltip={scope.class == "Floor" and "fp.block_flow_choices_tt" or "fp.flow_direction_tt"},
            tags={mod="fp", on_gui_selection_state_changed="choose_simplex_flow_mode", item_key=selected_item.key}}
        if not selected_item.active then editor.add{type="label", caption={"fp.flow_inactive"}} end
        local caption
        if not selected_item.active then caption={"fp.flow_inactive_tt"}
        elseif factory.top_floor.solver_error then caption={"fp.flow_result_unavailable"}
        else
            local input, output = external_balance(scope, selected_item.key)
            if input > 0 or output > 0 then
                local _, amount = item_views.process_item(player, selected_item.proto, math.max(input,output), nil, " · ")
                caption={scope.class == "Floor" and (input > 0 and "fp.block_flow_result_input" or "fp.block_flow_result_output")
                    or (input > 0 and "fp.flow_result_input" or "fp.flow_result_output"), amount}
            else caption={scope.class == "Floor" and "fp.block_flow_result_balanced" or "fp.flow_result_balanced"} end
        end
        editor.add{type="label", caption=caption, tags={flow_balance=true}}

    end
    local elements = lib.globals.main_elements(player).solver_bar
    elements.browser_items = nil
    if browser.open then
        local toolbar = parent.add{type="flow", direction="horizontal"}
        toolbar.style.vertical_align = "center"
        toolbar.add{type="label", caption={"fp.flow_search"}}
        local search = toolbar.add{type="textfield", text=browser.search, tooltip={"fp.flow_search_tt"},
            tags={mod="fp", on_gui_text_changed="search_flow_objects"}}
        search.style.width = 180
        local labels = {}
        for index, filter in ipairs(flow_filters) do
            local prefix = scope.class == "Floor" and (filter == "input" or filter == "output")
                and "fp.block_flow_filter_" or "fp.flow_filter_"
            labels[index]={prefix .. filter}
        end
        toolbar.add{type="drop-down", items=labels, selected_index=browser.filter,
            tags={mod="fp", on_gui_selection_state_changed="filter_flow_objects"}}
        local pane = parent.add{type="scroll-pane", style="naked_scroll_pane",
            horizontal_scroll_policy="never", vertical_scroll_policy="auto"}
        pane.style.maximal_height = 120
        local width = lib.globals.main_elements(player).flows.right_vertical.style.minimal_width
        local columns = math.max(1, math.floor((width-40)/40))
        local grid = pane.add{type="table", column_count=columns}
        grid.style.horizontal_spacing=0; grid.style.vertical_spacing=0
        elements.browser_items = grid
        elements.browser_empty = parent.add{type="label", caption={"fp.flow_no_matches"}}
        refresh_flow_browser(player, factory, floor)
    end
end

local function update_flow_choice(player, key, mode)
    local factory = lib.context.get(player, "Factory")
    if not factory or factory.archived or not factory.adjustable_blocks and factory.top_floor.solver ~= "simplex" then return end
    flow_scope(player, factory):set_flow_constraint(key, mode)
    solver.update(player, factory)
    lib.gui.run_refresh(player, "production")
end

solver_bar = {}

local ITEM_WEIGHT_LIMIT = 5

---@param player LuaPlayer
---@param proto FPItemPrototype
function solver_bar.add_item_weight(player, proto)
    if lib.context.get(player, "Factory").adjustable_blocks then return end
    local floor = lib.context.get(player, "Floor")  ---@as Floor
    local weights = floor.simplex_item_weights

    for _, entry in ipairs(weights) do
        if entry.proto.type == proto.type and entry.proto.name == proto.name then return end
    end
    table.insert(weights, {proto=proto, weight=0})
    lib.gui.run_refresh(player, "solver_bar")
end

-- ** LOCAL UTIL **
---@param player LuaPlayer
---@param tags Tags
---@param action string
local function change_item_weight(player, tags, action)
    if lib.context.get(player, "Factory").adjustable_blocks then return end
    local floor = lib.context.get(player, "Floor")  ---@as Floor
    local weights = floor.simplex_item_weights
    local index = tags.item_index --[[@as integer]]
    local entry = weights[index]
    if not entry then return end

    if action == "delete" then
        table.remove(weights, index)
    elseif action == "increase_weight" then
        entry.weight = math.min(entry.weight + 1, ITEM_WEIGHT_LIMIT)
    elseif action == "decrease_weight" then
        entry.weight = math.max(entry.weight - 1, -ITEM_WEIGHT_LIMIT)
    end

    solver.update(player)
    lib.gui.run_refresh(player, "production")
end

---@param player LuaPlayer
---@param tags SwitchMatrixItemTags
local function switch_matrix_item(player, tags, _)
    local floor = lib.context.get(player, "Floor")  ---@as Floor

    if tags.status == "unrestricted" then
        for index, item in pairs(floor.gaussian_free_items) do
            if item.type == tags.type and item.name == tags.name then
                table.remove(floor.gaussian_free_items, index)
                break
            end
        end
    else -- "constrained"
        local item_proto = prototyper.util.find("items", tags.name, tags.type)
        table.insert(floor.gaussian_free_items, item_proto)
    end

    solver.update(player)
    lib.gui.run_refresh(player, "production")
end


---@param player LuaPlayer
local function refresh_solver_bar(player)
    local ui_state = lib.globals.ui_state(player)
    if ui_state.main_elements.main_frame == nil then return end
    local solver_frame = ui_state.main_elements.solver_bar.frame
    local solver_flow = ui_state.main_elements.solver_bar.flow
    ui_state.tooltips.solver_bar = {}
    solver_flow.clear()
    solver_frame.visible = false

    local factory = lib.context.get(player, "Factory")  ---@as Factory?
    if ui_state.districts_view or factory == nil or not factory.valid then return end
    local floor = lib.context.get(player, "Floor")  ---@as Floor

    if not factory.adjustable_blocks and factory.top_floor.solver == "simplex"
            and not factory.archived and not factory:has_spatial_recipes() and not factory.space_context then
        local compatibility = factory:get_simplex_compatibility()
        if compatibility ~= "current" then
            local migration = solver_flow.add{type="flow", direction="horizontal"}
            migration.style.vertical_align = "center"
            migration.add{type="label", caption={compatibility == "pending" and "fp.blocks_conversion_notice" or "fp.blocks_legacy_notice"},
                tooltip={"fp.blocks_conversion_tt"}}
            migration.add{type="button", caption={"fp.blocks_convert"}, tooltip={"fp.blocks_conversion_tt"},
                tags={mod="fp", on_gui_click="convert_simplex_plan"}}
            if compatibility == "pending" then
                migration.add{type="button", caption={"fp.blocks_keep_legacy"},
                    tags={mod="fp", on_gui_click="keep_legacy_simplex"}}
            end
            solver_frame.visible = true
        end
    end

    local status_flow = solver_flow.add{type="flow", direction="horizontal", visible=false}
    status_flow.style.vertical_align = "center"
    local label_error = status_flow.add{type="label", style="fp_label_solver"}  ---@type LuaGuiElement
    local displayed_error = floor.solver_error or ((factory.adjustable_blocks or floor.solver == "simplex") and factory.top_floor.solver_error)
    if displayed_error and displayed_error ~= "free_items_unbalanced" then
        status_flow.visible = true
        label_error.caption = {"fp.error_message", {"fp.info_label", {"fp.solver_error_" .. displayed_error}}}
        label_error.tooltip = {"fp.solver_error_" .. displayed_error .. "_tt"}
        solver_frame.visible = true
        if (displayed_error == "quality_requires_simplex" or displayed_error == "flow_requires_simplex")
                and not factory.archived then
            status_flow.add{type="button", caption={"fp.quality_use_simplex"}, style="fp_button_green",
                tags={mod="fp", on_gui_click="quality_use_simplex"}}
        end
    end

    if factory.adjustable_blocks and not factory.archived then
        if next(floor.simplex_item_weights) then
            solver_flow.add{type="label", caption={"fp.blocks_weights_inactive"}}
        end
        refresh_simplex_flows(player, factory, floor, solver_flow)
        solver_frame.visible = true
        return
    end
    if not factory.archived and factory.top_floor.solver == "simplex" and floor.solver == "simplex" then
        local weights = floor.simplex_item_weights
        if next(weights) then

            local label = solver_flow.add{type="label", caption={"fp.info_label", {"fp.modified_weights"}},
                tooltip={"fp.modified_weights_tt"}, style="fp_label_solver"}
            label.style.bottom_padding = 0
            local flow = solver_flow.add{type="flow", direction="horizontal"}
            for index, entry in ipairs(weights) do
                local proto = entry.proto  ---@as FPItemPrototype
                local caption = (entry.weight > 0 and "+" or "") .. entry.weight
                local flags = {
                    increase_weight = (entry.weight < ITEM_WEIGHT_LIMIT),
                    decrease_weight = (entry.weight > -ITEM_WEIGHT_LIMIT)
                }
                local tags = {mod="fp", on_gui_click="change_item_weight", item_index=index,
                    on_gui_hover="set_tooltip", context="solver_bar", flags=flags}
                local button = flow.add{type="sprite-button", sprite=proto.sprite, caption=caption,
                    style="fp_sprite-button_item_weight", mouse_button_filter={"left-and-right"},
                    raise_hover_events=true, tags=tags}
                ui_state.tooltips.solver_bar[button.index] = {"fp.item_weight_tt", proto.localised_name, caption}
            end
        end
        refresh_simplex_flows(player, factory, floor, solver_flow)
        solver_frame.visible = true
        return
    end

    if factory.archived or floor.solver ~= "gaussian" or floor:count() == 0 then return end
    solver_flow = solver_flow.add{type="flow", direction="horizontal"}

    local free_items = floor.gaussian_free_items  ---@as FPItemPrototype[]
    local num_needed_free_items = floor.linear_dependence_data and floor.linear_dependence_data.num_needed_free_items or 0

    ---@param flow LuaGuiElement
    ---@param status "unrestricted" | "constrained"
    ---@param color "default" | "green"
    ---@param items FPItemPrototype[]
    local function build_unrestricted_item_buttons(flow, status, color, items)
        for _, proto in pairs(items) do
            ---@class SwitchMatrixItemTags
            ---@field status "unrestricted" | "constrained"
            ---@field type string
            ---@field name string
            flow.add{type="sprite-button", sprite=proto.sprite, tooltip={"fp.turn_" .. status, proto.localised_name},
                tags={mod="fp", on_gui_click="switch_matrix_item", status=status, type=proto.type, name=proto.name},
                style="fflib_slot_button_" .. color, mouse_button_filter={"left"}}
        end
    end

    if floor.linear_dependence_data and next(floor.linear_dependence_data.linearly_dependent_free_items) then
        status_flow.visible = true
        local num_needed_restricted_items = #floor.linear_dependence_data.linearly_dependent_free_items
        local num_items_to_remove = num_needed_restricted_items - num_needed_free_items

        label_error.caption = {"fp.error_message", {"fp.info_label", {"fp.remove_unrestricted_items", num_items_to_remove, {"fp.pl_item", num_items_to_remove}}}}
        label_error.tooltip = {"fp.remove_unrestricted_items_tt", num_items_to_remove, {"fp.pl_item", num_items_to_remove}}
        solver_frame.visible = true

        local flow_unrestricted = solver_flow.add{type="flow", direction="horizontal"}
        build_unrestricted_item_buttons(flow_unrestricted, "unrestricted", "default", floor.linear_dependence_data.linearly_dependent_free_items)
    elseif num_needed_free_items ~= 0 then
        status_flow.visible = true
        local needs_choice = floor.linear_dependence_data and #floor.linear_dependence_data.allowed_free_items > 0 or false

        if needs_choice then
            label_error.caption = {"fp.error_message", {"fp.info_label", {"fp.choose_unrestricted_items",
                num_needed_free_items, {"fp.pl_item", num_needed_free_items}}}}
            label_error.tooltip = {"fp.choose_unrestricted_items_tt", num_needed_free_items,
                {"fp.pl_item", num_needed_free_items}}
        elseif not floor.solver_error then
            label_error.caption = {"fp.info_label", {"fp.unrestricted_items_balanced"}}
            label_error.tooltip = {"fp.unrestricted_items_balanced_tt"}
        end
        solver_frame.visible = true

        local flow_unrestricted = solver_flow.add{type="flow", direction="horizontal"}
        build_unrestricted_item_buttons(flow_unrestricted, "unrestricted", "green", free_items)

        if needs_choice then  ---@cast floor.linear_dependence_data -nil
            local flow_constrained = solver_flow.add{type="flow", direction="horizontal"}
            build_unrestricted_item_buttons(flow_constrained, "constrained", "default", floor.linear_dependence_data.allowed_free_items)
        end
    end
end

---@param player LuaPlayer
local function build_solver_bar(player)
    local main_elements = lib.globals.main_elements(player)
    main_elements.solver_bar = {}

    local parent_frame = main_elements.production_box.vertical_frame
    local frame = parent_frame.add{type="frame", direction="horizontal", style="fp_frame_subfooter", visible=false}
    frame.style.padding = 0
    main_elements.solver_bar["frame"] = frame

    local scroll_pane = frame.add{type="scroll-pane", style="naked_scroll_pane",
        horizontal_scroll_policy="auto", vertical_scroll_policy="never"}
    scroll_pane.style.padding = {2, 12}
    scroll_pane.style.width = main_dialog.get_content_width(player)

    local flow = scroll_pane.add{type="flow", direction="vertical"}
    flow.style.vertical_spacing = 4
    main_elements.solver_bar["flow"] = flow

    refresh_solver_bar(player)
end


-- ** EVENTS **
local listeners = {}  ---@type ListenerDefinitions

---@param flags GUIActionFlags
---@return boolean?
---@return LocalisedString? warning
local function can_increase_weight(flags)
    if not flags.increase_weight then return false, {"fp.item_weight_limit", ITEM_WEIGHT_LIMIT} end
    return true
end

---@param flags GUIActionFlags
---@return boolean?
---@return LocalisedString? warning
local function can_decrease_weight(flags)
    if not flags.decrease_weight then return false, {"fp.item_weight_limit", ITEM_WEIGHT_LIMIT} end
    return true
end

listeners.gui = {
    on_gui_text_changed = {
        {
            name = "search_flow_objects",
            handler = function(player, _, event)
                local factory = lib.context.get(player, "Factory")
                if not factory then return end
                browser_state(player, factory).search = event.element.text
                refresh_flow_browser(player, factory, lib.context.get(player, "Floor"))
            end
        }
    },
    on_gui_selection_state_changed = {
        {
            name = "choose_block_flow_scope",
            handler = function(player, _, event)
                local factory = lib.context.get(player, "Factory")
                local floor = lib.context.get(player, "Floor")
                if not factory or not factory.adjustable_blocks then return end
                local state = lib.globals.ui_state(player)
                state.block_flow_scopes = state.block_flow_scopes or {}
                state.block_flow_scopes[factory.id .. ":" .. floor.id] = event.element.selected_index == 2 and "global" or "local"
                lib.gui.run_refresh(player, "solver_bar")
            end
        },
        {
            name = "filter_flow_objects",
            handler = function(player, _, event)
                local factory = lib.context.get(player, "Factory")
                if not factory then return end
                browser_state(player, factory).filter = event.element.selected_index
                refresh_flow_browser(player, factory, lib.context.get(player, "Floor"))
            end
        },
        {
            name = "choose_simplex_flow_mode",
            handler = function(player, tags, event)
                local mode = flow_modes[event.element.selected_index]
                update_flow_choice(player, tags.item_key, mode ~= "default" and mode or nil)
            end
        }
    },
    on_gui_click = {
        {
            name = "convert_simplex_plan",
            handler = function(player)
                local factory = lib.context.get(player, "Factory")
                if not factory or factory.archived or factory:has_spatial_recipes() or factory.space_context then return end
                factory.simplex_compatibility = "current"
                factory:set_adjustable_blocks(true)
                solver.update(player, factory)
                lib.gui.run_refresh(player, "production")
            end
        },
        {
            name = "keep_legacy_simplex",
            handler = function(player)
                local factory = lib.context.get(player, "Factory")
                if not factory or factory.archived or factory.adjustable_blocks then return end
                factory.simplex_compatibility = "legacy"
                lib.gui.run_refresh(player, "solver_bar")
            end
        },
        {
            name = "toggle_flow_browser",
            handler = function(player)
                local factory = lib.context.get(player, "Factory")
                if not factory then return end
                local browser = browser_state(player, factory)
                browser.open = not browser.open
                lib.gui.run_refresh(player, "solver_bar")
            end
        },
        {
            name = "switch_simplex_flow",
            handler = function(player, tags, event)
                local factory = lib.context.get(player, "Factory")
                if not factory or factory.archived or not factory.adjustable_blocks and factory.top_floor.solver ~= "simplex" then return end
                if event.button == defines.mouse_button_type.right then
                    local state = lib.globals.ui_state(player)
                    local selected = selected_flow(player, factory)
                    if selected and selected.factory_id == factory.id and selected.item_key == tags.item_key then
                        selected_flow(player, factory, nil, true)
                    else
                        selected_flow(player, factory, {factory_id=factory.id, item_key=tags.item_key}, true)
                    end
                    lib.gui.run_refresh(player, "solver_bar")
                else
                    local mode = (flow_scope(player, factory).simplex_flow_constraints or {})[tags.item_key]
                    update_flow_choice(player, tags.item_key, mode == "balance" and "free" or "balance")
                end
            end
        },
        {
            name = "quality_use_simplex",
            handler = function(player)
                local factory = lib.context.get(player, "Factory")
                if not factory or factory.archived then return end
                factory.top_floor:set_solver("simplex", true)
                factory:clear_solver_cache()
                solver.update(player, factory)
                lib.gui.run_refresh(player, "production")
            end
        },
        {
            name = "change_item_weight",
            actions_table = {
                increase_weight = {shortcut="left", core=true, enable=can_increase_weight},
                decrease_weight = {shortcut="shift-left", core=true, enable=can_decrease_weight},
                delete = {input="delete", core=true}
            },
            handler = change_item_weight
        },
        {
            name = "switch_matrix_item",
            handler = switch_matrix_item
        }
    }
}  ---@as GUIListenerDefinition

listeners.player = {
    build_gui_element = function(player, event)
        ---@cast event BuildGUIElementEventData
        if event.trigger == "main_dialog" then build_solver_bar(player) end
    end,
    refresh_gui_element = function(player, event)
        ---@cast event RefreshGUIElementEventData
        local triggers = {solver_bar=true, production_box=true, production=true, factory=true, all=true}
        if triggers[event.trigger] then refresh_solver_bar(player) end
    end
}

return { listeners }
