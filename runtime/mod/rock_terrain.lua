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

-- Temporary cover never moves a fighter. Check every site against the same
-- snapshot so adjoining hedge sections are allowed, but a second cast cannot
-- seal a gap between an existing obstacle and a wall or trainer.
local function placeCover(w,sim,attack,tune,x,y,ox,oy)
  local r,material=tune.obstacle_radius,tune.cover_material
  local largest=0
  for _,a in ipairs(w.actors) do
    if a.hp>0 and not a.withdrawn then largest=math.max(largest,a.r) end
  end
  local clearance=r+2*largest+1
  local dx,dy=x-ox,y-oy
  local length=math.sqrt(dx*dx+dy*dy)
  if length<.001 then dx,dy=attack.dx,attack.dy
  else dx,dy=dx/length,dy/length end
  local sites={}
  local function occupied(px,py)
    for _,a in ipairs(w.actors) do
      if a.hp>0 and not a.withdrawn and (px-a.x)^2+(py-a.y)^2<(r+a.r+.1)^2 then return true end
    end
  end
  local function site(along,across)
    local px,py=x+dx*along-dy*across,y+dy*along+dx*across
    if occupied(px,py) or sim.wallTime(w,ox,oy,px-ox,py-oy,0)
       or sim.wallTime(w,px,py,0,0,clearance) then return end
    for _,body in ipairs(w.solidBodies) do
      if (px-body.x)^2+(py-body.y)^2<(clearance+body.r)^2 then return end
    end
    sites[#sites+1]={x=px,y=py,r=r,material=material,breakable=true,hp=2,maxHp=2,
      life=tune.cover_seconds,remaining=tune.cover_seconds,expiresAt=w.time+tune.cover_seconds}
  end
  if material=="ice" then
    -- Leave the block on an empty mark or cut off retreat behind the target.
    site(occupied(x,y) and r+largest+4 or 0,0)
  elseif material=="stone" then
    local flank=r+largest+3
    site(0,-flank)
    site(0,flank)
  elseif material=="hedge" then
    for i=-1,1 do site(0,i*2*r) end
  end
  if #sites>0 then w.coverRevision=(w.coverRevision or 0)+1 end
  for _,body in ipairs(sites) do
    w.solidBodies[#w.solidBodies+1]=body
    if w.onCoverEvent then w.onCoverEvent(body,"rise") end
  end
end

local function response(rock,recipe,move,tune,attack,distance,reach)
  local name=(recipe.borrowedFrom or recipe.id):match(":MOVE_(.+)$")
  if name=="EXPLOSION" or name=="SELFDESTRUCT" then return 2 end
  if name=="CRUNCH" or name=="HYPER_BEAM" or name=="HORN_DRILL" then return 2 end
  if tune.revision=="stock_spit" then
    if attack.stockCount==3 then return 2 end
    if attack.stockCount==2 then return 1 end
    return
  end
  if attack.megaCharge==1 and (name=="MEGA_PUNCH" or name=="MEGA_KICK") then return 2 end
  if rock.material then
    local fire=move.type==Types.ID.FIRE and (tune.damage or 0)>0 and not tune.no_damage
    if rock.material=="ice" then
      if fire then return 2,"melt" end
      if name=="CRABHAMMER" or name=="HYPER_VOICE" or name=="IRON_TAIL" or name=="EARTHQUAKE" or name=="ROCK_SLIDE" or
          (name=="MAGNITUDE" and attack.sChargeFraction==1) then return 2 end
    elseif rock.material=="hedge" then
      if fire then return 2,"burn" end
      if name=="CUT" or name=="GUILLOTINE" or (name=="SLASH" and attack.dodgeSlash) then return 2 end
      if name=="RAZOR_LEAF" and distance and distance>=reach*tune.projectile_power_threshold then
        return 2
      end
    end
  end
  if move.category=="physical" then
    local smash=move.type==Types.ID.FIGHTING or tune.revision=="o_meteor" or tune.revision=="o_megahorn"
    return smash and 2 or 1
  end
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
  w.placeCover=function(attack,recipe,x,y,ox,oy)
    if w.winner then return end
    local tune=sim.config(recipe)
    local blocked,obstacle=sim.wallTime(w,ox,oy,x-ox,y-oy,0)
    if blocked and not obstacle then return end
    if tune.cover_material=="stone" then
      w.hitAreaObstacles(x,y,tune.radius,recipe,attack,nil,ox,oy)
    end
    if not blocked then placeCover(w,sim,attack,tune,x,y,ox,oy) end
  end
  w.breakObstacle=function(rock,kind)
    for i,body in ipairs(w.solidBodies) do
      if body==rock then
        table.remove(w.solidBodies,i)
        if rock.material then
          if w.onCoverEvent then w.onCoverEvent(rock,kind or "break") end
        else sim.effect(w,rock.debris,rock.x,rock.y-5,0) end
        return
      end
    end
  end
  w.hitObstacle=function(rock,recipe,attack,shot,distance,reach)
    local move=Moves.get(nativeMove(w.library.moves[recipe.borrowedFrom] or recipe))
    local damage,kind=response(rock,recipe,move,sim.config(recipe),attack,distance,reach)
    if not damage then return false end
    -- A contact window is sampled every simulation tick. Count its impact once,
    -- while allowing each strike of a multihit or shot of a volley to connect.
    attack.obstacleHits=attack.obstacleHits or {}
    local pulse=shot or attack.pulse or 0
    if attack.obstacleHits[rock]==pulse then return false end
    attack.obstacleHits[rock]=pulse
    rock.hp=math.max(0,rock.hp-damage)
    if rock.hp==0 then w.breakObstacle(rock,kind)
    elseif rock.material then
      if w.onCoverEvent then w.onCoverEvent(rock,"chip") end
    else sim.effect(w,rock.debris,rock.x,rock.y-5,0) end
    return true
  end
  w.hitAreaObstacles=function(x,y,radius,recipe,attack,inner,ox,oy,inShape)
    -- Snapshot visibility before breaking anything. A single pulse cannot hit
    -- a second obstacle through the first just because of list order.
    ox,oy=ox or x,oy or y
    local targets
    for _,rock in ipairs(w.solidBodies) do
      if rock.breakable then
        local d2=(rock.x-x)^2+(rock.y-y)^2
        if d2<=(radius+rock.r)^2 and (not inner or d2>=math.max(0,inner-rock.r)^2)
           and (not inShape or inShape(rock)) then
          local blocked,obstacle=sim.wallTime(w,ox,oy,rock.x-ox,rock.y-oy,0)
          if not blocked or obstacle==rock then
            targets=targets or {}
            targets[#targets+1]=rock
          end
        end
      end
    end
    local connected=false
    if targets then
      for _,rock in ipairs(targets) do
        connected=w.hitObstacle(rock,recipe,attack) or connected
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
  w.coverRevision=(w.coverRevision or 0)+1
  w.solidBodies[#w.solidBodies+1]={x=mark.x,y=mark.y,r=r,breakable=true,
    sprite=tune.stone_fx,debris=tune.debris_fx,hp=2}
end

function Terrain.step(w,sim)
  for i=#w.solidBodies,1,-1 do
    local body=w.solidBodies[i]
    if body.material and body.expiresAt then
      body.remaining=math.max(0,body.expiresAt-w.time)
      if body.remaining<=1e-8 then w.breakObstacle(body,"expire") end
    end
  end
  for i=#w.groundMarks,1,-1 do
    local mark=w.groundMarks[i]
    if w.time+1e-8>=mark.landsAt then
      table.remove(w.groundMarks,i)
      if w.onTombLanded then w.onTombLanded(mark) end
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
