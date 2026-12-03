-- Real main.lua lifecycle adapters; factory(T). No separate simplified battle.
return function(T)
 local L={}
 function L.attach(s,api)
  local w=s.world
  -- Identity is the stable battle-party Pokemon TABLE, never a species number,
  -- selected HUD slot or not-yet-instantiated reserve actor.
  T.attach(s,{
   identity=function(a)return a.id==1 and s.team[s.slot]or s.opponents[a.groupSlot or s.enemySlot]end,
   healthy=function(mon)
    for _,a in ipairs(w.actors)do
     local current=a.id==1 and s.team[s.slot]or s.opponents[a.groupSlot or s.enemySlot]
     if current==mon then return a.hp>0 end
    end
    return (mon.hp or 0)>0
   end,
   reserve=function(a)
    if a.id==1 then
     local slot=s.selectedSlot;local mon=slot and s.team[slot]
     if slot~=s.slot and mon and mon.hp>0 then return mon end
    elseif s.rocket then return s.rocket:reserve()
    elseif (s.trainerId or s.dojoTeam) and not s.pairTrainers then
     if s.aiTeam and s.aiTeam.valid(a,a.aiReserveToken) then return a.aiReserveToken end
     if s.aiTeam and s.aiTeam.enabled(a) then
      local rows=s.aiTeam.list(a);return rows[1] and rows[1].token
     end
     for slot=s.enemySlot+1,#s.opponents do local mon=s.opponents[slot];if mon.hp>0 then return mon end end
    end
   end,
  })
  local result=w.onOutcomeResolved
  w.onOutcomeResolved=function(outcome)
   if result then result(outcome)end
   if s.group then w.tFlow.lastTransaction=nil;return end
   local tx=w.tFlow.lastTransaction
   if tx and tx.playerFainted and tx.foeFainted then
    local participants={};for slot,on in pairs(s.participants or {})do participants[slot]=on end
    local nextFoe;for slot=s.enemySlot+1,#s.opponents do if s.opponents[slot].hp>0 then nextFoe=s.opponents[slot];break end end
    s.tSimultaneous={foe=s.foe,participants=participants,playerReserve=api.nextMember(s,s.slot,1),foeReserve=nextFoe,phase='player_faint'}
    s.mon.hp,s.foe.hp=w.actors[1].hp,w.actors[2].hp
    -- Existing native loss acknowledgement/recall/chooser is authoritative.
    w.winner=0
   end
   w.tFlow.lastTransaction=nil
  end
  s.battleFlowLifecycle={
   api=api,
   poll=function()
    local pending=s.tSimultaneous
    if not pending or pending.phase~='player_selected' or s.transfer or s.choosingReplacement then return end
    if w.actors[1].hp<=0 then return end
    pending.phase='foe_faint';s.participants=pending.participants
    w.winner=1;s.endAge=0;s.lossRead,s.lossRecalled=nil,nil
   end,
   selected=function()
    if s.tSimultaneous then s.tSimultaneous.phase='player_selected' end
   end,
   award=function(callback)
    local pending=s.tSimultaneous
    if not pending then return callback()end
    if pending.awarded then return {}end
    pending.awarded=true;s.participants=pending.participants
    local rewards=callback();s.tSimultaneous=nil
    return rewards
   end,
  }
  -- Exact production callbacks are exposed for integration tests, not copies.
  return s.battleFlowLifecycle
 end
 return L
end
