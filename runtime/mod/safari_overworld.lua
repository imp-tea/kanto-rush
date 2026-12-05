local Player=require('src.core.game3.player')
local Field=require('src.core.game3.field')
local Collision=require('src.core.game3.collision')
local Runtime=require('src.core.game3.runtime')
local Safari=require('src.core.game3.safari')
local Space=require('src.core.game3.scripting.space')
local Stack=require('src.ui.game3.stack')
local Pokemon=require('src.core.game3.pokemon')
local Audio=require('src.core.game3.audio')
local SE=require('src.core.game3.se_ids')
local Storage=require('src.core.game3.storage')
local Message=require('src.ui.game3.message')
local Text=require('src.core.game3.scripting.text_ir')
local outdoor={FR_SAFARI_ZONE_CENTER=true,FR_SAFARI_ZONE_EAST=true,FR_SAFARI_ZONE_NORTH=true,FR_SAFARI_ZONE_WEST=true}
local controls={leftshoulder='bait',rightshoulder='rock',triggerleft='sneak',triggerright='ball'}
local keys={['1']='bait',['2']='rock',['3']='sneak',['4']='ball'}
local direction={down={0,1},up={0,-1},left={-1,0},right={1,0}}
local lock='kanto_safari_throw'
local visitSeconds=8*60
local function clockText(session)
  local seconds=math.ceil(session.safari.secondsLeft or visitSeconds)
  return string.format('%d:%02d',math.floor(seconds/60),seconds%60)
