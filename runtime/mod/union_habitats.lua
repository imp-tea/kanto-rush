-- Roll once, on the host, before sharing teams. Only the two opponents
-- and whether the low-level shuffled catch rule applies go on the wire.
local Encounters=require("src.core.game3.encounters")
local H={}
local function landPool(map)
  local header=Encounters.tableFor(map)
  local land=header and header.land
  if not land or not land.slots or #land.slots==0 then return end
  return {map=map,method="land",slots=land.slots,weights=Encounters._h.LAND_WEIGHTS}
end
local function range(row)
  local lo=row.minLevel or row.level or row[2]
  local hi=row.maxLevel or row.level or row[3] or lo
  return math.min(lo,hi),math.max(lo,hi)
end
local function poolFor(policy,session,map)
  local pool=landPool(map)
  if not pool then return end
  policy.resolvePool(pool,session)
  pool.weights=policy.activeWeights(pool,session)
  return pool
end
function H.roll(policy,session,map)
  local shuffled=session.modData.kantoWildShuffle~=nil
  if map=="FR_ROUTE_1" and not shuffled then return "100313040" end
  local pool=assert(poolFor(policy,session,map))
  local function roll() return love.math.random() end
  local out={}
  for i=1,2 do
    local row=policy.frequency.pick(session,pool,roll)
    if not row then
      local total=0
      for _,weight in ipairs(pool.weights) do total=total+weight end
      local r=roll()*total
      for slot,weight in ipairs(pool.weights) do
        r=r-weight
        if r<0 then row=pool.slots[slot];break end
      end
    end
    out[i]=("%02x%02x"):format(row.species or row[1],love.math.random(range(row)))
  end
  return table.concat(out)..(shuffled and "1" or "0")
end

-- A guest may have a completely different clock and shuffle. The source
-- levels still have to exist on this map, even for a shuffled species.
local function eligible(pool,dex,level,shuffled)
  for _,row in ipairs(pool.slots) do
    local lo,hi=range(row)
    if (shuffled or dex==(row.species or row[1])) and level>=lo and level<=hi then return true end
  end
end

function H.decode(wire,policy,map)
  if #wire~=9 or not wire:match("[01]$") then return end
  local pool=landPool(map)
  if not pool then return end
  policy.addHabitats(pool)
  local pair={wire=wire,shuffled=wire:sub(-1)=="1",species={}}
  for i=1,2 do
    local j=i*4
    local dex,level=tonumber(wire:sub(j-3,j-2),16),tonumber(wire:sub(j-1,j),16)
    if not dex or dex<1 or dex>251 or not level or level<1 or level>100 then return end
    if not eligible(pool,dex,level,pair.shuffled) then return end
    pair[i]={species=dex,level=level}
    pair.species[i]=dex
  end
  return pair
end

function H.record(policy,session,map,seen)
  local pool=poolFor(policy,session,map)
  if pool then policy.frequency.record(session,pool,seen) end
end
return H
