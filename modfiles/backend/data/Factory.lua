local asteroid_migration = require("backend.handlers.asteroid_migration")
local Object = require("backend.data.Object")
local Floor = require("backend.data.Floor")
local FactoryItem = require("backend.data.FactoryItem")

---@alias FlowConstraint "balance" | "free" | "input" | "output"
---@alias FactorySearchIndex table<SearchCategory, table<string, boolean>>

---@class Factory: Object, ObjectMethods
---@field class "Factory"
---@field parent District
---@field next Factory?
---@field previous Factory?
---@field archived boolean
---@field name string
---@field simplex_compatibility "current" | "pending" | "legacy"?
---@field adjustable_blocks boolean?
---@field quantity_total boolean?
---@field space_context {kind: "orbit" | "route", name: string}?
---@field blueprints_inventory LuaInventory
---@field notes string
---@field productivity_boni table<string, IntegerEffectValue>
---@field laboratory_speed_bonus IntegerEffectValue?
---@field simplex_flow_constraints table<SolverItemKey, FlowConstraint>?
---@field first FactoryItem?
---@field top_floor Floor
---@field search_index FactorySearchIndex?
---@field tick_of_deletion uint?
---@field tick_of_solver_update uint?
---@field last_valid_modset ModToVersion?
local Factory = Object.methods()
Factory.__index = Factory
script.register_metatable("Factory", Factory)

---@param name string?
---@param solver_name SolverName
---@return Factory
local function init(name, solver_name)
    local object = Object.init({
        archived = false,
        --owner = nil,
        --shared = false,

        name = name,
        blueprints_inventory = game.create_inventory(MAGIC_NUMBERS.blueprint_limit),
        notes = "",
        productivity_boni = {},
        quality_future_mode = false,
        simplex_flow_constraints = {},
        adjustable_blocks = false,
        simplex_compatibility = "current",
        first = nil,
        top_floor = Floor.init(1, solver_name),

        tick_of_deletion = nil,
        tick_of_solver_update = nil,
        last_valid_modset = nil
    }, "Factory", Factory)  ---@as Factory
    object.top_floor.parent = object
    return object
end


function Factory:index()
    OBJECT_INDEX[self.id] = self
    for product in self:iterator() do product:index() end
    self.top_floor:index()
end

---@param factory Factory
---@return FactorySearchIndex
local function build_search_index(factory)
    local index = {}  ---@type FactorySearchIndex

    ---@param category SearchCategory
    ---@param name string
    ---@return boolean
    local function add(category, name)
        index[category] = index[category] or {}
        index[category][name] = true
        return false  -- visit the entire factory
    end

    for item in factory:iterator() do
        local proto = item.proto  ---@as FPItemPrototype
        add(proto.type, proto.name)
    end
    factory.top_floor:visit_searchable(add)
    return index
end

---@param visit SearchVisitor
---@return boolean
function Factory:visit_searchable(visit)
    self.search_index = self.search_index or build_search_index(self)
    for category, names in pairs(self.search_index) do
        for name in pairs(names) do
            if visit(category, name) then return true end
        end
    end
    return false
end


---@param product FactoryItem
---@param relative_object FactoryItem?
---@param direction NeighbourDirection?
function Factory:insert(product, relative_object, direction)
    product.parent = self
    self:_insert(product, relative_object, direction)
end

---@param product FactoryItem
function Factory:remove(product)
    product.parent = nil
    self:_remove(product)
end

---@param product FactoryItem
---@param new_product FactoryItem
function Factory:replace(product, new_product)
    product.parent = nil
    new_product.parent = self
    self:_replace(product, new_product)
end

---@param product FactoryItem
---@param direction NeighbourDirection
---@param spots integer?
function Factory:shift(product, direction, spots)
    self:_shift(product, direction, spots, {category=product.category})
end


---@param filter ObjectFilter
---@param pivot FactoryItem?
---@param direction NeighbourDirection?
---@return FactoryItem? product
function Factory:find(filter, pivot, direction)
    return self:_find(filter, pivot, direction)  ---@as FactoryItem?
end

---@return FactoryItem?
function Factory:find_last()
    return self:_find_last()  ---@as FactoryItem?
end


---@param filter ObjectFilter?
---@param pivot FactoryItem?
---@param direction NeighbourDirection?
---@return fun(): FactoryItem?
function Factory:iterator(filter, pivot, direction)
    return self:_iterator(filter, pivot, direction)
end

---@param filter ObjectFilter?
---@param pivot FactoryItem?
---@param direction NeighbourDirection?
---@return FactoryItem[]
function Factory:as_list(filter, pivot, direction)
    return self:_as_list(filter, pivot, direction)
end

---@param filter ObjectFilter?
---@param pivot FactoryItem?
---@param direction NeighbourDirection?
---@return number count
function Factory:count(filter, pivot, direction)
    return self:_count(filter, pivot, direction)
end


