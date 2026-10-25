local collection = {}

function collection.add_estimate(parent, machine, player, archived)
    local count = machine:get_collection_estimate()
    local tooltip = count and {"fp.collector_estimate_tt", count,
        lib.format.decimal(machine.collector_rate, lib.format.precision(player))}
        or {"fp.collector_estimate_unset"}
    local button = parent.add{type="button", style="tool_button", enabled=not archived,
        caption=count and {"fp.collector_estimate_count", count} or {"fp.collector_estimate_prompt"},
        tooltip=tooltip, tags={mod="fp", on_gui_click="configure_collection", machine_id=machine.id}}
    button.style.height = 28
end

return collection
