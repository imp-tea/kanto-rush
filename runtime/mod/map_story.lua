-- Story companions for reviewed terrain edits. Keep the immutable editor
-- baseline and the user's exported terrain unchanged.
local M={}
-- Fuchsia's two invisible barrier metatiles have matching plain floor art,
-- including the four half-width trim tiles at the west edge.
local mazeFloors={[642]=641,[650]=649}
function M.installKogaMaze(def,bundle)
 local events=bundle.events.FR_FUCHSIA_CITY_GYM
 local scripts=bundle.scripts
 local entry='kanto:koga-maze-entry'
 def.kantoMazeFloors=mazeFloors
 if events.mapScripts.onLoad==entry then return entry end
 local first='kanto:koga-maze-first-talk'
 local open='kanto:koga-maze-open'
 local flags=require('src.core.game3.constants.firered.flags').byName
 local met=flags.FLAG_UNUSED_0x4AF -- persistent FireRed event flag, below the trainer flag range
 local tiles={}
 for y=0,def.height-1 do for x=0,def.width-1 do
  local cell=def.midLayout:cellAt(x,y)
  local floor=mazeFloors[cell.mid]
  if floor and cell.coll==7 then tiles[#tiles+1]={op='setmetatile',x,y,floor,0} end
 end end
 tiles[#tiles+1]={op='return'}
 scripts[open]=tiles
 local line='kanto:koga-lower-walls'
 bundle.text[line]={{t='text',s='KOGA: I will lower the invisible'},{t='nl'},{t='text',s='walls for our battle.'},{t='eos'}}
 local talk=assert(scripts[events.objects[7].scriptKey])
 local battleIndex
 for i,row in ipairs(talk) do
  if row.op=='trainerbattle' then battleIndex=i;break end
 end
 assert(battleIndex,'Missing Koga battle')
 local intro=assert(talk[battleIndex].introText)
 scripts[first]={{op='checkflag',flag=met},{op='goto_if',cond=1,target='kanto:koga-maze-ready'},
  {op='checkflag',flag=flags.FLAG_BADGE05_GET},{op='goto_if',cond=1,target='kanto:koga-maze-ready'},
  {op='lock'},{op='faceplayer'},{op='loadword',dest=0,value=intro},{op='callstd',std=4},
  {op='loadword',dest=0,value=line},{op='callstd',std=4},{op='release'},{op='kanto_field:koga_intro_shown'},
  {op='setflag',flag=met},{op='goto',target=open}}
 scripts['kanto:koga-maze-ready']={{op='return'}}
 table.insert(talk,battleIndex,{op='call',target=first})
 -- Older saves with the Soul Badge have already met Koga.
 local check='kanto:koga-maze-check'
 scripts[check]={{op='checkflag',flag=met},{op='goto_if',cond=1,target=open},
  {op='checkflag',flag=flags.FLAG_BADGE05_GET},{op='goto_if',cond=1,target=open},{op='return'}}
 local previous=events.mapScripts.onLoad
 scripts[entry]={{op='call',target=check},previous and {op='goto',target=previous} or {op='end'}}
 events.mapScripts.onLoad=entry
 return entry
end
-- Walk to a native staging tile before handing control back to its script.
-- All movement is validated against the authored floor before adding a trigger.
local function stage(bundle,def,key,x,y,tx,ty,target)
 local Permissions=require('src.core.CollPermissions');local steps={}
 local function step(dx,dy,opcode)
  x,y=x+dx,y+dy
  local c=def.midLayout:cellAt(x,y)
  if not c or not Permissions.isWalkable(c.coll)or Permissions.isLedge(c.coll)then return false end
  steps[#steps+1]=opcode;return true
 end
 while x~=tx do local d=x<tx and 1 or -1;if not step(d,0,d==1 and 19 or 18)then return false end end
 while y~=ty do local d=y<ty and 1 or -1;if not step(0,d,d==1 and 16 or 17)then return false end end
 steps[#steps+1]=254;bundle.movements=bundle.movements or {};bundle.movements[key]=steps
 bundle.scripts[key]={{op='lockall'},{op='applymovement',localId=255,movement=key},
  {op='waitmovement',localId=255},{op='goto',target=target}}
 return true
end
-- These lift choices use explicit landing coordinates in the native
-- script, unlike ordinary stairs which resolve a destination warp by index.
local liftLandings={
 FR_ROCKET_HIDEOUT_B1F={warp=5,script='g3:08161591'},
 FR_ROCKET_HIDEOUT_B2F={warp=4,script='g3:081615b9'},
 FR_ROCKET_HIDEOUT_B4F={warp=2,script='g3:081615e1'},
 FR_SILPH_CO_2F={warp=7,script='g3:08162057'},
 FR_SILPH_CO_3F={warp=10,script='g3:0816207f'},
 FR_SILPH_CO_4F={warp=7,script='g3:081620a7'},
 FR_SILPH_CO_5F={warp=7,script='g3:081620cf'},
 FR_SILPH_CO_6F={warp=5,script='g3:081620f7'},
 FR_SILPH_CO_7F={warp=6,script='g3:0816211f'},
 FR_SILPH_CO_8F={warp=7,script='g3:08162147'},
 FR_SILPH_CO_9F={warp=5,script='g3:0816216f'},
 FR_SILPH_CO_10F={warp=6,script='g3:08162197'},
 FR_SILPH_CO_11F={warp=3,script='g3:081621bf'},
}
-- These shutters are painted by map-load and trainer-victory scripts. The
-- authored B1F corridor is four cells wide; the B4F doorway moved south.
local function hideoutShutter(def,bundle,x,y,width,closeKey,openKey)
 local closed,opened={},{}
 for dy=0,2 do
  for dx=0,width-1 do
   local cx,cy=x+dx,y+dy
   local floor=def.midLayout:cellAt(cx,cy)
   -- A preview may use a different layout. Only build on the office floor.
   if not floor or (floor.mid~=641 and floor.mid~=642) then return end
   opened[#opened+1]={cx,cy,floor.mid,0,op='setmetatile'}
   local tile=dy==2 and floor.mid or 718+dy*8+dx%2
   closed[#closed+1]={cx,cy,tile,dy==2 and 0 or 1,op='setmetatile'}
  end
 end
 closed[#closed+1]={op='return'}
 opened[#opened+1]={op='return'}
 bundle.scripts[closeKey],bundle.scripts[openKey]=closed,opened
end

-- The edited summit has a single-file staircase down to an 11-tile-wide
-- terrace. Ho-Oh banks over the east cliff while Red takes the stairs.
local function stageHoOhOnTerrace(bundle,trigger)
 local cmd=require('src.core.game3.scripting.movement').CMD
 local action=require('src.import.gba.movement_emerald').canonOf
 local diagonal=assert(action('MOVEMENT_ACTION_WALK_NORMAL_DIAGONAL_DOWN_RIGHT'))
 local flight={assert(action('MOVEMENT_ACTION_LEVITATE')),diagonal,diagonal,diagonal}
 for y=8,16 do flight[#flight+1]=cmd.WALK_DOWN end
 flight[#flight+1]=assert(action('MOVEMENT_ACTION_STOP_LEVITATE'))
 flight[#flight+1]=cmd.FACE_LEFT
 flight[#flight+1]=cmd.STEP_END
 bundle.movements['g3:081650d7']=flight

 local follow='kanto:ho-oh-follow'
 local walk={}
 for y=trigger.y+1,16 do walk[#walk+1]=cmd.WALK_DOWN end
 walk[#walk+1]=cmd.WALK_LEFT
 walk[#walk+1]=cmd.WALK_LEFT
 walk[#walk+1]=cmd.FACE_RIGHT
 walk[#walk+1]=cmd.STEP_END
 bundle.movements[follow]=walk

 -- Release the native camera as soon as its pan returns to Red. The normal
 -- field camera then follows his walk while the bird finishes its flight.
 local scene=bundle.scripts[trigger.scriptKey]
 for i,op in ipairs(scene) do
  if op.op=='special' and op.id==276 then -- RemoveCameraObject
   if scene[i+1].movement==follow then return end
   assert(scene[i-1].op=='waitmovement')
   scene[i-1]={op='waitmovement',localId=127}
   table.insert(scene,i+1,{op='applymovement',localId=255,movement=follow})
   table.insert(scene,i+2,{op='waitmovement',localId=0})
   return
  end
 end
end
function M.installSeafoamCurrent(mod,bundle)
 local upper,lower='FR_SEAFOAM_ISLANDS_B3F','FR_SEAFOAM_ISLANDS_B4F'
 local exit='kanto:seafoam-waterfall'
 if bundle.scripts[exit] then return end
 local Space=require('src.core.game3.scripting.space')
 local Flags=require('src.core.game3.scripting.flags')
 local Player=require('src.core.game3.player')
 local Collision=require('src.core.game3.collision')

 -- The hole script normally warps at the lip. Outside that script the
 -- waterfall skips coordinate events and pushes all the way to the wall.
 -- Reuse just the scene change and warp, without replaying the ride from B2F.
 local frames=bundle.events[upper].mapScripts.onFrame
 local fall=frames[1]
 local ride=bundle.scripts[fall.script]
 local transfer={{op='lockall'}}
 for i,row in ipairs(ride) do
  if row.op=='setvar' and row.var==0x4063 then -- VAR_MAP_SCENE_SEAFOAM_ISLANDS_B4F
   for j=i,#ride do transfer[#transfer+1]=ride[j] end
   break
  end
 end
 assert(transfer[3] and transfer[3].op=='warp','Missing Seafoam waterfall warp')
 bundle.scripts[exit]=transfer
 frames[#frames+1]={var=fall.var,value=2,script=exit} -- 1 starts the native fall
 local function checkWaterfall(ev)
  if ev.mapId~=upper then return end
  local x,y=Player.cellX,Player.cellY
  if (x==25 or x==26) and y>=19 and y<=22 and Collision.isWaterfall(Collision.behavior(x,y)) then
   Flags.setVar(Space.store,nil,fall.var,2)
  end
 end
 mod.events:on('world.stepped',function(ev)
  if ev.y==22 then checkWaterfall(ev) end
 end)
 mod.events:on('map.entered',checkWaterfall) -- Continue anywhere on the waterfall

 -- Avatar initialization clears the on-warp Surf special. Run it again
 -- when B4F takes control, before the three steps into open water.
 local entry=bundle.events[lower].mapScripts
 local arrival=bundle.scripts[entry.onFrame[1].script]
 local surf=bundle.scripts[entry.onWarpIntoMap[1].script][2]
 assert(surf.op=='special' and surf.id==353,'Missing Seafoam Surf special')
 table.insert(arrival,2,surf)
 mod.events:on('save.loading',function(ev)
  local save=ev.raw
  if save.map==lower and save.x==27 and save.y==18 then save.surfing=true end
 end)
end

-- B4F swaps its entire ROM layout after both boulders stop the current.
-- New shoreline uses the same flowing -> calm water artwork pairs as layout 279.
local function seafoamCalmWater(def,patch)
 local calm={[780]=299,[783]=299,[784]=288,[785]=291,[786]=289,[787]=298,
  [788]=300,[789]=304,[790]=305,[791]=291,[792]=304}
 local edits={}
 for _,change in ipairs(patch.changes) do
  local cell=change.after
  local mid=cell.coll==41 and cell.elev==1 and calm[cell.mid]
  edits[change.y*def.midLayout.width+change.x+1]=mid and {mid=mid,coll=cell.coll,elev=cell.elev} or cell
 end
 def.alternateLayoutCells=def.alternateLayoutCells or {}
 def.alternateLayoutCells[279]=edits
end

local function stageIcefallRescue(bundle,events)
 local scene=bundle.scripts[events.coordEvents[1].scriptKey]
 local approach='kanto:icefall-approach'
 if scene[2].target==approach then return end
 -- From each entrance lane Red takes the center aisle to two tiles behind
 -- Lorelei. Her native sidestep then leaves room for Red to confront the grunt.
 local lanes={{19,17,17,17,254},{17,17,17,254},{18,17,17,17,254}}
 local dispatch={{op='getplayerxy',0x8004,0x8005}}
 for i,moves in ipairs(lanes) do
  local key=approach..'-'..i
  bundle.scripts[key]={{op='applymovement',localId=255,movement=moves},
   {op='waitmovement',localId=255},{op='return'}}
  local x=events.coordEvents[i].x
  dispatch[#dispatch+1]={op='compare_var_to_value',var=0x8004,value=x}
  dispatch[#dispatch+1]={op='goto_if',cond=1,target=key}
 end
 dispatch[#dispatch+1]={op='return'}
 bundle.scripts[approach]=dispatch
 table.insert(scene,2,{op='call',target=approach})

 -- All three flee through the door (12,23), a few steps apart. Hide each
 -- on arrival while the native script waits for the rest of the group.
 local cmd=require('src.core.game3.scripting.movement').CMD
 local runDown,runLeft,runRight=0x3d,0x3f,0x40
 local function escape(key,path,startY)
  for y=startY+1,23 do path[#path+1]=runDown end
  path[#path+1]=cmd.SET_INVISIBLE
  path[#path+1]=cmd.STEP_END
  bundle.movements[key]=path
 end
 escape('g3:08163ef0',{runRight},10)
 escape('g3:08163efa',{cmd.DELAY_16,runLeft},10)
 escape('g3:08163f05',{cmd.DELAY_16,cmd.DELAY_16,cmd.DELAY_16,runDown,runDown,runRight,runRight},14)
end
function M.apply(id,def,bundle,patch)
 local added={coordEvents={}}
 if id=='FR_SEAFOAM_ISLANDS_B4F' and patch then
  seafoamCalmWater(def,patch)
 elseif id=='FR_FOUR_ISLAND_ICEFALL_CAVE_BACK' then
  local ev=bundle.events[id]
  if ev.objects[1].y==10 and ev.objects[3].x==12 and ev.objects[3].y==13 and ev.coordEvents[1].y==18 then
   stageIcefallRescue(bundle,ev)
  end
 elseif id=='FR_NAVEL_ROCK_SUMMIT' then
  -- The native cutscene approaches Red from the north. Land one tile in
  -- front of the trigger and pan the camera halfway up the approach.
  local events=bundle.events[id]
  local bird,trigger=events.objects[1],events.coordEvents[1]
  if bird.x==trigger.x and bird.y<trigger.y then
   local gap=trigger.y-bird.y
   local panOut,panBack,descent={},{28,28},{}
   for i=1,math.floor(gap/2) do panOut[i]=17;panBack[#panBack+1]=16 end
   for i=1,gap-1 do descent[i]=16 end
   panOut[#panOut+1]=254;panBack[#panBack+1]=254
   for _,opcode in ipairs({37,28,28,254}) do descent[#descent+1]=opcode end
   bundle.movements['g3:081650cd']=panOut
   bundle.movements['g3:081650d1']=panBack
   bundle.movements['g3:081650d7']=descent
   if bird.x==9 and bird.y==4 and trigger.y==6 then stageHoOhOnTerrace(bundle,trigger) end
  end
 elseif id=='FR_SILPH_CO_7F' then
  local ev=bundle.events[id]
  local rival,left,lower,pad=ev.objects[1],ev.coordEvents[1],ev.coordEvents[2],def.warps[5]
  if left.x==rival.x and left.y==rival.y-2 and lower.x==rival.x+1 and lower.y==rival.y-1
   and pad.x==lower.x and pad.y==left.y then
   -- The lower approach now starts beside Blue. Step Red left to face him.
   local key='kanto:silph-7f-rival-lower'
   local native=lower.scriptKey
   bundle.scripts[key]=bundle.scripts[key] or bundle.scripts[native]
   if stage(bundle,def,native,lower.x,lower.y,rival.x,lower.y,key) then
    -- From either lane Blue exits on the incoming pad, clear of Red.
    bundle.movements['g3:08161ab9']={19,17,28,254}
    bundle.movements['g3:08161abf']={19,17,17,28,254}
   end
  end
 elseif id=='FR_SILPH_CO_11F' then
  local ev=bundle.events[id]
  local boss,right=ev.objects[3],ev.coordEvents[2]
  if boss.x==right.x+1 and boss.y==right.y-4 then
   -- Start beside the relocated desk, then meet Red in the native aisle.
   bundle.movements['g3:08161f1d']={18,16,16,16,16,47,254}
   bundle.movements['g3:08161f23']={18,16,16,16,254}
  end
 elseif id=='FR_ROCKET_HIDEOUT_B1F' then
  hideoutShutter(def,bundle,20,19,4,'g3:08161233','g3:0816126a')
 elseif id=='FR_ROCKET_HIDEOUT_B4F' then
  -- On the authored floor the doorway is flanked by the upper wall at (19,16).
  local wall=def.midLayout:cellAt(19,16)
  if wall and wall.mid==649 then
   hideoutShutter(def,bundle,17,16,2,'g3:0816146a','g3:081614a1')
  end
 end
 local landing=liftLandings[id]
 if landing then
  local warp=def.warps[landing.warp]
  for _,op in ipairs(bundle.scripts[landing.script])do
   if op.op=='setdynamicwarp' then op[4],op[5]=warp.x,warp.y end
  end
 elseif id=='FR_CELADON_CITY_GAME_CORNER' then
  local stair=def.warps[4]
  local offsets={{0,0},{1,0},{2,0},{1,1},{2,1}}
  for _,key in ipairs({'g3:0816c656','g3:0816cabe'})do
   local i=0
   for _,op in ipairs(bundle.scripts[key])do if op.op=='setmetatile' then
    i=i+1;op[1],op[2]=stair.x+offsets[i][1],stair.y+offsets[i][2]
   end end
  end
 end
 if id=='FR_CERULEAN_CITY'then
  local ev=assert(bundle.events[id]);local coords={};local occupied={}
  for _,e in ipairs(ev.coordEvents or {})do if not e.kantoRivalLane then
   coords[#coords+1]=e;occupied[e.x..','..e.y]=true
  end end
  -- Native left branch stages Blue at (22,0), then walks him to Red at y=6.
  -- New western lanes route Red to (22,6), preserving the long native exit.
  local Permissions=require('src.core.CollPermissions')
  for x=21,0,-1 do
   local c=def.midLayout:cellAt(x,6)
   if not c or not Permissions.isWalkable(c.coll)or Permissions.isLedge(c.coll)or c.elev~=3 then break end
   local key='kanto:cerulean-rival-lane-'..x
   if not occupied[x..',6']and stage(bundle,def,key,x,6,22,6,'g3:0816649a')then
    local row={x=x,y=6,elevation=3,var=0x4052,value=0,kantoRivalLane=true,scriptKey=key}
    coords[#coords+1]=row;added.coordEvents[#added.coordEvents+1]=row
   end
  end
  ev.coordEvents=coords;def.coordEvents=coords
  return added
 end
 if id=='FR_ROUTE_24' then
  -- Rebuild challenge lanes from edited trainer positions and current terrain.
  -- Never retain stale invisible triggers at the previous trainer rows.
  local Permissions=require('src.core.CollPermissions')
  local ev=assert(bundle.events[id]);local coords={};local occupied={}
  for _,e in ipairs(ev.coordEvents or {})do if not e.kantoBridgeLane and not e.kantoBridgeReward then
   coords[#coords+1]=e;occupied[e.x..','..e.y]=true
  end end
  for _,e in ipairs(ev.objects or {})do occupied[e.x..','..e.y]=true end
  for _,e in ipairs(ev.bgEvents or {})do occupied[e.x..','..e.y]=true end
  local trainers={[2]=144,[3]=122,[4]=92,[5]=123,[6]=110}
  local done='kanto:nugget-lane-done';bundle.scripts[done]={{op='end'}}
  local lanes={};local ordered={}
  for _,npc in ipairs(ev.objects)do
   local tid=trainers[npc.localId]
   if tid then
    local function floor(x)
     if x<0 or x>=def.width then return false end
     local c=def.midLayout:cellAt(x,npc.y)
     return c and Permissions.isWalkable(c.coll)and not Permissions.isLedge(c.coll)
      and (c.elev==0 or npc.elevation==0 or c.elev==npc.elevation)
    end
    local left,right=npc.x,npc.x
    while floor(left-1)do left=left-1 end
    while floor(right+1)do right=right+1 end
    for x=left,right do
     local at=x..','..npc.y
     if not occupied[at]then
      if not lanes[at]then
       lanes[at]={x=x,y=npc.y,elevation=npc.elevation,candidates={}}
       ordered[#ordered+1]=lanes[at]
      end
      local candidates=lanes[at].candidates
      candidates[#candidates+1]={npc=npc,tid=tid}
     end
    end
   end
  end
  for _,lane in ipairs(ordered)do
   local prefix='kanto:nugget-lane-'..lane.x..'-'..lane.y..'-'
   for i,c in ipairs(lane.candidates)do
    bundle.scripts[prefix..i]={
     {op='checktrainerflag',trainer=c.tid},
     {op='goto_if',cond=1,target=i<#lane.candidates and prefix..(i+1)or done},
     {op='setvar',var=0x800f,value=c.npc.localId},
     {op='goto',target=c.npc.scriptKey},
    }
   end
   local row={x=lane.x,y=lane.y,elevation=lane.elevation,kantoBridgeLane=true,scriptKey=prefix..1}
   coords[#coords+1]=row;added.coordEvents[#added.coordEvents+1]=row
  end
  -- Cover the full bridge exit before it opens into the northern grass.
  -- Keep the Rocket and original approach triggers at the user's positions.
  local rocket,approach
  for _,npc in ipairs(ev.objects)do if npc.localId==1 then rocket=npc end end
  for _,e in ipairs(coords)do if e.scriptKey=='g3:08168660'then approach=e end end
  if rocket and approach then
   local bridge={[710]=true,[733]=true,[734]=true,[718]=true,[741]=true,[742]=true}
   for y=rocket.y+1,math.min(def.height-1,rocket.y+4)do
    local found=false
    for x=0,def.width-1 do
     local c=def.midLayout:cellAt(x,y)
     if c and bridge[c.mid]and Permissions.isWalkable(c.coll)and c.elev==3 then
      found=true
      local key='kanto:nugget-reward-lane-'..x..'-'..y
      if not occupied[x..','..y]and stage(bundle,def,key,x,y,approach.x,approach.y,approach.scriptKey)then
       local row={x=x,y=y,elevation=3,var=approach.var,value=approach.value,kantoBridgeReward=true,scriptKey=key}
       coords[#coords+1]=row;added.coordEvents[#added.coordEvents+1]=row
      end
     end
    end
    if found then break end
   end
  end
  ev.coordEvents=coords;def.coordEvents=coords
  return added
 end
 if id~='FR_OAKS_LAB' then return added end
 local ev=assert(bundle.events[id]);local coords={}
 for _,e in ipairs(ev.coordEvents)do
  -- Reapplying is safe without accumulating our generated triggers.
  if not e.kantoLabLane then coords[#coords+1]=e end
 end
 for _,x in ipairs({3,4,8,9})do
  local cell=def.midLayout:cellAt(x,8)
  if cell and cell.coll==0 and cell.elev==3 then
   local dest=x<5 and 5 or 7
   local key='kanto:oak-lab-lane-'..x
   local steps={}
   for _=1,math.abs(dest-x)do steps[#steps+1]=x<dest and 19 or 18 end
   steps[#steps+1]=254
   bundle.movements[key]=steps
   bundle.scripts[key]={
    {op='lockall'},
    {op='applymovement',localId=255,movement=key},
    {op='waitmovement',localId=255},
    {op='goto',target=x<5 and 'g3:081692e7' or 'g3:081692ff'},
   }
   for scene=2,3 do
    local row={x=x,y=8,elevation=3,var=0x4055,value=scene,kantoLabLane=true,
     scriptKey=scene==2 and 'g3:081692c3' or key}
    coords[#coords+1]=row;added.coordEvents[#added.coordEvents+1]=row
   end
  end
 end
 -- Map loads reattach these records from the bundle. Original NPCs, signs,
 -- coordinate scripts, entrance warps and starter choices are untouched.
 ev.coordEvents=coords;def.coordEvents=coords
 return added
end
return M
