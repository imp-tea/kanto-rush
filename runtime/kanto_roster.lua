-- Read legacy saves before selecting the active profile. Conversion always
-- writes a separate trainer so the original collection is recoverable.
local Pokemon = require("src.core.game3.pokemon")
local Saves = require("src.core.SaveData")
local Serializer = require("src.core.SaveSerializer")
local Schema = require("src.core.game3.save_schema_firered")
local R = {}
local families, stages
local function stageOf(id)
  if not families then
    families, stages = {}, {}
    for n=1,386 do
      local s=Pokemon.speciesFromNational(n)
      for _,e in ipairs(Pokemon.evolutions(s)) do families[e.target]=s end
    end
  end
  if not stages[id] then stages[id]=families[id] and stageOf(families[id])+1 or 1 end
  return stages[id]
end
local function replacement(id, unavailable)
  local t,stats=Pokemon.types(id),Pokemon.stats(id)
  local best,cost
  for s=1,248 do
    if not unavailable[s] and s~=151 and s~=150 and (s<144 or s>146)
      and (s<138 or s>142) and (s<243 or s>245) then
      local other,base=Pokemon.types(s),Pokemon.stats(s)
      local score=math.abs(stageOf(s)-stageOf(id))*1000
      if t[1]~=other[1] then score=score+300 end
      if t[2]~=other[2] then score=score+100 end
      for _,stat in ipairs({"hp","atk","def","spe","spa","spd"}) do score=score+math.abs(stats[stat]-base[stat]) end
      if not cost or score<cost then best,cost=s,score end
    end
  end
  return best
end
function R.inspect(save)
  local md=save.modData or {}
  local plan=md.kantoWildShuffle
  local report={map={},lines={},shuffle=plan and plan.roster~=251}
  local used={}
  local function add(id,starter)
    if not id or id<=251 or report.map[id] then return end
    local target=replacement(id,used)
    report.map[id]=target
    if starter then used[target]=true end
    report.lines[#report.lines+1]=Pokemon.name(id).." > "..Pokemon.name(target)
  end
  for _,id in ipairs(md.kantoStarters or {}) do if id<=251 then used[id]=true end end
  for _,id in ipairs(md.kantoStarters or {}) do add(id,true) end
  Schema.eachHeldMon(save,function(mon) add(tonumber(mon.species or mon.speciesId)) end)
  if #report.lines == 0 then
    for _, key in ipairs({"seen", "owned", "caught"}) do
      for id in pairs((save.dex or {})[key] or {}) do
        if (tonumber(id) or 0) > 251 then
          report.lines[1] = "Update Pokédex entries"
          break
        end
      end
      if #report.lines > 0 then break end
    end
  end
  if report.shuffle then report.lines[#report.lines+1]="Refresh encounter layout" end
  if #report.lines>0 then return report end
end
function R.convert(save, report)
  local md=save.modData or {}
  save.modData=md
  local dex=save.dex or {}
  save.dex=dex
  for _,key in ipairs({"seen","owned","caught"}) do
    dex[key]=dex[key] or {}
    for id in pairs(dex[key]) do if (tonumber(id) or 0)>251 then dex[key][id]=nil end end
  end
  for i,id in ipairs(md.kantoStarters or {}) do md.kantoStarters[i]=report.map[id] or id end
  for _,key in ipairs(save.map == "FR_OAKS_LAB" and {0x4002,0x4003} or {}) do
    local vars=save.vars or {}
    for _,k in ipairs({key,tostring(key)}) do if report.map[vars[k]] then vars[k]=report.map[vars[k]] end end
  end
  Schema.eachHeldMon(save,function(mon)
    local old=tonumber(mon.species or mon.speciesId)
    local id=report.map[old]
    if not id then return end
    mon.species,mon.speciesId=id,id
    if mon.personality then
      local identity=table.concat({mon.otId or 0,mon.otSecretId or 0,mon.personality},":")
      for _,key in ipairs({"kantoLearnedMoves","kantoLoadouts","kantoExplicitLoadouts"}) do
        if md[key] then md[key][identity]=nil end
      end
    end
    if not Pokemon.isEgg(mon) then
      if mon.name==Pokemon.name(old) then mon.name=Pokemon.name(id) end
      dex.seen[id],dex.owned[id],dex.caught[id]=true,true,true
    end
    mon.growthRate=Pokemon.speciesMeta(id).growthRate
    mon.exp=require("src.core.game3.summary_data").expForLevel(mon.growthRate,mon.level or 1)
    mon.ability=Pokemon.abilityId(id,mon.personality or 0)
    mon.abilityId,mon.gender=mon.ability,Pokemon.gender(id,mon.personality or 0)
    mon.moves,mon.pp,mon.maxPp=Pokemon.movesAtLevel(id,mon.level or 1)
    Pokemon.applyStats(mon)
  end)
  if report.shuffle then
    md.kantoPendingShuffleSeed=md.kantoWildShuffle.seed
    md.kantoWildShuffle=nil
  end
  dex.nationalUnlocked=true
end
function R.read(slot)
  local bytes=Saves.readSlotSource("firered",slot)
  return bytes and Serializer.decode(bytes)
end
function R.copy(slot)
  local id,err=Saves.duplicateSlot("firered",slot,"Kanto + Johto")
  if not id then return nil,err end
  local ok,written=pcall(function()
    local save=assert(R.read(id))
    R.convert(save,assert(R.inspect(save)))
    return Saves.writeSlot("firered",id,save)
  end)
  if ok and written and Saves.setActiveSlot("firered",id) then return id end
  Saves.deleteSlot("firered",id)
  return nil,"Could not create updated copy."
end
return R
