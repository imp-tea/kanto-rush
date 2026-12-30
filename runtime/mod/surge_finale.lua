-- Combat rules for the last eight moves on the Vermilion route.
return function(K,flow,impact)
  local S,B=K.sim,K.behaviors
  local F={}
  local function active(w,a)return a and a.hp>0 and not a.withdrawn and w.actors[a.id]==a end

  -- Preserve source timers separately. Two boosts to the same stat can expire at different times.
  local function boosts(w,a)
    local groups={}
    local function add(name,remaining,stages)
      if remaining<=0 then return end
      local positive,total={},0
      for stat,value in pairs(stages) do
        if value>0 then positive[stat]=value;total=total+value end
      end
      if total>0 then groups[#groups+1]={name=name,remaining=remaining,stages=positive,total=total} end
    end
    for name,e in pairs(a.mistyStatContributions or {}) do add(name,w.mistyStats.remaining(a,name),e.stages) end
    local st=a.statuses
    for name,stages in pairs({growth={spAtk=1,attack=st.growth and st.growth.sun and 1 or 0},
        rage={attack=st.rage and st.rage.stacks or 0},swagger={attack=1},
        curse_boost={attack=1,defense=1},defense_up={defense=st.defense_up and st.defense_up.stages or 1}}) do
      if st[name] and not st[name].statsSuppressed then add(name,st[name].remaining,stages) end
    end
    table.sort(groups,function(a,b)
      if a.total~=b.total then return a.total>b.total end
      if a.remaining~=b.remaining then return a.remaining>b.remaining end
      return a.name<b.name
    end)
    return groups
  end
  local function copyStages(w,a,b)
    local groups=boosts(w,b)
    table.sort(groups,function(x,y)
      if x.remaining==y.remaining then return x.name<y.name end
      return x.remaining>y.remaining
    end)
    -- Start with the longest-lived layers and add only the missing stages.
    local taken={}
    for _,part in ipairs(groups) do
      local gains={}
      for stat,value in pairs(part.stages) do
        taken[stat]=(taken[stat] or 0)+value
        local goal=math.min(taken[stat],w.mistyStats.stage(b,stat))
        local gain=goal-w.mistyStats.stage(a,stat)
        if gain>0 and goal>0 then gains[stat]=gain end
      end
      if next(gains) then
        w.psychSerial=(w.psychSerial or 0)+1
        w.mistyStats.set(a,'psych_up_'..w.psychSerial,math.min(7,part.remaining),{stages=gains,label='Psych Up'})
      end
    end
  end
  local function psychTarget(w,a)
    local b=a.id==1 and S.lockedTarget(w,a) or (a.id~=1 and S.target(w,a))
    if active(w,b) and (a.x-b.x)^2+(a.y-b.y)^2<=80^2 and B.trackable(b) then return b end
  end
  local function reason(s,a,rev,ownOnly)
    if rev=='recycle' then
      if not a.potionHeal then return 'Use a healing Potion first' end
      if a.hp>=a.maxHP then return 'HP is full' end
    elseif rev=='substitute' then
      if a.substitute then return 'Substitute is already active' end
      if a.hp<=math.max(1,math.floor(a.maxHP/5)) then return 'Too little HP for a substitute' end
    elseif rev=='psych_up' then
      if ownOnly then return end
      local b=psychTarget(s.world,a)
      if not b then return 'Lock onto a foe within 80 px' end
      for _,stat in ipairs({'attack','defense','spAtk','spDef'}) do
        local value=s.world.mistyStats.stage(b,stat)
        if value>0 and value>s.world.mistyStats.stage(a,stat) then return end
      end
      return 'No stronger stat boosts to copy'
    elseif rev=='baton_pass' then
      if flow.outOfTrainerRange(s,a) then return flow.rangeMessage end
      if s.transfer or (a.id==1 and (s.swapRemaining or 0)>0) or (s.enemyPassReady or 0)>s.world.time and a.id~=1 then return 'Switch cooling down' end
      if (a.id~=1 and (s.group or not (s.trainerId or s.dojoTeam))) or not s.tFlow.adapters.reserve(a) then return 'Select a healthy reserve' end
      local ok,msg=flow.canVoluntary(s,a,'switch')
      if not ok then return msg end
    end
  end

  local function makeSeam(w,a,c,r)
    local tune=B.config(r)
    local stop=S.wallTime(w,a.x,a.y,c.dx*tune.range,c.dy*tune.range,0)
    local length=tune.range*(stop or 1)
    local seam={owner=a,cast=c,recipe=r,x=a.x,y=a.y,dx=c.dx,dy=c.dy,length=length,
      radius=tune.radius,nodes={}}
    local count=math.max(1,math.ceil(length/6))
    local seed=(c.id*157+math.floor(a.x)*23+math.floor(a.y)*11)%65536
    local function random()
      seed=(seed*25173+13849)%65536
      return seed/65536
    end
    for i=0,count do
      local t=i/count
      local offset=i>0 and i<count and (random()-.5)*6 or 0
      local along=length*t
      local branch=0
      if i>1 and i<count and i%3==2 then branch=(random()>.5 and 1 or -1)*(4+4*random()) end
      seam.nodes[#seam.nodes+1]={x=c.dx*along-c.dy*offset,y=c.dy*along+c.dx*offset,
        branch=branch,width=(.4+random()*.9)*math.min(1,.15+6*math.min(t,1-t))}
    end
    return seam
  end

  -- Vertices are fixed when cast. Light and shadow pick out opposite lips
  -- of the fracture; chips jump only when the ground gives way.
  function F.drawSeam(seam,x,y,progress)
    local g=love.graphics
    local eruption=seam.openAge and math.min(1,seam.openAge/.32)
    local lift=eruption and math.sin(math.pi*eruption) or 0
    local alpha=eruption and 1-eruption or 1
    local nx,ny=-seam.dy,seam.dx
    local count=math.floor((#seam.nodes-1)*(progress or 1))+1
    g.setLineStyle('rough')
    for i=2,count do
      local p,q=seam.nodes[i-1],seam.nodes[i]
      local ax,ay,bx,by=x+p.x,y+p.y,x+q.x,y+q.y
      local wp,wq=p.width*(1.8+2.5*lift),q.width*(1.8+2.5*lift)
      g.setColor(.59,.39,.22,.9*alpha);g.setLineWidth(2+2*wq);g.line(ax,ay,bx,by)
      g.setColor(.18,.12,.10,alpha)
      g.polygon('fill',ax-nx*wp,ay-ny*wp,bx-nx*wq,by-ny*wq,bx+nx*wq,by+ny*wq,ax+nx*wp,ay+ny*wp)
      local lip=wq+.6
      g.setColor(.93,.76,.47,.9*alpha);g.setLineWidth(1)
      g.line(ax-nx*(wp+.6),ay-ny*(wp+.6),bx-nx*lip,by-ny*lip)
      if q.branch~=0 then
        local tx,ty=bx+nx*q.branch-seam.dx*2,by+ny*q.branch-seam.dy*2
        g.setColor(.28,.19,.13,alpha);g.line(bx,by,tx,ty,tx-seam.dx*3+nx*q.branch*.35,ty-seam.dy*3+ny*q.branch*.35)
        g.setColor(.82,.64,.39,alpha)
        g.rectangle('fill',math.floor(tx+nx*q.branch*lift),math.floor(ty+ny*q.branch*lift-4*lift),2,1)
      end
    end
  end

  local function touchesSeam(w,f,b)
    return active(w,b) and S.canHarm(w,f.owner,b) and not b.toss and B.phaseAmount(b)==0
      and S.circleSweep(f.x,f.y,f.dx*f.length,f.dy*f.length,b.x,b.y,b.r+f.radius)
      and not S.wallTime(w,f.x,f.y,b.x-f.x,b.y-f.y,0)
  end

  local function stepSeams(w,dt)
    if w.winner then return end
    for i=#w.fissures,1,-1 do
      local f=w.fissures[i]
      if f.openAge then
        f.openAge=f.openAge+dt
        if f.openAge>=.32 then table.remove(w.fissures,i) end
      else
        -- Resolve every footprint on the seam on the triggering tick, once.
        for _,b in ipairs(w.actors) do
          if touchesSeam(w,f,b) then
            f.openAge=0
            S.hit(w,f.owner,b,f.recipe,b.x+b.hurtX,b.y+b.hurtY,f.cast,1,f.dx,f.dy)
          end
        end
      end
    end
  end

  function F.attach(s,switchPartner)
    local w=s.world
    w.batonPassBoost=function(a)return boosts(w,a)[1]end
    local oldUnavailable,oldCan=w.moveUnavailable,w.canAttack
    w.moveUnavailable=function(a,key,ownOnly)
      local r=w.library.moves[key]
      return r and reason(s,a,B.config(r).revision,ownOnly) or oldUnavailable and oldUnavailable(a,key,ownOnly)
    end
    w.canAttack=function(a,key,ownOnly)
      local why=reason(s,a,B.config(w.library.moves[key]).revision,ownOnly)
      if why then
        if why==flow.rangeMessage then impact.rangePopup(s,a,why)
        elseif a.id==1 then s.notice,s.noticeUntil=why,s.age+1.5 end
        return false
      end
      return not oldCan or oldCan(a,key,ownOnly)
    end
    w.fissures={}

    w.mistyStats.addShieldProvider(w,'barrier',function(_,b,r)
      if b.statuses.barrier and r.category=='physical' then return .55 end
    end)
    local hit=w.afterHit
    w.afterHit=function(a,b,r,c,amount,shot)
      if hit then hit(a,b,r,c,amount,shot) end
      local shield=b.statuses.barrier
      if shield and amount>0 and r.category=='physical' and not B.config(r).damage_mode and not w.mistyStats.bypassPhysical(r,c) then
        shield.layers=(shield.layers or 2)-1
        if shield.layers==0 then b.statuses.barrier=nil end
      end
    end

    local started=w.onAttackStarted
    w.onAttackStarted=function(a,c,r)
      if started then started(a,c,r) end
      if B.config(r).revision=='fissure' then
        w.oContactMoves.retell(w,a,c,r,.75)
        c.mistyNativePower=110
        c.seam=makeSeam(w,a,c,r)
      end
    end
    local delivery=w.releaseRevision
    w.releaseRevision=function(a,c,r)
      if c.seam then
        w.fissures[#w.fissures+1]=c.seam
        S.event(w,'self',a,r.name)
        return true
      end
      return delivery and delivery(a,c,r)
    end

    local release=w.onAttackReleased
    w.onAttackReleased=function(a,c,r)
      if release then release(a,c,r) end
      local t=B.config(r)
      if t.revision=='recycle' and a.potionHeal then
        c.recycledHP=B.heal(a,math.max(1,math.floor(math.min(.15*a.maxHP,.5*a.potionHeal))))
        a.potionHeal=nil
      elseif t.revision=='substitute' and not reason(s,a,t.revision) then
        local payment=math.max(1,math.floor(a.maxHP*.2))
        a.hp=a.hp-payment
        if a.onHealthChange then a.onHealthChange(a,-payment) end
        a.substitute={owner=a,key=c.key,x=a.x,y=a.y,hurtX=a.hurtX,hurtY=a.hurtY,hurtRadius=a.hurtRadius,
          id=a.id,species=a.species,facing=a.facing,remaining=7,hp=payment}
      elseif t.revision=='psych_up' then
        local b=psychTarget(w,a)
        if b then copyStages(w,a,b) end
      elseif t.revision=='baton_pass' and flow.outOfTrainerRange(s,a) then
        impact.rangePopup(s,a,flow.rangeMessage)
      elseif t.revision=='baton_pass' and not reason(s,a,t.revision) then
        local part=boosts(w,a)[1]
        switchPartner(s,a,function(incoming)
          if part then w.mistyStats.set(incoming,'baton_pass',math.min(6,part.remaining),{stages=part.stages,label='Baton Pass'}) end
          S.effect(w,t.impact,incoming.x,incoming.y+incoming.hurtY,incoming.facing,incoming)
        end)
      end
    end
    local step=w.stepRevisions
    w.stepRevisions=function(dt)
      if step then step(dt) end
      stepSeams(w,dt)
      for _,a in ipairs(w.actors) do
        if a.substitute then
          a.substitute.remaining=a.substitute.remaining-dt
          if a.substitute.remaining<=0 or not active(w,a) then a.substitute=nil end
        end
      end
    end
    w.damageSubstitute=function(a,decoy,r,c,shot)
      local t=B.config(r)
      local hp=w.contactDamage(a,decoy.owner,r,c,shot or 1,t.hit_count or 1,{})
      if hp then decoy.hp=decoy.hp-w.scaleDamage(hp*(c.damageScale or 1),r,c,decoy) end
      if decoy.hp<=0 then
        decoy.owner.substitute=nil
        local effect=S.effect(w,33,decoy.x+decoy.hurtX,decoy.y+decoy.hurtY,decoy.facing)
        if effect then effect.impactKey=decoy.key end
      end
    end
  end
  return F
end
