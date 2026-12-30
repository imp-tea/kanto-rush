-- A temporary field layer. Map.load would run arrival scripts and move the
-- story player, so only read layouts here. The clerk owns the return warp.
local Map=require("src.core.game3.map")
local Collision=require("src.core.game3.collision")
local Permissions=require("src.core.CollPermissions")
local maps={
  {"FR_VIRIDIAN_CITY_POKEMON_CENTER_2F","Viridian Center 2F"},
  {"FR_VIRIDIAN_CITY_POKEMON_CENTER_1F","Viridian Center 1F"},
  {"FR_VIRIDIAN_CITY","Viridian City"},
  {"FR_ROUTE_1","Route 1"},
  {"FR_ROUTE_2","Route 2"},
  {"FR_ROUTE_2_VIRIDIAN_FOREST_SOUTH_ENTRANCE","South Gate"},
  {"FR_VIRIDIAN_FOREST","Viridian Forest"},
  {"FR_ROUTE_2_VIRIDIAN_FOREST_NORTH_ENTRANCE","North Gate"},
  {"FR_PEWTER_CITY","Pewter City"},
  {"FR_PEWTER_CITY_GYM","Pewter Gym"},
  {"FR_ROUTE_3","Route 3"},
  {"FR_ROUTE_4","Route 4"},
  {"FR_MT_MOON_1F","Mt. Moon 1F"},
  {"FR_MT_MOON_B1F","Mt. Moon B1F"},
  {"FR_MT_MOON_B2F","Mt. Moon B2F"},
  {"FR_CERULEAN_CITY","Cerulean City"},
  {"FR_CERULEAN_CITY_GYM","Cerulean Gym"},
  {"FR_ROUTE_24","Route 24"},
  {"FR_ROUTE_25","Route 25"},
  {"FR_ROUTE_25_SEA_COTTAGE","Sea Cottage"},
  {"FR_CERULEAN_CITY_HOUSE2","Robbed House"},
}
-- Connected outdoor maps share a seam. Doorways use the landing tile
-- immediately inside the far end so a second step can take you back.
local links={
  [3]={south={4,12,40},north={5,12,-80}},[4]={north={3,-12,-40}},
  [5]={south={3,-12,80},north={9,-12,-40}},[9]={south={5,12,40},east={11,48,10}},
  [11]={west={9,-48,-10},north={12,60,-20}},[12]={south={11,-60,20},east={16,108,-10}},
  [16]={west={12,-108,10},north={18,12,-40}},[18]={south={16,-12,40},east={19,24,0}},
  [19]={west={18,-24,0}},
}
local doors={
  [1]={{2,2,6,"right"}},[2]={{1,2,6,"right"},{3,26,27,"down"}},
  [3]={{2,7,7,"up"}},[5]={{6,7,9,"up"},{8,7,2,"down"}},
  [6]={{5,5,52,"down"},{7,29,61,"up"}},[7]={{6,7,2,"down"},{8,7,9,"up"}},
  [8]={{7,5,10,"down"},{5,5,12,"up"}},[9]={{10,9,16,"up"}},
  [10]={{9,15,17,"down"}},
  -- A bare destination means follow its matching ladder's native warp index.
  [12]={{13,18,36,"up"},{14}},[13]={{12,19,6,"down"},{14}},
  [14]={{12,32,6,"down"},{13},{15}},[15]={{14}},
  [16]={{17,10,18,"right"},{21}},[17]={{16,31,22,"down"}},
  [19]={{20,7,8,"up"}},[20]={{19,51,5,"down"}},[21]={{16}},
}
local function adjacent(from,to)
  for _,row in pairs(links[from] or {}) do if row[1]==to then return true end end
  for _,row in ipairs(doors[from] or {}) do if row[1]==to then return true end end
