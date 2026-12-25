-- Native encounter slots select the wildlife. The map's metatiles define where
-- each individual can actually walk or swim, including the path to a lure.
local Collision=require('src.core.game3.collision')
local Encounters=require('src.core.game3.encounters')
local Objects=require('src.core.game3.objects')
local H={}
local landWeights={20,20,10,10,10,10,5,5,4,4,1,1}
local waterWeights={60,30,5,4,1}
local rodWeights={{70,30},{60,20,20},{40,40,15,4,1}}
function H.new(map,policy,session)
  local t=assert(Encounters.tableFor(map),'missing Safari encounter table: '..map)
  local h={w=Collision._widthCells,h=Collision._heightCells,cells={},land={},water={},pools={land={},water={}}}
  -- The habitat lasts for a visit. Check the current period at each spawn.
  function h.weights(p) return policy.activeWeights(p,session) end
  local function pool(area,weights,method,biome,first)
    if not area then return end
    local source=area.slots or area.mons or area
    if #source==0 then return end
    local p={map=map,method=method,slots={},weights={}}
    for i,weight in ipairs(weights) do
      local row=source[math.min(#source,(first or 1)+i-1)]
      if row then p.slots[i],p.weights[i]=row,weight end
    end
    policy.resolvePool(p,session)
    table.insert(h.pools[biome],p)
  end
  pool(t.land or t.grass,landWeights,'land','land')
  pool(t.water or t.surf,waterWeights,'water','water')
  local at=1
  for i,weights in ipairs(rodWeights) do
    pool(t.fishing,weights,'rod'..(i-1),'water',at)
    at=at+#weights
  end
  for y=0,h.h-1 do for x=0,h.w-1 do
    local id=y*h.w+x+1
    local water=Collision.isWater(x,y)
    if (water or Collision.isWalkable(x,y)) and not Collision.warpAt(x,y) and not Objects.at(x,y)
        and not Collision.ledgeFacings(x,y) then
      local biome=water and 'water' or 'land'
      h.cells[id]={id=id,x=x*16+8,y=y*16+8,biome=biome,neighbors={},elevation=Collision.elevationAt(x,y)}
      if water or Collision.isGrass(x,y) or Encounters.terrainAt(x,y)=='land' then
        table.insert(h[biome],h.cells[id])
      end
    end
  end end
  for id,c in pairs(h.cells) do
    for _,offset in ipairs({1,-1,h.w,-h.w}) do
      local n=h.cells[id+offset]
      if n and n.biome==c.biome and math.abs(n.x-c.x)<=16
          and not Collision.elevationMismatchOn(Collision._mapDef,c.elevation,math.floor(n.x/16),math.floor(n.y/16)) then
        table.insert(c.neighbors,n.id)
      end
    end
  end
  return h
end
function H.cell(h,x,y)
  local tx,ty=math.floor(x/16),math.floor(y/16)
  if tx>=0 and tx<h.w and ty>=0 and ty<h.h then return h.cells[ty*h.w+tx+1] end
end
local function connected(from,to)
  if not from or not to then return false end
  for _,id in ipairs(from.neighbors) do if id==to.id then return true end end
  return false
end
-- Walk a ray through the habitat graph. At a diagonal corner both adjoining
-- tiles must be clear, so a wander leg cannot cut across a bank or rock.
function H.ahead(h,x,y,heading,distance)
  local from=H.cell(h,x,y)
  if not from then return end
  local dx,dy=math.cos(heading),math.sin(heading)
  local clear=0
  for step=2,distance+4,2 do
    local to=H.cell(h,x+dx*step,y+dy*step)
    if to~=from then
      if not to then break end
      if from.x~=to.x and from.y~=to.y then
        local sideX,sideY=H.cell(h,to.x,from.y),H.cell(h,from.x,to.y)
        if not (connected(from,sideX) and connected(sideX,to) and
            connected(from,sideY) and connected(sideY,to)) then break end
      elseif not connected(from,to) then break end
      from=to
    end
    clear=step
  end
  local reach=math.min(distance,clear-3)
  if reach>=12 then return x+dx*reach,y+dy*reach end
end
function H.roll(h,biome,random)
  local pools=h.pools[biome]
  if #pools==0 then return end
  local p=pools[1+math.floor(random()*#pools)]
  local weights=h.weights(p)
  local total=0
  for _,v in ipairs(weights) do total=total+v end
  local ticket=random()*total
  for i,row in ipairs(p.slots) do
    ticket=ticket-weights[i]
    if ticket<0 then
      local lo=row.minLevel or row.level or row[2] or 5
      local hi=row.maxLevel or row.level or row[3] or lo
      return row.species or row[1],lo+math.floor(random()*(hi-lo+1))
    end
  end
end
-- Breadth-first routing. score returns a preference for a reachable cell and
-- optionally requests an early stop (for a specific bait or the first exit).
function H.route(h,x,y,depth,score)
  local start=H.cell(h,x,y)
  if not start then return end
  local queue,parent,steps={start.id},{[start.id]=0},{[start.id]=0}
  local best,bestScore
  local i=1
  while queue[i] do
    local id=queue[i];i=i+1
    local d=steps[id]
    local v,done=score(h.cells[id],d)
    if v and (not bestScore or v>bestScore) then best,bestScore=id,v end
    if done then break end
    if d<depth then
      for _,n in ipairs(h.cells[id].neighbors) do
        if not steps[n] then
          parent[n],steps[n]=id,d+1;queue[#queue+1]=n
        end
      end
    end
  end
  if not best then return end
  local path,goal={},best
  while best~=start.id do table.insert(path,1,best);best=parent[best] end
  return path,goal
end
-- The first edge tile visited by breadth-first search has the shortest walk.
-- For a landlocked patch or enclosed pond, minimize the gap from the whole
-- tile to the visible rectangle's perimeter, breaking ties by walking distance.
function H.escapeRoute(h,x,y,view)
  local left,top,right,bottom=view.x,view.y,view.x+view.w,view.y+view.h
  return H.route(h,x,y,h.w*h.h,function(c)
    local dx=math.max(left-c.x,c.x-right)
    local dy=math.max(top-c.y,c.y-bottom)
    local distance
    if dx<=0 and dy<=0 then
      distance=math.max(0,-math.max(dx,dy)-8)
    else
      distance=math.sqrt(math.max(0,dx-8)^2+math.max(0,dy-8)^2)
    end
    return -distance,distance==0
  end)
end
return H
