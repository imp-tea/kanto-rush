-- Histories are keyed by map and native species ID. Only eligible species
-- accrue a miss, even when different rods or terrain share the same map.
return function(mod,policy)
  local Runtime=require('src.core.game3.runtime')
  local Rng=require('src.core.game3.rng')
  local F={}
  local function species(row) return tostring(row.species or row[1]) end
  local missGrowth=1.08

  function F.pick(session,pool,roll)
    local all=session and session.modData and session.modData.kantoWildMisses
    local misses=all and all[pool.map]
    if not misses then return end
    local maxMisses=0
    for i,row in ipairs(pool.slots) do
      if (pool.weights[i] or 1)>0 then
        maxMisses=math.max(maxMisses,misses[species(row)] or 0)
      end
    end
    -- Subtract a common exponent so even very old streaks stay finite.
    -- All level slots of a species receive the same relative adjustment.
    local weights,sum={},0
    for i,row in ipairs(pool.slots) do
      local weight=pool.weights[i] or 1
      if weight>0 then weight=weight*missGrowth^((misses[species(row)] or 0)-maxMisses) end
      weights[i]=weight
      sum=sum+weight
    end
    local draw=roll()*sum
    for i,weight in ipairs(weights) do
      draw=draw-weight
      if draw<0 then return pool.slots[i] end
    end
  end

  function F.record(session,pool,seen)
    if #seen==0 then return end -- No species was identified in the Tower.
    session.modData=session.modData or {}
    local data=session.modData
    data.kantoWildMisses=data.kantoWildMisses or {}
    local misses=data.kantoWildMisses[pool.map] or {}
    data.kantoWildMisses[pool.map]=misses
    local eligible={}
    for i,row in ipairs(pool.slots) do
      if (pool.weights[i] or 1)>0 then eligible[species(row)]=true end
    end
    for id in pairs(eligible) do misses[id]=(misses[id] or 0)+1 end
    for _,id in ipairs(seen) do misses[tostring(id)]=nil end
  end
  mod.hooks:wrap('encounter.pick_slot',function(nextHook,pool)
    local session=Runtime.getSession()
    policy.resolvePool(pool,session)
    pool.weights=policy.activeWeights(pool,session)
    -- The native picker defaults to slot one for a zero total.
    for _,weight in ipairs(pool.weights) do
      if weight>0 then return F.pick(session,pool,function()return Rng.Random()/65536 end) or nextHook() end
    end
  end)
  mod.hooks:wrap('encounter.admit_random',function(nextHook)
    return nextHook() and Rng.Random()<32768
  end)
  mod.events:on('encounter.pool_seen',function(e) F.record(e.session,e.pool,e.seen) end)
  return F
end
