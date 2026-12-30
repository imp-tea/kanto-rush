-- The field simulation stays stopped while this clock runs. Camera positions
-- are resolved at draw time so resizing during a pan keeps its endpoints.
local StatGrowth=require("src.ui.game3.stat_growth")
local C={}
local duration={faint=.24,pullBack=.44,toOpponent=.78,reveal=.40,toPlayer=.80,wildFaint=.60,toField=.80}
local function phaseDuration(c)
  if c.phase=="toOpponent" then return c.outbound or duration.toOpponent end
  if c.phase=="toPlayer" then return c.inbound or duration.toPlayer end
  return c.phase=="toField" and (c.returnDuration or duration.toField) or duration[c.phase]
end
local function ease(t)
  t=math.min(1,math.max(0,t))
  return t*t*(3-2*t)
end
local function phase(c,name)
  c.phase,c.time=name,0
end
local hookDelay,flightTime=.12,.68
function C.startWild(s,hook)
  s.wildIntro={phase=hook and 'fishing' or 'focus',time=0,hook=hook}
  -- The starting positions (including the fishing landing) are already
  -- known. Keep this framing through the reveal, return and first live tick.
  if not s.staticCamera then C.follow(s,0,true) end
  if hook then s.introPrompt=nil end
end

function C.openingBlend(s)
  if s.lab and s.group then return 1 end
  return ease(s.age/.95)
end

-- Keep the simulation actor at the validated landing. Draw and depth-sort
-- its single real sprite along the arc while the encounter clock is stopped.
function C.fishingPose(s,a)
  local c=s.wildIntro
  if not c or c.phase~='fishing' or a~=s.world.actors[2] then return a.x,a.y,0,0 end
  local t=math.max(0,math.min(1,(c.time-hookDelay)/flightTime))
  local hook=c.hook
  local x=hook.x+(a.x-hook.x)*ease(t)
  local y=hook.y+(a.y-hook.y)*ease(t)
  local buried=1-ease(t/.22)
  local wet=buried+(a.waterTerrain==1 and ease((t-.78)/.22) or 0)
  return x,y,4*26*t*(1-t),buried,wet
end

function C.updateWild(s,dt,vfx)
  local c=s.wildIntro
  local previous=c.time
  c.time=c.time+dt
  if c.phase=='fishing' then
    local audio=require('src.core.game3.audio')
    local se=require('src.core.game3.se_ids')
    if previous<hookDelay and c.time>=hookDelay then
      vfx.dust(s,s.vfx,c.hook.x,c.hook.y,10)
      audio.playSe(se.SE_PUDDLE)
    end
    if c.time>=hookDelay+flightTime then
      local b=s.world.actors[2]
      vfx.dust(s,s.vfx,b.x,b.y,10)
      audio.playSe(b.waterTerrain==1 and se.SE_PUDDLE or se.SE_LEDGE)
      s.audio:cry(b,'encounter')
      s.introPrompt=true
      phase(c,'focus')
    end
    return
  end
  -- Even an immediate confirm finishes the initial pan before returning.
  if c.phase=='focus' and c.time>=1.15 and not s.introPrompt and not c.waitCries then
    phase(c,'return')
  elseif c.phase=='return' and c.time>=duration.toPlayer then
    s.wildIntro=nil;s.intro=0
  end
end
local knockoutRate=.4
local function beginFaint(s,cut)
  -- Slow the impact itself. The dedicated shot replaces ordinary hit stop
  -- so the burst, hurt animation and camera run on one clock from contact.
  cut.phase,cut.time="faint",0
  if s.staticCamera then
    cut.static=true
    s.cut=cut
    s.attack,s.dodge=nil,nil
    return
  end
  if s.hitLag>0 then cut.contact=s.hitFeedback end
  s.cut,s.hitLag,s.hitFeedback=cut,0,nil
  s.clock:set("knockout",knockoutRate)
  s.attack,s.dodge=nil,nil
end
function C.start(s,nextName,rewards)
  beginFaint(s,{fallen=s.enemyName,nextName=nextName,wild=not s.trainerId,
    rewards=rewards,rewardIndex=1,returnDuration=math.max(.8,s.ground.retreatDuration or 0)})
end
-- Losses and the Combat Lab have their own result handlers. Play the same
-- slowed contact shot before handing control back, without entering rewards.
function C.finishShot(s)
  if s.staticCamera or s.finishPlayed or s.cut then return end
  s.finishPlayed=true
  for _,a in ipairs(s.world.actors) do
    if a.hp<=0 and not a.withdrawn then
      beginFaint(s,{actor=a,brief=true})
      return
    end
  end
