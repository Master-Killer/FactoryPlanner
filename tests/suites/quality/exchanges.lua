---@diagnostic disable

return {check=function(context)
    local player=game.players[1]
    local factory=context.classes.Factory.init("quality-exchange","simplex")
    local target=context.classes.FactoryItem.init(prototyper.util.find("items","iron-plate","item"), "product",
        prototyper.util.find("qualities","rare"))
    factory:insert(target)
    factory.quality_future_mode=true
    local encoded=lib.porter.generate_export_string({factory})
    local packed=lib.porter.unpack_export_string(encoded)
    assert(packed.quality_schema==3)
    local imported,error=lib.porter.process_export_string(player,encoded)
    assert(imported and not error)
    assert(imported.factories[1].first.quality_proto.name=="rare"
        and imported.factories[1].quality_future_mode)

    packed.quality_schema=99
    imported,error=lib.porter.process_export_string(player,lib.porter.pack_export_string(packed))
    assert(not imported and error=="quality_schema_unsupported",
        "An unknown quality format must not be imported with a silent conversion")

    packed.quality_schema=nil
    packed.factories[1].quality_future_mode=nil
    packed.factories[1].items[1].quality_proto=nil
    imported,error=lib.porter.process_export_string(player,lib.porter.pack_export_string(packed))
    assert(imported and not error)
    assert(imported.factories[1].first.quality_proto.name=="normal"
        and not imported.factories[1].quality_future_mode)
end}
