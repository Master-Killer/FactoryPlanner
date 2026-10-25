---@class MachineDialogModalData: ModuleConfiguratorModalData
---@field machine_id ObjectID
---@field object Machine
---@field machine_backup Machine
---@field beacon_backup Beacon

-- ** LOCAL UTIL **
---@param parent_flow LuaGuiElement
---@param modal_elements table
---@param identifier "machine" | "fuel"
local function add_defaults_buttons(parent_flow, modal_elements, identifier)
    parent_flow.add{type="empty-widget", style="fflib_horizontal_pusher"}

    ---@class SetMachineDefaultTags
    ---@field action "machine" | "fuel" | "machine_all" | "fuel_all"

    ---@type SetMachineDefaultTags
    local tags_machine = {mod="fp", on_gui_click="set_machine_default", action=identifier}
    local button = parent_flow.add{type="sprite-button", tags=tags_machine, sprite="fp_default",
        tooltip={"fp.save_as_default_" .. identifier}, style="tool_button"}
    modal_elements[identifier] = button

    local action = (identifier .. "_all")  ---@as "machine_all" | "fuel_all"
    ---@type SetMachineDefaultTags
    local tags_all = {mod="fp", on_gui_click="set_machine_default", action=action}
    local button_all = parent_flow.add{type="sprite-button", tags=tags_all, sprite="fp_default_all",
        tooltip={"fp.save_for_all_" .. identifier}, style="tool_button"}
    modal_elements[action] = button_all
end

---@param player LuaPlayer
local function refresh_defaults_buttons(player)
    local modal_data = lib.globals.modal_data(player)  ---@as MachineDialogModalData
    local modal_elements = modal_data.modal_elements
    local machine = modal_data.object  ---@as Machine

    -- Machine
    local machine_category = machine.proto.combined_category
    local machine_tooltip = defaults.generate_tooltip(player, "machines", machine_category)
    local equals_machine = defaults.equals_default(player, "machines", machine, machine_category)
    local equals_all_machines = defaults.equals_all_defaults(player, "machines", machine)

    modal_elements.machine.tooltip = {"", {"fp.save_as_default_machine"}, "\n\n", machine_tooltip}
    modal_elements.machine.enabled = not equals_machine
    modal_elements.machine_all.enabled = not equals_all_machines

    -- Fuel
    local fuel_required = (machine.proto.energy_type == "burner")  ---@cast machine.proto.burner -nil
    local fuel_tooltip = {"fp.machine_no_fuel_required"}  ---@type LocalisedString
    local equals_fuel, equals_all_fuels = false, false
    if fuel_required then  ---@cast machine.fuel -nil
        local category = machine.proto.burner.combined_category
        fuel_tooltip = defaults.generate_tooltip(player, "fuels", category)
        equals_fuel = defaults.equals_default(player, "fuels", machine.fuel, category)
        equals_all_fuels = defaults.equals_all_defaults(player, "fuels", machine.fuel)
    end

    modal_elements.fuel.tooltip = {"", {"fp.save_as_default_fuel"}, "\n\n", fuel_tooltip}
    modal_elements.fuel.visible = fuel_required
    modal_elements.fuel_all.visible = fuel_required
    modal_elements.fuel.enabled = fuel_required and not equals_fuel
    modal_elements.fuel_all.enabled = fuel_required and not equals_all_fuels
end

---@param player LuaPlayer
---@param tags SetMachineDefaultTags
local function set_defaults(player, tags, _)
    local modal_data = lib.globals.modal_data(player)  ---@as MachineDialogModalData
    local machine = modal_data.object

    local machine_data = {
        prototype = machine.proto.name,
        quality = machine.quality_proto.name,
        modules = machine.module_set:compile_default()
    }

    if tags.action == "machine_all" then
        defaults.set_all(player, "machines", machine_data)
    elseif tags.action == "machine" then
        defaults.set(player, "machines", machine_data, machine.proto.combined_category)

    elseif tags.action == "fuel_all" then
        defaults.set_all(player, "fuels", {prototype=machine.fuel.proto.name,
            quality=machine.fuel.quality_proto and machine.fuel.quality_proto.name})
    elseif tags.action == "fuel" then
        local category = machine.proto.burner--[[@cast -nil]].combined_category
        defaults.set(player, "fuels", {prototype=machine.fuel.proto.name,
            quality=machine.fuel.quality_proto and machine.fuel.quality_proto.name}, category)
    end

    refresh_defaults_buttons(player)
