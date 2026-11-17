local Recipe = require("backend.data.Recipe")
local technology = {}

function technology.name(proto)
    return proto.technology_name or proto.name:match("^custom%-technology%-(.+)$")
end

-- Missing technology outputs and historical research references need an explicit choice.
function technology.pending(factory)
    local references = {}
    for item in factory:iterator() do
        if item.proto.name:find("^custom%-research")
                or (item.proto.simplified and technology.name(item.proto)) then
            references[#references + 1] = {item_id=item.id, product_name=item.proto.name}
        end
    end
    local function visit(floor)
        for line in floor:iterator() do
            if line.class == "Floor" then visit(line)
            elseif line.recipe.proto.name:find("^impostor%-research%-") then
                references[#references + 1] = {line_id=line.id,
                    product_name=line.recipe.proto.research_product}
            elseif line.recipe.proto.simplified and line.recipe.proto.name:find("^impostor%-technology%-") then
                references[#references + 1] = {line_id=line.id}
            end
        end
    end
    visit(factory.top_floor)
    return references
end

function technology.convert(player, factory, reference, item_proto)
    local recipe_proto = prototyper.util.find("recipes", "impostor-technology-" .. item_proto.technology_name)
    assert(recipe_proto, "Technology needs a compatible laboratory")
    local function visit(floor)
        for line in floor:iterator() do
            if line.class == "Floor" then visit(line)
            elseif line.id == reference.line_id or (reference.product_name
                    and (line.recipe.proto.research_product == reference.product_name
                        or (line.recipe.proto.products and line.recipe.proto.products[1]
                            and line.recipe.proto.products[1].name == reference.product_name))) then
                local quality = line.recipe.quality_proto
                local packs = line.recipe.research_packs
                line.recipe = Recipe.init(line, recipe_proto, quality)
                line.recipe.research_packs = packs
                local machine = prototyper.util.find("machines", line.machine.proto.name, recipe_proto.combined_category)
                if machine then line:change_machine_to_proto(player, machine)
                else
                    line:change_machine_to_default(player)
                    lib.cursor.create_flying_text(player, {"fp.technology_equipment_changed"})
                end
                line:validate(player)
                if line.valid then line:summarize_effects() end
            end
        end
    end
    if reference.item_id then
        local item = OBJECT_INDEX[reference.item_id]
        item.proto = item_proto
        item.quality_proto = nil
    end
    visit(factory.top_floor)
    factory.simplex_flow_constraints = factory.simplex_flow_constraints or {}
    if reference.product_name then
        local old_key = "entity/" .. reference.product_name
        local new_key = "entity/" .. item_proto.name
        if factory.simplex_flow_constraints[old_key] then
            factory.simplex_flow_constraints[new_key] = factory.simplex_flow_constraints[old_key]
            factory.simplex_flow_constraints[old_key] = nil
        end
        local function update_free(floor)
            for key, proto in pairs(floor.gaussian_free_items or {}) do
                if proto.name == reference.product_name then
                    floor.gaussian_free_items[key] = item_proto
                end
            end
            for line in floor:iterator() do if line.class == "Floor" then update_free(line) end end
        end
        update_free(factory.top_floor)
    end
    factory:clear_solver_cache()
    factory:validate(player)
end

function technology.details(player, name, parent)
    parent.clear()
    local proto = name and prototypes.technology[name]
    if not proto then return end
    local force = player.force
    local tech = force.technologies[name]
    local label = parent.add{type="label", caption=proto.localised_name, style="bold_label"}
    label.style.single_line = false
    label.style.maximal_width = 390
    local packs = parent.add{type="table", column_count=8}
    for _, ingredient in ipairs(proto.research_unit_ingredients) do
        packs.add{type="sprite-button", sprite="item/" .. ingredient.name, number=ingredient.amount,
            style="slot_button", elem_tooltip={type="item", name=ingredient.name}}
    end
    parent.add{type="label", caption={"fp.technology_time", proto.research_unit_energy / 60}}
    if tech then
        parent.add{type="label", caption={"fp.technology_count", tech.research_unit_count, tech.level}}
        if tech.research_unit_count_formula then
            parent.add{type="label", caption={"fp.technology_formula", tech.research_unit_count_formula}}
        end
        local state = "available"
        if force.current_research and force.current_research.name == name then state = "ongoing"
        elseif tech.researched then state = "researched"
        elseif not tech.enabled then state = "disabled"
        else
            for _, prerequisite in pairs(tech.prerequisites) do
                if not prerequisite.researched then state = "prerequisites"; break end
            end
        end
        parent.add{type="label", caption={"fp.technology_state_" .. state}}
    end
    local recipe = prototyper.util.find("recipes", "impostor-technology-" .. name)
    local issue = proto.research_trigger and "technology_trigger" or not recipe and "technology_no_lab"
    if issue then
        local warning = parent.add{type="label", caption={"fp." .. issue}}
        warning.style.single_line = false
    end
    parent.add{type="button", caption={"fp.technology_view"},
        tags={mod="fp", on_gui_click="picker_view_technology", technology_name=name}}
end

return technology
