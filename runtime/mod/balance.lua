-- Field-only pacing knobs. Keep native HP, stats, EVs and move data intact.
local Balance={damageMultiplier=.50,experienceMultiplier=1.15}

function Balance.damage(amount,recipe,cast,target)
  if amount==nil or amount<=0 then return amount end
  if recipe and (recipe.borrowedFrom or recipe.id):match(':MOVE_EMBER$') then
    -- The six particles already split one roll. Round the reduced total once
    -- per target so each particle cannot separately round up to a whole HP.
    cast.emberContacts=cast.emberContacts or {}
    local prior=cast.emberContacts[target] or 0
    cast.emberContacts[target]=prior+amount
    local function total(raw)
      return raw>0 and math.max(1,math.floor(raw*.75*Balance.damageMultiplier+.5)) or 0
    end
    return total(prior+amount)-total(prior)
  end
  -- Integer HP: round to nearest, retaining the existing one-HP minimum.
  return math.max(1,math.floor(amount*Balance.damageMultiplier+.5))
end

function Balance.experience(amount)
  if amount<=0 then return amount end
  return math.max(1,math.floor(amount*Balance.experienceMultiplier+1e-9))
end

return Balance