end


---@param player LuaPlayer
local function refresh_fuel_frame(player)
    local modal_data = lib.globals.modal_data(player)  ---@as MachineDialogModalData
    local modal_elements = modal_data.modal_elements
    local machine = modal_data.object

    local burns_fuel = (machine.proto.energy_type == "burner")
    modal_elements.fuel_label.visible = (not burns_fuel)
    modal_elements.fuel_button_flow.clear()

    if not burns_fuel then return end  ---@cast machine.fuel -nil

    local elem_type = machine.fuel.proto.elem_type
    if elem_type == "item" then elem_type = "item-with-quality" end

    local button_fuel = modal_elements.fuel_button_flow.add{type="choose-elem-button", elem_type=elem_type,
        elem_filters=machine:compile_fuel_filter(),
        tags={mod="fp", on_gui_elem_changed="choose_fuel"}, style="fp_sprite-button_inset"}
    button_fuel.style.size = 40
    button_fuel.elem_value = elem_type == "item-with-quality" and
        {name=machine.fuel.proto.name, quality=machine.fuel.quality_proto.name} or machine.fuel.proto.name
end


---@param player LuaPlayer
local function reset_machine(player)
    local modal_data = lib.globals.modal_data(player)  ---@as MachineDialogModalData
    local machine = modal_data.object
    if machine.proto.virtual_source and not machine.proto.environment_source then
        modal_data.modal_elements.collector_rate.text = ""
        modal_dialog.set_submit_button_state(modal_data.modal_elements, true)
        return
    end
    machine:reset(player)
    if modal_data.modal_elements.collector_distance then
        modal_data.modal_elements.collector_distance.text = "10"
        modal_data.modal_elements.collector_utilization.text = "100"
    end
    if modal_data.modal_elements.ammo_quality then modal_data.modal_elements.ammo_quality.elem_value = "normal" end

    -- Some manual refreshing which don't have their own method
    local modal_elements = lib.globals.modal_elements(player)
    modal_elements["machine_button"].elem_value = machine:elem_value()

    refresh_fuel_frame(player)
    module_configurator.refresh_modules_flow(player, false)
    refresh_defaults_buttons(player)
end


---@param parent_frame LuaGuiElement
---@return LuaGuiElement flow_choices
local function create_choice_frame(parent_frame)
    local frame_choices = parent_frame.add{type="frame", direction="horizontal", style="fp_frame_module"}
    frame_choices.style.width = (MAGIC_NUMBERS.module_dialog_element_width / 2) - 2
    local flow_choices = frame_choices.add{type="flow", direction="horizontal"}
    flow_choices.style.horizontally_stretchable = true
    flow_choices.style.horizontal_spacing = 4
    flow_choices.style.vertical_align = "center"
    flow_choices.style.height = 40

    return flow_choices
end

---@param parent_frame LuaGuiElement
---@param player LuaPlayer
---@param line Line
local function add_machine_frame(parent_frame, player, line)
    local modal_elements = lib.globals.modal_data(player)--[[@cast -nil]].modal_elements
    local flow_choices = create_choice_frame(parent_frame)

    local button_machine = flow_choices.add{type="choose-elem-button", elem_type="entity-with-quality",
        tags={mod="fp", on_gui_elem_changed="choose_machine"}, style="fp_sprite-button_inset",
        elem_filters=line:compile_machine_filter(player.force--[[@as LuaForce]])}
    button_machine.elem_value = line.machine:elem_value()
    button_machine.style.size = 40
    modal_elements["machine_button"] = button_machine
    add_defaults_buttons(flow_choices, modal_elements, "machine")
end

