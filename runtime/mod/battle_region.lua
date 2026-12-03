-- Keep the encounter on its original field session. Only combat positions and
-- collision use the larger grid, in the same placement as the field renderer.
local Map=require("src.core.game3.map")
local Connections=require("src.core.game3.connections")
local Collision=require("src.core.game3.collision")
local Moves=require("src.core.game3.field_moves")
local Ghosts=require("src.core.game3.ghosts")
local Region={}
Region.__index=Region
local cell=16

function Region.new(game)
  local maps,id=game.data.maps,game.session.map
  local root=maps[id]
  if not Moves.isOutdoors(root.mapType) or #Connections.each(root)==0 then return end
  local entries=Map.computeWorld(maps,id,math.huge,nil,nil,function(key,def) Map.ensureMidLayout(game,key,def) end)
  if #entries==0 then return end
  table.insert(entries,1,{id=id,def=root,ox=0,oy=0})
  local origins=game.fieldBackdrop and game.fieldBackdrop.origins
  local here=origins and origins[id]
  local self=setmetatable({maps={},byId={},left=0,top=0,right=0,bottom=0},Region)
  for _,p in ipairs(entries) do
    if Moves.isOutdoors(p.def.mapType) then
      local native=p.def.midLayout
      local placed=here and origins[p.id]
      if placed then p.ox,p.oy=placed.x-here.x,placed.y-here.y end
      p.w,p.h=native.trueWidth or native.width,native.trueHeight or native.height
      self.maps[#self.maps+1]=p
      self.byId[p.id]=p
      self.left,self.top=math.min(self.left,p.ox),math.min(self.top,p.oy)
      self.right,self.bottom=math.max(self.right,p.ox+p.w),math.max(self.bottom,p.oy+p.h)
    end
  end
  if #self.maps<2 then return end
  self.reach=math.max(self.right-self.left,self.bottom-self.top)
  return self
end

-- Seal portions of the perimeter without an authored connection. In particular
-- two routes touching in the backdrop do not automatically form a passage.
function Region:addEdges(p,walls)
  local openings={north={},south={},east={},west={}}
  for _,c in ipairs(Connections.each(p.def)) do
    local q=self.byId[c.map]
    if q then
      local d=c.dir
      if (d=="north" and q.oy+q.h==p.oy) or (d=="south" and q.oy==p.oy+p.h) then
        for x=math.max(0,q.ox-p.ox),math.min(p.w,q.ox+q.w-p.ox)-1 do openings[d][x]=true end
      elseif (d=="west" and q.ox+q.w==p.ox) or (d=="east" and q.ox==p.ox+p.w) then
        for y=math.max(0,q.oy-p.oy),math.min(p.h,q.oy+q.h-p.oy)-1 do openings[d][y]=true end
      end
    end
  end
  local x,y=(p.ox-self.left)*cell,(p.oy-self.top)*cell
  for _,d in ipairs({"north","south","west","east"}) do
    local horizontal=d=="north" or d=="south"
    local count=horizontal and p.w or p.h
    local start
    for i=0,count do
      if i==count or openings[d][i] then
        if start then
          local length=(i-start)*cell
          local wx=x+(horizontal and start*cell or d=="west" and -1 or p.w*cell)
          local wy=y+(not horizontal and start*cell or d=="north" and -1 or p.h*cell)
          walls[#walls+1]={x=wx,y=wy,w=horizontal and length or 1,h=horizontal and 1 or length}
          start=nil
        end
      elseif not start then start=i end
    end
  end
end

local function loadFloor(p,stage,w,elevation)
  local def=p.def
  local ox,oy=p.ox-stage.ox/cell,p.oy-stage.oy/cell
  local warps={}
  for _,warp in ipairs(def.warps or {}) do warps[warp.y*1024+warp.x]=true end
  -- Use the same event objects shown in the neighboring field, including
  -- story-flag visibility and moving NPCs' reserved destination tiles.
  local pool=Ghosts.poolOn(p.id,def)
  local objects={}
  for _,lid in ipairs(pool and pool.order or {}) do
    local npc=pool.byId[lid]
    if npc and npc.visible and not npc.hidden and not npc.passable then
      objects[npc.cellY*1024+npc.cellX]=npc
      if npc.moving then objects[npc.targetY*1024+npc.targetX]=npc end
    end
  end
  for y=0,p.h-1 do
    local run
    for x=0,p.w-1 do
      local id=(oy+y)*stage.columns+ox+x
      local free,wet,ridge=Collision.battleTerrainOn(p.id,def,x,y,elevation,warps[y*1024+x])
      if wet then stage.water[id]=true end
      if ridge then stage.ledges[id]=ridge end
      local npc=objects[y*1024+x]
      if npc and free then
        local body={x=(ox+x+.5)*cell,y=(oy+y+.5)*cell,r=6,eventObject=npc}
        if (tonumber(npc.trainerType) or 0)>0 then
          body.trainerCrossing=true
          stage.trainerCrossings[#stage.trainerCrossings+1]=body
        end
        w.solidBodies[#w.solidBodies+1]=body
        if body.trainerCrossing then stage.passable[id]=true end
      elseif free then stage.passable[id]=true end
      if free then run=nil
      elseif run then run.w=run.w+cell
      else
        run={x=(ox+x)*cell,y=(oy+y)*cell,w=cell,h=cell}
        w.walls[#w.walls+1]=run
      end
    end
  end
end

function Region:attach(stage,w,elevation)
  self.elevation=elevation
  self.pending={}
  for i,p in ipairs(self.maps) do
    self:addEdges(p,w.walls)
    if i>1 then
      -- An unopened map still stops long-range rays and teleports.
      p.cover={unloaded=true,x=(p.ox-self.left)*cell,y=(p.oy-self.top)*cell,w=p.w*cell,h=p.h*cell}
      w.walls[#w.walls+1]=p.cover
      self.pending[#self.pending+1]=p
    end
  end
  self:approach(stage,w)
end

function Region:approach(stage,w)
  for i=#self.pending,1,-1 do
    local p=self.pending[i]
    local r=p.cover
    for _,a in ipairs(w.actors) do
      if a.hp>0 and not a.withdrawn and a.x>=r.x-192 and a.y>=r.y-192 and
          a.x<=r.x+r.w+192 and a.y<=r.y+r.h+192 then
        for j,wall in ipairs(w.walls) do if wall==r then table.remove(w.walls,j);break end end
        loadFloor(p,stage,w,self.elevation)
        table.remove(self.pending,i)
        break
      end
    end
  end
end
return Region