end
return function(mod,H,W,view,policy,C)
  local api={}
  local s
  local function enabled(game)
    return game and game.phase=='field' and game.session and outdoor[game.session.map] and Safari.isActive(game.session)
  end
  local function fieldReady()
    return not Field.isLocked() and not Stack.top() and not Runtime.uiBusy() and not Space.vm:isRunning()
  end
  local function free()
    return s and not s.capture and not s.ending and fieldReady()
  end
  local function hint(text)
    s.notice,s.noticeUntil=text,s.age+1.8
  end
  local function cancelInput()
    s.aim,s.rx,s.ry,s.keys,s.deferred=nil,0,0,{},nil
  end
  local function endIfEmpty()
    if s and not s.ending and not s.capture and #s.throws==0 and Safari.balls(s.session)<=0 then
      s.ending=true;cancelInput()
      Safari.outOfBalls(s.session,s.game)
    end
  end
  local function tickVisit(game,elapsed)
    local state=game.session.safari
    -- Convert a visit already underway on the old step budget.
    local remaining=state.secondsLeft or visitSeconds*math.min(1,Safari.steps(game.session)/Safari.STEPS)
    state.secondsLeft=math.max(0,remaining-math.max(0,elapsed))
    if state.secondsLeft>0 then return false end
    if s then
      cancelInput()
      if #s.throws>0 then return false end
      s.ending=true
    end
    Safari.timesUp(game.session,game)
    return true
  end
  local function enter(game)
    local session=game.session
    session.modData=session.modData or {}
    local data=session.modData.safariWildlife or {areas={}}
    session.modData.safariWildlife=data
    local p=data.areas[session.map]
    local revisit=p and data.lastArea~=session.map
    if not p then
      p={serial=0,animals={},baits={}}
      data.areas[session.map]=p
    end
    s={session=session,game=game,map=session.map,population=p,habitat=H.new(session.map,policy,session),sneak=data.sneak or false,
      redX=Player.px+8,redY=Player.py+8,age=0,clock=0,alertTick=0,alertStarts={},ready={},throws={},keys={},rx=0,ry=0,
      hud={mark=function() end}}
    -- A save restored during a ball animation cannot resume its transient UI.
    for _,a in ipairs(p.animals) do if a.phase=='capture' then W.flee(s,a) end end
    data.lastArea=session.map
    if revisit or not p.populated then W.visit(s,revisit);p.populated=true end
  end
  local function leave()
    if not s then return end
    if s.session==s.game.session and (s.session.map~=s.map or not Safari.isActive(s.session)) then
      s.session.modData.safariWildlife.lastArea=nil
    end
    if s.hitstop or s.capture then Field.unlock(lock) end
    if s.captureFlow then C.cancel(s) end
    s=nil
  end
  local function boundCursor(t,dx,dy)
    local x,y=t.x+dx-s.redX,t.y+dy-s.redY
    local scale=math.min(1,W.throwRange/math.max(.01,W.gap(x,y)))
    t.x=math.max(0,math.min(s.habitat.w*16-1,s.redX+x*scale))
    t.y=math.max(0,math.min(s.habitat.h*16-1,s.redY+y*scale))
    t.invalid=t.kind=='bait' and not H.cell(s.habitat,t.x,t.y)
  end
  local function item(kind,down)
    if s.session.safari.secondsLeft==0 then return end
    if kind=='sneak' then
      if down then
        s.sneak=not s.sneak
        s.session.modData.safariWildlife.sneak=s.sneak
      end
      return
    end
    if down then
      if s.aim or s.clock<(s.ready[kind] or 0) then return end
      if kind=='ball' then
        if Safari.balls(s.session)<=0 then return end
        if #s.session.party>=6 and not Storage.findOpenSlot(Storage.ensure(s.session)) then hint('The party and PC are full.');return end
      end
      local dir=direction[Player.facing] or direction.down
      s.aim={kind=kind,x=s.redX+24*dir[1],y=s.redY+24*dir[2]}
      boundCursor(s.aim,0,0)
    elseif s.aim and s.aim.kind==kind then
      local t=s.aim;s.aim=nil
      boundCursor(t,0,0)
      if t.invalid then hint('Aim bait at open ground or water.');return end
      t.fromX,t.fromY=s.redX,s.redY
      t.distances={}
      for _,a in ipairs(s.population.animals) do
        t.distances[a.id]=W.gap(a.x-t.fromX,a.y-t.fromY)
      end
      t.age,t.duration=0,.16+.0025*W.gap(t.x-s.redX,t.y-s.redY)
      if kind=='ball' then s.session.safari.balls=s.session.safari.balls-1 end
      table.insert(s.throws,t)
      s.ready[kind]=s.clock+2
      Audio.playSe(SE.SE_BALL_THROW)
    end
  end
  function api.pad(game,e)
    if not s or not enabled(game) or s.map~=game.session.map then return false end
    if not free() then
      if (s.hitstop or s.capture) and not Stack.top() and not Runtime.uiBusy() then
        local button,phase=e.button,e.phase
        if phase=='axis' then button,phase=game.input:triggerAxis(e.axis,e.value) end
        if phase=='released' and s.aim and controls[button]==s.aim.kind then
          s.deferred=s.aim.kind
        end
        return controls[e.button]~=nil or e.button=='x' or e.button=='start' or e.phase=='axis' and e.axis~='leftx' and e.axis~='lefty'
      end
      return false
    end
    local button,phase=e.button,e.phase
    if phase=='axis' then
      if e.axis=='rightx' or e.axis=='righty' then
        s[e.axis=='rightx' and 'rx' or 'ry']=e.value
        return true
      end
      button,phase=game.input:triggerAxis(e.axis,e.value)
    end
    if controls[button] then
      s.keyboard=false
      if phase then item(controls[button],phase=='pressed') end
      return true
    end
    -- X normally hands field control to the player's lead Pokémon.
    return button=='x' or button=='rightstick'
  end
  function api.key(game,e)
    if not s or not enabled(game) or s.map~=game.session.map then return false end
    if not free() then
      if s.hitstop and e.phase=='released' then
        s.keys[e.key]=nil
        if s.aim and keys[e.key]==s.aim.kind then s.deferred=s.aim.kind end
      end
      return (s.hitstop or s.capture) and not Stack.top() and not Runtime.uiBusy() and (keys[e.key]~=nil or e.key=='x')
    end
    local k=e.key
    if keys[k] or k=='j' or k=='l' or k=='i' or k=='k' then
      s.keyboard=true
      local down=e.phase=='pressed'
      if keys[k] and not (down and s.keys[k]) then item(keys[k],down) end
      s.keys[k]=down
      return true
    end
    return k=='x'
  end
  local function impact(a)
    s.contact={x=a.x,y=a.y,at=s.age}
    s.hitstop=.115
    Field.lock(lock)
  end
  local function land(t)
    local p=s.population
    local target,best
    for _,a in ipairs(p.animals) do
      if a.phase~='flee' and a.phase~='capture' then
        local distance=W.throwContact(a,t.kind,t.x,t.y,s.age)
        if distance and (not best or distance<best) then target,best=a,distance end
      end
    end
    if t.kind=='ball' then
      if not target then hint('The Safari Ball missed.');return end
      impact(target);Audio.playSe(SE.SE_BALL_BOUNCE_2)
      local name=Pokemon.name(target.mon.species)
      if target.spotted and W.front(target,t.fromX,t.fromY)>=math.cos(math.pi/4) and W.random()<.5 then
        W.flee(s,target);hint(name..' swatted the ball away!');return
      end
      local chance=W.catchChance(target,t.fromX,t.fromY,t.distances[target.id] or W.gap(target.x-t.fromX,target.y-t.fromY))
      local caught=W.random()<chance
      W.flee(s,target) -- relinquish any bait before entering the ball
      target.phase='capture'
      s.capture={actor=target,caught=caught,shakes=caught and 3 or math.floor(W.random()*3),age=0,played=0}
      s.contact=nil
      cancelInput()
      return
    end
    if target then
      W.flee(s,target);impact(target)
      Audio.playSe(t.kind=='rock' and SE.SE_M_ROCK_THROW or SE.SE_BALL_BOUNCE_1)
    end
    for _,a in ipairs(p.animals) do
      if a~=target and W.gap(a.x-t.x,a.y-t.y)<=80 then W.distract(a,t.x,t.y) end
    end
    if t.kind=='bait' then
      local c=H.cell(s.habitat,t.x,t.y)
      if not c then return end
      for i=#p.baits,1,-1 do
        local b=p.baits[i]
        if not b.eater and W.gap(b.x-t.x,b.y-t.y)<=160 then table.remove(p.baits,i) end
      end
      p.serial=p.serial+1
      table.insert(p.baits,{id=p.serial,x=t.x,y=t.y,biome=c.biome,remaining=4})
    end
  end
  local function captureStep(dt)
    local cap=s.capture
    if cap.message then return end
    cap.age=cap.age+dt
    local shakes=math.min(cap.shakes,math.max(0,math.floor((cap.age-.48)/.72)+1))
    if shakes>cap.played then Audio.playSe(SE.SE_BALL);cap.played=shakes end
    if cap.age<.6+.72*cap.shakes then return end
    local a=cap.actor
    if not cap.caught then
      Audio.playSe(SE.SE_BALL_OPEN);hint(Pokemon.name(a.mon.species)..' broke free!')
      W.flee(s,a);s.capture=nil;Field.unlock(lock);endIfEmpty();return
    end
    Audio.playSe(SE.SE_BALL_CLICK)
    cap.message=true
    s.enemyName=Pokemon.name(a.mon.species)
    local owner=s
    Message.show('Gotcha! '..s.enemyName..' was caught!',{session=s.session,speed=0,done=function()
      if s~=owner then return end
      s.ball={target={species=a.mon.species,mon=a.mon,status=a.mon.status},itemId=5}
      C.post(s,function()
        if s~=owner then return end
        for i,animal in ipairs(s.population.animals) do if animal==a then table.remove(s.population.animals,i);break end end
        s.capture,s.ball=nil,nil;Field.unlock(lock);endIfEmpty()
      end)
      if not s.captureFlow and s.capture then
        W.flee(s,a);s.capture=nil;Field.unlock(lock);endIfEmpty()
      end
    end})
  end
  local function ageOtherAreas(session,dt)
    local data=session and session.modData and session.modData.safariWildlife
    if not data or not session.map then return end
    for map,p in pairs(data.areas) do
      if map==session.map then
        p.awaySeconds=nil
      elseif p.populated then
        p.awaySeconds=(p.awaySeconds or 0)+math.max(0,dt)
        if p.awaySeconds>5 then
          p.animals,p.populated,p.awaySeconds={},nil,nil
          for _,bait in ipairs(p.baits) do
            if bait.eater then bait.eater,bait.invited=nil,nil end
          end
        end
      end
    end
  end
  function api.update(game,dt,inBattle)
    ageOtherAreas(game.session,dt)
    if inBattle then return end
    if s and (game.session~=s.session or not enabled(game) or game.session.map~=s.map) then leave() end
    if not enabled(game) then
      local data=game.session and game.session.modData and game.session.modData.safariWildlife
      if data and data.lastArea and game.session.map~=data.lastArea then data.lastArea=nil end
      if data and data.sneak and not Safari.isActive(game.session) then data.sneak=nil end
      -- Rest houses and the Secret House share the outdoor visit's clock.
      local map=game.session and game.session.map
      if game.phase=='field' and map and map:match('^FR_SAFARI_ZONE_') and not outdoor[map]
          and Collision._mapId==map and Safari.isActive(game.session) and fieldReady() then
        tickVisit(game,dt)
      end
      return
    end
    if Collision._mapId~=game.session.map or Collision._widthCells<=0 then return end
    if not s then enter(game) end
    s.redX,s.redY=Player.px+8,Player.py+8
    local elapsed=dt
    dt=math.min(.10,math.max(0,dt))
    if s.hitstop then
      s.hitstop=s.hitstop-dt
      if s.hitstop<=0 then s.hitstop=nil;if not s.capture then Field.unlock(lock) end end
      return
    end
    if s.capture then captureStep(dt);return end
    if not free() then cancelInput();return end
    if tickVisit(game,elapsed) then return end
    s.age,s.clock=s.age+dt,s.clock+dt
    if s.deferred then item(s.deferred,false);s.deferred=nil end
    if s.aim then
      local dx=s.rx+(s.keys.l and 1 or 0)-(s.keys.j and 1 or 0)
      local dy=s.ry+(s.keys.k and 1 or 0)-(s.keys.i and 1 or 0)
      local len=W.gap(dx,dy);local speed=len>.15 and 125*dt/math.max(1,len) or 0
      boundCursor(s.aim,dx*speed,dy*speed)
    end
    local mode=s.sneak and (Player.moving and 'sneak' or 'crouch') or
      (Player.moving and (Player.running and 'run' or 'walk') or 'stand')
    s.alertTick=s.alertTick+dt
    local check=s.alertTick>=W.alertInterval
    if check then s.alertTick=s.alertTick-W.alertInterval end
    W.update(s,dt,check,mode)
    for i=#s.throws,1,-1 do
      local t=s.throws[i];t.age=t.age+dt
      if t.age>=t.duration then
        table.remove(s.throws,i);land(t)
        if s.capture or s.hitstop then break end
      end
    end
    endIfEmpty()
  end
  mod.hooks:wrap('movement.speed',function(nextHook,frames,ctx)
    local speed=nextHook(frames,ctx)
    return s and s.sneak and free() and math.max(26,speed) or speed
  end)
  mod.hooks:wrap('encounter.roll',function(nextHook,pool,ctx)
    if outdoor[ctx.mapId] and Safari.isActive(Runtime.getSession()) then return nil end
    return nextHook(pool,ctx)
  end)
  mod.content.tokens:register('KANTO_SAFARI_CLOCK',function(game) return clockText(game.session) end)
  mod.events:on('game.ready',function(ev)
    local game=ev.game
    game.safariVisitSeconds=visitSeconds
    local text=Space.ensureBundle(nil).text
    text.gText_MenuSafariStats=Text.fromAscii('TIME   {KANTO_SAFARI_CLOCK}\\nBALLS  {STR_VAR_3}')
    -- The paid entry script displays this immediately after the ball handoff.
    text['g3:08197d80']=Text.fromAscii("You've got eight minutes! We'll call\\nwhen time or Safari Balls run out.\\pHit a Pokémon with a rock to scare it\\noff. Leave bait to draw others in!\\pSneak up behind a Pokémon and throw\\nyour Safari Ball from close range!")
    -- The guide beside the attendant offers the explanation on any visit.
    text['g3:08197eb0']=Text.fromAscii('Want a few tips for the Safari Game?')
    text['g3:08197ee3']=Text.fromAscii('Different Pokémon live in each of\\nthe four areas. Even in the water!\\pA rock hit scares a Pokémon away.\\nLeave bait, then come back later.\\pWatch the eye above each Pokémon.\\nSneak up behind it before it spots you.\\pThe closer you are when you throw\\nyour Safari Ball, the better!')
    text['g3:0819809e']=Text.fromAscii('Good luck out there!')
    text['g3:08177ceb']=Text.fromAscii('When a rock lands nearby, Pokémon\\nturn to look. A direct hit scares them off!')
    text.Help_Text_AnswerWhatAreSafariRules=Text.fromAscii('You have eight minutes and 30 Safari Balls.\\pOpen the menu to check your time and balls.')
    game.safariWildlife=api
    local earlier=game.collectFieldActors
    game.collectFieldActors=function(list,cx,cy,w,h)
      if earlier then earlier(list,cx,cy,w,h) end
      if s and s.game==game and s.map==game.session.map and game.phase=='field' then
        s.camera={x=cx,y=cy,w=w,h=h}
        view.collect(s,list,W)
      end
    end
    local pending=game.safariBallPending
    game.safariBallPending=function()
      return s and s.game==game and (s.capture~=nil or #s.throws>0 or s.ending) or pending and pending()
    end
    local allowed=game.allowsFieldWildBattle
    game.allowsFieldWildBattle=function() return not enabled(game) and (not allowed or allowed()) end
  end)
  function api.hud(game,viewport)
    if s and s.game==game and s.map==game.session.map and (free() or s.hitstop or s.capture and not s.capture.message) then
      view.hud(s,viewport,clockText(s.session))
    end
  end
  function api.spawnAt(species,level,x,y)
    local cell=s and H.cell(s.habitat,x,y)
    if cell then return W.spawn(s,cell,species,level) end
  end
  function api.current() return s end
  return api
end
