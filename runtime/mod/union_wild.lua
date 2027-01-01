-- Shared wild and trainer encounters. Both simulations rebuild the same
-- opponents, with fresh actor identities on replacement.
local Pokemon=require("src.core.game3.pokemon")
local Catching=require("src.core.game3.battle.catching")
local Wild={}
local otherWild={[3]=4,[4]=3}
function Wild.announce(s,actor)
  s.reinforcements=s.reinforcements or {}
  s.reinforcements[#s.reinforcements+1]=actor
end

local function sendOut(s,api,i,slot)
  local w,mon=s.world,s.opponents[slot]
  local old=w.actors[i]
  local a=api.kernel.sim.new(api.library).actors[2]
  a.id,a.team=i,2
  if old then
    api.leave(s,old)
    a.x,a.y=old.x,old.y
    a.invulnerable,a.firstIncomingCast=.35,w.nextAttack
  else
    local spawn=s.ground.spawns[i]
    a.x,a.y=spawn.x,spawn.y
  end
  w.actors[i]=a
  local name=api.bind(s,a,mon)
  if not old then a.cooldowns={} end
  s.sides[i]={slot=1,rosterIndex=slot,team={mon},name=name,
    brain=api.wild.new(a,w.time,s.opponentSeed+slot+2,s.tuning)}
  s.deployed=slot
  if old then
    api.kernel.sim.move(w,a,0,0)
    Wild.announce(s,a)
  end
  if i==3 then s.foe,s.enemyName=mon,name end
end

-- Fixed encounter windows for the original route walkthrough. In a
-- story session the host sends the window and its native terrain.
local courts={
  FR_ROUTE_1={10,6,12,9},FR_ROUTE_2={2,56,12,7},FR_VIRIDIAN_FOREST={10,55,12,7},
  FR_PEWTER_CITY_GYM={3,4,12,9},FR_ROUTE_3={35,9,12,7},FR_ROUTE_4={75,11,12,7},
  FR_MT_MOON_1F={24,2,12,8},FR_MT_MOON_B1F={15,2,12,7},FR_MT_MOON_B2F={17,26,12,7},
  FR_CERULEAN_CITY={8,17,12,7},FR_CERULEAN_CITY_GYM={2,6,12,9},
  FR_ROUTE_24={2,9,12,7},FR_ROUTE_25={32,3,12,7},
}

-- Keep both sides on the same connected floor, even when a cliff or a
-- building divides the window. Visit cells in a fixed order on both peers.
local function connected(tiles,cols,rows)
  local seen,largest={},{}
  for first=0,cols*rows-1 do
    if tiles[first]>0 and not seen[first] then
      local group={first}
      seen[first]=true
      local function visit(i)
        if not seen[i] and tiles[i] and tiles[i]>0 then
          group[#group+1],seen[i]=i,true
        end
      end
      for _,i in ipairs(group) do
        if i%cols>0 then visit(i-1) end
        if i%cols<cols-1 then visit(i+1) end
        visit(i-cols)
        visit(i+cols)
      end
      if #group>#largest then largest=group end
    end
  end
  return largest
end

local function court(s,rules,sim)
  local g,w=s.ground,s.world
  local info=rules.encounter or rules.wild
  local x,y,cols,rows=unpack(assert(info.court or courts[rules.map]))
  g.ox,g.oy,g.columns,g.rows=x*16,y*16,cols,rows
  g.behaviorAt=info.behaviorAt or rules.behaviorAt
  w.w,w.h,w.walls=cols*16,rows*16,{}
  local tile=info.battleTile or rules.battleTile
  local tiles={}
  for i=0,cols*rows-1 do
    tiles[i]=tile and tile(x+i%cols,y+math.floor(i/cols)) or 1
  end
  local floor=connected(tiles,cols,rows)
  g.passable={}
  for _,i in ipairs(floor) do g.passable[i]=true end
  for j=0,rows-1 do
    local wall
    for i=0,cols-1 do
      if g.passable[j*cols+i] then wall=nil
      elseif wall then wall.w=wall.w+16
      else
        wall={x=i*16,y=j*16,w=16,h=16}
        w.walls[#w.walls+1]=wall
      end
    end
  end

  -- Prefer the usual lanes. Keep trainers on dry land and leave clearance
  -- around the Pokémon when a wall cuts across a starting position.
  local used={}
  local function place(tx,ty,trainer)
    local best,point=math.huge
    local function consider(px,py,i)
      local score=(px-tx)^2+(py-ty)^2
      if trainer and tiles[i]~=1 then score=score+1e5 end
      if not trainer then
        if sim.wallTime(w,px,py,0,0,11) then score=score+1e5 end
        -- A long detour around a wall can leave the sides fighting in
        -- different rooms. Prefer an open lane to both allied leads.
        if g.spawns then
          for side=1,2 do
            local a=g.spawns[side]
            if sim.wallTime(w,px,py,a.x-px,a.y-py,7) then score=score+50000 end
          end
        end
      end
      for _,p in ipairs(used) do
        local d=(px-p.x)^2+(py-p.y)^2
        if d<16^2 then score=score+1e6
        elseif d<24^2 then score=score+(24^2-d)*50 end
      end
      if score<best then best,point=score,{x=px,y=py} end
    end
    local target=math.floor(ty/16)*cols+math.floor(tx/16)
    if not trainer and g.passable[target] then consider(tx,ty,target) end
    for _,i in ipairs(floor) do
      local px,py=i%cols*16,math.floor(i/cols)*16
      consider(px+8,py+8,i)
      -- A two-tile passage has more room for a large Pokémon on the
      -- seam between the four open cells than at any tile center.
      if not trainer and px>0 and g.passable[i-1] and g.passable[i-cols] and g.passable[i-cols-1] then
        consider(px,py,i)
      end
    end
    used[#used+1]=point
    return point
  end
  local top,bottom=w.h/2-30,w.h/2+30
  g.spawns={place(44,top),place(44,bottom)}
  g.spawns[3]=place(w.w-44,#s.opponents==1 and w.h/2 or top)
  if #s.opponents>1 then g.spawns[4]=place(w.w-44,bottom) end
  g.posts={place(16,top,true),place(16,bottom,true)}
  if rules.encounter then g.posts[3]=place(w.w-16,w.h/2,true) end
  g.trainer=g.posts[1]
end

function Wild.stage(s,api,seed,rules)
  local w=s.world
  s.cleared,s.throws,w.coinsCollected={},{},{0,0}
  s.throwPriority,s.opponentSeed=seed%2+1,seed
  s.game.session.map=rules.map
  if rules.encounter then
    s.coopTrainer=rules.encounter.id
    s.opponents,s.tuning=api.trainers.roster(rules.encounter,api,seed,s.team)
  else
    s.shuffled=rules.wild.shuffled
    s.unique,s.uncatchable,s.wet=rules.wild.unique,rules.wild.uncatchable,rules.wild.wet
    s.opponents={}
    for slot,row in ipairs(rules.wild) do
      local mon={species=Pokemon.speciesFromNational(row.species),level=row.level,metLevel=row.level,
        personality=row.personality or seed+slot+2,item=0,ivs=row.ivs or {hp=15,atk=15,def=15,spa=15,spd=15,spe=15},
        status=row.status,isShiny=row.isShiny}
      Pokemon.applyStats(mon)
      mon.fieldMaxHp=mon.maxHp
      if rules.wild.legendary then
        mon.level=math.min(100,mon.level+2)
        Pokemon.applyStats(mon)
        mon.maxHp=math.ceil(mon.maxHp*1.75)
      end
      mon.hp=math.min(mon.maxHp,math.ceil((row.hp or mon.fieldMaxHp)*mon.maxHp/mon.fieldMaxHp))
      mon.unionMoves=api.enemyMoves(mon)
      s.opponents[slot]=mon
    end
  end
  court(s,rules,api.kernel.sim)
  -- Only the players opt into partner damage. Foes keep their team protection.
  w.protectedTeams={[1]=not rules.friendlyFire,[2]=true}
  w.target=function(a) return api.kernel.sim.target(w,a) end
  for slot=1,math.min(2,#s.opponents) do sendOut(s,api,slot+2,slot) end
end

-- Only record the simulation outcome. Both the confirmed and rewindable
-- worlds run this code, neither has access to the player's save or Bag.
local function clear(s,a,ball)
  local entry={slot=s.sides[a.id].rosterIndex or a.id-2,participants={s.sides[1].participants,s.sides[2].participants}}
  if ball then
    entry.owner,entry.ball,entry.hp,entry.status=ball.owner,ball.itemId,a.hp,ball.status
  end
  s.cleared[#s.cleared+1]=entry
  a.withdrawn,a.hp,a.attack,a.dodge=true,0,nil,nil
end

function Wild.attempt(s,api,i)
  local w,side=s.world,s.sides[i]
  local bag,id=side.bag,side.kit[side.index]
  local player=w.actors[i]
  local a=w.actors[player.selectedTarget]
  if player.hp<=0 or a.hp<=0 or w.time<side.itemReady then return end
  local function message(text) side.notice,side.untilAge=text,s.age+1.6 end
  if s.uncatchable then return message("Cannot catch this opponent.") end
  if s.unique and i~=1 then return message("Only the host can catch it.") end
  if not id then return message("No usable balls.") end
  if bag.free==0 then return message("Party and PC full.") end
  for _,ball in ipairs(s.throws) do
    if ball.actor==a then return message("Partner is throwing.") end
  end
  local mon=s.opponents[a.id-2]
  mon.hp=a.hp
  local target={species=mon.species,mon=mon,status=api.conditions.fieldStatus(a),
    type1=a.battler.type1,type2=a.battler.type2}
  local battle={wild=true,singleWild=s.unique,terrain=s.wet and "water" or "land",turn=1+math.floor(w.time/5)}
  local owner={dex=bag.dex,modData={kantoWildShuffle=s.shuffled or nil}}
  local caught,shakes=Catching.tryCatch(id,target,battle,owner,function(lo,hi)
    return lo+math.floor(api.kernel.behaviors.random(w)*(hi-lo+1))
  end)
  side.notice=nil
  s.throws[#s.throws+1]={owner=i,itemId=id,actor=a,status=target.status,caught=caught,
    origin=s.ground.posts[i],shakes=math.min(3,shakes)}
  return true
end

-- Freeze combat during the throw, as in solo play.
function Wild.capture(s)
  local ball=s.throws[1]
  if not ball then return false end
  local a=ball.actor
  if not ball.start then
    ball.start,s.ball=s.age,ball
    if s.audio then s.audio:cue("capture_throw",a,{role="capture"}) end
  end
  local age=s.age-ball.start
  local resultAt=.8+ball.shakes*.42
  if s.audio then
    if age>=.36 and not ball.opened then
      ball.opened=true
      s.audio:cue("capture_open",a,{role="capture"})
    end
    local shake=math.floor((age-.8)/.42)+1
    if shake>0 and shake<=ball.shakes and shake~=ball.lastShake then
      ball.lastShake=shake
      s.audio:cue("capture_shake",a,{role="capture"})
    end
  end
  ball.angle=age<.36 and 2*math.pi*age/.36 or
    age>.8 and age<resultAt and .32*math.sin(2*math.pi*(age-.8)/.42) or 0
  if age>=resultAt and not ball.revealed then
    ball.revealed,ball.broken=true,not ball.caught
    if s.audio then s.audio:cue(ball.caught and "capture_click" or "capture_open",a,{role="capture"}) end
  end
  if age<resultAt+.65 then return true end
  if ball.caught then
    clear(s,a,ball)
    local bag=s.sides[ball.owner].bag
    bag.free=bag.free-1
    s.opponents[a.id-2].hp=0
  end
  s.ball=nil
  table.remove(s.throws,1)
  s.throwPriority=3-ball.owner
  local lost={}
  for i,actor in ipairs(s.world.actors) do lost[i]=actor.hp<=0 end
  return true,Wild.resolve(s,lost)
end

function Wild.target(w,a,id)
  id=id or otherWild[a.selectedTarget]
  if not w.actors[id] or w.actors[id].hp<=0 then id=otherWild[id] end
  a.suspendedLock,a.phaseLock=nil,nil
  a.selectedTarget,a.lockTarget=id,id
end

function Wild.inputs(s,api,inputs,step)
  for i=3,#s.world.actors do
    local a=s.world.actors[i]
    if a.hp>0 then
      api.stamina.recover(a,step)
      inputs[i]=api.wild.input(s,a,s.sides[i].brain)
    end
  end
end

function Wild.resolve(s,lost,api)
  local w=s.world
  local defeated=lost[1] and lost[2]
  for i=3,#w.actors do
    if lost[i] and not w.actors[i].withdrawn then
      clear(s,w.actors[i])
      if not defeated and s.coopTrainer and s.deployed<#s.opponents then
        sendOut(s,api,i,s.deployed+1)
        -- The faint cleared locks on the old actor. The same field slot
        -- now holds a different opponent, so reacquire it for each ally
        -- who was targeting that slot, even on a double knockout.
        for seat=1,2 do
          local ally=w.actors[seat]
          if ally.hp>0 and ally.selectedTarget==i then Wild.target(w,ally,i) end
        end
        lost[i]=false
      end
    end
  end
  if lost[3] and (not w.actors[4] or lost[4]) then return defeated and 0 or 1,"knockout" end
  if defeated then return 2,"knockout" end
  -- A simultaneous faint may have ended the active round even though
  -- a trainer still has reserves. Replacement is handled by the caller.
  w.winner=nil
  for i,a in ipairs(w.actors) do
    if lost[i] then a.withdrawn=true end
    if i<=2 and lost[a.selectedTarget] then Wild.target(w,a) end
  end
end
return Wild