---@param attach_products boolean
---@param export_format boolean
---@return LocalisedString caption
---@return LocalisedString? tooltip
function Factory:tostring(attach_products, export_format)
    local caption, tooltip = self.name, nil  -- don't return a tooltip for the export_format

    if attach_products and self.valid then
        local product_string = ""
        for product in self:iterator() do
            product_string = product_string .. "[img=" .. product.proto.sprite .. "]"
        end
        if product_string ~= "" then product_string = product_string .. "  " end
        caption = product_string .. caption
    end

    if not export_format then
        local status_string = ""
        if self.tick_of_deletion then status_string = status_string .. "[img=fp_trash_red] " end
        if not self.valid then status_string = status_string .. "[img=fp_warning_red] " end
        caption = status_string .. caption

        local trashed_string = ""  ---@type LocalisedString
        if self.tick_of_deletion then
            local ticks_left_in_trash = self.tick_of_deletion - game.tick
            local minutes_left_in_trash = math.ceil(ticks_left_in_trash / 3600)
            trashed_string = {"fp.factory_trashed", minutes_left_in_trash}
        end

        local invalid_string = (not self.valid) and {"fp.factory_invalid"} or ""
        tooltip = {"", {"fp.tt_title", caption}, trashed_string, invalid_string}
    end

    return caption, tooltip
end


---@param force LuaForce
---@param recipe_name string
---@return IntegerEffectValue productivity_bonus
function Factory:get_productivity_bonus(force, recipe_name)
    local custom_bonus = self.productivity_boni[recipe_name]
    if custom_bonus then return custom_bonus
    else return lib.effects.get_recipe_productivity(force, recipe_name) end
end


---@param force LuaForce
---@return number modifier
function Factory:get_laboratory_speed_modifier(force)
    if self.laboratory_speed_bonus ~= nil then
        return self.laboratory_speed_bonus / MAGIC_NUMBERS.effect_precision
    end
    return force.laboratory_speed_modifier
end


---@param desired_tick MapTick
---@param player LuaPlayer
function Factory:schedule_solver_update(desired_tick, player)
    -- Get rid of any previously scheduled refreshes
    if self.tick_of_solver_update then
        lib.nth_tick.cancel(self.tick_of_solver_update)
        self.tick_of_solver_update = nil
    end

    ---@class UpdateSolverMetadata
    ---@field player_index PlayerIndex
    ---@field factory_id ObjectID
    local metadata = {player_index=player.index, factory_id=self.id}

    local actual_tick = lib.nth_tick.register(desired_tick, "update_solver", metadata)
    self.tick_of_solver_update = actual_tick
end


---@param player LuaPlayer
---@param starting_tick MapTick?
---@return MapTick? running_tick
function Factory:refresh_lines(player, starting_tick)
    if not self.top_floor:refresh_lines(player) then return starting_tick end

    self:validate(player)  -- lines only repair themselves, validity is determined from here
    if not starting_tick then return nil end  -- callers that re-solve on their own pass no tick

    -- Keep the selected factory's data consistent until its scheduled UI refresh
    if lib.context.get(player, "Factory") == self then solver.update(player, self, true) end

    self:schedule_solver_update(starting_tick, player)
    return starting_tick + MAGIC_NUMBERS.factory_solver_update_delay
end

function Factory:migrate_asteroids(player)
    return asteroid_migration.run(self, player)
end

function Factory:clear_solver_cache()
    self.top_floor:clear_solver_cache("bottom")
end

-- Preserve the displayed objectives when changing between rates and total quantities.
---@param enabled boolean
---@param timescale Timescale
function Factory:set_quantity_total(enabled, timescale)
    if (self.quantity_total or false) == enabled then return end
    local multiplier = enabled and timescale or (1 / timescale)
    for product in self:iterator() do
        local amount = product:get_defined_amount() or product.amount
        product.definition = {type="amount", amount=amount * (product.proto.name:match("^custom%-platform%-") and 1 or multiplier)}
    end
    self.quantity_total = enabled
    self:clear_solver_cache()
end

-- Spatial plans still use their dedicated per-floor calculation.
function Factory:supports_block_flows()
    return (self.top_floor.solver == "simplex" or self.adjustable_blocks) and not self.space_context and not self:has_spatial_recipes()
end

function Factory:get_simplex_compatibility()
    if not self.simplex_compatibility then
        self.simplex_compatibility = self.adjustable_blocks and "current" or "pending"
    end
    return self.simplex_compatibility
end

-- Preserve per-floor solver choices and weights when switching calculation modes.
function Factory:set_adjustable_blocks(enabled)
    self.adjustable_blocks = enabled == true
    self:clear_solver_cache()
end

---@param item_key SolverItemKey
---@param mode FlowConstraint?
function Factory:set_flow_constraint(item_key, mode)
    assert(mode == nil or mode == "balance" or mode == "free" or mode == "input" or mode == "output")
    self.simplex_flow_constraints = self.simplex_flow_constraints or {}
    self.simplex_flow_constraints[item_key] = mode
    self:clear_solver_cache()
end


