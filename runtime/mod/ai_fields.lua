-- Public field snapshots and conservative tactical estimates. These never run
-- native hit/status hooks or inspect an opponent's loadout, items or passives.
return function(K,M)
 local F={};local S=K.sim;local Chart=require('src.core.game3.battle.types');local Types=Chart.ID
 local specs={
  q_spore={kind='spore',radius=40,duration=4},
  rain={kind='rain',duration=10,weather=true},
  mist={kind='mist',radius=34,duration=6.5},
  mud_patch={kind='mud',radius=36,duration=math.huge},
  s_water={kind='water',radius=36,duration=7},
  s_gas={kind='gas',radius=30,duration=5},
  s_smog={kind='smog',radius=42,duration=2},
  sandstorm={kind='sandstorm',radius=52,duration=8},
 }
 local function typed(a,kind)
  local b=a.battler or a;return b.type1==Types[kind] or b.type2==Types[kind]
 end
 local function sandImmune(a)return typed(a,'ROCK') or typed(a,'GROUND') or typed(a,'STEEL')end
 local function vulnerable(a,element)
  local b=a.battler or a;return Chart.effectiveness(Types[element],b.type1,b.type2)>0
 end
 local function age(w,o,future)return math.max(0,w.time-o.at)+(future or 0)end
 local function alive(w,o,f,future)return f.remaining>age(w,o,future) end
 local function geometry(w,f)
  if not f.walls then return false end
  local r=f.radius;local clear=f.x-r>0 and f.y-r>0 and f.x+r<w.w and f.y+r<w.h
  if clear then for _,wall in ipairs(w.walls)do
   if wall.x<=f.x+r and wall.x+wall.w>=f.x-r and wall.y<=f.y+r and wall.y+wall.h>=f.y-r then clear=false;break end
  end end
  if clear then for _,body in ipairs(w.solidBodies or {})do
   if body.breakable and math.abs(body.x-f.x)<=r+body.r and math.abs(body.y-f.y)<=r+body.r then clear=false;break end
  end end
  return not clear and S.coverQuery(w,f.x,f.y,r,0) or false
 end
 function F.prepare(w,o)
  -- The caller owns a fresh decision context. Queries cannot survive a
  -- decision or hide later wall/breakable-cover changes behind an old cache.
  o.fieldGeometry={}
  for _,f in ipairs(o.fields or {})do o.fieldGeometry[f]=geometry(w,f)end
 end
 local function contains(w,f,x,y,cache)
  if (x-f.x)^2+(y-f.y)^2>f.radius^2 then return false end
  if not f.walls then return true end
  if cache and cache[f]~=nil then local query=cache[f];return not query or not query(x-f.x,y-f.y)end
  return not S.wallTime(w,f.x,f.y,x-f.x,y-f.y,0)
 end
 F.contains=contains
 function F.describe(d)
  local t=d.tune;local spec=specs[t.revision]
  if t.weather=='sun' or t.weather=='hail' then spec={kind=t.weather,duration=6,weather=true}end
  if not spec then return end
  d.field={};for k,v in pairs(spec)do d.field[k]=v end
  if spec.kind=='sandstorm' then d.field.radius=t.radius;d.field.duration=t.ground_seconds end
  d.self=true;d.ranged=false;d.duration=spec.duration
 end
 function F.observe(s,a,target,o)
  local w=s.world;o.fields={};o.weather=nil
  if w.weather then o.weather={kind=w.weather.name,remaining=w.weather.remaining}end
  local function add(f,kind,walls,remaining)
   if M.distance(a.x,a.y,f.x,f.y)>160+f.radius then return end
   o.fields[#o.fields+1]={kind=kind,x=f.x,y=f.y,radius=f.radius,remaining=remaining,
    own=f.owner==a,foe=f.owner==target,walls=walls,statsSuppressed=not not f.statsSuppressed,
    -- Own exposure is known. Never copy the enemy's admission/decoy rolls.
    attempted=not not (f.attempted and f.attempted[a]),
    exposure=kind=='spore' and (f.exposure[a] or 0) or nil,
    checkIn=kind=='smog' and (f.checked and -1 or .5-f.age) or nil}
  end
  for _,f in ipairs(w.sGroundFields or {})do add(f,f.kind,true,f.duration-f.age)end
  for _,f in ipairs(w.mistClouds or {})do add(f,'mist',false,f.duration-f.age)end
  for _,f in ipairs(w.qSporePatches or {})do add(f,'spore',true,f.duration-f.age)end
  for _,f in pairs(w.mudPatches or {})do add(f,'mud',false,math.huge)end
  table.sort(o.fields,function(f,g)
   local fd,gd=M.distance(a.x,a.y,f.x,f.y),M.distance(a.x,a.y,g.x,g.y)
   if fd~=gd then return fd<gd end
   if f.kind~=g.kind then return f.kind<g.kind end
   if f.x~=g.x then return f.x<g.x end
   if f.y~=g.y then return f.y<g.y end
   return f.remaining>g.remaining
  end)
 end
 function F.weather(w,o,future)
  return o.weather and alive(w,o,o.weather,future) and o.weather.kind or nil
 end
 function F.active(w,a,o,d)
  if d.field.weather then return F.weather(w,o,0)==d.field.kind and o.weather.remaining-age(w,o) or 0 end
  local left=0
  for _,f in ipairs(o.fields or {})do
   if f.own and f.kind==d.field.kind and not f.statsSuppressed and contains(w,f,a.x,a.y,o.fieldGeometry) then left=math.max(left,f.remaining-age(w,o))end
  end
  return left
 end
 local function weatherScale(kind,element)
  if kind=='rain' then return element=='WATER' and 1.25 or element=='FIRE' and .8 or 1 end
  if kind=='sun' then return element=='FIRE' and 1.25 or element=='WATER' and .75 or 1 end
  return 1
 end
 function F.damageScale(w,a,o,d,future,x,y)
  local scale=weatherScale(F.weather(w,o,future),d.type)
  local mist,shield,guard=false,false,1
  for _,f in ipairs(o.fields or {})do if alive(w,o,f,future) then
   if f.kind=='mist' and not f.statsSuppressed and d.category=='special' then
    if f.own and contains(w,f,x or a.x,y or a.y,o.fieldGeometry) then mist=true end
    if f.foe and contains(w,f,o.x,o.y,o.fieldGeometry) then shield=true end
   elseif (f.kind=='water' and d.type=='FIRE' or f.kind=='mud' and d.type=='ELECTRIC') and contains(w,f,o.x,o.y,o.fieldGeometry) then
    guard=.5
   end
  end end
  -- Native shields do not stack copies of the same effect.
  return scale*(mist and 1.25 or 1)*(shield and .8 or 1)*guard
 end
 function F.weatherHazard(w,a,o,future)
  return F.weather(w,o,future)=='hail' and not typed(a,'ICE') and .65 or 0
 end
 function F.position(s,a,o,x,y,future)
  local w=s.world;local benefit,hazard,reason=0,0,nil;local rewards,risks={},{}
  local mistUseful
  local elapsed=age(w,o,future)
  for _,f in ipairs(o.fields or {})do if f.kind~='spore' and alive(w,o,f,future) and contains(w,f,x,y,o.fieldGeometry) then
   local gain,risk,why=0,0,nil
   if f.kind=='water' and o.attackType=='FIRE' and o.attackDamaging~=false and vulnerable(a,'FIRE') then gain=.9;why='Shelter in Water Sport'
   elseif f.kind=='mud' and o.attackType=='ELECTRIC' and o.attackDamaging~=false and vulnerable(a,'ELECTRIC') then gain=.9;why='Shelter in Mud Sport'
   elseif f.kind=='mist' then
    if f.own and not f.statsSuppressed then
     if mistUseful==nil then
      mistUseful=o.attackCategory=='special' and o.attackDamaging~=false
      for _,key in ipairs(a.moves)do
       local recipe=w.library.moves[key]
       if recipe and recipe.category=='special' and (S.config(recipe).damage or 0)>0 then mistUseful=true;break end
      end
     end
     if mistUseful then gain=.55;why='Fight from own Mist' end
    elseif not f.own then risk=.65 end
   elseif f.kind=='sandstorm' and not sandImmune(a) then risk=.45
   elseif (f.kind=='gas' or f.kind=='smog') and not f.own and not f.attempted
    and (f.kind~='smog' or f.checkIn>=elapsed) and M.remaining(a,'poison',future)<1
    and M.remaining(a,'protect',future)<=0 and M.remaining(a,'safeguard',future)<=0 then risk=1.6 end
   rewards[f.kind]=math.max(rewards[f.kind] or 0,gain);risks[f.kind]=math.max(risks[f.kind] or 0,risk)
   if gain>0 then reason=why end
  end end
  for _,n in pairs(rewards)do benefit=benefit+n end
  for _,n in pairs(risks)do hazard=hazard+n end
  return benefit,hazard,reason
 end
 -- Spore is a continuous-exposure admission, not continuous damage. Keep
 -- forecast state private; the native field owns attempts, shields and sleep.
 function F.risk(s,a,o,state,x,y,ex,ey,t0,t1,evading,guarding,contact)
  local total=0;local w=s.world
  if not state.active then
   state.active={};state.geometry=o.fieldGeometry or {};local box=state.bounds
   for _,f in ipairs(o.fields or {})do
    if f.kind=='spore' and not f.own and not f.attempted and alive(w,o,f,t0)
     and (not box or f.x+f.radius>=box.minX and f.x-f.radius<=box.maxX and f.y+f.radius>=box.minY and f.y-f.radius<=box.maxY)then
     state.active[#state.active+1]={field=f,exposure=f.exposure or 0}
     if state.geometry[f]==nil then state.geometry[f]=geometry(w,f)end
    end
   end
  end
  local i=1
  while i<=#state.active do
    local v=state.active[i];local f=v.field
    if alive(w,o,f,t0)then
     local dt=math.min(t1-t0,f.remaining-age(w,o,t0))
     -- Both endpoints must remain in the patch. A crossing cannot inherit
     -- time spent outside; sub-step edge error stays bounded by the .1 s grid.
     local inside
     if v.x==x and v.y==y then inside=v.inside else inside=contains(w,f,x,y,state.geometry)end
     v.x,v.y,v.inside=x,y,inside
     local finish=inside
     if inside and (ex~=x or ey~=y)then finish=contains(w,f,ex,ey,state.geometry);v.x,v.y,v.inside=ex,ey,finish end
     if inside and finish and not evading((t0+t1)/2)then
      local at=t0+math.max(0,.45-v.exposure);v.exposure=v.exposure+dt
      if v.exposure>=.45 then
       v.attempted=true
       if not guarding(at) and M.effects.statusUseful(a,{status='sleep',status_duration=2.75},at)then
        total=total+2.4;contact(at,2.4,{category='status',damaging=false,utilityDecoy=true,delivery='field'})
       end
      end
     else v.exposure=0 end
    else v.attempted=true end
    if v.attempted then table.remove(state.active,i)else i=i+1 end
  end
  return total
 end
 function F.points(s,a,o,add)
  local used,count={},0
  for _,f in ipairs(o.fields or {})do if alive(s.world,o,f,0) then
   local id=f.kind..':'..math.floor(f.x/16)..':'..math.floor(f.y/16)
   if not used[id] then
    used[id]=true;count=count+1;if count>6 then break end
    add(f.x,f.y)
    local nx,ny=S.normalize(a.x-f.x,a.y-f.y)
    if nx==0 and ny==0 then nx=1 end
    add(f.x+nx*(f.radius+a.r+4),f.y+ny*(f.radius+a.r+4))
    for i=0,3 do local angle=i*math.pi/2;add(f.x+math.cos(angle)*f.radius*.6,f.y+math.sin(angle)*f.radius*.6)end
   end
  end end
 end
 local function followup(w,a,o,d,descs,reserve,distance,travel,scale)
  local best,key=0,nil
  for _,f in ipairs(descs)do if M.available(w,a,f) and not f.field and f.damage>0 and a.stamina>=d.cost+f.cost+reserve then
   local gap=math.max(0,distance-f.reach-(o.hurtRadius or 8)+2)/math.max(1,a.speed)
   local wait=math.max(gap,(a.cooldowns[f.key] or 0)-travel-d.startup-d.recovery)
   local life=d.duration-d.recovery-wait-f.startup
   local contact=travel+d.startup+d.recovery+wait+f.startup+(f.kind=='projectile' and distance/math.max(1,f.tune.speed or 120) or 0)
   local value=f.damage/10*math.min(2,M.matchup(f,o,a,contact,w.time))*scale(f)*math.min(1,life/3)
   if life>.3 and value>best then best,key=value,f.key end
  end end
  return best,key
 end
 function F.value(w,a,o,d,descs,travel,reserve,settings,distance,site)
  local f=d.field;local x,y=site and site.x or a.x,site and site.y or a.y
  distance=distance or M.distance(x,y,o.x,o.y)
  local future=travel+d.startup;local elapsed=age(w,o,future)
  if f.weather then
   if F.weather(w,o,future)==f.kind and o.weather.remaining-elapsed>1 then return nil,'Weather already effective' end
   local old=F.weather(w,o,future)
   -- Compare the best affordable attack before/after the change. Taking only
   -- positive deltas would overlook weakening our existing best attack.
   local before=followup(w,a,o,d,descs,reserve,distance,travel,function(shot)return weatherScale(old,shot.type)end)
   local after,key=followup(w,a,o,d,descs,reserve,distance,travel,function(shot)return weatherScale(f.kind,shot.type)end)
   local value=(after-before)*(f.duration>=8 and 2.5 or 2)
   if value<=0 then key=nil end
   local threat=o.attackDamaging~=false and o.attackType
   local defense=threat and (weatherScale(old,threat)-weatherScale(f.kind,threat))*3 or 0
   if f.kind=='hail' then value=value+(not typed(o,'ICE') and 1.35 or 0)-(not typed(a,'ICE') and 1.65 or 0)end
   if old=='hail' and not typed(a,'ICE') then defense=defense+.65 end
   value=value*settings.follow+defense
   if value<=.2 then return nil,'No favorable weather exchange' end
   return .4+value,nil,key
  end
  local fresh={x=x,y=y,radius=f.radius,walls=f.kind~='mist' and f.kind~='mud'}
  local inside=contains(w,fresh,o.x,o.y)
  for _,old in ipairs(o.fields or {})do
   local replaces=old.kind==f.kind and (old.own or f.kind=='sandstorm' or f.kind=='water' or f.kind=='mud')
   if replaces and old.remaining-elapsed>1 and contains(w,old,x,y)
    and (f.kind~='mist' or not old.statsSuppressed)
    and (f.kind~='gas' and f.kind~='smog' and f.kind~='sandstorm' and f.kind~='spore' or contains(w,old,o.x,o.y)) then
    return nil,'Existing field covers this exchange'
   end
  end
  if f.kind=='spore' then
   local tx,ty=o.x+(o.vx or 0)*math.min(1,future+.45),o.y+(o.vy or 0)*math.min(1,future+.45)
   if not inside or not contains(w,fresh,tx,ty) or not M.effects.statusUseful(o,{status='sleep',status_duration=2.75},elapsed+.45)then
    return nil,'Target unlikely to remain exposed to spores'
   end
   local effect={status='sleep',duration=2.75,startup=d.startup+.45,recovery=d.recovery,cost=d.cost}
   local gain,key=M.effects.followup(w,a,o,descs,effect,travel,reserve,distance)
   return .7+math.min(1.7,gain*settings.follow),nil,key
  elseif f.kind=='gas' or f.kind=='smog' then
   local poison=inside and M.effects.statusUseful(o,{status='poison',status_duration=6},elapsed+(f.kind=='smog' and .5 or 0))
   -- A status cloud is not a Poison-type hit: native admission owns immunity.
   local value=poison and 1.6 or 0
   if f.kind=='smog' and distance<=f.radius+(o.hurtRadius or 8) and not S.wallTime(w,x,y,o.x-x,o.y-y,0)
    and M.remaining(o,'protect',elapsed)<=0 then value=value+d.damage/10*math.min(2,M.matchup(d,o,a,travel+d.startup,w.time))*.85 end
   if value==0 then return nil,'No exposed target in the field' end
   return value
  elseif f.kind=='sandstorm' then
   if not inside or sandImmune(o) then return nil,'No exposed target in the storm' end
   local value=1.7-(sandImmune(a) and 0 or 1.9)
   return value>0 and value or nil,'Storm would hurt its caster too'
  elseif f.kind=='mist' then
   local value,key=followup(w,a,o,d,descs,reserve,distance,travel,function(shot)return shot.category=='special' and .25 or 0 end)
   local defense=o.attackCategory=='special' and o.attackDamaging~=false and .6 or 0
   if value+defense<=.1 then return nil,'No affordable special follow-up or observed threat' end
   return .55+value*settings.follow+defense+(inside and .2 or 0),nil,key
  elseif f.kind=='water' or f.kind=='mud' then
   local element=f.kind=='water' and 'FIRE' or 'ELECTRIC'
   local value=o.attackType==element and o.attackDamaging~=false and vulnerable(a,element) and 1.5 or 0
   if f.kind=='water' and M.passive(a)=='water_skin' and a.hp<a.maxHP*.85
    and (not w.waterSkinRemaining or w.waterSkinRemaining(a)>0) then
    local cell,wet;if site then cell,wet=M.tile(site.s,o,x,y)end
    if not wet and not (cell and (cell.wet or cell.ice)) then value=value+1.3 end
   end
   if inside then
    for _,shot in ipairs(descs)do if shot.damage>0 and shot.type==element then value=value-1;break end end
   end
   return value>.2 and value or nil,'No useful shelter at this position'
  end
 end
 return F
end
