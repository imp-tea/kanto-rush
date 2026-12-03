local Battle=require('src.core.game3.battle')
local Dex=require('src.core.game3.dex')
local Pokemon=require('src.core.game3.pokemon')
local Rng=require('src.core.game3.rng')
return function(H,library,shapes,water)
  local W={lookDuration=.75,alertInterval=.25,fleeFadeDuration=.35,throwRange=7*16}
  local pi=math.pi
  local baitViewEdge=.5 -- cos(60°), the half-strength angle for seeing Red
  local function random() return Rng.Random()/65536 end
  local function clamp(v,lo,hi) return math.max(lo,math.min(hi,v)) end
  local function gap(x,y) return math.sqrt(x*x+y*y) end
  local function turn(a,b,step)
    local delta=(b-a+pi)%(2*pi)-pi
    return a+clamp(delta,-step,step),math.abs(delta)<=step
  end
  local function front(a,x,y)
    local dx,dy=x-a.x,y-a.y
    return (dx*math.cos(a.heading)+dy*math.sin(a.heading))/math.max(.001,gap(dx,dy))
  end
  -- Positive in every direction outside the actual camera rectangle.
  function W.offscreen(v,x,y)
    if not v then return 0 end
    return gap(math.max(0,v.x-x,x-v.x-v.w),math.max(0,v.y-y,y-v.y-v.h))
  end
  -- Base cue strengths in awareness points per second.
  local cues={
    run={sound=60,sight=60},walk={sound=40,sight=40},sneak={sound=20,sight=25},
    stand={sound=0,sight=25},crouch={sound=0,sight=15},
  }
  function W.alertRate(mode,cosine,tiles,sensitivity,eating)
    local net=-(12-.4*sensitivity)
    local cue=cues[mode]
    if cue then
      local distance=math.max(1,tiles)
      local hearing=(3/distance)^.9
      local vision=hearing*math.max(0,cosine)
      if eating then vision=vision*.4 end
      net=net+cue.sound*hearing+cue.sight*vision
    end
    return net*5
  end
  function W.catchChance(a,originX,originY,releaseDistance)
    local rear=(1-front(a,originX,originY))*.5
    local close=clamp((W.throwRange-releaseDistance)/(W.throwRange-16),0,1)
    -- Use the native species rate to set the odds of an unspotted, long frontal throw.
    local species=a.catchRate/(a.catchRate+45)
    local baseOdds=.04+2.5*species^3
    -- Each advantage can quadruple the odds. Closing the last few tiles matters most.
    local odds=baseOdds*4^(close^1.5+rear)*(a.spotted and .30 or 1)
    return odds/(1+odds)
  end
  -- Reticles pick a point in the picture. Balls and rocks can hit the visible body
  -- above the ground anchor as well as the original ground target.
  function W.throwContact(a,kind,x,y,age)
    local body=library.bodies[tostring(a.dex)]
    local dx,dy=x-a.x,y-a.y
    local footRadius=clamp((body.idle_width or 16)*.42,6,15)
    local footHit=dx*dx+dy*dy<=footRadius^2
    if kind~='ball' and kind~='rock' then return footHit and dx*dx+dy*dy end
    local defaults=library.arena_rules.actor_defaults
    local radius=shapes.hurtRadius(defaults,a.dex)
    local dir=math.floor(2-a.heading/(pi/4)+.5)%8
    local pose=body.water_idle[dir+1]
    local dip=a.biome=='water' and water.dip(body,1,1,age,a.dex,dir) or 0
    local top=math.min(0,math.min(defaults.hurt_offset[2],pose.bottom-pose.height+radius)+dip)
    dx=dx-defaults.hurt_offset[1]
    local by=dy-clamp(dy,top,0)
    if footHit or dx*dx+by*by<=(radius+3)^2 then
      -- Prefer the nearer body center when two silhouettes overlap.
      return dx*dx+(dy-top*.5)^2
    end
  end
  local sensitivity={[113]=9,[128]=6,[115]=7,[111]=0,[123]=8,[127]=7,[147]=-4,[148]=2,
    [79]=-10,[54]=-5,[102]=-6,[48]=6,[29]=2,[32]=4,[84]=8,[46]=-5,[118]=3,[129]=-8}
  function W.spawn(s,c,species,level)
    if not species then species,level=H.roll(s.habitat,c.biome,random) end
    if not species then return end
    local mon=Battle.makeFieldFoe({species=species,level=level},s.session)
    local dex=Pokemon.national(species)
    assert(library.bodies[tostring(dex)],'Safari body missing: '..tostring(dex))
    local p=s.population
    p.serial=p.serial+1
    local rate=tonumber((Pokemon.speciesMeta(species) or {}).catchRate) or 45
    local a={id=p.serial,mon=mon,dex=dex,biome=c.biome,x=c.x,y=c.y,heading=random()*2*pi,
      phase='stand',timer=2+3*random(),alert=12+18*random(),catchRate=rate,
      sensitivity=sensitivity[dex] or clamp(math.floor((100-rate)/15),-10,10)}
    a.shiny=Pokemon.isShiny(mon)
    table.insert(p.animals,a)
    return a
  end
  local function freeMeal(s,a)
    for _,b in ipairs(s.population.baits) do if b.eater==a.id then b.eater=nil end end
    a.food,a.mealHeading=nil,nil
  end
  local function rest(a)
    a.phase,a.timer,a.path,a.turnTo='stand',2+3*random(),nil,nil
    a.walkX,a.walkY=nil,nil
  end
  local function wander(s,a)
    a.timer=2+3*random()
    local choice=random()
    if choice<.18 then a.turnTo=random()*2*pi;return end
    local distance=a.timer*18
    local x,y
    if choice<.59 then x,y=H.ahead(s.habitat,a.x,a.y,a.heading,distance) end
    if not x then
      local step=random()<.5 and pi/4 or -pi/4
      local start=a.heading+step*(1+3*random())
      for i=0,7 do
        x,y=H.ahead(s.habitat,a.x,a.y,start+i*step,distance)
        if x then break end
      end
    end
    if x then a.phase,a.walkX,a.walkY,a.path,a.turnTo='walk',x,y,nil,nil end
  end
  function W.flee(s,a)
    freeMeal(s,a)
    a.investigation,a.warned,a.alertHold=nil,nil,nil
    a.phase,a.path,a.turnTo,a.notice,a.spotted='flee',nil,nil,nil,false
    a.escapeView,a.escapeCell,a.fleeFade=nil,nil,nil
  end
  function W.distract(a,x,y)
    if a.phase=='flee' or a.phase=='capture' then return end
    local heading=math.atan2(y-a.y,x-a.x)
    a.notice,a.sign=.9,'sound'
    a.alertHold=1
    if a.investigation then
      a.investigation.heading=heading
      return
    end
    if not a.spotted and a.phase~='eating' then rest(a) end
    a.turnTo,a.interestTime=heading,.9
  end
  local function see(s,a,b)
    if b.eater and b.eater~=a.id then return false end
    local distance=gap(b.x-a.x,b.y-a.y)
    if a.biome~=b.biome or distance>80 then return false end
    if distance>4 and front(a,b.x,b.y)<baitViewEdge-1e-9 then return false end
    local c=H.cell(s.habitat,b.x,b.y)
    if not c then return false end
    local path=H.route(s.habitat,a.x,a.y,20,function(n)
      if n.id==c.id then return 1,true end
    end)
    if not path then return false end
    a.food,a.path,a.phase=b.id,path,'seek'
    a.mealHeading=distance<=16 and a.heading or nil
    return true
  end
  local function invite(s,b)
    if b.invited or b.eater then return end
    local c=H.cell(s.habitat,b.x,b.y)
    if c then
      local a=W.spawn(s,c)
      if a then
        b.invited,b.eater=true,a.id
        a.food,a.phase,a.x,a.y,a.mealHeading=b.id,'eating',b.x,b.y,a.heading
      end
    end
  end
  function W.visit(s,revisit)
    local p,h=s.population,s.habitat
    for i=#p.animals,1,-1 do
      local a=p.animals[i]
      if a.phase=='flee' then table.remove(p.animals,i)
      elseif revisit then
        a.investigation,a.warned,a.alertHold=nil,nil,nil
        a.spotted,a.alert,a.notice,a.interestTime=false,15,0,0
        if a.phase~='eating' then rest(a);freeMeal(s,a) end
      end
    end
    for _,b in ipairs(p.baits) do if revisit then invite(s,b) end end
    for _,biome in ipairs({'land','water'}) do
      local cells=h[biome]
      local count=0
      for _,a in ipairs(p.animals) do if a.biome==biome then count=count+1 end end
      if #cells>0 and #h.pools[biome]>0 then
        local capacity=biome=='water' and math.min(4,math.ceil(#cells/44)) or math.min(9,math.max(2,math.ceil(#cells/24)))
        local target=math.floor(capacity/2)
        if capacity%2==1 and random()<.5 then target=target+1 end
        for i=count+1,target do
          if not revisit or random()<.65 then
            local c
            for _=1,16 do
              local candidate=cells[1+math.floor(random()*#cells)]
              local clear=gap(candidate.x-s.redX,candidate.y-s.redY)>24
              for _,a in ipairs(p.animals) do if gap(a.x-candidate.x,a.y-candidate.y)<24 then clear=false;break end end
              if clear then c=candidate;break end
            end
            if c then W.spawn(s,c) end
          end
        end
      end
    end
  end
  local function follow(s,a,dt,speed,finalX,finalY)
    local h=s.habitat
    local id=a.path and a.path[1]
    local dest=id and h.cells[id]
    local x,y=dest and dest.x or finalX,dest and dest.y or finalY
    if not x then return true end
    local dx,dy=x-a.x,y-a.y
    local length=gap(dx,dy)
    if a.phase=='seek' and a.mealHeading then
      a.heading=a.mealHeading
    elseif length>.01 then
      local ready
      a.heading,ready=turn(a.heading,math.atan2(dy,dx),dt*(a.phase=='flee' and 15 or 5))
      if not ready then return false end
    end
    local step=math.min(dt*speed,length)
    if length>0 then a.x,a.y=a.x+step*dx/length,a.y+step*dy/length end
    a.walking=step>0
    if a.walking and a.phase=='seek' and not a.mealHeading and gap(finalX-a.x,finalY-a.y)<=16 then
      a.mealHeading=a.heading
    end
    if length<=step then
      if id then table.remove(a.path,1) else return true end
    end
    return false
  end
  local function tick(s,a,dt,check,mode,canNotice)
    a.walking=false
    a.notice=math.max(0,(a.notice or 0)-dt)
    if a.phase=='capture' then return end
    if a.phase=='flee' then
      if a.fleeFade then
        a.fleeFade=a.fleeFade+dt
        return a.fleeFade>=W.fleeFadeDuration
      end
      local v,old=s.camera,a.escapeView
      if not v then return end
      if not old or math.abs(v.x-old.x)>=16 or math.abs(v.y-old.y)>=16 or v.w~=old.w or v.h~=old.h then
        a.path,a.escapeCell=H.escapeRoute(s.habitat,a.x,a.y,v)
        a.escapeView={x=v.x,y=v.y,w=v.w,h=v.h}
      end
      local dest=s.habitat.cells[a.escapeCell]
      if not dest or follow(s,a,dt,82,dest.x,dest.y) then a.fleeFade=0 end
      return
    end
    -- Wildlife time pauses during catch animations. Keep turning and eating
    -- during a distraction, but discard awareness ticks until it wears off.
    if a.alertHold then
      a.alertHold=a.alertHold-dt
      if check and a.alertHold < -1e-6 then a.alertHold=nil end
    end
    local dist=gap(s.redX-a.x,s.redY-a.y)
    if dist>=320 and a.spotted then
      a.warned=nil
      a.spotted,a.alert,a.notice=false,0,0;rest(a)
    elseif check and not a.spotted and not a.alertHold then
      local sensing=canNotice and dist<320
      local rate=W.alertRate(sensing and mode or nil,front(a,s.redX,s.redY),dist/16,a.sensitivity,a.phase=='eating')
      local change=rate*W.alertInterval
      local previous=a.alert
      a.alert=clamp(previous+change,0,100)
      if not a.warned and not a.investigation and change>0 and a.alert>=60 then
        -- Even a point-blank sprint must leave a visible opportunity to react.
        a.alert=math.max(previous,60)
        local heading=(a.interestTime or 0)>0 and a.turnTo or math.atan2(s.redY-a.y,s.redX-a.x)
        if a.phase=='walk' or a.phase=='stand' then rest(a) end
        a.investigation={age=0,heading=heading}
        a.warned,a.notice,a.interestTime=true,0,0
        return
      end
      if a.alert<=40 then a.warned=nil end
    end
    local look=a.investigation
    if look then
      look.age=look.age+dt
      if look.age>=.18 then a.heading=turn(a.heading,look.heading,dt*6) end
      if look.age<W.lookDuration then return end
      a.investigation=nil
    end
    -- The warning gives Red time to react while the Pokémon still sees and
    -- hears him. Resolve detection once the entire glance has played.
    if not a.spotted and not a.alertHold and a.alert>=100 then
      freeMeal(s,a);rest(a)
      a.spotted,a.sign,a.notice,a.interestTime=true,'!',2.2,0
      a.heading=math.atan2(s.redY-a.y,s.redX-a.x)
    end
    if (a.interestTime or 0)>0 then
      a.interestTime=a.interestTime-dt
      if a.turnTo then a.heading=turn(a.heading,a.turnTo,dt*7) end
      if a.phase~='eating' then return end
    end
    if a.spotted then
      a.heading=math.atan2(s.redY-a.y,s.redX-a.x)
      return
    end
    if a.phase=='seek' or a.phase=='eating' then
      local b
      for _,item in ipairs(s.population.baits) do if item.id==a.food then b=item;break end end
      if not b or b.eater and b.eater~=a.id then freeMeal(s,a);rest(a);return end
      if a.phase=='eating' or follow(s,a,dt,23,b.x,b.y) then
        a.phase,b.eater='eating',a.id
        a.mealHeading=a.mealHeading or a.heading
        if (a.interestTime or 0)<=0 then a.heading=a.mealHeading end
        b.remaining=b.remaining-dt
        if b.remaining<=0 then
          for i,item in ipairs(s.population.baits) do if item==b then table.remove(s.population.baits,i);break end end
          freeMeal(s,a);rest(a)
        end
      end
      return
    end
    if check then
      for _,b in ipairs(s.population.baits) do if see(s,a,b) then return end end
    end
    a.timer=a.timer-dt
    if a.phase=='stand' then
      if a.turnTo then a.heading=turn(a.heading,a.turnTo,dt*4) end
      if a.timer<=0 then wander(s,a) end
    elseif not a.walkX or a.timer<=0 or follow(s,a,dt,18,a.walkX,a.walkY) then rest(a) end
  end
  local function touchingRed(s,a)
    if a.phase=='flee' or a.phase=='capture' then return false end
    local dx,dy=a.x-s.redX,a.y-s.redY
    local radius=6+shapes.groundRadius(library.arena_rules.actor_defaults,a.dex)
    return dx*dx+dy*dy<=radius*radius
  end
  function W.update(s,dt,check,mode)
    local p=s.population
    for _,b in ipairs(p.baits) do
      if W.offscreen(s.camera,b.x,b.y)>=48 then invite(s,b) end
    end
    for i=#p.animals,1,-1 do
      local a=p.animals[i]
      local visible=s.camera and W.offscreen(s.camera,a.x,a.y)==0
      if visible and not s.alertStarts[a.id] then
        s.alertStarts[a.id]=s.clock+1
        if not a.seen then Dex.registerEncounter(s.session.dex,a.mon.species,s.session);a.seen=true end
      end
      local canNotice=visible and s.clock>=s.alertStarts[a.id]
      if touchingRed(s,a) then W.flee(s,a) end
      if tick(s,a,dt,check,mode,canNotice) then
        s.alertStarts[a.id]=nil
        table.remove(p.animals,i)
      elseif a.walking and touchingRed(s,a) then
        W.flee(s,a)
      end
    end
  end
  W.random,W.gap,W.front=random,gap,front
  return W
end