end
-- Give long sweeps more time, with a bounded pause even across a large map.
local function panTime(base,x,y,to)
  local dx,dy=x-to.x,y-to.y
  return base+math.min(.65,math.max(0,math.sqrt(dx*dx+dy*dy)-96)/440)
end
local function frameTrainer(s,from)
  local c,rival=s.cut,s.ground.rival
  if s.staticCamera or not (c.nextName and rival) then return end
  c.outbound=panTime(duration.toOpponent,from.x,from.y,rival)
end
function C.reinforce(s,name,deploy,resume)
  s.cut={phase='toOpponent',time=0,nextName=name,deploy=deploy,resume=resume,reinforcement=true}
  frameTrainer(s,s.world.actors[1])
  s.attack,s.dodge,s.pendingChannel=nil,nil,nil
end
function C.battleContinues(s)
  local c=s.cut
  if c.nextName or s.rocket and s.rocket:reserve()then return true end
  for i=2,#s.world.actors do
    local foe=s.world.actors[i]
    if foe.hp>0 and not foe.withdrawn then return true end
  end
  return false
end
local function returnToPlayer(s)
  local c=s.cut
  if not s.staticCamera then
    -- Restore the group's real selection before measuring the destination.
    -- The cut still blocks combat until the pan has landed.
    if c.resume then c.resume();c.resume=nil end
    C.follow(s,0,true)
    if c.outbound then c.inbound=panTime(duration.toPlayer,s.focusX,s.focusY,s.ground.rival) end
  end
  phase(c,"toPlayer")
end
local function showOpponent(s)
  local c=s.cut
  if s.rewardFlow and not c.evolutionsDone then
    c.evolutionsDone=true
    if C.battleContinues(s)then
      s.rewardFlow.afterRewards(function()showOpponent(s)end)
      return
    end
    -- Final KO: retain leveledSlots through closing dialogue/camera return.
    -- finish() owns the post-battle evolution checkpoint.
  end
  if c.nextName then phase(c,"announce")
  elseif c.groupContinue then returnToPlayer(s)
  elseif s.trainerId then phase(c,"dialogue"); s.page=1
  else phase(c,"wildFaint") end
end
function C.advance(s,sendOut)
  local c=s.cut
  if c.phase=="faintText" or c.phase=="rewards" then
    if c.phase=="rewards" then
      local reward=c.rewards[c.rewardIndex]
      if c.statWindow then
        StatGrowth.advance()
        if StatGrowth.isOpen() then return end
        c.statWindow=nil
      elseif reward.levelStep then
        StatGrowth.open(reward.mon,reward.levelStep.oldStats,reward.levelStep.newStats)
        c.statWindow=true
        return
      end
      if reward.moveTutorialEnd then
        s.game.session.modData.kantoMoveTutorialSeen=true;s.moveTutorialPending=nil
      end
      if reward.learnedMove and s.rewardFlow then
        s.rewardFlow.assign(reward,function()
          c.rewardIndex=c.rewardIndex+1
          if c.rewards[c.rewardIndex]then phase(c,"rewards")else showOpponent(s)end
        end)
        return
      end
      c.rewardIndex=c.rewardIndex+1
    end
    if c.rewards[c.rewardIndex] then phase(c,"rewards") else showOpponent(s) end
  elseif c.phase=="announce" then
    if c.deploy then c.deploy()else sendOut(s)end
    phase(c,"reveal")
  end
end
function C.closeStats(s)
  if s.cut and s.cut.statWindow then
    StatGrowth.close({silent=true})
    s.cut.statWindow=nil
  end
