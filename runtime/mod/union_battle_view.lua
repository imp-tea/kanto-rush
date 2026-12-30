-- Keep field coordinates and simulation IDs identical on both machines.
-- Only the HUD puts the local team first, as in a story battle.
local Client=require("src.online.Client")
local Items=require("src.core.game3.items_data")
local Union=require("src.core.game3.link.union_room")
local Pics=require("src.core.game3.constants.firered.trainer_classes").byName
return function(view,Cinematic,Meters,Portraits,memory,Controls)
  return function(m,game)
    local s,seat=m.display or m.state,m.seat
    local own,peer=s.sides[seat],s.sides[3-seat]
    local actors=s.world.actors
    local field=setmetatable({staticCamera=game.session.options.kantoBattleCamera=="static",focusX=184,focusY=120,blackout=0},{__index=s})
    -- Start each shared battle looking at its own arena. The plaza is
    -- substantially wider than a field encounter.
    field.cameraFx=m.state.vfx
    if s.coop then field.focusX,field.focusY=s.world.w/2,s.world.h/2 end
    local hud=setmetatable({world=setmetatable({actors={},winner=false},{__index=s.world}),
      team=own.team,opponents=s.coop and s.opponents or peer.team,fighters={},blackout=0,trainerId=s.coopTrainer or not s.coop,
      holdToUse=m.holdToUse,
      game={session={gender=game.session.gender,dex=game.session.dex}},canConcede=not s.coop or s.coopTrainer~=nil,unionOpponent=m.names[3-seat]},
      {__index=s})
    for _,member in ipairs(not s.coop and Client.plaza().members or {}) do
      if not s.coop and member.slot==12-m.roomSeat then
        hud.trainerPic=member.avatar.gender==1 and Pics.TRAINER_PIC_LEAF or Pics.TRAINER_PIC_RED
      end
    end
    local function sync()
      local a,b=actors[seat],actors[3-seat]
      if s.coop then
        field.watchedAlly=a.withdrawn and b or nil
        b=actors[(field.watchedAlly or a).selectedTarget]
        peer=s.sides[b.id]
      end
      hud.world.actors[1],hud.world.actors[2]=a,b
      hud.mon,hud.foe=own.team[own.slot],peer.team[peer.slot]
      hud.slot,hud.enemySlot=own.slot,peer.rosterIndex or peer.slot
      hud.playerName,hud.enemyName=own.name,peer.name
      hud.fighters[own.slot]=a
      hud.selectedSlot,hud.swapRemaining=m.preview and m.preview.previewAim.selected or own.selected,own.wait
      hud.held,hud.keyboard=(m.preview or a).unionHeld or {},not m.pad
      hud.running,hud.runElapsed=own.concede>0,own.concede/120
      if own.kit then
        hud.itemHold=m.itemHold
        hud.item,hud.itemReady=own.kit[own.index],own.itemReady
        hud.kitLabel=hud.item and Items.displayName(hud.item) or "Empty"
        if own.bag then
          hud.kitLabel=hud.item and hud.kitLabel.." x"..own.bag.count[hud.item] or nil
          hud.ball=false -- Keep the two local panels visible during a throw.
        end
      end
      local link=m.link
      local ping=link and link.rtt and link.rtt>=0 and link.rtt.."ms" or "--"
      hud.route=link and link.direct and "P2P" or "Relay"
      hud.quality=ping.."  "..(link and link.loss or 0).."% loss"
      hud.notice=not s.coop and m.tick<360 and ("Battle starts in "..math.ceil((360-m.tick)/120)) or nil
      if s.coop and field.watchedAlly then hud.notice="Watching "..m.names[3-seat] end
      hud.noticeUntil=field.watchedAlly and math.huge or 1
      if s.coop then
        field.cut,hud.cut,hud.introPrompt=nil,nil,nil
        local k=s.knockouts
        if m.tick>=234 and m.tick<360 then
          local foes=s.sides[3].name..(s.sides[4] and " and "..s.sides[4].name or "")
          hud.introPrompt=true
          hud.introText=s.coopTrainer and m.walk.trainer.npc.name.." sent out "..foes.."!" or "Wild "..foes.." appeared!"
        elseif k then
          local id=k.ids[k.at]
          local back=k.ticks>=k.pullBack
          local cut={actor=actors[id],brief=true,static=field.staticCamera,
            phase=back and "pullBack" or "faint",time=back and (k.ticks-k.pullBack)/120 or math.min(.24,k.ticks/300)}
          field.cut,hud.cut=cut,cut
          if k.ticks>=34 then
            local owner=id==seat and "Your " or id<=2 and m.names[id].."'s " or ""
            hud.introPrompt,hud.introText=true,owner..s.sides[id].name.." fainted!"
          end
        elseif s.announcement then
          hud.introPrompt,hud.introText=true,s.announcement.text
        end
      end
      if s.ball then
        local ball=s.ball
        local who=ball.owner==seat and "You" or m.names[ball.owner]
        local name=s.sides[ball.actor.id].name
        hud.notice=not ball.revealed and (who.." threw a ball at "..name.."!") or
          ball.caught and (who.." caught "..name.."!") or (name.." broke free!")
        hud.noticeUntil=math.huge
      elseif own.notice and s.age<own.untilAge then
        hud.notice,hud.noticeUntil=own.notice,own.untilAge
      end
      if s.coop then
        hud.clock={rates={},shade=s.pausedBy and 1 or 0}
        if s.pausedBy==seat then
          hud.clock.rates[s.itemPrompt and "selector" or s.pauseMode]=0
          hud.notice=nil
        elseif s.pausedBy then
          hud.notice,hud.noticeUntil="Waiting for "..m.names[s.pausedBy].."...",math.huge
          m.itemHold=nil
        end
      end
    end
    sync()
    hud.meters=Meters.new(hud)
    hud.portraits=Portraits.new(hud,memory)
    m.hud=hud
    function m.pressed(slot) Controls.pressed(hud,slot) end
    function m.draw(v)
      if not (m.walk and m.walk.approach and m.tick<234) then view.hud(hud,v) end
    end
    function m.returnStep(dt)
      if not field.returnPan then
        local p=m.walk.me
        field.returnPan={age=0,duration=.85,from=field.lastCamera,toX=p.px+8,toY=p.py+8}
        m.returning=true
      end
      local pan=field.returnPan
      pan.age=math.min(pan.duration,pan.age+math.min(dt,.1))
      return pan.age>=pan.duration
    end
    local remote=Union.vobjId(12-m.roomSeat)
    function m.fieldViewOptions(width,height)
      local options=view.field(field,width,height)
      if m.walk then return m.walk.battleView(field,options,m.tick) end
      local t=math.min(1,m.tick/108)
      options.cameraBlend=t*t*(3-2*t)
      local collect=options.collectActors
      -- Move just the two draw records. The real trainers stay at their
      -- conversation tiles, even if the connection drops during the match.
      function options.collectActors(list)
        for i=#list,1,-1 do
          local native=list[i]
          local side=native.kind=="player" and seat or
            (native.eventObject and native.eventObject.virtualId==remote and 3-seat)
          if native.kind=="follower" then table.remove(list,i)
          elseif side then
            local sprite={}
            for k,v in pairs(native) do sprite[k]=v end
            local x=s.ground.ox+(side==1 and 128 or 240)-8
            local y=s.ground.oy+176-8
            sprite.x=math.floor(native.x+(x-native.x)*t+.5)
            sprite.y=math.floor(native.y+(y-native.y)*t+.5)
            sprite.sortY=sprite.y
            sprite.facing=t<1 and "up" or (side==1 and "right" or "left")
            sprite.walkPhase=t<1 and math.floor(m.tick/10)%2 or 0
            sprite.stepFlip=math.floor(m.tick/20)%2==1
            list[i]=sprite
          end
        end
        collect(list)
      end
      return options
    end
    return function(dt)
      sync()
      field.preview=m.preview
      if s.coop and m.tick<360 then
        local b=actors[3]
        if m.tick<=264 then
          field.focusX,field.focusY=b.x,b.y-10
        else
          Cinematic.follow(field,dt)
        end
      elseif not field.cut then Cinematic.follow(field,dt) end
      hud.meters:update(dt)
      hud.portraits:update(dt)
    end
  end
end
