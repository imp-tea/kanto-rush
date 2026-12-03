local S={dodgeCost=10}
function S.delay(actor) actor.staminaDelay=1 end
function S.spend(actor,cost,noDelay)
 if actor.stamina+1e-9<cost then return false end
 actor.stamina=math.max(0,actor.stamina-cost)
 if not noDelay then
  S.delay(actor)
  if cost>0 and actor.onMoveStaminaSpent then actor:onMoveStaminaSpent(cost) end
 end
 return true
end
function S.recover(actor,dt,rate)
 local delay=actor.staminaDelay or 0
 local lock=actor.statuses and actor.statuses.recovery_lock
 local held=math.min(math.max(delay,lock and lock.remaining or 0),dt)
 actor.staminaDelay=math.max(0,delay-dt)
 if actor.statuses and actor.statuses.withdraw then return end
 if actor.statuses and actor.statuses.lingering_fear then rate=rate*.6 end
 if actor.hasWallShelter and actor:hasWallShelter() then rate=rate*1.2 end
 actor.stamina=math.min(100,actor.stamina+rate*(actor.statuses and actor.statuses.moon_stamina and 2 or 1)*(dt-held))
end
return S
