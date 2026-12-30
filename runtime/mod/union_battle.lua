-- A temporary arena for two human controllers. Keep the same seat order on
-- both machines, including when the guest issued the challenge.
return function(api)
  local Sim,library,Transfer=api.kernel.sim,api.library,api.transfer
  local ID=require("src.core.game3.constants.firered.items").byName
  local step=1/120
  local function pullBackAt(id)
    -- Give players one second to read the message before pulling back.
    return id<=2 and 154 or 121
  end
  local function trainerItem(s,side,a,action)
    local kit=side.kit
    if not kit or #kit==0 then return end
    if action==1 or action==2 then
      side.index=(side.index-1+(action==1 and -1 or 1))%#kit+1
    elseif action==3 and s.world.time>=side.itemReady then
      if api.items.applyActor(s,kit[side.index],a) then
        table.remove(kit,side.index)
        if side.index>#kit then side.index=1 end
        side.itemReady=s.world.time+api.items.cooldown
      end
    end
  end
  local function reserve(side,delta)
    local slot=side.selected or side.slot
    for _=1,#side.team do
      slot=(slot-1+delta)%#side.team+1
      if slot~=side.slot and side.team[slot].hp>0 then return slot end
    end
  end
  local function selectReserve(side)
    local mon=side.team[side.selected]
    if not mon or mon.hp<=0 or side.selected==side.slot then side.selected=reserve(side,1) end
    return side.selected
  end

  return function(teams,seat,seed,shadow,rules)
    local coop=rules.coop and api.coop
    local w=Sim.new(library)
    w.w,w.h,w.walls,w.rngState=368,304,{},seed
    w.solidBodies={}
    local stage={ox=16,oy=64,columns=23,rows=19,passable={},trainer={x=128,y=176}}
    local s={world=w,unionSeat=seat,ground=stage,game={session={map="FR_UNION_ROOM_PLAZA"}},
      team=teams[1],opponents=teams[2],dojoTeam=true,slot=1,enemySlot=1,
      mon=teams[1][1],foe=teams[2][1],fighters={},fieldBadges={badges={}},
      clock=api.clock.new(),age=0,intro=0,endAge=0,accumulator=0,hitLag=0,held={},healthNumbers={},
      keys={},walkSpeed=w.actors[1].speed,sides={},ax=1,ay=0,swapRemaining=0,
      lastCamera={x=stage.ox,y=stage.oy,width=w.w,height=w.h}}
    if coop then
      s.coop,s.levelCap=true,rules.cap
      coop.stage(s,api,seed,rules)
      s.lastCamera={x=stage.ox,y=stage.oy,width=w.w,height=w.h}
    else
      for i=0,stage.columns*stage.rows-1 do stage.passable[i]=true end
    end
    if shadow then
      s.shadow=true
      -- State held by move hooks must also participate in a rewind.
      s.histories={}
      function s.track(...)
        for _,t in ipairs({...}) do s.histories[#s.histories+1]=t end
      end
    end
    local function deploy(i,slot,initial)
      local side=s.sides[i]
      local old=w.actors[i]
      local a=old
      if not initial then
        if coop then api.health.withdraw(side,old) end
        api.leave(s,old)
        old.withdrawn=true
        side.bench[side.slot]=old
        a=Sim.new(library).actors[i]
        w.actors[i]=a
        a.firstIncomingCast=w.nextAttack
      end
      local mon=side.team[slot]
      side.slot,side.selected=slot,nil
      selectReserve(side)
      if i==1 then s.slot,s.mon,s.fighters[slot]=slot,mon,a
      elseif not coop then s.enemySlot,s.foe=slot,mon end
      if coop then
        a.team=1
        local flag=2^(slot-1)
        if math.floor(side.participants/flag)%2==0 then side.participants=side.participants+flag end
      end
      local name=api.bind(s,a,mon)
      side.name=name
      if i==1 then s.playerName=name elseif not coop then s.enemyName=name end
      a.x,a.y=i==1 and 124 or 244,120
      if coop then
        a.x,a.y=stage.spawns[i].x,stage.spawns[i].y
        local left=(side.guardUntil or 0)-w.time
        if left>0 then a.statuses.mist={fromBag=true,remaining=left,duration=10} end
      end
      if initial then a.cooldowns={}
      else
        a.x,a.y=old.x,old.y
        Sim.move(w,a,0,0)
        a.invulnerable=.35
        side.wait=3
        if side.bench[slot] then
          a.stamina,a.staminaDelay=side.bench[slot].stamina,side.bench[slot].staminaDelay
          side.bench[slot]=nil
        end
      end
      if coop then coop.target(w,a,old.selectedTarget or i+2) else a.lockTarget=3-i end
      a.facing=Sim.facing(side.ax,0)
    end
    for i=1,2 do
      s.sides[i]={team=teams[i],bench={},wait=0,ax=(coop or i==1) and 1 or -1,ay=0,concede=0}
      if coop then
        local side=s.sides[i]
        api.health.start(side)
        side.bag,side.kit=rules.bags[i],rules.bags[i].kit
        side.index,side.itemReady,side.participants=side.bag.index,0,0
      elseif rules.trainer then
        local side=s.sides[i]
        side.kit={ID.ITEM_POTION,ID.ITEM_FULL_HEAL,ID.ITEM_ETHER}
        side.index,side.itemReady=1,0
      end
      local lead=1
      while teams[i][lead].hp==0 do lead=lead+1 end
      deploy(i,lead,true)
    end
    s.selectedSlot=s.sides[1].selected
    s.unionReserve=function(a)
      local side=s.sides[a.id]
      return side.team[selectReserve(side)]
    end
    s.unionPass=function(a,callback) s.sides[a.id].pass=callback end
    api.initialize(s)
    w.humanManualAim=function(a) return a.manualAim end
    local function steer(world,a,side,c,edge)
      if edge and c.lock then Sim.toggleLock(world,a) end
      local aim=c.ax~=0 or c.ay~=0
      if aim then side.ax,side.ay=Sim.normalize(c.ax,c.ay)
      elseif c.mx~=0 or c.my~=0 then side.ax,side.ay=Sim.normalize(c.mx,c.my) end
      a.manualAim=aim or not a.lockTarget
      a.speed=a.walkSpeed*math.min(1,math.sqrt(c.mx*c.mx+c.my*c.my))
      a.unionHeld=c.held
      local x,y=a.x+a.emitterX+side.ax*100,a.y+a.emitterY+side.ay*100
      return {mx=c.mx,my=c.my,aimx=x,aimy=y,dodge=edge and c.dodge,
        attack=edge and c.slot and a.moves[c.slot] or nil}
    end

    local function canSwitch(side,a)
      return a.hp>0 and not a.withdrawn and side.wait<=0 and selectReserve(side) and not
        (a.attack or a.dodge or a.hurt>0 or a.sleep>0 or a.knockback or a.chargingHydro)
        and api.flow.canVoluntary(s,a,"switch")
    end
    local function control(i,c,edge)
      local side,a=s.sides[i],w.actors[i]
      side.wait=math.max(0,side.wait-step)
      for _,b in pairs(side.bench) do api.stamina.recover(b,step,true) end
      if coop and a.withdrawn then return {} end
      if edge and c.cycle~=0 then side.selected=reserve(side,c.cycle) end
      if not coop and edge and c.swap and canSwitch(side,a) then
        deploy(i,side.selected)
        a=w.actors[i]
      end
      if coop and edge and c.nextTarget then coop.target(w,a) end
      if not coop and edge and c.item~=0 then trainerItem(s,side,a,c.item) end
      local input=steer(w,a,side,c,edge)
      if i==1 then
        s.ax,s.ay,s.held=side.ax,side.ay,c.held
        s.swapRemaining,s.selectedSlot=side.wait,side.selected
      else
        a.aiAim=a.manualAim and {x=input.aimx,y=input.aimy} or nil
      end
      api.stamina.recover(a,step)
      return input
    end

    -- Replay just unconfirmed local controls on a disposable actor. This
    -- world has no live move hooks, damage, audio, or shared random draws.
    local function copy(t)
      if not t then return end
      local out={}
      for k,v in pairs(t) do out[k]=v end
      return out
    end
    local function clashFreeze()
      return s.hitLag>0 and s.hitFeedback and s.hitFeedback.clash
    end
    function s.predict(pending,first,last)
      if s.pausedBy or s.ball or s.knockouts or s.transfer or clashFreeze() then return end
      local active=w.actors[seat]
      if first>last or active.hp<=0 or active.knockback or active.toss or active.hurt>0 then return end
      local a,side=copy(active),copy(s.sides[seat])
      a.dodge,a.attack,a.cooldowns=copy(active.dodge),copy(active.attack),copy(active.cooldowns)
      a.statuses=copy(active.statuses)
      a.statuses.confuse=copy(active.statuses.confuse)
      local scratch={actors=copy(w.actors),rules=w.rules,library=library,w=w.w,h=w.h,walls=w.walls,
        solidBodies=w.solidBodies,time=w.time,nextAttack=w.nextAttack,rngState=w.rngState,
        confusionRng=copy(w.confusionRng),events={},effects={},trails={}}
      scratch.actors[seat]=a
      -- A predicted walk may reach the opponent, but it cannot push them.
      -- Keep the normal through-opponent behavior during a roll.
      local barriers,rolling=copy(w.solidBodies),copy(w.solidBodies)
      for i,other in ipairs(w.actors) do
        if i~=seat and other.hp>0 and not other.withdrawn then
          local opponent=Sim.hostile(a,other)
          if not opponent or not other.dodge then barriers[#barriers+1]=other end
          if not opponent then rolling[#rolling+1]=other end
        end
      end
      function scratch.payAction(_,key)
        local cost=w.actionCost(a,key,api.cost(key))
        if a.stamina<cost then return false end
        a.stamina=a.stamina-cost
        return true
      end
      for n=first,last do
        local c=pending[n]
        if c.cycle~=0 then side.selected=reserve(side,c.cycle) end
        for tick=1,2 do
          local input=steer(scratch,a,side,c,tick==1)
          scratch.time=scratch.time+step
          a.age=a.age+step
          a.dodgeCooldown=math.max(0,a.dodgeCooldown-step)
          a.dodgeRecovery=math.max(0,a.dodgeRecovery-step)
          a.moving,a.voluntaryMotion=false,false
          scratch.solidBodies=(a.dodge or input.dodge) and rolling or barriers
          Sim.stepControl(scratch,a,input,step)
          -- Hold the windup at release until both players agree on the cast.
          local cast=a.attack
          if cast and not cast.released then cast.age=math.min(cast.release,cast.age+step) end
        end
      end
      a.previewAim=side
      return a
    end

    -- Keep exchanging inputs and checking results at the usual rate while
    -- both battle clocks stand still. Only the owner navigates the selector.
    local function paused(commands,edge)
      if not edge then return s.pausedBy end
      for i=1,2 do
        local side,a,c=s.sides[i],w.actors[i],commands[i]
        local team=c.cycle~=0 and reserve(side,c.cycle)
        local item=(c.item==1 or c.item==2) and #side.kit>0
        if s.pausedBy==i then
          local stick=s.pauseStick
          local moved=math.abs(c.mx-stick.mx)+math.abs(c.my-stick.my)+math.abs(c.ax-stick.ax)+math.abs(c.ay-stick.ay)>.35
          if c.pause or c.swap or c.item==3 or s.pauseMode=="selector" and
              (c.slot or c.dodge or c.lock or c.nextTarget or moved and (c.mx~=0 or c.my~=0 or c.ax~=0 or c.ay~=0) and not (team or item)) then
            s.pausedBy,s.pauseMode,s.pauseStick=nil,nil,nil
            return false
          end
        elseif not s.pausedBy and (c.pause or not a.withdrawn and (team or item)) then
          s.pausedBy,s.pauseMode,s.pauseStick=i,c.pause and "pause" or "selector",
            {mx=c.mx,my=c.my,ax=c.ax,ay=c.ay}
        end
        if s.pausedBy==i then
          if team then side.selected=team end
          if item then trainerItem(s,side,a,c.item) end
          return true
        end
      end
    end

    -- Run the lead throws inside the existing introduction. Prediction
    -- starts after the countdown, so only the confirmed game plays cries.
    function s.opening(tick)
      if tick==234 then
        local actors={w.actors[1],w.actors[2]}
        if s.coopTrainer then actors[3],actors[4]=w.actors[3],w.actors[4] end
        s.transfer=Transfer.sequence(actors,"send")
      elseif s.transfer and Transfer.advance(s,step) then s.transfer=nil end
    end

    local function sendReplacements()
      local actors=s.reinforcements
      if not actors then return end
      s.reinforcements=nil
      local names={}
      for i,a in ipairs(actors) do names[i]=s.sides[a.id].name end
      s.announcement={text=table.concat(names," and ").." entered the battle!"}
      s.transfer=Transfer.sequence(actors,"send")
    end

    local function resolve(lost)
      if coop then
        local result,reason=coop.resolve(s,lost,api)
        if result then return result,reason end
      elseif lost[1] or lost[2] then return lost[1] and lost[2] and 0 or lost[1] and 2 or 1,"knockout" end
      local knockout=w.winner~=nil
      w.winner=nil
      for i=1,2 do
        local side=s.sides[i]
        local pass=side.pass
        side.pass=nil
        local faint=w.actors[i].hp<=0
        if (faint or pass) and selectReserve(side) then
          deploy(i,side.selected)
          if coop then coop.announce(s,w.actors[i]) end
          if pass and not faint then pass(w.actors[i]) end
        end
        if knockout then w.actors[i].lockTarget=3-i end
      end
      sendReplacements()
    end

    -- A KO holds the original actor and party slot through the shot and
    -- recall. Wild Pokémon have no trainer to recall them.
    local function recall(lost,ids)
      local actors={}
      for _,id in ipairs(ids or {}) do
        if id<=2 or s.coopTrainer then actors[#actors+1]=w.actors[id] end
      end
      for i=1,2 do
        if s.sides[i].pass and w.actors[i].hp>0 then actors[#actors+1]=w.actors[i] end
      end
      if #actors==0 then return resolve(lost) end
      s.transfer=Transfer.sequence(actors,"recall")
      s.transfer.lost=lost
    end

    -- Two switch presses can arrive a frame apart. Keep the second
    -- trainer's request while the first is mid-throw.
    local function switches(commands)
      for i=1,2 do
        local a,side=w.actors[i],s.sides[i]
        if commands and commands[i].swap and canSwitch(side,a) then
          side.queued=side.selected
        end
      end
      if s.transfer or not (s.sides[1].queued or s.sides[2].queued) then return end
      local actors={}
      for i=1,2 do
        if s.sides[i].queued then actors[#actors+1]=w.actors[i] end
      end
      s.transfer=Transfer.sequence(actors,"recall")
      s.transfer.manual=true
      return true
    end

    local function transferStep()
      local t=s.transfer
      if not Transfer.advance(s,step) then return end
      s.transfer=nil
      if t.mode=="send" then
        s.announcement=nil
        if t.manual then switches() end
      elseif t.lost then
        local winner,reason=resolve(t.lost)
        if winner then
          -- Keep recalled bodies off the field through the results.
          for _,a in ipairs(t.actors) do if a.hp<=0 then a.withdrawn=true end end
        end
        return winner,reason
      else
        local nextActors={}
        for j,a in ipairs(t.actors) do
          local side=s.sides[a.id]
          deploy(a.id,side.queued)
          side.queued=nil
          nextActors[j]=w.actors[a.id]
        end
        s.transfer=Transfer.sequence(nextActors,"send")
        s.transfer.manual=true
      end
    end

    function s.tick(commands,edge)
      if s.transfer then
        api.presentation(s,step)
        if edge and s.transfer.manual then switches(commands) end
        return transferStep()
      end
      local k=s.knockouts
      if k then
        k.ticks=k.ticks+1
        -- Match the solo slow-motion impact. Let the flash, particles
        -- and damage numbers expire without stepping the fighters.
        api.presentation(s,k.ticks<=72 and step*.4 or step)
        local actor=w.actors[k.ids[k.at]]
        actor.age=math.min(.24,k.ticks/300)
        if k.ticks<k.pullBack+53 then return end
        k.at,k.ticks=k.at+1,0
        if k.ids[k.at] then
          k.pullBack=pullBackAt(k.ids[k.at])
          return
        end
        s.knockouts=nil
        return recall(k.lost,k.ids)
      end
      if not s.ball and not clashFreeze() then
        for i=1,2 do
          local side=s.sides[i]
          side.concede=commands[i].forfeit and side.concede+1 or 0
        end
        local left,right=s.sides[1].concede>=120,s.sides[2].concede>=120
        if left or right then return (coop or left and right) and 0 or left and 2 or 1,"forfeit" end
        if s.itemPrompt then
          if edge then api.supplies.choose(s,api,commands) end
          return
        end
        if coop and paused(commands,edge) then return end
        if coop and edge then
          if api.supplies.actions(s,api,commands) then return 0,"forfeit" end
          if s.itemPrompt or switches(commands) then return end
        end
      end
      s.age=s.age+step
      if clashFreeze() then api.consumeLag(s,step);return end
      if coop and not s.coopTrainer then
        local busy,winner,reason=coop.capture(s)
        if busy then return winner,reason end
      end
      local inputs={}
      for i=1,2 do inputs[i]=control(i,commands[i],edge) end
      if coop then coop.inputs(s,api,inputs,step) end
      Sim.beginOutcome(w)
      Sim.step(w,step,inputs)
      Sim.endOutcome(w)
      api.afterStep(s,step)
      local lost={}
      for i,a in ipairs(w.actors) do
        local side=s.sides[i]
        side.team[side.slot].hp=a.hp
        lost[i]=a.hp<=0 and not selectReserve(side)
      end
      if coop then
        local fallen={}
        for i,a in ipairs(w.actors) do
          if a.hp<=0 and not a.withdrawn then fallen[#fallen+1]=i end
        end
        if #fallen>0 then
          -- The presentation runs on the same fixed clock on both peers.
          -- Keep the actual actors until the last shot, including a double KO.
          s.knockouts={ids=fallen,lost=lost,at=1,ticks=0,pullBack=pullBackAt(fallen[1])}
          s.hitLag,s.hitFeedback=0,nil
          return
        end
        if s.sides[1].pass or s.sides[2].pass then return recall(lost) end
      end
      return resolve(lost)
    end
    return s
  end
end
