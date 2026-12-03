-- Bridge native story events and the real-time simulation into one session file.
return function(mod, activeBattle)
  local log = require("src.debug.PlayLog")
  local Stack = require("src.ui.game3.stack")
  log.start()
  log.event("mod.loaded", {id="kanto_field", build=mod:read("build-id.txt")})

  local function nativeEvent(name, event)
    local values = {}
    for key,value in pairs(event) do
      if type(value)=="number" or type(value)=="boolean" or type(value)=="string" then
        values[key]=value
      end
    end
    if type(event.mon)=="table" then values.speciesId=event.mon.species or event.mon.speciesId end
    log.event(name,values)
  end
  for _,name in ipairs({
    "save.loading","save.loaded","save.created","save.writing","map.entered","map.reloaded","player.warped",
    "world.stepped","world.interacted","world.trainer_engaged","world.blacked_out","script.started","script.ended",
    "battle.started","battle.ended","battle.move_used","battle.damage_dealt","battle.fainted","battle.ball_thrown",
    "pokemon.received","pokemon.caught","pokemon.evolved","pokemon.level_up","pokemon.move_learned",
  }) do
    mod.events:on(name,function(event) nativeEvent(name,event) end)
  end

  local function actorState(a)
    local statuses={}
    for status in pairs(a.statuses or {}) do statuses[#statuses+1]=status end
    table.sort(statuses)
    if (a.sleep or 0)>0 then statuses[#statuses+1]="asleep" end
    local stamina=a.stamina and ("%.0f"):format(a.stamina) or "-"
    return ("#%d dex=%d hp=%d/%d stamina=%s pos=%.0f,%.0f target=%s cast=%s status=%s%s"):format(
      a.id,a.species,a.hp,a.maxHP,stamina,a.x,a.y,tostring(a.lockTarget or "-"),
      a.attack and a.attack.key or "-",table.concat(statuses,","),a.withdrawn and " withdrawn" or "")
  end
  local function snapshot(game,s)
    local session=game and game.session
    local top=Stack.top()
    local fields={map=session and session.map, x=session and session.x, y=session and session.y,
      screen=top and top.id or "field", phase=game and game.phase}
    if s then
      fields.time=("%.2f"):format(s.world.time)
      fields.item=s.item
      fields.selectedSlot=s.selectedSlot
      fields.target=s.targetId
      fields.rate=s.clock and s.clock.rate
      fields.cinematic=s.cut and s.cut.phase or s.transfer and s.transfer.mode or s.wildIntro and s.wildIntro.phase
      fields.outcome=s.outcome or s.world.winner
      fields.projectiles=#s.world.projectiles
      for _,a in ipairs(s.world.actors) do fields["actor"..a.id]=actorState(a) end
    end
    log.event("state",fields)
  end

  local lastGame,lastScreen,lastPhase,elapsed
  log.context=function() snapshot(lastGame,activeBattle()) end
  local D={event=log.event}
  function D.update(game,dt)
    lastGame=game
    local s=activeBattle()
    local screen=Stack.top()
    local phase=game.phase
    elapsed=(elapsed or 0)+dt
    if screen~=lastScreen or phase~=lastPhase or (s and elapsed>=2) then
      lastScreen,lastPhase,elapsed=screen,phase,0
      snapshot(game,s)
    end
  end
  function D.attach(s)
    log.event("combat.open",{map=s.game.session.map,trainer=s.trainerId,practice=s.practice,dojo=not not s.dojo,
      towerGhost=s.towerGhost,scripted=s.foe and not not s.foe.wildScripted})
    snapshot(s.game,s)
    s.world.onPlayEvent=function(event)
      local actor=s.world.actors[event.actor]
      log.event("combat."..event.kind,{t=("%.3f"):format(event.time),actor=event.actor,
        species=actor and actor.species, move=actor and actor.attack and actor.attack.key,
        detail=event.text,x=event.x,y=event.y})
    end
  end
  return D
end