end
function C.update(s,dt,finish,transfer)
  local c=s.cut
  local hold=phaseDuration(c)
  if not hold then return end
  c.time=c.time+dt
  if c.phase=="faint" then
    local fallen=c.actor or s.world.actors[2]
    fallen.age=c.time
    local cast=c.contact and c.contact.cast
    if cast then cast.age=cast.age+dt end
  end
  if c.time<hold then return end
  if c.phase=="faint" then
    s.clock:set("knockout",nil)
    c.contact=nil
    c.continuing=not c.static and not c.brief and C.battleContinues(s)
    frameTrainer(s,c.actor or s.world.actors[2])
    phase(c,c.brief and "pullBack" or "toOpponent")
  elseif c.phase=="pullBack" then
    if s.dojo then s.endAge=duration.faint end
    s.cut,s.framing=nil,nil
  elseif c.phase=="toOpponent" then
    if c.reinforcement then phase(c,"announce")
    else
      phase(c,"faintText")
      if s.ground.rival then
        local fallen=c.actor or s.world.actors[2]
        transfer.start(s,fallen,fallen.fieldTrainer or s.ground.rival,"recall")
      end
    end
  elseif c.phase=="reveal" then
    returnToPlayer(s)
  elseif c.phase=="toPlayer" then
    s.cut=nil
    if s.staticCamera then s.focusX,s.focusY,s.framing=nil,nil,nil end
    if c.resume then c.resume()end
  elseif c.phase=="wildFaint" then
    if c.resume and not c.groupFinal then returnToPlayer(s) else phase(c,"toField") end
  elseif c.phase=="toField" then
    s.cut=nil
    finish(s,"win")
  end
end
function C.endDialogue(s)
  s.page=nil
  phase(s.cut,"toField")
end
-- Follow in stage coordinates, independent of viewport size and render rate.
-- Only the desired focus is tethered. A dodge or teleport can outrun the camera.
function C.follow(s,dt,instant)
  if s.world.winner then return end
  local a=s.watchedAlly or s.preview or s.world.actors[s.unionSeat or 1]
  local tx,ty=a.x,a.y
  local foe=s.world.actors[a.lockTarget or s.watchedAlly and a.selectedTarget]
  local escaping=s.safari and s.safari.pilot and s.safari.pilot.phase=="fleeing"
  local locked=foe and foe.hp>0 and not foe.withdrawn and not escaping
  if locked then
    local dx,dy=(foe.x-a.x)*.5,(foe.y-a.y)*.5
    local distance=math.sqrt(dx*dx+dy*dy)
    local scale=distance>100 and 100/distance or 1
    tx,ty=tx+dx*scale,ty+dy*scale
  end
  if not s.staticCamera and not s.safari and s.towerGhost~="hidden" then
    -- Measure the space needed on each side of the point we're following.
    -- Extra fighters can widen the shot without dragging its centre away.
    local spanX,spanY=0,0
    if locked then
      for _,b in ipairs(s.world.actors) do
        if b.hp>0 and not b.withdrawn then
          spanX=math.max(spanX,2*math.abs(b.x-tx))
          spanY=math.max(spanY,2*math.abs(b.y-ty))
        end
      end
      ty=ty-9
    end
    local f=s.framing or {x=spanX,y=spanY,weight=0}
    s.framing=f
    -- Open faster than we close. Ignore small changes at melee distance.
    local function approach(old,new)
      if instant then return new end
      local speed=new>old and 12 or 5
      return new+(old-new)*math.exp(-speed*dt)
    end
    if locked then f.x,f.y=approach(f.x,spanX),approach(f.y,spanY) end
    f.weight=approach(f.weight,locked and 1 or 0)
  end
  local x,y=s.focusX or a.x,s.focusY or a.y
  local dx,dy=tx-x,ty-y
  local distance=math.sqrt(dx*dx+dy*dy)
  local step=s.walkSpeed*dt
  if instant or distance<=math.min(step,.05) then
    s.focusX,s.focusY=tx,ty
  else
    -- Ease the last few pixels when an actor stops or the target changes.
    local fraction=math.min(step/distance,1-math.exp(-16*dt))
    s.focusX,s.focusY=x+dx*fraction,y+dy*fraction
  end
end
-- The push and the following pan share one endpoint, including on resize.
local function shot(c)
  if not c then return 0,0 end
  if c.phase=="faint" then
    -- Lead with the first impact frame, then coast to the hold.
    local t=math.min(1,(c.time+knockoutRate/120)/.1)
    return c.static and 0 or t*(2-t),0
  end
  if c.phase=="toOpponent" or c.phase=="pullBack" then
    return (c.static or c.reinforcement) and 0 or 1,ease(c.time/phaseDuration(c))
  end
  return 0,1
end

function C.hudOpacity(c)
  local push,pull=shot(c)
  return 1-push*(1-ease((pull-.35)/.65))
end

local zoomStrength=.5
-- The opening wild pan already reached battle zoom. After a knockout,
-- the return pan changes position and zoom together.
local function panProgress(s)
  local c=s.wildIntro or s.cut
  if c and (c.phase=="return" or c.phase=="toPlayer") then return ease(c.time/(c.inbound or duration.toPlayer)) end
  if s.transfer and s.trainerId and s.intro>0 and not s.cut then
    return ease(s.transfer.time/s.transfer.duration)
  end
  return 1
