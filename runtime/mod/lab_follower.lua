-- Two fixed bits of starter choreography, not reactive overlap avoidance:
-- spawn behind Red, then walk around him once when Blue's challenge begins.
local Collision=require('src.core.game3.collision')
local Objects=require('src.core.game3.objects')
local Space=require('src.core.game3.scripting.space')
local Flags=require('src.core.game3.scripting.flags')
local behind={up={0,1},down={0,-1},left={1,0},right={-1,0}}
local lanes={['g3:081692e7']=5,['g3:081692f3']=6,['g3:081692ff']=7,
 ['kanto:oak-lab-lane-3']=5,['kanto:oak-lab-lane-4']=5,['kanto:oak-lab-lane-8']=7,['kanto:oak-lab-lane-9']=7}
return function(game,world,npc,spawning)
 if not game.session or game.session.map~='FR_OAKS_LAB'then return end
 local player=world.player
 local scene=Space.store and Flags.getVar(Space.store,nil,0x4055)or 0
 local function floor(x,y)
  return Collision.inBounds(x,y)and Collision.isWalkable(x,y)and not Collision.isWater(x,y)
   and not Collision.elevationMismatchOn(Collision._mapDef,player.elevation,x,y)
 end
 if spawning then
  if scene<4 then
   local d=behind[player.facing]or behind.up;local x,y=player.cellX+d[1],player.cellY+d[2]
   if floor(x,y)then return {x=x,y=y}end
  end
  return
 end
 local vm=Space.vm;local key=vm and vm._scriptKey
 local tx=scene==3 and vm and vm:isRunning()and lanes[key]
 if not tx then npc.kantoLabRoute=nil;return end
 -- Let a committed trail step finish. Never restart interpolation or jump.
 if npc.moving then return {x=npc.targetX,y=npc.targetY}end
 local route=npc.kantoLabRoute
 if not route or route.vm~=vm or route.key~=key then
  local function clear(x,y)
   if x==tx and y==7 then return false end -- Blue's destination.
   if y==8 and x>=math.min(tx,player.cellX)and x<=math.max(tx,player.cellX)then return false end -- Red's staging path.
   if x==player.cellX and y==player.cellY then return false end
   return floor(x,y)and not Objects.blocks(x,y,nil,player.elevation)
  end
  local queue={{x=npc.cellX,y=npc.cellY,path={}}};local seen={[npc.cellX..','..npc.cellY]=true};local goal
  for i=1,300 do
   local q=queue[i];if not q then break end
   if q.x==tx and q.y==9 then goal=q.path;break end
   for _,d in ipairs({{1,0},{-1,0},{0,1},{0,-1}})do
    local x,y=q.x+d[1],q.y+d[2];local at=x..','..y
    if not seen[at]and clear(x,y)then
     seen[at]=true;local path={};for j,p in ipairs(q.path)do path[j]=p end
     path[#path+1]={x=x,y=y};queue[#queue+1]={x=x,y=y,path=path}
    end
   end
  end
  assert(goal,'No clear starter path around Red for the rival challenge')
  route={vm=vm,key=key,points=goal,index=1,x=tx,y=9};npc.kantoLabRoute=route
 end
 while route.points[route.index]and npc.cellX==route.points[route.index].x and npc.cellY==route.points[route.index].y do route.index=route.index+1 end
 return route.points[route.index]or{x=route.x,y=route.y}
end
