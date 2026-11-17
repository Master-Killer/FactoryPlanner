---@diagnostic disable
local options=require('__factoryplanner-test__.options')
local exchange=require('__factoryplanner-test__.exchange')
local District=require('__factoryplanner__.backend.data.District')
local Line=require('__factoryplanner__.backend.data.Line')
local Tableau=require('__factoryplanner__.backend.calculation.SimplexTableau')
local Engine=require('__factoryplanner__.backend.calculation.simplex_engine')
local original_solve,original_plan=Tableau.solve,Engine.solve_plan
local label
local project_surplus=false
local structures=require("__factoryplanner__.backend.calculation.structures")
function Tableau:solve(...)
    if label then
        helpers.write_file('quality/'..label..'-model.json',helpers.table_to_json{
            matrix=self.matrix,objective=self.objective,solution=self.solution,rows=self.rows,cols=self.cols},false)
    end
    local omitted={}
    if project_surplus then
        local remove_rows,remove_cols={},{}
        for key,row in pairs(self.rows) do
            local item=key:match('^item;(.*)$')
            local export=item and self.cols['item;'..item..';export']
            if export and self.objective[export]==0 then
                local safe=true
                for name,col in pairs(self.cols) do
                    local value=self.matrix[col][row]
                    if col~=export and value~=0 and (not name:match('^line;') or value<0) then safe=false end
                end
                if safe then
                    local lines={}
                    for name,col in pairs(self.cols) do
                        local id=tonumber(name:match('^line;(%d+)$'))
                        if id and self.matrix[col][row]>0 then lines[id]=self.matrix[col][row] end
                    end
                    omitted[item]=lines;remove_rows[row]=true;remove_cols[export]=true
                end
            end
        end
        local rows,cols,matrix,objective,solution={},{},{},{},{}
        local row_map={};local n=0
        for row=1,#self.solution do if not remove_rows[row] then n=n+1;row_map[row]=n;solution[n]=self.solution[row] end end
        for key,row in pairs(self.rows) do if row_map[row] then rows[key]=row_map[row] end end
        local col_map={};n=0
        for col=1,#self.matrix do
            if not remove_cols[col] then
                n=n+1;col_map[col]=n;matrix[n]={};objective[n]=self.objective[col]
                for row,new in pairs(row_map) do matrix[n][new]=self.matrix[col][row] end
            end
        end
        for key,col in pairs(self.cols) do if col_map[col] then cols[key]=col_map[col] end end
        self.rows,self.cols,self.matrix,self.objective,self.solution=rows,cols,matrix,objective,solution
    end
    local result=original_solve(self,...)
    if result.status=='solved' then
        for item,lines in pairs(omitted) do
            local amount=0
            for id,rate in pairs(lines) do amount=amount+rate*(result.line_result_map[id] and result.line_result_map[id].machine_amount or 0) end
            structures.map.add(result.products,structures.unpack_item(item,amount))
        end
    end
    if label then
        helpers.write_file('quality/'..label..'-result.json',helpers.table_to_json{
            status=result.status,products=result.products,ingredients=result.ingredients,line_result_map=result.line_result_map},false)
    end
    return result
end
function Engine.solve_plan(...)
    local results=original_plan(...)
    if label then
        local floors={}
        for id,result in pairs(results) do floors[tostring(id)]={products=result.products,ingredients=result.ingredients} end
        helpers.write_file('quality/'..label..'-floors.json',helpers.table_to_json(floors),false)
    end
    return results
end
local function scan(floor,callback)
    for line in floor:iterator() do
        if line.class=='Floor' then scan(line,callback) else callback(line) end
    end
end
local function setup(player)
    player.force.research_all_technologies()
    if options.max_quality=='rare' then
        player.force.technologies['epic-quality'].researched=false
        player.force.technologies['legendary-quality'].researched=false
        assert(not player.force.is_quality_unlocked('epic'))
        assert(not player.force.is_quality_unlocked('legendary'))
        assert(player.force.is_quality_unlocked('rare'))
    end
end
local function fresh(player)
    local imported,err=lib.porter.process_export_string(player,exchange);assert(imported,err)
    local f=imported.factories[1];assert(f.valid)
    local d=District.init();lib.globals.player_table(player).realm:insert(d);d:insert(f)
    lib.context.set(player,f)
    return f