end

function C.zoom(s,width,height,pixels)
  if s.staticCamera then return 1,1 end
  local f=s.framing
  local zoom=1
  -- Calculate full travel in display pixels, then blend toward map zoom.
  local function magnification(factor,minWidth,minHeight)
    local limit=math.min(width/minWidth,height/minHeight)
    local whole=math.floor(math.min(limit*pixels,factor*pixels+.5))/pixels
    if whole<=1 then return math.max(1,math.min(factor,limit)) end
    return whole
  end
  local wide=pixels>=2 and .8 or 1
  local c=s.cut
  if f then
    local close=magnification(1.7,162,108)
    local distance=math.sqrt(f.x*f.x+f.y*f.y)
    local target=close+(wide-close)*ease((distance-38)/166)
    target=math.max(wide,math.min(target,width/(f.x+88),height/(f.y+88)))
    local blend=1
    if s.wildIntro then blend=C.openingBlend(s)
    elseif not c then blend=panProgress(s) end
    zoom=1+(target-1)*ease(f.weight)*blend
  end
  local peak=magnification(3,100,72)
  -- A continuing wild group stays on the fallen Pokemon. A trainer switch
  -- instead pulls back during the pan, leaving room for the throw. Use the
  -- same stable endpoint before and after the actor is replaced.
  local hold=c and c.continuing and not c.nextName and peak or 1
  if c and c.phase=="toPlayer" then
    zoom=hold+(zoom-hold)*panProgress(s)
  elseif c and c.continuing then
    local _,pull=shot(c)
    zoom=peak+(hold-peak)*pull
  elseif c then
    local push,pull=shot(c)
    local baseZoom=zoom
    zoom=zoom+(peak-zoom)*push
    zoom=zoom+((c.brief and s.coop and baseZoom or 1)-zoom)*pull
  end
  if s.returnPan then zoom=zoom+(1-zoom)*ease(s.returnPan.age/s.returnPan.duration) end
  return 1+zoomStrength*(zoom-1),1+zoomStrength*(wide-1)
end

