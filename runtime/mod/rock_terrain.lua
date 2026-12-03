local Moves=require("src.core.game3.battle.moves")
local Types=require("src.core.game3.battle.types")
local nativeMove=...
local Terrain={}

function Terrain.markPoint(w,sim,owner,attack)
  local x,y=attack.groundX,attack.groundY
  local blocked,rock=sim.wallTime(w,owner.x,owner.y,x-owner.x,y-owner.y,0)
  if blocked then
    if not rock then return end
    x,y=rock.x,rock.y
  end
  return x,y
end

function Terrain.bind(w,sim)
  w.groundMarks={}
  w.placeGround=function(owner,attack,recipe)
    local tune=sim.config(recipe)
    -- A wall between caster and mark breaks the cast. Trainers allow ranged moves through.
    local x,y=Terrain.markPoint(w,sim,owner,attack)
    if not x then return end
    w.groundMarks[#w.groundMarks+1]={x=x,y=y,owner=owner,attack=attack,recipe=recipe,
      landsAt=w.time+tune.warning_seconds}
  end
  w.breakObstacle=function(rock)
    for i,body in ipairs(w.solidBodies) do
      if body==rock then
        table.remove(w.solidBodies,i)
        sim.effect(w,rock.debris,rock.x,rock.y-5,0)
        return
      end
    end
  end
  w.hitObstacle=function(rock,recipe,attack,shot)
    local move=Moves.get(nativeMove(recipe))
    if move.category~="physical" then return false end
    -- A contact window is sampled every simulation tick. Count its impact once,
    -- while allowing each strike of a multihit or shot of a volley to connect.
    attack.obstacleHits=attack.obstacleHits or {}
    local pulse=shot or attack.pulse or 0
    if attack.obstacleHits[rock]==pulse then return false end
    attack.obstacleHits[rock]=pulse
    rock.hp=rock.hp-(move.type==Types.ID.FIGHTING and 2 or 1)
    if rock.hp<=0 then w.breakObstacle(rock)
    else sim.effect(w,rock.debris,rock.x,rock.y-5,0) end
    return true
  end
  w.hitAreaObstacles=function(x,y,radius,recipe,attack)
    local connected=false
    for i=#w.solidBodies,1,-1 do
      local rock=w.solidBodies[i]
      if rock.breakable then
        local dx,dy=rock.x-x,rock.y-y
        local blocked,obstacle=sim.wallTime(w,x,y,dx,dy,0)
        if dx*dx+dy*dy<=(radius+rock.r)^2 and (not blocked or obstacle==rock) then
          connected=w.hitObstacle(rock,recipe,attack) or connected
        end
      end
    end
    return connected
  end
end

-- Only leave a solid stone where a fighter can walk around it on either side.
-- In a doorway, or next to a trainer or another stone, the impact crumbles.
local function solidify(w,sim,mark,tune)
  local r=tune.obstacle_radius
  local clearance=r+2*math.max(w.actors[1].r,w.actors[2].r)+1
  if sim.wallTime(w,mark.x,mark.y,0,0,clearance) then return end
  for _,body in ipairs(w.solidBodies) do
    if (mark.x-body.x)^2+(mark.y-body.y)^2<(clearance+body.r)^2 then return end
  end
  -- Resolve both footprints before moving either of them. If the chosen nudge
  -- would cross the other fighter, leave the tile clear for this cast.
  local shifts={}
  for i,actor in ipairs(w.actors) do
    local dx,dy=actor.x-mark.x,actor.y-mark.y
    local distance=math.sqrt(dx*dx+dy*dy)
    if distance<r+actor.r then
      if distance<.001 then dx,dy=mark.attack.dx,mark.attack.dy
      else dx,dy=dx/distance,dy/distance end
      local travel=r+actor.r-distance+.1
      dx,dy=dx*travel,dy*travel
      for _,other in ipairs(w.actors)do if other~=actor and other.hp>0 then
      local hit=sim.circleSweep(actor.x,actor.y,dx,dy,other.x,other.y,actor.r+other.r)
      if hit and (hit>0 or (actor.x-other.x)*dx+(actor.y-other.y)*dy<0) then return end
      end end
      shifts[i]={x=actor.x+dx,y=actor.y+dy}
    end
  end
  for i,spot in pairs(shifts) do w.actors[i].x,w.actors[i].y=spot.x,spot.y end
  w.solidBodies[#w.solidBodies+1]={x=mark.x,y=mark.y,r=r,breakable=true,
    sprite=tune.stone_fx,debris=tune.debris_fx,hp=2}
end

function Terrain.step(w,sim)
  for i=#w.groundMarks,1,-1 do
    local mark=w.groundMarks[i]
    if w.time+1e-8>=mark.landsAt then
      table.remove(w.groundMarks,i)
      local tune=sim.config(mark.recipe)
      sim.effect(w,tune.debris_fx,mark.x,mark.y-5,0)
      for _,target in ipairs(w.actors)do if target~=mark.owner and target.hp>0 then
       local dx,dy=target.x-mark.x,target.y-mark.y
       if dx*dx+dy*dy<=(tune.radius+target.hurtRadius)^2 and not sim.wallTime(w,mark.x,mark.y,dx,dy,0)then
        sim.hit(w,mark.owner,target,mark.recipe,mark.x,mark.y,mark.attack)
       end
      end end
      if w.winner then return end
      w.hitAreaObstacles(mark.x,mark.y,tune.radius,mark.recipe,mark.attack)
      solidify(w,sim,mark,tune)
    end
  end
end

function Terrain.clear(w)
  w.groundMarks={}
  for i=#w.solidBodies,1,-1 do
    if w.solidBodies[i].breakable then table.remove(w.solidBodies,i) end
  end
end

return Terrain