end
local function remove_quality(f)
    scan(f.top_floor,function(line)
        if line.recipe.proto.quality_kind=='mining' then
            local removed={}
            for module in line.machine.module_set:iterator() do
                if module.proto.name:match('^quality%-module') then removed[#removed+1]=module end
            end
            for _,module in ipairs(removed) do line.machine.module_set:remove(module) end
            line.machine:summarize_effects()
        end
    end)
end
local function add_plates(player,f,all)
    local names=all and {'uncommon','rare','epic','legendary'} or {'uncommon','rare'}
    for _,name in ipairs(names) do
        local line=Line.init(prototyper.util.find('recipes','iron-plate'));f.top_floor:insert(line)
        line.recipe.quality_proto=prototyper.util.find('qualities',name)
        line:change_machine_to_proto(player,prototyper.util.find('machines','electric-furnace','smelting'))
    end
end
local function solve(player,f,variant,sample)
    label=sample==1 and variant or nil
    solver.update(player,f)
    label=nil
    local ores={};local mines={}
    scan(f.top_floor,function(line)
        if line.recipe.proto.quality_kind=='mining' then
            mines[#mines+1]={id=line.id,name=line.recipe.proto.name,machines=line.machine.amount}
        end
    end)
    for _,item in pairs(f.top_floor.products) do
        if item.proto.name=='iron-ore' then ores[item.quality_proto and item.quality_proto.name or 'normal']=item.amount end
    end
    local result={variant=variant,sample=sample,status=f.top_floor.solver_error or 'solved',target=f.first.amount,
        expected=f.first:get_defined_amount(),ores=ores,mines=mines,common=f.adjustable_blocks,future=f.quality_future_mode,unlocked={rare=player.force.is_quality_unlocked('rare'),epic=player.force.is_quality_unlocked('epic'),legendary=player.force.is_quality_unlocked('legendary')},version=script.active_mods.factoryplanner}
    log('FP_QUALITY_REPRO '..helpers.table_to_json(result))
    return result
end
return function()
    if options.graphics then
        script.on_nth_tick(20,function()
            script.on_nth_tick(20,nil)
            local player=game.players[1];setup(player)
            local f=fresh(player);project_surplus=options.variant=="project-surplus"
            solve(player,f,options.variant,1)
            main_dialog.rebuild(player,false);lib.gui.run_refresh(player,"all")
            local frame=lib.globals.main_elements(player).main_frame;frame.visible=true;frame.location={24,24}
            script.on_nth_tick(24,function()
                script.on_nth_tick(24,nil)
                game.take_screenshot{player=player,show_gui=true,force_render=true,resolution={player.display_resolution.width,player.display_resolution.height},path="quality/"..options.variant..".png"}
            end)
            log("FP_QUALITY_REPRO_PASS")
        end)
        return
    end
    local player=game.players[1];setup(player)
    local variants={'baseline','without-quality','plates-two','plates-all','explicit-ore-output','project-surplus','legacy'}
    if options.max_quality=='rare' then variants={'baseline','without-quality','plates-two','explicit-ore-output','project-surplus','legacy'} end
    for _,variant in ipairs(variants) do
        for sample=1,3 do
            local f=fresh(player)
            if variant=='without-quality' then remove_quality(f)
            elseif variant=='plates-two' then add_plates(player,f,false)
            elseif variant=='plates-all' then add_plates(player,f,true)
            elseif variant=='explicit-ore-output' then
                for _,q in ipairs(options.max_quality=='rare' and {'uncommon','rare'} or {'uncommon','rare','epic','legendary'}) do f:set_flow_constraint('item@'..#q..':'..q..'/iron-ore','output') end
            elseif variant=='legacy' then f:set_adjustable_blocks(false);f.simplex_compatibility='legacy' end
            project_surplus=variant=="project-surplus"
            solve(player,f,variant,sample)
            project_surplus=false
        end
    end
    -- Build a witness from the same factory with only its mining modules removed.
    local f=fresh(player)
    local original=solve(player,f,'witness-original',1)
    project_surplus=true
    solve(player,f,'witness-projected',1)
    project_surplus=false
    remove_quality(f)
    local plain=solve(player,f,'witness-plain',1)
    project_surplus=true
    solve(player,f,'witness-plain-projected',1)
    project_surplus=false
    helpers.write_file('quality/witness-meta.json',helpers.table_to_json{original=original,plain=plain},false)
    log('FP_QUALITY_REPRO_PASS')
end
