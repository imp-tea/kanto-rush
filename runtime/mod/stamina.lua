local Pokemon=require("src.core.game3.pokemon")
local S={dodgeCost=10}

-- Level 1 is the baseline. A hatchling has metLevel 0. Derive both
-- portions from origin data so trades, old saves and multi-level gains agree.
function S.stats(mon,metLevel)
 local base=Pokemon.stats(mon.species)
 local capacity=math.max(90,math.min(115,100+math.floor((base.hp-70)/4+.5)))
 local recovery=math.max(13,math.min(15,14+math.floor((base.spe-70)/5+.5)/10))
 -- An equalized battle can put a Pokémon below its original catch level.
 local met=math.max(1,math.min(mon.level,metLevel or mon.metLevel or 1))
 return capacity+math.floor((met-1)*.75+.5)+(mon.level-met),recovery
end

function S.bind(s,actor,mon)
 local met
 if s.dojo or (actor.id~=1 and s.trainerId) then
  met=1 -- Lab fighters and NPC trainers get full training.
 elseif actor.id~=1 and not s.unionSeat then
  met=mon.level -- Uncaught wild opponents have no saved origin yet.
 end
 actor.maxStamina,actor.staminaRegen=S.stats(mon,met)
 actor.stamina=actor.maxStamina
end

function S.refresh(actor,mon)
 -- Keep stamina already spent when leveling or evolving between opponents.
 local spent=actor.maxStamina-actor.stamina
 actor.maxStamina,actor.staminaRegen=S.stats(mon)
 actor.stamina=math.max(0,actor.maxStamina-spent)
end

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
function S.recover(actor,dt,benched,multiplier)
 local rate=benched and 8 or actor.staminaRegen*(multiplier or 1)
 if actor.statuses and actor.statuses.numb then rate=rate*.5 end
 local delay=actor.staminaDelay or 0
 local lock=actor.statuses and actor.statuses.recovery_lock
 local held=math.min(math.max(delay,lock and lock.remaining or 0),dt)
 actor.staminaDelay=math.max(0,delay-dt)
 if actor.statuses and actor.statuses.withdraw then return end
 if actor.statuses and actor.statuses.lingering_fear then rate=rate*.6 end
 if actor.hasWallShelter and actor:hasWallShelter() then rate=rate*1.2 end
 actor.stamina=math.min(actor.maxStamina,actor.stamina+rate*(actor.statuses and actor.statuses.moon_stamina and 2 or 1)*(dt-held))
end
return S