end
local delta={up={0,-1},down={0,1},left={-1,0},right={1,0}}
local directions={"right","left","down","up"}
local function loadArea(game,index,id,label,mirror)
  if not id then id,label=unpack(maps[index]) end
  local def=game.data.maps[id]
  local l=Map.ensureMidLayout(game,id,def)
  local area={trainers={},links=links[index] or {},id=id,label=label,layout=l,width=l.trueWidth or l.width,height=l.trueHeight or l.height}
  if not index then
    area.connections=require("src.core.game3.connections").each(def)
    for _,link in ipairs(area.connections) do
      link.def=game.data.maps[link.map]
      if link.def then
        local layout=Map.ensureMidLayout(game,link.map,link.def)
        local dir=link.dir
        link.ox=dir=="west" and -(layout.trueWidth or layout.width) or dir=="east" and area.width or link.offset
        link.oy=dir=="north" and -(layout.trueHeight or layout.height) or dir=="south" and area.height or link.offset
      end
    end
    function area.link(key)
      for _,n in ipairs(area.connections) do if n.map==key and n.def then return n end end
    end
  end
  if mirror then
    -- Override only these reads. Neither the guest layout cache nor the
    -- active plaza collision grid should retain the host's puzzle state.
    local base=l
    area.changes={}
    l=setmetatable({}, {__index=base})
    function l:midAt(x,y)
      local cell=area.changes[y*256+x]
      return cell and cell[1] or base:midAt(x,y)
    end
    function l:collAt(x,y)
      local cell=area.changes[y*256+x]
      return cell and cell[2] or base:collAt(x,y)
    end
    area.layout=l
    def=setmetatable({midLayout=l},{__index=def})
  end
  -- The host lends both players the field ability for the duration of the walk.
  area.canRun=tonumber(def.allowRunning)==1
  function area.behaviorAt(x,y) return Collision.behaviorOn(def,x,y) end
  function area.inside(x,y)
    return x>=0 and y>=0 and x<area.width and y<area.height
  end
  area.warps=def.warps
  function area.warp(x,y)
    for _,w in ipairs(def.warps or {}) do
      if w.x==x and w.y==y then return w.destMap,w.destWarp end
    end
  end
  -- Only the shared trainer posts obstruct walking.
  function area.trainerAt(x,y)
    for _,npc in ipairs(area.trainers) do if npc.x==x and npc.y==y then return npc end end
  end
  function area.water(x,y)
    return Collision.isWaterOn(def,x,y,l:collAt(x,y))
  end
  function area.open(x,y)
    if not area.inside(x,y) or area.warp(x,y) or area.trainerAt(x,y) then return false end
    local c=l:collAt(x,y)
    if area.water(x,y) then return area.surfing==true end
    return Permissions.isWalkable(c) and not Permissions.isLedge(c)
  end
  -- The same water and ledges that block a walking trainer can be
  -- battle floor. Use the native map definition, including tile changes.
  function area.battleTile(x,y)
    local warp=area.warp(x,y)
    local open,wet,ridge=Collision.battleTerrainOn(id,def,x,y,0,warp)
    if not open then return 0 end
    return (wet or ridge or warp) and 2 or 1
  end
  function area.ledge(x,y,dir)
    if not area.inside(x,y) or not Permissions.isLedge(l:collAt(x,y)) then return false end
    local _,_,faces=Collision.battleTerrainOn(id,def,x,y)
    return faces and faces[dir]
  end
  if not index then
    -- Keep both avatars in the host's coordinate system, including the
    -- walkable strip across a connected edge. Doors never connect here.
    function area.locate(x,y)
      if area.inside(x,y) then return area,x,y end
      local n,tx,ty=require("src.core.game3.connections").atPos(area.connections,x,y,area.width,area.height)
      if not n then return end
      if not n.area then n.area=loadArea(game,0,n.map,n.map:gsub("^FR_",""):gsub("_"," ")) end
      if n.area.inside(tx,ty) then
        n.area.surfing=area.surfing
        return n.area,tx,ty
      end
    end
    function area.walkable(x,y)
      local a,tx,ty=area.locate(x,y)
      return a and a.open(tx,ty) and not area.trainerAt(x,y)
    end
    return area
  end
  if index==0 then return area end
  function area.wild(x,y)
    if not area.open(x,y) then return false end
    if index>=13 and index<=15 then return area.behaviorAt(x,y)==8 end
    return (index==4 or index==5 or index==7 or index==11 or index==12 or index==18 or index==19)
      and l:collAt(x,y)==0x18
  end
  return area