---@param parent_frame LuaGuiElement
---@param player LuaPlayer
local function add_fuel_frame(parent_frame, player)
    local modal_elements = lib.globals.modal_data(player)--[[@cast -nil]].modal_elements
    local flow_choices = create_choice_frame(parent_frame)

    local label_fuel = flow_choices.add{type="label", caption={"fp.machine_no_fuel_required"}}
    label_fuel.style.padding = {6, 4}
    modal_elements["fuel_label"] = label_fuel

    local flow_fuel_button = flow_choices.add{type="flow", direction="horizontal"}
    modal_elements["fuel_button_flow"] = flow_fuel_button
    -- Button recreated on refresh because its type can change
    add_defaults_buttons(flow_choices, modal_elements, "fuel")

    refresh_fuel_frame(player)
end


---@param player LuaPlayer
---@param event EventData.on_gui_elem_changed
local function handle_machine_choice(player, _, event)
    local modal_data = lib.globals.modal_data(player)  ---@as MachineDialogModalData
    local machine = modal_data.object
    local elem_value = event.element.elem_value  ---@as PrototypeWithQuality

    if not elem_value then
        event.element.elem_value = machine:elem_value()  -- reset the machine so it can't be nil
        lib.cursor.create_flying_text(player, {"fp.no_removal", {"fp.pu_machine", 1}})
        return  -- nothing changed
    end

    local new_machine_proto = prototyper.util.find("machines", elem_value.name, machine.proto.combined_category)
    local new_quality_proto = prototyper.util.find("qualities", elem_value.quality, nil)

    -- Can't use Line:change_machine_to_proto() as that modifies the line, which we can't do
    machine.proto = new_machine_proto
    machine.quality_proto = new_quality_proto
    machine:normalize_fuel(player)
    machine.module_set:normalize({compatibility=true, trim=true, effects=true})

    -- Make sure the line's beacon is removed if this machine no longer supports it
    if not machine.parent:uses_beacon_effects() then machine.parent:set_beacon(nil) end

    refresh_fuel_frame(player)
    module_configurator.refresh_modules_flow(player, false)
    refresh_defaults_buttons(player)
end

---@param player LuaPlayer
---@param event EventData.on_gui_elem_changed
local function handle_fuel_choice(player, _, event)
    local modal_data = lib.globals.modal_data(player)  ---@as MachineDialogModalData
    local machine = modal_data.object  ---@cast machine.fuel -nil
    local elem_value = event.element.elem_value

    if not elem_value then
        event.element.elem_value = machine.fuel.quality_proto and
            {name=machine.fuel.proto.name, quality=machine.fuel.quality_proto.name} or machine.fuel.proto.name
        lib.cursor.create_flying_text(player, {"fp.no_removal", {"fp.pu_fuel", 1}})
        return  -- nothing changed
    end

    local combined_category = machine.proto.burner--[[@cast -nil]].combined_category
    local fuel_name = type(elem_value) == "table" and elem_value.name or elem_value
    local proto = prototyper.util.find("fuels", fuel_name, combined_category)  ---@as FPFuelPrototype
    machine.fuel:set_proto(proto, player)
    machine.fuel.quality_proto = type(elem_value) == "table" and
        prototyper.util.find("qualities", elem_value.quality or "normal") or nil

    refresh_defaults_buttons(player)
end