---@class PackedFactory: PackedObject
---@field class "Factory"
---@field name string
---@field simplex_compatibility "current" | "pending" | "legacy"?
---@field adjustable_blocks boolean?
---@field quantity_total boolean?
---@field space_context {kind: "orbit" | "route", name: string}?
---@field blueprint_strings table<integer, string> sparse
---@field notes string
---@field productivity_boni table<string, IntegerEffectValue>
---@field laboratory_speed_bonus IntegerEffectValue?
---@field simplex_flow_constraints table<SolverItemKey, FlowConstraint>?
---@field items PackedFactoryItem[]
---@field top_floor PackedFloor

---@param full boolean
---@return PackedFactory packed_self
function Factory:pack(full)
    local blueprint_strings = {}
    for index = 1, #self.blueprints_inventory do
        local item = self.blueprints_inventory[index]  ---@as LuaItemStack
        if item.valid_for_read then
            blueprint_strings[index] = item.export_stack()
        end
    end

    return {
        class = self.class,
        name = self.name,
        blueprint_strings = blueprint_strings,
        notes = self.notes,
        productivity_boni = lib.flib.shallow_copy(self.productivity_boni),
        laboratory_speed_bonus = self.laboratory_speed_bonus,
        quality_future_mode = self.quality_future_mode or false,
        quantity_total = self.quantity_total or false,
        adjustable_blocks = self.adjustable_blocks == true,
        simplex_compatibility = self:get_simplex_compatibility(),
        space_context = self.space_context and lib.flib.shallow_copy(self.space_context) or nil,
        simplex_flow_constraints = lib.flib.shallow_copy(self.simplex_flow_constraints or {}),
        items = self:_pack(full),
        top_floor = self.top_floor:pack(full)
    }
end

---@param packed_self PackedFactory
---@return Factory factory
local function unpack(packed_self)
    local unpacked_self = init(packed_self.name, packed_self.top_floor.solver)

    unpacked_self.blueprints_inventory = game.create_inventory(MAGIC_NUMBERS.blueprint_limit)
    for index, blueprint in pairs(packed_self.blueprint_strings) do
        unpacked_self.blueprints_inventory[index].import_stack(blueprint)
    end

    unpacked_self.notes = packed_self.notes
    unpacked_self.productivity_boni = packed_self.productivity_boni
    unpacked_self.laboratory_speed_bonus = packed_self.laboratory_speed_bonus
    unpacked_self.quality_future_mode = packed_self.quality_future_mode or false
    unpacked_self.quantity_total = packed_self.quantity_total == true
    unpacked_self.adjustable_blocks = packed_self.adjustable_blocks == true
    local compatibility = packed_self.simplex_compatibility
    unpacked_self.simplex_compatibility = (compatibility == "current" or compatibility == "legacy") and compatibility
        or (unpacked_self.adjustable_blocks and "current" or "pending")
    local context = packed_self.space_context
    if type(context) == "table" and (context.kind == "orbit" or context.kind == "route") and type(context.name) == "string" then
        unpacked_self.space_context = {kind=context.kind, name=context.name}
    end
    unpacked_self.simplex_flow_constraints = lib.flib.shallow_copy(packed_self.simplex_flow_constraints or {})

    unpacked_self.first = Object.unpack(packed_self.items, FactoryItem.unpack, unpacked_self)  ---@as FactoryItem

    unpacked_self.top_floor = Floor.unpack(packed_self.top_floor)
    unpacked_self.top_floor.parent = unpacked_self

    return unpacked_self
end

---@param player LuaPlayer
---@return Factory clone
function Factory:clone(player)
    local clone = unpack(self:pack(false))
    clone:validate(player)
    return clone
end


---@param player LuaPlayer
---@return boolean valid
function Factory:validate(player)
    self.search_index = nil

    local previous_validity = self.valid
    self.valid = true

    self.valid = self:_validate(player) and self.valid
    self.valid = self.top_floor:validate(player) and self.valid
    if self.valid then self:migrate_asteroids(player) end

    -- Remove any invalid boni, no need to mark the factory as invalid
    for recipe_name, _ in pairs(self.productivity_boni) do
        if not PRODUCTIVITY_RECIPES[recipe_name] then
            self.productivity_boni[recipe_name] = nil
        end
    end

    if self.valid then self.last_valid_modset = nil
    -- If this factory became invalid with the current configuration, retain the modset before the current one
    -- The one in storage is still the previous one as it's only updated after migrations
    elseif previous_validity and not self.valid then self.last_valid_modset = storage.installed_mods end

    return self.valid  ---@as boolean
end

---@param player LuaPlayer
---@return boolean success
function Factory:repair(player)
    self:_repair(player)
    self.top_floor:repair(player)

    self.last_valid_modset = nil
    self.valid = true
    return self.valid
end


-- Spatial recipes carry their own provenance and require a platform location.
function Factory:has_spatial_recipes()
    local function scan(floor)
        for line in floor:iterator() do
            if line.class == "Floor" then
                if scan(line) then return true end
            elseif line.recipe.proto.asteroid_stage or line.recipe.proto.propulsion_fill then return true end
        end
        return false
    end
    return scan(self.top_floor)
end

return {init = init, unpack = unpack}