end

local function place(x,y,face)
  return {x=x,y=y,tx=x,ty=y,px=x*16,py=y*16,face=face,frames=0}
end
local function distance(a,b)
  return math.max(math.abs(a.tx-b.tx),math.abs(a.ty-b.ty))
end

return function(view,trainers,encounters,Journey)
  return function(game,seat,id,name,motion,mask)
    local w={host=seat==1,name=name,areas={},visit=0,round=0,grace=0}
    -- A ledge is a single step. Never publish, stop or roll an encounter
    -- on the impassable tile halfway through it.
    function w.advanceStep(a)
      if a.frames==0 then return end
      a.px=a.px+(a.tx-a.x)*16/a.frames
      a.py=a.py+(a.ty-a.y)*16/a.frames
      if a.px==a.tx*16 and a.py==a.ty*16 then
        a.x,a.y,a.frames,a.jumping=a.tx,a.ty,0,false
        return true
      end
    end
    if mask=="journey" then
      local j=Journey(game,w,id,motion,loadArea,place,delta)
      view(w,game,seat)
      return j
    end
    for i in ipairs(maps) do w.areas[i]=loadArea(game,i) end
    function w.refresh(data)
      trainers.populate(w,game,data,encounters)
      local function post(index,event,object,name)
        local a=w.areas[index]
        local n=game.data.maps[a.id].objects[object]
        a.trainers[#a.trainers+1]={event=event,x=n.x,y=n.y,sprite=n.graphicsId,face="down",sight=0,name=name}
      end
      if not w.fossil then
        post(15,2,1,"Fossils");post(15,2,2,"Fossils")
      end
      if not w.ticket then post(20,w.helped and 4 or 3,w.helped and 1 or 2,"Bill") end
    end
    w.refresh(mask)
    local input=game.input
    local function notice(text)
      w.notice,w.untilTime=text,love.timer.getTime()+2
    end
    local function enter(index,x,y,face)
      w.index,w.area=index,w.areas[index]
      w.visit=w.visit+1
      w.me,w.peer,w.ready=place(x,y,face),{},false
      w.waiting=love.timer.getTime()
      w.notice,w.grace,w.encounter=nil,0,nil
      input:reset()
    end
    enter(1,seat==1 and 6 or 7,4,"down")
    local function regroup(p)
      for _,dir in ipairs(directions) do
        local x,y=p.tx+delta[dir][1],p.ty+delta[dir][2]
        if w.area.open(x,y) then w.me=place(x,y,p.face);return end
      end
      w.me=place(p.tx,p.ty,p.face)
    end
    local function receive(p)
      if not p or p.walk~=id then return end
      local area=w.areas[p.area]
      if not area or not area.open(p.x,p.y) or not area.open(p.tx,p.ty) then return end
      if math.abs(p.x-p.tx)+math.abs(p.y-p.ty)==2 and
          not area.ledge((p.x+p.tx)/2,(p.y+p.ty)/2,p.face) then return end
      -- The host waits for a guest pose on each new map before moving.
      -- A repeated snapshot can therefore recover even a lost transition.
      if not w.host and p.visit==w.visit+1 and adjacent(w.index,p.area) then
        enter(p.area,p.tx,p.ty,p.face)
        regroup(p)
      end
      if p.visit~=w.visit or p.area~=w.index then return end
      if not w.host then w.lastHost=p end
      w.ready=true
      motion.advance(w.peer,p)
      if not w.host and distance(w.me,p)>28 then
        regroup(p)
        notice("Regrouped with "..name..".")
      end
    end
    local function cross(index,x,y,face)
      if not w.host then return notice("Wait for "..name.." to lead.") end
      if w.index==3 and index==5 and not w.northOpen then
        return notice("Host needs the Pokedex to go north.")
      end
      if index==11 and w.index==9 then
        if not w.trainers[414].beaten then return notice("Beat Brock to reach Route 3.") end
        if not w.shoes then w.encounter={event=1};return end
      elseif index==21 and not w.ticket then return notice("Visit Bill on Route 25 first.")
      elseif index==18 and w.index==16 and not w.trainers[w.rival].beaten then
        w.encounter=w.trainers[w.rival];return
      elseif index==19 and not w.trainers[356].beaten then return notice("Clear Nugget Bridge first.") end
      if w.areas[index].open(x,y) then enter(index,x,y,face) end
    end
    local function step(dir)
      local a=w.me
      a.face=dir
      local x,y=a.x+delta[dir][1],a.y+delta[dir][2]
      local dest,warp=w.area.warp(x,y)
      for _,row in ipairs(doors[w.index] or {}) do
        if dest==maps[row[1]][1] then
          if row[2] then return cross(unpack(row)) end
          if w.index==15 and warp==7 and not w.fossil then
            if not w.host then return notice("Wait for the host.") end
            if w.trainers[170].beaten then w.encounter={event=2} else w.encounter=w.trainers[170] end
            return
          end
          local area=w.areas[row[1]]
          local landing=area.warps[warp]
          for _,face in ipairs({"down","up","left","right"}) do
            local px,py=landing.x+delta[face][1],landing.y+delta[face][2]
            if area.open(px,py) then return cross(row[1],px,py,face) end
          end
        end
      end
      local link=y==-1 and w.area.links.north or y==w.area.height and w.area.links.south
        or x==-1 and w.area.links.west or x==w.area.width and w.area.links.east
      if link then return cross(link[1],x-link[2],y-link[3],dir)
      elseif dest or not w.area.inside(x,y) then return notice("Outside the walking area.")
      end
      local hop=w.area.ledge(x,y,dir)
      if hop then x,y=x+delta[dir][1],y+delta[dir][2] end
      if not w.area.open(x,y) then return end
      local run=w.shoes and w.area.canRun and input:isDown("b")
      a.tx,a.ty,a.jumping,a.frames=x,y,hop,hop and 32 or run and 8 or 16
      a.stepFlip=not a.stepFlip
    end
    -- Use the field bindings but keep shortcuts (including reload) out of
    -- this transient layer. The normal story stack stays underneath it.
    function w.input(event,pad)
      w.pad=pad
      if not pad then
        if event.phase=="pressed" then input:keypressed(event.key) else input:keyreleased(event.key) end
      elseif event.phase=="axis" then input:gamepadaxis(event.joystick,event.axis,event.value)
      elseif event.phase=="pressed" then input:gamepadpressed(event.joystick,event.button)
      else input:gamepadreleased(event.joystick,event.button) end
    end
    local function spot(a)
      for _,npc in ipairs(w.area.trainers) do
        if not npc.beaten and not npc.event then
          if npc.turn and (npc.turn=="any_dir" or a.x==npc.x) and
              math.abs(npc.x-a.x)+math.abs(npc.y-a.y)<=npc.sight and
              (a.x==npc.x or a.y==npc.y) then return npc end
          local d=delta[npc.face]
          for i=1,npc.sight do
            local x,y=npc.x+i*d[1],npc.y+i*d[2]
            if not w.area.open(x,y) then break end
            if a.x==x and a.y==y then return npc end
          end
        end
      end
    end
    local function trigger(a)
      local x,y=a.x,a.y
      if w.index==15 and x==14 and y==11 and not w.trainers[170].beaten then return w.trainers[170] end
      if w.index==16 then
        if y==6 and x>=20 and x<=24 and not w.trainers[w.rival].beaten then return w.trainers[w.rival] end
        if w.ticket and x==33 and (y==5 or y==7) and not w.trainers[355].beaten then return w.trainers[355] end
      end
      if w.index==18 and x>=8 and x<=12 then
        for i,id in ipairs({110,123,92,122,144,356}) do
          if y<=(i==6 and 17 or 34-3*i) and not w.trainers[id].beaten then return w.trainers[id] end
        end
      end
      return spot(a)
    end
    function w.canChallenge(npc,x,y)
      return w.area.open(x,y) and (math.abs(npc.x-x)+math.abs(npc.y-y)==1 or trigger({x=x,y=y})==npc)
    end
    w.options=w.host and {"Resume","End walk"} or {"Resume","Regroup","End walk"}
    function w.handleInput()
      if input:wasPressed("start") then
        if w.menu then w.menu=nil else w.menu=1 end
      elseif w.menu then
        if input:wasPressed("b") then w.menu=nil
        elseif input:wasPressed("down") then w.menu=w.menu%#w.options+1
        elseif input:wasPressed("up") then w.menu=(w.menu-2)%#w.options+1
        elseif input:wasPressed("a") then
          local choice=w.menu
          w.menu=nil
          if choice==#w.options then w.leaving=true end
          if choice==2 and not w.host and w.ready then regroup(w.lastHost) end
        end
      elseif w.ready and w.me.frames==0 and input:wasPressed("a") then
        local a=w.me
        local d=delta[a.face]
        local npc=w.area.trainerAt(a.x+d[1],a.y+d[2])
        if npc and npc.event and not w.host then notice("The host chooses story events.")
        elseif npc and npc.event==2 and not w.trainers[170].beaten then w.encounter=w.trainers[170]
        elseif npc and npc.id==355 and not w.ticket then notice("Visit Bill first.")
        elseif npc and npc.id==356 and not npc.beaten then w.encounter=trigger(a) or npc
        elseif npc and npc.beaten then notice(npc.name.." already defeated.")
        elseif npc then w.encounter=npc end
      end
    end
    function w.encounterKey()
      return ("%08x%08x"):format(w.visit,w.round+1)
    end
    function w.resume(message)
      w.grace,w.menu,w.encounter,w.trainer,w.wild=12,nil,nil,nil,nil
      notice(message)
    end
    local function tick()
      receive(motion.fieldPose)
      local a=w.me
      if a.frames==0 and w.ready and not w.menu then
        for _,dir in ipairs(directions) do
          if input:isDown(dir) then step(dir);break end
        end
      end
      a=w.me
      if w.advanceStep(a) then
        w.encounter=trigger(a)
        if w.host and w.index==9 and a.x==46 and a.y>=21 and a.y<=23 and w.trainers[414].beaten and not w.shoes then
          w.encounter={event=1}
        end
        if w.grace>0 then w.grace=w.grace-1
        elseif not w.encounter and w.area.wild(a.x,a.y) then
          -- Only a request. The host chooses both opponents and levels.
          if w.index==4 or love.math.random(w.index>=13 and w.index<=15 and 18 or 9)==1 then w.encounter=true end
        end
      end
    end
    local elapsed=0
    function w.update(dt)
      if w.leaving or not w.ready and love.timer.getTime()-w.waiting>15 then return "leave" end
      elapsed=elapsed+math.min(dt,.1)*60
      while elapsed>=1 and not w.encounter do tick();elapsed=elapsed-1 end
      local a=w.me
      motion.publish({walk=id,area=w.index,visit=w.visit,x=a.x,y=a.y,tx=a.tx,ty=a.ty,
        face=a.face,frames=a.frames})
      if w.encounter then
        local npc=w.encounter
        w.encounter,w.grace=false,12
        if npc~=true and npc.event then return "scene",npc.event end
        if npc~=true then return "trainer",npc end
        return "wild"
      end
    end
    view(w,game,seat)
    return w
  end
end
