-- Shared editor/runtime data contract. Imported JSON is never executed as Lua.
local Canon=require('src.import.canonical_json')
local Layout=require('src.core.game3.layout_native')
local Permissions=require('src.core.CollPermissions')
local P={schema='kanto.map-patch',version=1,encoding='game3-native-coll-v1'}
function P.clone(v)
 if type(v)~='table'then return v end
 local out={};for k,x in pairs(v)do out[k]=P.clone(x)end;return out
end
function P.same(a,b)return Canon.encode(a)==Canon.encode(b)end
function P.hash(v)
 return love.data.encode('string','hex',love.data.hash('sha256',type(v)=='string' and v or Canon.encode(v)))
end
function P.decode(text)
 assert(type(text)=='string' and #text<=4*1024*1024,'Patch exceeds 4 MB')
 -- Data-only JSON. Reject duplicate keys, trailing data, null, malformed
 -- numbers and lone surrogates; no executable loader or network module.
 local i=1;local value
 local escapes={['"']='"',['\\']='\\',['/']='/',b='\b',f='\f',n='\n',r='\r',t='\t'}
 local function ws()local _,last=text:find('^[ \t\r\n]*',i);i=(last or i-1)+1 end
 local function codepoint(cp)
  if cp<128 then return string.char(cp)
  elseif cp<2048 then return string.char(192+math.floor(cp/64),128+cp%64)
  elseif cp<65536 then return string.char(224+math.floor(cp/4096),128+math.floor(cp/64)%64,128+cp%64)
  else return string.char(240+math.floor(cp/262144),128+math.floor(cp/4096)%64,128+math.floor(cp/64)%64,128+cp%64)end
 end
 local function hex()
  local digits=text:sub(i,i+3);assert(digits:match('^%x%x%x%x$'),'Invalid Unicode escape')
  i=i+4;return tonumber(digits,16)
 end
 local function str()
  local out={};i=i+1
  while i<=#text do
   local c=text:sub(i,i);i=i+1
   if c=='"'then return table.concat(out)
   elseif c=='\\'then
    local e=text:sub(i,i);i=i+1
    if e=='u'then
     local cp=hex()
     if cp>=0xd800 and cp<=0xdbff then
      assert(text:sub(i,i+1)=='\\u','Missing low Unicode surrogate');i=i+2
      local low=hex();assert(low>=0xdc00 and low<=0xdfff,'Invalid low Unicode surrogate')
      cp=0x10000+(cp-0xd800)*1024+low-0xdc00
     else assert(cp<0xdc00 or cp>0xdfff,'Lone low Unicode surrogate')end
     out[#out+1]=codepoint(cp)
    else out[#out+1]=assert(escapes[e],'Invalid JSON escape')end
   else assert(c:byte()>=32,'Control character in string');out[#out+1]=c end
  end
  error('Unterminated JSON string')
 end
 value=function(depth)
  assert(depth<32,'JSON too deeply nested');ws();local c=text:sub(i,i)
  if c=='"'then return str()
  elseif c=='{'or c=='['then
   local object=c=='{';local close=object and '}' or ']';local keys,out={},{};i=i+1;ws()
   if text:sub(i,i)==close then i=i+1;return out end
   while true do
    ws();local key=#out+1
    if object then
     assert(text:sub(i,i)=='"','Expected JSON key');key=str()
     assert(not keys[key],'Duplicate JSON key: '..key);keys[key]=true;ws()
     assert(text:sub(i,i)==':','Expected colon');i=i+1
    end
    out[key]=value(depth+1);ws();c=text:sub(i,i);i=i+1
    if c==close then break end;assert(c==',','Expected comma or closing bracket')
   end
   return out
  elseif text:sub(i,i+3)=='true'then i=i+4;return true
  elseif text:sub(i,i+4)=='false'then i=i+5;return false
  else
   local start=i;if c=='-'then i=i+1 end
   local digit=text:sub(i,i)
   assert(digit:match('%d'),'Invalid JSON value (null is not supported)')
   if digit=='0'then i=i+1
   else repeat i=i+1 until not text:sub(i,i):match('%d')end
   if text:sub(i,i)=='.'then
    i=i+1;assert(text:sub(i,i):match('%d'),'Invalid JSON fraction')
    repeat i=i+1 until not text:sub(i,i):match('%d')
   end
   if text:sub(i,i):match('[eE]')then
    i=i+1;if text:sub(i,i):match('[+-]')then i=i+1 end
    assert(text:sub(i,i):match('%d'),'Invalid JSON exponent')
    repeat i=i+1 until not text:sub(i,i):match('%d')
   end
   local number=assert(tonumber(text:sub(start,i-1)),'Invalid JSON number')
   assert(number>-math.huge and number<math.huge,'Number overflow');return number
  end
 end
 local result=value(0);ws();assert(i>#text,'Trailing data after JSON');return result
end
local function integer(n,low,high)return type(n)=='number' and n==math.floor(n)and n>=low and n<=high end
local function keys(t,allowed)
 assert(type(t)=='table','Expected an object')
 for k in pairs(t)do assert(allowed[k],'Unknown field: '..tostring(k))end
end
local function array(a,max)
 assert(type(a)=='table' and #a<=max,'Invalid array size')
 for k in pairs(a)do assert(integer(k,1,#a),'Expected a dense array')end
end
function P.snapshot(def,context)
 local l=def.midLayout;local cells={}
 for y=0,l.trueHeight-1 do for x=0,l.trueWidth-1 do cells[#cells+1]=P.clone(l:cellAt(x,y))end end
 local geometry={width=l.trueWidth,height=l.trueHeight,stride=l.width,storage_height=l.height,
  border_width=l.borderWidth,border_height=l.borderHeight,border=P.clone(l.borderMids)}
 local baseline={geometry=geometry,layout_hash=P.hash({geometry=geometry,cells=cells}),
  tileset_hash=context.tileset_hash,events_hash=P.hash({events=context.events,warps=def.warps,connections=def.connections}),
  builder_hash=context.builder_hash}
 return {map_id=context.id,pair=l.pair,baseline=baseline,cells=cells}
end
function P.neighborFingerprint(def,events)
 local snapshot=P.snapshot(def,{id=def.id,events=events})
 return {geometry=snapshot.baseline.geometry,layout_hash=snapshot.baseline.layout_hash,events_hash=snapshot.baseline.events_hash}
end
local opposite={north='south',south='north',east='west',west='east'}
function P.edgePoint(dir,along,depth,width,height)
 if dir=='north' then return along,depth end
 if dir=='south' then return along,height-1-depth end
 if dir=='west' then return depth,along end
 assert(dir=='east','Unknown map connection direction')
 return width-1-depth,along
end
local function hasReturn(def,dir,id,offset)
 for _,back in ipairs(def.connections or {})do
  if back.dir==opposite[dir] and back.map==id and back.offset==-offset then return true end
 end
end
local function edgeCell(def,dir,along,depth)
 local l=def.midLayout
 local x,y=P.edgePoint(dir,along,depth,l.trueWidth,l.trueHeight)
 if x>=0 and y>=0 and x<l.trueWidth and y<l.trueHeight then return l:cellAt(x,y) end
end
-- Use the imported collision and elevation at each native crossing. This also
-- preserves Surf lanes and raised bridges, which use different permissions.
function P.readSeam(def,conn,neighbor)
 assert(hasReturn(neighbor,conn.dir,def.id,conn.offset),'Missing reciprocal connection to '..conn.map)
 local seam={dir=conn.dir,map=conn.map,offset=conn.offset,lanes={}}
 local span=(conn.dir=='north' or conn.dir=='south') and def.width or def.height
 for along=0,span-1 do
  local localCell=edgeCell(def,conn.dir,along,0)
  local far=edgeCell(neighbor,opposite[conn.dir],along-conn.offset,0)
  if far and not Permissions.isWall(localCell.coll) and not Permissions.isWall(far.coll)
    and not Permissions.isLedge(localCell.coll) and not Permissions.isLedge(far.coll)
    and Permissions.of(localCell.coll)==Permissions.of(far.coll) then
   seam.lanes[#seam.lanes+1]={along=along,far={coll=far.coll,elev=far.elev},
    cells={localCell,edgeCell(def,conn.dir,along,1)}}
  end
 end
 assert(#seam.lanes>0,'No native crossings to '..conn.map)
 return seam
end
function P.compatibleGate(cell,original)
 return cell and cell.coll==original.coll and cell.elev==original.elev
end
function P.connectionGates(context,width,height)
 local out={}
 for _,seam in ipairs(context.seams or {})do
  for _,lane in ipairs(seam.lanes)do for depth=0,1 do
   local x,y=P.edgePoint(seam.dir,lane.along or lane.x,depth,width,height)
   local ox,oy=P.edgePoint(seam.dir,lane.along or lane.x,depth,context.edgeWidth or width,context.edgeHeight or height)
   out[#out+1]={x=x,y=y,originalX=ox,originalY=oy,
    cell=lane.cells[depth+1],map=seam.map,dir=seam.dir}
  end end
 end
 return out
end
function P.connectionWalkable(c)
 return c and Permissions.isWalkable(c.coll)and not Permissions.isLedge(c.coll)and(c.elev==0 or c.elev==3)
end
function P.routeConnections(state,context,checkPath)
 if not context.seams then return true end
 if context.worldSeams then
  for _,g in ipairs(P.connectionGates(context,state.width,state.height))do
   assert(g.x>=0 and g.y>=0 and g.x<state.width and g.y<state.height,'Resize would crop the '..g.map..' connection')
   assert(P.compatibleGate(state.cells[g.y*state.width+g.x+1],g.cell),
    'Preserve the collision and elevation of the '..g.map..' crossing at '..g.x..','..g.y)
   for _,m in ipairs(state.markers)do
    if m.x==g.x and m.y==g.y then
     assert(m.x==g.originalX and m.y==g.originalY and m.x==m.data.x and m.y==m.data.y,'Move '..m.key..' off the '..g.map..' connection approach')
    end
   end
  end
  return true
 end
 local walk=P.connectionWalkable
 local occupied={}
 for _,m in ipairs(state.markers)do occupied[m.x..','..m.y]=m.key end
 local gates=P.connectionGates(context,state.width,state.height)
 assert(state.height>=6,'Route 1 needs room for both connection approaches (at least 6 rows)')
 for _,g in ipairs(gates)do
  assert(g.x<state.width,'Resize would crop the '..g.map..' connection; Route 1 must remain at least 14 cells wide')
  assert(not occupied[g.x..','..g.y],'Move the event off the '..g.map..' connection approach')
  assert(walk(state.cells[g.y*state.width+g.x+1]),'Keep the '..g.map..' connection approach walkable at '..g.x..','..g.y)
 end
 if not checkPath then return true end
 -- Check a two-way walking path (ledges are excluded) between all entrance
 -- lanes. This also catches a wall across the route, rather than just a
 -- superficially open border cell. Normal encounters do not alter the graph.
 local start=gates[1];local queue={{start.x,start.y}};local seen={[start.y*state.width+start.x+1]=true};local n=1
 while queue[n]do
  local a=queue[n];n=n+1
  for _,d in ipairs({{1,0},{-1,0},{0,1},{0,-1}})do
   local x,y=a[1]+d[1],a[2]+d[2];local i=y*state.width+x+1
   if x>=0 and y>=0 and x<state.width and y<state.height and not seen[i]
    and not occupied[x..','..y]and walk(state.cells[i])then seen[i]=true;queue[#queue+1]={x,y}end
  end
 end
 for _,g in ipairs(gates)do assert(seen[g.y*state.width+g.x+1],'The two route connections are cut off; clear a walking path between them')end
 return true
end
local function makeV1(base,cells,notes)
 local edits={};local width=base.baseline.geometry.width
 for i,cell in ipairs(cells)do if not P.same(cell,base.cells[i])then
  edits[#edits+1]={x=(i-1)%width,y=math.floor((i-1)/width),before=P.clone(base.cells[i]),after=P.clone(cell)}
 end end
 return {schema=P.schema,version=1,engine='gen1recomp',game='firered',encoding=P.encoding,
  map_id=base.map_id,pair=base.pair,cell_size=16,baseline=P.clone(base.baseline),notes=notes or '',changes=edits}
end
local function validateV1(base,patch,context)
 keys(patch,{schema=true,version=true,engine=true,game=true,encoding=true,map_id=true,pair=true,cell_size=true,baseline=true,notes=true,changes=true})
 assert(patch.schema==P.schema and patch.version==1,'Unsupported patch schema/version')
 assert(patch.engine=='gen1recomp' and patch.game=='firered' and patch.encoding==P.encoding and patch.cell_size==16,'Wrong engine or cell encoding')
 assert(patch.map_id==base.map_id and patch.pair==base.pair,'Wrong map or tileset')
 assert(type(patch.notes)=='string' and #patch.notes<=8000,'Invalid notes')
 assert(P.same(patch.baseline,base.baseline),'Baseline conflict: reopen the current map before applying this patch')
 array(patch.changes,#base.cells)
 local seen={};local output=P.clone(base.cells);local width,height=base.baseline.geometry.width,base.baseline.geometry.height
 local function cell(c)
  keys(c,{mid=true,coll=true,elev=true})
  assert(integer(c.mid,0,1023) and context.validMids[c.mid],'Unknown metatile')
  assert(integer(c.coll,0,255) and context.validColl[c.coll],'Unsupported collision value')
  assert(integer(c.elev,0,15),'Invalid elevation')
 end
 for _,edit in ipairs(patch.changes)do
  keys(edit,{x=true,y=true,before=true,after=true})
  assert(integer(edit.x,0,width-1) and integer(edit.y,0,height-1),'Cell outside map')
  local i=edit.y*width+edit.x+1;assert(not seen[i],'Duplicate cell');seen[i]=true
  cell(edit.before);cell(edit.after)
  assert(P.same(edit.before,base.cells[i]),'Cell conflict at '..edit.x..','..edit.y)
  assert(not P.same(edit.before,edit.after),'Redundant unchanged cell')
  local coord=edit.x..','..edit.y
  local artOnly=context.artOnly and context.artOnly[coord]
  assert(not context.protected[coord]or (artOnly and edit.before.coll==edit.after.coll and edit.before.elev==edit.after.elev),
   'Event cell is read-only; reviewed artwork edits must preserve collision and elevation')
  output[i]=P.clone(edit.after)
 end
 if context.worldSeams then
  P.routeConnections({width=width,height=height,cells=output,markers=context.markers},context)
 end
 return output
end
local function applyV1(def,base,patch,context)
 local output=P.validate(base,patch,context)
 local current=P.snapshot(def,context)
 if P.same(current.cells,output) and P.same(current.baseline.geometry,base.baseline.geometry)
   and current.baseline.events_hash==base.baseline.events_hash then return false end
 assert(P.same(current,base),'Live map differs from the patch baseline; no edits applied')
 local g=base.baseline.geometry;local l=def.midLayout;local cells=P.clone(l.cells)
 for y=0,g.height-1 do for x=0,g.width-1 do cells[y*l.width+x+1]=output[y*g.width+x+1]end end
 local nextLayout=Layout.fromDecoded({width=l.width,height=l.height,trueWidth=l.trueWidth,trueHeight=l.trueHeight,
  cells=cells,borderWidth=l.borderWidth,borderHeight=l.borderHeight,borderMids=P.clone(l.borderMids)},l.mapId,l.pair)
 def.midLayout=nextLayout;def.width,def.height=g.width,g.height
 return true
end
-- Version 2 adds dimensions, event relocation and optional trainer facings. V1 exports
-- remain readable; new terrain-only exports still use V1 for compatibility.
local eventFields={NPC='objects',Sign='bgEvents',Trigger='coordEvents'}
local fixedFacing={up=7,down=8,left=9,right=10}
-- Only events which shared a native tile can share a tile after relocation.
function P.sameNativeTile(a,b)
 return a.data.x==b.data.x and a.data.y==b.data.y
end
function P.carriesTile(m)
 return m.kind=='Warp' or (m.kind=='Sign' and m.data.type~='hidden_item')
end
-- Scripts expect the rival's approaches and the Marowak stair gate in these formations.
local formations={
 FR_ROUTE_24={'NPC:1','Trigger:1','Trigger:2'},
 FR_POKEMON_TOWER_2F={'NPC:1','Trigger:1','Trigger:2'},
 FR_POKEMON_TOWER_6F={'Warp:1','Trigger:1','Trigger:2'},
 FR_POKEMON_TOWER_1F={'Warp:2','Warp:1','Warp:3'},
}
function P.eventFormation(id)return formations[id]end
function P.canMoveMarker(context,m)
 return context.canMoveEvents and (context.id~='FR_ROUTE_25' or m.kind=='NPC')
end
function P.canFaceTrainer(context,m)
 return context.canFaceTrainers and m.kind=='NPC' and (m.data.trainerType==1 or m.data.trainerType==3) and (m.data.sight or 0)>0
end
function P.trainerFacing(context,m,direction)
 assert(P.canFaceTrainer(context,m),'Select a sight trainer')
 if direction==nil then return nil end
 local mt=assert(fixedFacing[direction],'Unknown trainer facing')
 if mt~=m.data.movementType then return direction end
end
function P.originalCell(base,x,y,fill)
 local g=base.baseline.geometry
 if x>=0 and y>=0 and x<g.width and y<g.height then return base.cells[y*g.width+x+1]end
 return fill
end
local function positions(markers)
 local out={};for _,m in ipairs(markers)do out[m.key]={x=m.x,y=m.y}end;return out
end
function P.make(base,cells,notes,state)
 if not state or not state.context.canMoveEvents then return makeV1(base,cells,notes)end
 local g=base.baseline.geometry;local originals=positions(state.context.markers);local moves,facings={},{}
 for _,m in ipairs(state.markers)do
  local before=assert(originals[m.key],'Unknown event identity')
  if m.facing then facings[#facings+1]={key=m.key,direction=m.facing}end
  if before.x~=m.x or before.y~=m.y then moves[#moves+1]={key=m.key,before=P.clone(before),after={x=m.x,y=m.y}}end
 end
 local changedEventTile=false
 for _,m in ipairs(state.markers)do
  if m.x>=0 and m.y>=0 and m.x<state.width and m.y<state.height
   and not P.same(cells[m.y*state.width+m.x+1],P.originalCell(base,m.x,m.y,state.fill))then changedEventTile=true end
 end
 if not state.context.seams and state.width==g.width and state.height==g.height and #moves==0 and #facings==0 and not changedEventTile then return makeV1(base,cells,notes)end
 local patch=makeV1(base,base.cells,notes);patch.version=2
 if state.context.seams then patch.version=3;patch.connection_hash=state.context.connection_hash end
 patch.geometry={width=state.width,height=state.height,fill=P.clone(state.fill)}
 if #facings>0 then patch.trainer_facings=facings end
 patch.event_moves=moves;patch.script_hash=state.context.script_hash;patch.changes={}
 for y=0,state.height-1 do for x=0,state.width-1 do
  local before=P.originalCell(base,x,y,state.fill);local after=cells[y*state.width+x+1]
  if not P.same(before,after)then patch.changes[#patch.changes+1]={x=x,y=y,before=P.clone(before),after=P.clone(after)}end
 end end
 return patch
end
local function validateV2(base,patch,context)
 keys(patch,{schema=true,version=true,engine=true,game=true,encoding=true,map_id=true,pair=true,cell_size=true,
  baseline=true,notes=true,changes=true,geometry=true,event_moves=true,trainer_facings=context.canFaceTrainers,script_hash=true,connection_hash=true})
 assert(patch.schema==P.schema and(patch.version==2 or patch.version==3),'Unsupported patch schema/version')
 assert(patch.engine=='gen1recomp' and patch.game=='firered' and patch.encoding==P.encoding and patch.cell_size==16,'Wrong engine or cell encoding')
 assert(patch.map_id==base.map_id and patch.pair==base.pair,'Wrong map or tileset')
 assert(type(patch.notes)=='string' and #patch.notes<=8000,'Invalid notes')
 assert(P.same(patch.baseline,base.baseline),'Baseline conflict: reopen the current map before applying this patch')
 assert(patch.script_hash==context.script_hash,'Script baseline conflict: review the current map scripts')
 local g=patch.geometry;keys(g,{width=true,height=true,fill=true})
 local limit=context.dimensionLimit or 128
 assert(integer(g.width,4,limit) and integer(g.height,4,limit),'Map dimensions must be 4–'..limit..' cells')
 if patch.version==3 then
  assert(context.canResize and context.seams,'Connected-map editing is unavailable on this map')
  assert(patch.connection_hash==context.connection_hash,'Connection baseline changed: reopen this map with the current neighbor maps')
 else
  assert(context.canMoveEvents and base.map_id~='FR_ROUTE_1','Event edits are not enabled for this map')
  assert(patch.connection_hash==nil,'Unexpected connection metadata')
  if not context.canResize then
   local original=base.baseline.geometry
   assert(g.width==original.width and g.height==original.height,'Only event movement is enabled for this map; dimensions must stay unchanged')
  else
   assert(not next(context.connections or {}),'Connected-map resizing needs a seam audit')
  end
 end
 local function cell(c)
  keys(c,{mid=true,coll=true,elev=true})
  assert(integer(c.mid,0,1023)and context.validMids[c.mid],'Unknown metatile')
  assert(integer(c.coll,0,255)and context.validColl[c.coll],'Unsupported collision value')
  assert(integer(c.elev,0,15),'Invalid elevation')
 end
 cell(g.fill)
 local output={};for y=0,g.height-1 do for x=0,g.width-1 do output[#output+1]=P.clone(P.originalCell(base,x,y,g.fill))end end
 array(patch.changes,g.width*g.height)
 local seen={}
 for _,edit in ipairs(patch.changes)do
  keys(edit,{x=true,y=true,before=true,after=true})
  assert(integer(edit.x,0,g.width-1)and integer(edit.y,0,g.height-1),'Cell outside resized map')
  local i=edit.y*g.width+edit.x+1;assert(not seen[i],'Duplicate cell');seen[i]=true
  cell(edit.before);cell(edit.after)
  assert(P.same(edit.before,output[i]),'Cell conflict at '..edit.x..','..edit.y)
  assert(not P.same(edit.before,edit.after),'Redundant unchanged cell');output[i]=P.clone(edit.after)
 end
 local markers=P.clone(context.markers);local lookup={};for _,m in ipairs(markers)do lookup[m.key]=m end
 array(patch.event_moves,#markers);local moved={}
 for _,edit in ipairs(patch.event_moves)do
  keys(edit,{key=true,before=true,after=true});local m=assert(lookup[edit.key],'Unknown event: creation/deletion is not supported')
  assert(P.canMoveMarker(context,m),'This event cannot be moved on this map')
  assert(not moved[edit.key],'Duplicate event move');moved[edit.key]=true
  keys(edit.before,{x=true,y=true});keys(edit.after,{x=true,y=true})
  assert(P.same(edit.before,{x=m.x,y=m.y}),'Event coordinate conflict: '..edit.key)
  assert(not P.same(edit.before,edit.after),'Redundant event move')
  m.x,m.y=edit.after.x,edit.after.y
 end
 if patch.trainer_facings~=nil then
  array(patch.trainer_facings,#markers)
  for _,edit in ipairs(patch.trainer_facings)do
   keys(edit,{key=true,direction=true})
   local m=assert(lookup[edit.key],'Unknown trainer')
   assert(not m.facing,'Duplicate trainer facing')
   m.facing=assert(P.trainerFacing(context,m,edit.direction),'Missing or redundant trainer facing')
  end
 end
 local formation=P.eventFormation(base.map_id)
 if formation then
  local anchor=lookup[formation[1]]
  for _,key in ipairs(formation)do
   local member=lookup[key]
   assert(member.x-anchor.x==member.data.x-anchor.data.x and member.y-anchor.y==member.data.y-anchor.data.y,
    'Move linked events together on '..base.map_id)
  end
 end
 if base.map_id=='FR_CELADON_CITY_GAME_CORNER' then
  local stair=lookup['Warp:4']
  assert(stair.x+2<g.width and stair.y+1<g.height,'Leave room for the hidden staircase artwork')
 end
 local occupied={};local events=P.clone(context.events);local warps={}
 -- Warps are not in the script event bundle. Keep their array order/IDs.
 for _,m in ipairs(context.markers)do if m.kind=='Warp'then warps[m.index]=P.clone(m.data)end end
 for _,m in ipairs(markers)do
  assert(integer(m.x,0,g.width-1)and integer(m.y,0,g.height-1),'Resize would cut off '..m.key..'; move it inside the map first')
  local coord=m.x..','..m.y;assert(not occupied[coord] or P.sameNativeTile(occupied[coord],m),'Events overlap at '..coord);occupied[coord]=m
  local c=output[m.y*g.width+m.x+1]
  if moved[m.key]or m.kind=='NPC'or m.kind=='Trigger'then
   if not P.carriesTile(m) then
    local original=P.originalCell(base,m.data.x,m.data.y)
    local swimmer=m.kind=='NPC'and Permissions.isWater(original.coll)and Permissions.isWater(c.coll)
    -- Some native objects sit on scenery, e.g. the item on the B1F Room 5 shelf.
    local nativeFooting=P.same(c,original)
    assert((Permissions.isWalkable(c.coll)and not Permissions.isLedge(c.coll))or swimmer or nativeFooting,'Event needs compatible land/water footing: '..m.key)
    local elevation=m.data.elevation or 0
    assert((nativeFooting and not moved[m.key]) or elevation==0 or c.elev==0 or elevation==c.elev,'Destination elevation does not match '..m.key)
   else
    local original=P.originalCell(base,m.data.x,m.data.y)
    assert(P.same(c,original),'Move the original door/sign tile with '..m.key)
   end
  else
   assert(P.same(c,P.originalCell(base,m.x,m.y)),'Paint cannot replace an event tile: '..m.key)
  end
  local row=m.kind=='Warp'and warps[m.index]or assert(events[eventFields[m.kind]])[m.index]
  row.x,row.y=m.x,m.y
  if m.facing then
   row.movementType=fixedFacing[m.facing];row.movement='STAY';row.range=m.facing:upper();row.facing=m.facing
  end
 end
 local state={width=g.width,height=g.height,fill=P.clone(g.fill),cells=output,markers=markers,events=events,warps=warps}
 P.routeConnections(state,context)
 return output,state
end
function P.validate(base,patch,context)
 if patch.version==2 or patch.version==3 then return validateV2(base,patch,context)end
 local cells=validateV1(base,patch,context);local g=base.baseline.geometry
 local warps={};for _,m in ipairs(context.markers)do if m.kind=='Warp'then warps[m.index]=P.clone(m.data)end end
 return cells,{width=g.width,height=g.height,fill=P.clone(base.cells[1]),cells=cells,markers=P.clone(context.markers),events=P.clone(context.events),warps=warps}
end
function P.apply(def,base,patch,context,bundle,maps)
 if patch.version~=2 and patch.version~=3 then return applyV1(def,base,patch,context)end
 local cells,state=P.validate(base,patch,context)
 if patch.version==3 then
  assert(maps and bundle,'Connected-map application needs live maps and event records')
  assert(P.same(def.connections,context.connections),'Live map connections differ from the audited baseline')
  if context.worldSeams then
   for _,seam in ipairs(context.seams)do
    local neighbor=assert(maps[seam.map],'Missing neighboring map: '..seam.map)
    assert(hasReturn(neighbor,seam.dir,def.id,seam.offset),'Neighbor connection changed: '..seam.map)
    for _,lane in ipairs(seam.lanes)do
     assert(P.compatibleGate(edgeCell(neighbor,opposite[seam.dir],lane.along-seam.offset,0),lane.far),
      'Neighbor crossing changed: '..seam.map)
    end
   end
  else
   for id,neighbor in pairs(context.neighbors)do
    local live=assert(maps[id],'Missing neighboring map: '..id)
    assert(P.same(P.neighborFingerprint(live,bundle.events[id]),neighbor.fingerprint),'Live neighbor differs from connection baseline: '..id)
   end
  end
 end
 local current=P.snapshot(def,context);local l=def.midLayout;local g=base.baseline.geometry
 local liveEvents=bundle and bundle.events[base.map_id]or def._kantoMapEvents or context.events
 if context.borderProxies then
  -- These display copies are positioned from their owner after all authored maps load.
  -- Compare authored events independently of a previously resolved copy position.
  liveEvents=P.clone(liveEvents)
  for index,original in pairs(context.borderProxies)do
   local row=liveEvents.objects[index];row.x,row.y=original.x,original.y
  end
 end
 local borderOK=l.borderWidth==g.border_width and l.borderHeight==g.border_height and P.same(l.borderMids,g.border)
 if l.width==state.width and l.trueWidth==state.width and l.height==state.height and l.trueHeight==state.height
  and borderOK and P.same(current.cells,cells)and P.same(def.warps,state.warps)and P.same(liveEvents,state.events)then return false end
 assert(P.same(current,base)and P.same(liveEvents,context.events),'Live map/events differ from baseline; no edits applied')
 local nextLayout=Layout.fromDecoded({width=state.width,height=state.height,trueWidth=state.width,trueHeight=state.height,cells=cells,
  borderWidth=l.borderWidth,borderHeight=l.borderHeight,borderMids=P.clone(l.borderMids)},l.mapId,l.pair)
 -- Everything above validates/builds before publishing any runtime mutation.
 def.midLayout=nextLayout;def.width,def.height=state.width,state.height;def.warps=state.warps
 def._kantoMapEvents=state.events
 def.objects=P.clone(state.events.objects);def.bgEvents=P.clone(state.events.bgEvents);def.coordEvents=P.clone(state.events.coordEvents)
 if bundle then bundle.events[base.map_id]=state.events end
 return true
end
return P