function C.camera(s,width,height,ground)
  local a=s.world.actors[1]
  local stage=s.ground
  if s.practice and not s.returnPan then return ground.camera(stage.ox+a.x,stage.oy+a.y,width,height)end
  local function origin(x,y)
    if s.staticCamera then return math.floor(stage.ox+x-width/2),math.floor(stage.oy+y-height/2) end
    return stage.ox+x-width/2,stage.oy+y-height/2
  end
  local ax,ay=origin(a.x,a.y)
  if s.captureTransition and s.returnedToField and not s.returnPan then
    local red=stage.trainer
    return math.floor(stage.ox+(red.startX or red.x)-width/2),math.floor(stage.oy+(red.startY or red.y)-height/2)
  end
  if s.returnPan then
    local p=s.returnPan;local from=p.from
    local sx,sy=from and from.x or ax,from and from.y or ay
    if from then sx=sx+(from.width-width)/2;sy=sy+(from.height-height)/2 end
    if p.fade then return sx,sy end
    local red=stage.trainer
    local ex=math.floor(stage.ox+(red.startX or red.x)-width/2)
    local ey=math.floor(stage.oy+(red.startY or red.y)-height/2)
    if p.toActor then ex,ey=ax,ay end
    if p.toX then ex,ey=math.floor(p.toX-width/2),math.floor(p.toY-height/2) end
    local t=ease(p.age/p.duration)
    return math.floor(sx+(ex-sx)*t+.5),math.floor(sy+(ey-sy)*t+.5)
  end
  if s.wildIntro then
    local b=s.world.actors[2]
    -- Exploration already renders connected maps/border beyond map edges.
    -- Don't clamp this shot to a narrow route: that can leave the appearing
    -- Pokemon at the screen edge even after the pan has finished.
    local x,y,lift=C.fishingPose(s,b)
    local bx,by=origin(x,y-10-lift*.25)
    local c=s.wildIntro
    if c.phase~="return" then return bx,by end
    if s.framing then ax,ay=origin(s.focusX,s.focusY) end
    local t=panProgress(s)
    if s.staticCamera then return math.floor(bx+(ax-bx)*t+.5),math.floor(by+(ay-by)*t+.5) end
    return bx+(ax-bx)*t,by+(ay-by)*t
  end
  local c=s.cut
  local x,y=s.focusX or a.x,s.focusY or a.y
  if not c or c.phase=="toPlayer" then
    if not c then
      local progress=panProgress(s)
      x,y=a.x+(x-a.x)*progress,a.y+(y-a.y)*progress
    end
    -- The tether can exceed half a narrow viewport. Keep the controlled
    -- fighter on screen even if a distant target is beyond the widest shot.
    if s.framing then
      local player=s.watchedAlly or s.preview or s.world.actors[s.unionSeat or 1]
      local mx,my=math.max(0,width/2-24),math.max(0,height/2-26)
      x=math.max(player.x-mx,math.min(player.x+mx,x))
      y=math.max(player.y-9-my,math.min(player.y-9+my,y))
    end
    if not c then
      if s.lab and s.group then return ground.camera(stage.ox+x,stage.oy+y,width,height) end
      return origin(x,y)
    end
    if s.framing then ax,ay=origin(x,y) end
  end
  local subject=(c.continuing and not c.nextName and c.actor) or stage.rival or c.actor or s.world.actors[s.targetId or 2]
  local bx,by=origin(subject.x,subject.y-10)
  local t=1
  if c.phase=="faint" or c.phase=="toOpponent" or c.phase=="pullBack" then
    local push,pull=shot(c)
    local b=c.actor or s.world.actors[2]
    local body=s.world.library.bodies[tostring(b.species)]
    -- Keep the attacker in the opposite third on a close strike. At long
    -- range let it leave the frame and centre the shot on the impact.
    local dx,dy=x-b.x,y-(b.y-9)
    -- Less vertical room between the bars, especially above tall sprites.
    local pair=1-ease((math.sqrt(dx*dx+4*dy*dy)-34)/22)
    local lift=math.max(15,body.idle_height*.6)
    local impactX=b.x+pair*dx*.67
    local impactY=b.y-lift+pair*dy*.67
    ax,ay=origin(x+(impactX-x)*push,y+(impactY-y)*push)
    if c.brief then bx,by=origin(x,y) end
    t=pull
  elseif c.phase=="toPlayer" then
    t=1-panProgress(s)
  elseif c.phase=="toField" then
    -- Match FireRed's actual exploration camera on the last frame.
    local red=stage.trainer
    ax=math.floor(stage.ox+(red.startX or red.x)-width/2)
    ay=math.floor(stage.oy+(red.startY or red.y)-height/2)
    t=1-ease(c.time/phaseDuration(c))
  end
  return ax+(bx-ax)*t,ay+(by-ay)*t
end
function C.message(s)
  if s.coop and s.introPrompt then return s.introText end
  if s.transfer or s.cut and s.cut.brief then return end
  if s.page then return s.pages[s.page] end
  if s.introPrompt then return s.introText end
  if s.tutorialMessage and s.tutorialMessage()then return s.tutorialMessage()end
  if s.outcome then return s.resultText end
  -- Group practice shows the team result, even if the player fell earlier.
  if s.lab and s.group then return end
  if s.world.winner and s.world.winner~=1 and (s.finishPlayed or s.staticCamera and s.hitLag<=0) and not s.lossRead then
    return s.playerName.." fainted!"
  end
  local c=s.cut
  if not c then return end
  if c.phase=="faintText" then return c.fallen.." fainted!" end
  if c.phase=="rewards" then
    local reward=c.rewards[c.rewardIndex]
    return s.keyboard and reward.keyboardText or reward.text
  end
  if c.phase=="announce" then
    return s.trainerName.." sends out "..c.nextName.."!"
  end
end
function C.enemyAlpha(c)
  if c.brief or c.reinforcement then return 1 end
  if c.wild then
    if c.phase=="toField" or c.phase=="toPlayer"then return 0 end
    return c.phase=="wildFaint" and 1-ease(c.time/duration.wildFaint) or 1
  end
  if c.phase=="faint" or c.phase=="toOpponent" or c.phase=="reveal" or c.phase=="toPlayer" then return 1 end
  return 0
end
function C.barAmount(c)
  if c.phase=="toPlayer" then return math.min(1,(phaseDuration(c)-c.time)/.25) end
  return 1-C.returnProgress(c)
end
function C.returnProgress(c)
  return c and c.phase=="toField" and ease(c.time/phaseDuration(c)) or 0
end
return C
