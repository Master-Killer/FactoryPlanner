local fixtures = require("fixtures")
local gui = require("helpers").gui
local production_order = script and require("__factoryplanner__.ui.main.production_order")

local cases = {}

cases.table = {check=function(context)
    local player, classes = context.player, context.classes
    local factory = fixtures.factory(context, "Production order", "simplex")
    local top = factory.top_floor
    local function add(floor, name)
        local line = fixtures.line(context, floor, name)
        assert(line:change_machine_to_default(player))
        return line
    end
    local plate = add(top, "iron-plate")
    local inactive = add(top, "copper-plate")
    local block = classes.Floor.init(2, "simplex")
    top:insert(block)
    local gear = add(block, "iron-gear-wheel")
    local sibling = classes.Floor.init(2, "simplex")
    top:insert(sibling)
    local brick = add(sibling, "stone-brick")
    fixtures.target(context, factory, "iron-gear-wheel", "product", {type="amount", amount=10})
    fixtures.target(context, factory, "stone-brick", "product", {type="amount", amount=10})
    solver.update(player, factory)
    assert(plate.production_ratio > 0 and gear.production_ratio > 0 and inactive.production_ratio == 0)
    local top_cache = assert(top.solver_result_cache)
    local block_cache = assert(block.solver_result_cache)
    local sibling_cache = assert(sibling.solver_result_cache)
    lib.globals.preferences(player).fold_out_subfloors = true
    main_dialog.rebuild(player, true)
    local elements = lib.globals.main_elements(player)
    local order_button = elements.production_box.order_button

    local function expect_order(...)
        local actual = {}
        local function collect(element)
            if element.get_tag("on_gui_click") == "act_on_line_recipe" then
                actual[#actual+1] = element.get_tag("line_id")
            end
            for _, child in ipairs(element.children) do collect(child) end
        end
        collect(elements.production_box.production_scroll_pane)
        local expected = {...}
        assert(#actual == #expected)
        for i, recipe in ipairs(expected) do assert(actual[i] == recipe.id, "Unexpected recipe at position " .. i) end
    end

    assert(order_button.visible and order_button.enabled and not order_button.toggled)
    expect_order(plate, inactive, block, gear, sibling, brick)
    gui.click(player, order_button)
    assert(order_button.toggled)
    expect_order(block, gear, inactive, plate, sibling, brick)
    assert(top.first == plate and plate.next == inactive and inactive.next == block and block.first == gear)
    assert(top.solver_result_cache == top_cache and block.solver_result_cache == block_cache
        and sibling.solver_result_cache == sibling_cache)

    local pick_up = gui.require(elements.main_frame, {on_gui_click="pick_up_line", line_id=plate.id})
    gui.click(player, pick_up)
    assert(not order_button.toggled and not order_button.enabled)
    expect_order(plate, inactive, block, gear, sibling, brick)
    gui.click(player, gui.require(elements.main_frame, {on_gui_click="pick_up_line", line_id=plate.id}))
    assert(order_button.toggled and order_button.enabled)
    expect_order(block, gear, inactive, plate, sibling, brick)

    local ingredient = gui.require(elements.main_frame, {on_gui_click="act_on_line_item",
        line_id=gear.id, item_category="ingredient", item_index=1})
    gui.click(player, ingredient, {control=true})
    if not gear.next then
        local recipe_id = prototyper.util.find("recipes", "iron-plate").id
        local modal = lib.globals.modal_elements(player).modal_frame
        local choice = gui.require(modal, {on_gui_click="pick_recipe", recipe_proto_id=recipe_id})
        gui.click(player, choice)
    end
    assert(gear.next and gear.next.recipe.proto.name == "iron-plate")
    assert(not order_button.toggled)
    expect_order(plate, inactive, block, gear, gear.next, sibling, brick)
    assert(sibling.solver_result_cache == sibling_cache)

    gui.click(player, order_button)
    gui.click(player, elements.production_box.fold_out_subfloors_button)
    assert(order_button.toggled)
    local collapsed = gui.require(elements.main_frame, {on_gui_click="act_on_line_recipe", line_id=block.id})
    assert(collapsed.valid)
    assert(not gui.find(elements.main_frame, {on_gui_click="act_on_line_recipe", line_id=gear.id}))
end}

cases.cycles = {check=function()
    local function line(product, ingredient, status)
        local function items(item)
            return item and {{proto={type="item", name=item}, amount=1}} or {}
        end
        return {class="Line", products=items(product), ingredients=items(ingredient), machine={},
            recipe={get_name_with_temperature=function(_, proto) return proto.name end},
            get_status=function() return status end}
    end
    local first = line("steel", "chest")
    local second = line("chest", "steel")
    local idle = line("steel", nil, "no_demand")
    local consumer = line("furnace", "steel")
    local rows = {first, idle, second, consumer}
    local floor = {level=1, first=first, is_suspended=function() return false end}
    local factory = {top_floor=floor}
    floor.get_factory = function() return factory end
    floor.iterator = function()
        local index = 0
        return function()
            index = index + 1
            return rows[index]
        end
    end
    local sorted = production_order.by_dependencies(floor, {})
    assert(sorted[1] == consumer and sorted[2] == idle and sorted[3] == first and sorted[4] == second)
    assert(floor.first == first)
    floor.solver_error = "no_solution"
    sorted = production_order.by_dependencies(floor, {})
    for i, row in ipairs(rows) do assert(sorted[i] == row) end
end}

return cases
