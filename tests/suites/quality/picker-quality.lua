---@diagnostic disable

local options=script and require("options") or {}
return {check=function(context)
    local c,player=context.classes,game.players[1]
    local district=c.District.init();lib.globals.player_table(player).realm:insert(district)
    local factory=c.Factory.init("quality-product-picker","simplex")
    district:insert(factory);lib.context.set(player,factory)
    local normal=prototyper.util.find("qualities","normal")
    local plate=prototyper.util.find("items","iron-plate","item")
    local target=c.FactoryItem.init(plate, "product",normal);target.definition.amount=1;factory:insert(target)
    main_dialog.rebuild(player,false)
    local player_table=lib.globals.player_table(player)
    local previous=player_table.translation_tables
    local translations=table.deepcopy(previous or {item={},fluid={},entity={}})
    translations.quality={normal="Normale",uncommon="Peu commun",rare="Rare",epic="Épique",legendary="Légendaire"}
    translations.item["cargo-wagon"]="Wagon de marchandises"
    translations.item["iron-plate"]="Plaque de fer"
    player_table.translation_tables=translations
    lib.gui.open_dialog(player,{dialog="picker",modal_data={item_category="product"}})
    local elements=lib.globals.modal_elements(player)
    assert(elements.quality_selector.parent.parent==elements.auxiliary_flow,
        "Quality controls must be below the item grid, outside the amount pane")
    assert(elements.auxiliary_flow.children[1]==elements.picker_content_frame)
    local function search(text)
        elements.search_textfield.text=text;modal_dialog.run_search(player)
    end
    local function button(name)
        local proto=prototyper.util.find("items",name,"item")
        for _,group in pairs(elements.groups) do
            for _,row in pairs(group.subgroup_tables) do
                for _,b in pairs(row) do
                    if b.tags.item_id==proto.id and b.tags.category_id==proto.category_id then return b end
                end
            end
        end
    end
    local function click(element)
        lib.globals.ui_state(player).last_action=nil
        script.get_event_handler(defines.events.on_gui_click){name=defines.events.on_gui_click,tick=game.tick,
            player_index=player.index,element=element,button=defines.mouse_button_type.left,
            control=false,alt=false,shift=false}
    end
    search("WAGON RARE")
    assert(elements.quality_selector.elem_value=="rare" and elements.quality_buttons.rare.toggled)
    assert(button("cargo-wagon").visible and button("cargo-wagon").quality.name=="rare")
    assert(not button("iron-plate").visible,"Item and quality terms must both match")
    search("wagon peu commun")
    assert(elements.quality_selector.elem_value=="uncommon" and button("cargo-wagon").visible,
        "Translated multiword qualities must select their exact quality")
    search("cargo-wagon epic")
    assert(elements.quality_selector.elem_value=="epic" and button("cargo-wagon").visible,
        "Prototype item and quality names must also work")
    search("RARE")
    assert(button("iron-plate").visible and button("iron-plate").tags.enabled)
    click(button("iron-plate"))
    elements.item_amount_textfield.text="1"
    click(elements.quality_buttons.normal)
    assert(elements.quality_conflict and not elements.dialog_submit_button.enabled,
        "Footer choices must preserve duplicate-quality protection")
    search("")
    click(button("copper-plate"))
    assert(elements.dialog_submit_button.enabled, "A different product must clear the previous duplicate warning")
    click(elements.quality_buttons.rare)
    click(button("iron-plate"))
    assert(not elements.quality_conflict and elements.dialog_submit_button.enabled)
    search("water rare")
    for _,group in pairs(elements.groups) do
        for _,row in pairs(group.subgroup_tables) do
            for item,b in pairs(row) do
                if item.type=="fluid" then assert(not b.visible,"Quality queries must exclude fluids") end
            end
        end
    end
    search("no-such-item rare")
    assert(elements.warning_label.visible and elements.quality_selector.parent.visible,
        "An empty search result must not hide the quality controls")
    search("")
    lib.gui.close_dialog(player,"submit")
    assert(factory:find{proto=plate,quality_proto=prototyper.util.find("qualities","rare")},
        "Submitting must preserve the exact quality chosen below the grid")
    lib.gui.open_dialog(player,{dialog="picker",modal_data={item_category="product",create_factory=true}})
    elements=lib.globals.modal_elements(player)
    click(button("iron-plate"))
    elements.item_amount_textfield.text="1"
    click(elements.quality_buttons.rare)
    assert(elements.dialog_submit_button.enabled, "A new factory must accept a quality already used in the current factory")
    lib.gui.close_dialog(player,"submit")
    local new_factory=lib.context.get(player,"Factory")
    assert(new_factory~=factory and new_factory:find{proto=plate,quality_proto=prototyper.util.find("qualities","rare")})
    lib.context.set(player,factory)
    lib.gui.open_dialog(player,{dialog="picker",modal_data={item_category="product"}})
    elements=lib.globals.modal_elements(player)
    if options.screenshots then
        local root=lib.globals.main_elements(player).main_frame
        root.visible=true;root.location={24,24}
        local resolution={player.display_resolution.width,player.display_resolution.height}
        script.on_nth_tick(602,function()
            script.on_nth_tick(602,nil)
            game.take_screenshot{player=player,show_gui=true,force_render=true,resolution=resolution,
                path="quality-ui/product-quality-footer.png"}
        end)
        script.on_nth_tick(604,function()script.on_nth_tick(604,nil);search("wagon rare") end)
        script.on_nth_tick(606,function()
            script.on_nth_tick(606,nil)
            game.take_screenshot{player=player,show_gui=true,force_render=true,resolution=resolution,
                path="quality-ui/product-quality-search.png"}
        end)
        script.on_nth_tick(608,function()
            script.on_nth_tick(608,nil);lib.gui.close_dialog(player,"cancel");player_table.translation_tables=previous
        end)
    else
        lib.gui.close_dialog(player,"cancel");player_table.translation_tables=previous
    end
end}
