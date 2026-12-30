-- Keep battle HP in Level Sync units until the owner's reward journal is
-- applied. Only genuine changes cross back to the original party.
local Conditions=...
local Health={}

function Health.start(side)
  side.initialHealth={}
  for slot,mon in ipairs(side.team) do
    side.initialHealth[slot]={hp=mon.hp,status=mon.status}
  end
end

-- The active actor owns timed conditions. A reserve (including a revived
-- one) owns its own record. Never read a withdrawn actor after a Revive.
function Health.read(side,actor,slot)
  local mon=side.team[slot]
  if slot~=side.slot then return mon.hp,mon.status,mon.sleep end
  local status=Conditions.fieldStatus(actor) or actor.statuses.paralyze and "PAR" or nil
  local sleep=status=="SLP" and math.max(1,math.ceil(actor.sleep)) or nil
  return actor.hp,status,sleep
end

function Health.withdraw(side,actor)
  local mon=side.team[side.slot]
  mon.hp,mon.status,mon.sleep=Health.read(side,actor,side.slot)
end

function Health.changes(side,actor,won)
  local changes={}
  local lead
  local recover=won
  for slot,mon in ipairs(side.team) do
    local before=side.initialHealth[slot]
    local hp,status,sleep=Health.read(side,actor,slot)
    -- The opening lead is the first conscious member, even if another
    -- Pokemon was on the field for the last knockout.
    if not lead and before.hp>0 then lead=slot end
    if hp>0 then recover=false end
    if hp~=before.hp or status~=before.status or sleep and sleep>0 then
      changes[#changes+1]={slot=slot,hp=hp~=before.hp and hp or nil,maxHp=mon.maxHp,
        status=status,sleep=sleep}
    end
  end
  return changes,recover and lead or nil
end

function Health.apply(team,changes)
  for _,row in ipairs(changes) do
    local mon=team[row.slot]
    -- Preserve a true KO, never round a survivor down to zero, and skip
    -- the round trip altogether when the scaled HP did not change.
    if row.hp then
      mon.hp=row.hp==0 and 0 or math.max(1,math.min(mon.maxHp,math.floor(row.hp*mon.maxHp/row.maxHp+.5)))
    end
    mon.status,mon.sleep,mon.statusNum=row.status,row.sleep or 0,0
  end
end
return Health
