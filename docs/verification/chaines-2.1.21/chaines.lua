local exports=require('suite.exports')
local options=require('options')
local structures=require('__factoryplanner__.backend.calculation.structures')
return {check=function(context)
 local player=game.players[1]
 player.force.research_all_technologies()
 if options.profile=='rare' then
  player.force.technologies['epic-quality'].researched=false
  player.force.technologies['legendary-quality'].researched=false
  player.force.mining_drill_productivity_bonus=0
  player.force.laboratory_productivity_bonus=0
 end
 for _,entry in ipairs(exports) do
  for repetition=1,3 do
   local snapshot={label=entry.label,repetition=repetition,profile=options.profile,variant=options.variant}
   local ok,err=xpcall(function()
    local imported,reason=lib.porter.process_export_string(player,entry.export)
    assert(imported,reason)
    local factory=imported.factories[1]
    local district=context.classes.District.init()
    if entry.label=='ancien-vulcain' then district.location_proto=prototyper.util.find('locations','vulcanus') end
    if string.find(entry.label,'electromagnetique',1,true) then district.location_proto=prototyper.util.find('locations','fulgora') end
    snapshot.location=district.location_proto.name
    lib.globals.player_table(player).realm:insert(district);district:insert(factory)
    lib.context.set(player,factory)
    snapshot.valid=factory.valid;snapshot.solver=factory.top_floor.solver;snapshot.uses_quality=solver.uses_quality(factory)
    snapshot.invalid={}
    local function inspect(floor)
     for line in floor:iterator() do
      if line.class=='Floor' then inspect(line)
      elseif not line.valid then snapshot.invalid[#snapshot.invalid+1]=line.recipe.proto.name end
     end
    end
    inspect(factory.top_floor)
    if not factory.valid then snapshot.status='invalid'; return end
    if entry.adjust=='simplex' then factory.top_floor.solver='simplex' end
    if entry.adjust=='closed' then
     for _,name in ipairs{'electronic-circuit-recycling','plastic-bar-recycling'} do
      local line=context.classes.Line.init(prototyper.util.find('recipes',name));factory.top_floor:insert(line)
      line:change_machine_to_proto(player,prototyper.util.find('machines','recycler','recycling'))
     end
     for _,name in ipairs{'processing-unit','advanced-circuit','low-density-structure'} do factory:set_flow_constraint('item/'..name,'balance') end
    end
    if entry.adjust=='local_accumulator' then factory:set_flow_constraint('item/accumulator','balance') end
    snapshot.solver=factory.top_floor.solver
    solver.update(player,factory)
    snapshot.status=factory.top_floor.solver_error or 'solved'
    snapshot.targets={};snapshot.inputs={};snapshot.surplus={};snapshot.lines={};snapshot.floor_errors={};snapshot.blockers={}
    for target in factory:iterator() do snapshot.targets[structures.pack_item(target)]={actual=target.amount,wanted=target:get_defined_amount()} end
    for _,item in pairs(factory.top_floor.ingredients) do snapshot.inputs[structures.pack_item(item)]=item.amount end
    for _,item in pairs(factory.top_floor.byproducts) do snapshot.surplus[structures.pack_item(item)]=item.amount end
    local function walk(floor,path)
     if floor.solver_error then snapshot.floor_errors[path]=floor.solver_error end
     local index=0
     for line in floor:iterator() do
      index=index+1
      if line.class=='Floor' then walk(line,path..'/'..index)
      else
       local key=path..'/'..index..' '..line.recipe.proto.name..' '..line.recipe.quality_proto.name
       snapshot.lines[key]={machines=line.machine.amount,crafts=line.production_ratio}
       snapshot.blockers[key]=line:get_blocker()
      end
     end
    end
    walk(factory.top_floor,'root')
    snapshot.dependent_lines={}
    local dependence=factory.top_floor.linear_dependence_data
    if dependence then
     snapshot.num_needed_free_items=dependence.num_needed_free_items
     for id,_ in pairs(dependence.linearly_dependent_lines or {}) do snapshot.dependent_lines[#snapshot.dependent_lines+1]=OBJECT_INDEX[id].recipe.proto.name end
     table.sort(snapshot.dependent_lines)
    end
    snapshot.free_items={}
    for _,item in pairs(factory.top_floor.gaussian_free_items) do snapshot.free_items[#snapshot.free_items+1]=item.name end
   end,debug.traceback)
   if not ok then snapshot.error=err end
   log('CHAIN_SNAPSHOT '..helpers.table_to_json(snapshot))
  end
 end
end}