---@param player LuaPlayer
---@param modal_data MachineDialogModalData
local function open_machine_dialog(player, modal_data)
    modal_data.object = OBJECT_INDEX[modal_data.machine_id]  ---@as Machine
    modal_data.line = modal_data.object.parent

    modal_data.module_set = modal_data.object.module_set
    modal_data.machine_backup = modal_data.object:clone(player)
    modal_data.beacon_backup = modal_data.line.beacon and modal_data.line.beacon:clone(player)

    local content_frame = modal_data.modal_elements.content_frame

    if modal_data.object.proto.virtual_source and not modal_data.object.proto.environment_source then
        content_frame.style.width = 460
        local description = content_frame.add{type="label", caption={"fp.collector_rate_description"}}
        description.style.single_line = false
        description.style.maximal_width = 440
        local row = content_frame.add{type="flow", direction="horizontal"}
        row.style.vertical_align = "center"
        row.add{type="label", caption={"fp.collector_rate_label"}}
        local field = row.add{type="textfield", text=tostring(modal_data.object.collector_rate or ""),
            tags={mod="fp", on_gui_text_changed="collector_rate_changed"}, tooltip={"fp.collector_rate_tt"}}
        field.style.width = 100
        modal_data.modal_elements.collector_rate = field
        return
    end

    -- Input quality stays editable here when its direct table control is hidden.
    local recipe = modal_data.line.recipe
    if not modal_data.line:can_improve_quality() and recipe.proto.can_set_quality
        and #storage.prototypes.qualities > 1 then
        local flow = content_frame.add{type="flow", direction="horizontal"}
        flow.style.vertical_align = "center"
        flow.add{type="label", caption={"fp.quality_recipe"}, tooltip={"fp.quality_consume_recipe_tt"}}
        local selector = flow.add{type="choose-elem-button", elem_type="quality", style="fp_sprite-button_inset",
            tooltip={"fp.quality_consume_recipe_tt"}}
        selector.elem_value = recipe.quality_proto.name
        selector.style.size = 24
        modal_data.modal_elements.recipe_quality_selector = selector
    end

    -- Machine & Fuel
    local flow_machine = content_frame.add{type="flow", direction="horizontal"}
    add_machine_frame(flow_machine, player, modal_data.line)
    add_fuel_frame(flow_machine, player)

    if modal_data.object.proto.asteroid_collector then
        local row = content_frame.add{type="flow", direction="horizontal"}
        row.style.vertical_align = "center"
        row.add{type="label", caption={"fp.collector_distance"}, tooltip={"fp.collector_cycle_tt"}}
        local field = row.add{type="textfield", text=tostring(modal_data.object.collector_distance or 10),
            tags={mod="fp", on_gui_text_changed="collector_distance_changed"}, tooltip={"fp.collector_cycle_tt"}}
        field.style.width = 100
        modal_data.modal_elements.collector_distance = field
        local usage_row = content_frame.add{type="flow", direction="horizontal"}
        usage_row.style.vertical_align = "center"
        usage_row.add{type="label", caption={"fp.collector_utilization"}, tooltip={"fp.collector_utilization_tt"}}
        local usage = usage_row.add{type="textfield", text=tostring(modal_data.object.collector_utilization or 100),
            tags={mod="fp", on_gui_text_changed="collector_distance_changed"}, tooltip={"fp.collector_utilization_tt"}}
        usage.style.width = 100
        modal_data.modal_elements.collector_utilization = usage
        local description = content_frame.add{type="label", caption={"fp.collector_cycle_summary"}, tooltip={"fp.collector_cycle_tt"}}
        description.style.single_line = false
        description.style.maximal_width = 550
    elseif modal_data.line.recipe.proto.asteroid_stage == "defence" then
        local row = content_frame.add{type="flow", direction="horizontal"}
        row.style.vertical_align = "center"
        row.add{type="label", caption={"fp.asteroid_ammo_quality"}, tooltip={"fp.asteroid_defence_tt"}}
        local selector = row.add{type="choose-elem-button", elem_type="quality", style="fp_sprite-button_inset"}
        selector.elem_value = modal_data.object.ammo_quality or "normal"
        modal_data.modal_elements.ammo_quality = selector
        local description = content_frame.add{type="label", caption={"fp.asteroid_defence_tt"}}
        description.style.single_line = false
        description.style.maximal_width = 550
    end

    -- Modules
    modal_data.defaults_refresher = "machine_defaults_refresher"
    module_configurator.add_modules_flow(content_frame, modal_data)
    module_configurator.refresh_modules_flow(player, false)
end

