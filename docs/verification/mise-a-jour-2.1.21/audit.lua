local helpers = require('helpers')
return {
setup=function()
 local deepcopy=require('util').table.deepcopy
 for _,suffix in ipairs{'ore','p','a','b','c','d'} do
  local item=deepcopy(data.raw.item['iron-plate']); item.name='audit-'..suffix; data:extend{item}
 end
 data:extend{{type='recipe-category',name='audit'}}
 local function recipe(name,inputs,outputs)
  local function list(items)
   local result={}; for key,amount in pairs(items) do result[#result+1]={type='item',name='audit-'..key,amount=amount} end; return result
  end
  data:extend{{type='recipe',name='audit-'..name,categories={'audit'},enabled=true,energy_required=1,ingredients=list(inputs),results=list(outputs),main_product='audit-'..(name=='source' and 'p' or name=='first' and 'c' or 'd')}}
 end
 recipe('source',{ore=1},{p=1,a=10,b=10})
 recipe('first',{a=10},{c=1})
 recipe('second',{a=1,b=1},{d=1})
 recipe('disjoint',{b=1},{d=1})
 local machine=deepcopy(data.raw['assembling-machine']['assembling-machine-2'])
 machine.name='audit-machine'; machine.crafting_categories={'audit'}; machine.crafting_speed=1; machine.energy_usage='100kW'
 machine.energy_source={type='electric',usage_priority='secondary-input',drain='0W'}
 machine.module_slots=0; machine.allowed_effects=nil; machine.effect_receiver=nil; machine.fast_replaceable_group=nil; machine.next_upgrade=nil
 data:extend{machine}
end,
check=function(context)
 local cl=context.classes; local player=game.players[1]
 local function amount(items,name)
  for _,item in pairs(items) do if item.proto.name=='audit-'..name then return item.amount end end; return 0
 end
 local cases={
  {name='coproducts',recipes={'source'}},
  {name='single_consumer',recipes={'source','second'}},
  {name='disjoint_consumers',recipes={'source','first','disjoint'}},
  {name='exhausted_shared',recipes={'source','first','second'}},
  {name='reverse_order',recipes={'source','second','first'}},
  {name='priority_exhausted',recipes={'source','first','second'},priority='a'},
  {name='priority_available',recipes={'source','first','second'},priority='b'},
  {name='ordinary_chain',recipes={'first','source'},target='c'},
  {name='blocked_internal_supply',recipes={'second','source'},target='d',source_zero=true},
 }
 for _,mode in ipairs{'sequential','simplex','gaussian'} do
  for _,case in ipairs(cases) do
   local district=cl.District.init(); local f=cl.Factory.init('audit',mode); district:insert(f)
   local lines={}
   for _,r in ipairs(case.recipes) do
    local line=cl.Line.init(prototyper.util.find('recipes','audit-'..r)); f.top_floor:insert(line)
    line:change_machine_to_proto(player,prototyper.util.find('machines','audit-machine','audit')); lines[r]=line
   end
   if case.priority then lines.second.recipe.priority_item=prototyper.util.find('items','audit-'..case.priority,'item') end
   local new=script.active_mods.factoryplanner=='2.1.21'
   local target=cl.FactoryItem.init(prototyper.util.find('items','audit-'..(case.target or 'p'),'item'),new and 'product' or nil)
   target.definition.amount=1; f:insert(target)
   if case.source_zero then
    local zero=cl.FactoryItem.init(prototyper.util.find('items','audit-p','item'),new and 'product' or nil)
    zero.definition={type='machines',machine_count=0}; f:insert(zero)
   end
   solver.update(player,f)
   log(string.format('AUDIT_ROW %s %s target=%g first=%g second=%g disjoint=%g import_a=%g import_b=%g error=%s',mode,case.name,target.amount,lines.first and lines.first.production_ratio or 0,lines.second and lines.second.production_ratio or 0,lines.disjoint and lines.disjoint.production_ratio or 0,amount(f.top_floor.ingredients,'a'),amount(f.top_floor.ingredients,'b'),tostring(f.top_floor.solver_error)))
  end
 end
end}
