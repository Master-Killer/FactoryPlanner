local export=require('suite.export')
return {check=function(context)
 local player=game.players[1]
 for index=1,3 do
  local imported,err=lib.porter.process_export_string(player,export); assert(imported,err)
  local factory=imported.factories[1]; assert(factory.valid,'invalid factory')
  local district=context.classes.District.init(); district:insert(factory)
  solver.update(player,factory)
  local imports={}
  for _,item in pairs(factory.top_floor.ingredients) do imports[#imports+1]=item.proto.type..'/'..item.proto.name..'='..string.format('%.12g',item.amount) end
  table.sort(imports); log('AUDIT_IMPORTS '..index..' '..table.concat(imports,'; '))
  log(string.format('AUDIT_REAL %d status=%s target=%g',index,tostring(factory.top_floor.solver_error),factory.first.amount))
 end
end}