---@param player LuaPlayer
---@param action GUICloseAction
local function close_machine_dialog(player, action)
    local modal_data = lib.globals.modal_data(player)  ---@as MachineDialogModalData
    local machine, line = modal_data.object, modal_data.line

    if action == "submit" then
        local field = modal_data.modal_elements.collector_rate
        if field then
            local rate = lib.gui.parse_expression_field(field, true)
            machine.collector_rate = rate and rate > 0 and rate < math.huge and rate or nil
        end
        local distance_field = modal_data.modal_elements.collector_distance
        if distance_field then
            machine.collector_distance = lib.gui.parse_expression_field(distance_field, true)
            machine.collector_utilization = lib.gui.parse_expression_field(modal_data.modal_elements.collector_utilization, true)
        end
        local ammo_selector = modal_data.modal_elements.ammo_quality
        if ammo_selector then machine.ammo_quality = ammo_selector.elem_value or "normal" end
        local selector = modal_data.modal_elements.recipe_quality_selector
        if selector then
            local quality = prototyper.util.find("qualities", selector.elem_value or "normal")
            if quality and quality ~= line.recipe.quality_proto then
                line.recipe.quality_proto = quality
                line.recipe:build_items()
                local factory = lib.context.get(player, "Factory")
                factory.last_recipe_line_id = line.id
                factory:clear_solver_cache()
            end
        end
        machine.module_set:normalize({sort=true})

        solver.update(player)
        lib.gui.run_refresh(player, "production")

    else  -- action == "cancel"
        line.machine = modal_data.machine_backup
        line.machine.module_set:normalize({effects=true})
        line:set_beacon(modal_data.beacon_backup)
        -- Need to refresh so the buttons have the 'new' backup machine for further actions
        lib.gui.run_refresh(player, "production")
    end
end

-- ** EVENTS **
local listeners = {}  ---@type ListenerDefinitions

listeners.gui = {
    on_gui_text_changed = {{
        name = "collector_distance_changed",
        handler = function(player)
            local elements = lib.globals.modal_elements(player)
            local distance = lib.gui.parse_expression_field(elements.collector_distance, true)
            local usage = lib.gui.parse_expression_field(elements.collector_utilization, true)
            modal_dialog.set_submit_button_state(elements, distance ~= nil and distance >= 2 and distance <= 100
                and usage ~= nil and usage > 0 and usage <= 100,
                {"fp.collector_distance_invalid"})
        end
    },{
        name = "collector_rate_changed",
        handler = function(player)
            local elements = lib.globals.modal_elements(player)
            local field = elements.collector_rate
            local rate = lib.gui.parse_expression_field(field, true)
            local valid = field.text == "" or rate and rate > 0 and rate < math.huge
            modal_dialog.set_submit_button_state(elements, valid == true, {"fp.collector_rate_invalid"})
        end
    }},
    on_gui_elem_changed = {
        {
            name = "choose_machine",
            handler = handle_machine_choice
        },
        {
            name = "choose_fuel",
            handler = handle_fuel_choice
        }
    },
    on_gui_click = {
        {
            name = "configure_collection",
            handler = function(player, tags)
                lib.gui.open_dialog(player, {dialog="machine", modal_data={machine_id=tags.machine_id}})
            end
        },
        {
            name = "set_machine_default",
            handler = set_defaults
        }
    },
    on_gui_checked_state_changed = {
        {
            name = "machine_checkbox_all",
            handler = refresh_defaults_buttons
        }
    }
}  ---@as GUIListenerDefinition

listeners.dialog = {
    dialog = "machine",
    metadata = function(modal_data)
        ---@cast modal_data MachineDialogModalData
        local machine = OBJECT_INDEX[modal_data.machine_id]  ---@as Machine
        local recipe_name = machine.parent.recipe.proto.localised_name
        return {
            caption = machine.proto.virtual_source and {"fp.collector_estimate_title"}
                or {"", {"fp.edit"}, " ", {"fp.pl_machine", 1}},
            subheader_text = {"fp.machine_dialog_description", recipe_name},
            show_submit_button = true,
            reset_handler_name = "reset_machine"
        }  ---@as ModalDialogSettings
    end,
    open = open_machine_dialog,
    close = close_machine_dialog
}

listeners.global = {
    machine_defaults_refresher = refresh_defaults_buttons,
    reset_machine = reset_machine
}

return { listeners }
