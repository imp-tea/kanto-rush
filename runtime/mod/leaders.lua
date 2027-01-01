-- Field-only encounter additions: leave native trainer records, prizes and
-- script completion untouched. Signature aces still finish each gym battle.
local Pokemon=require("src.core.game3.pokemon")
local Evolution=require("src.core.game3.evolution")
local L={movesets={},lateParties={}}
-- Resolve a fresh actor-owned list. Never alter native mon.moves or player
-- learned history. Missing mappings are authoring errors, not silent omissions.
function L.moves(library,trainerId,dex,partySlot)
  local team=L.lateParties[trainerId]
  local spec
  if team then
    spec=assert(team[partySlot],'Missing boss party slot: '..tostring(partySlot))
    assert(spec.dex==dex,'Boss move list does not match the active species')
  else
    spec=(L.movesets[trainerId] or {})[dex]
  end
  if not spec then return nil end
  local moves=spec.slotMoves and spec.slotMoves[partySlot] or spec.moves
  local out,used={},{}
  assert(library.bodies[tostring(dex)],'Missing gym body: '..tostring(dex))
  assert(type(moves)=='table' and #moves>0,'Empty gym moveset')
  local count=0
  for slot in pairs(moves)do
    assert(type(slot)=='number' and slot>=1 and slot<=#moves and slot%1==0,'Sparse gym moveset')
    count=count+1
  end
  assert(count==#moves,'Sparse gym moveset')
  for i,name in ipairs(moves)do
    assert(type(name)=='string' and name:match('^[A-Z_]+$'),'Invalid gym move name')
    local key=string.format('%03d:MOVE_%s',dex,name)
    local recipe=library.moves[key]
    assert(recipe and not recipe.borrowedFrom,'Missing gym animation mapping: '..key)
    assert(not used[key],'Duplicate gym move: '..key)
    used[key]=true;out[i]=key
  end
  return out
end
function L.validate(library)
  for trainerId,team in pairs(L.lateParties)do
    assert(#team==6,'Expected six boss party members: '..trainerId)
    for slot,member in ipairs(team)do
      assert(#L.moves(library,trainerId,member.dex,slot)==8,'Expected eight moves: '..trainerId..' slot '..slot)
    end
  end
  for trainerId,team in pairs(L.movesets)do
    for dex,spec in pairs(team)do
      L.moves(library,trainerId,dex)
      for slot in pairs(spec.slotMoves or {})do L.moves(library,trainerId,dex,slot)end
    end
  end
end
-- Eight-move lists already supply extra pressure. Keep a small boss advantage
-- without the old aggression floor skipping the normal spacing/reset phases.
local tuning={tempo=.95,reaction=.95,aggression=.12,stamina=1.05}
local trainerTuning={tempo=.975,reaction=.975,aggression=.06,stamina=1}
-- FireRed uses separate trainer classes for Blue before the ship, later in
-- the story, and as Champion (including the rematch).
local leaderClasses={[84]=true,[87]=true,[81]=true,[89]=true,[90]=true}
-- Tactical difficulty is encounter identity, independent of Classic timing
-- multipliers. Giovanni's earlier story fights use the boss policy too.
function L.aiSkill(trainerId,trainerClass,trainerTower)
  -- Facility classes use a different numeric namespace from native trainers.
  if trainerTower then return 'trainer' end
  if not trainerId then return 'wild' end
  if trainerClass==83 or leaderClasses[trainerClass] or L.movesets[trainerId] or L.lateParties[trainerId] then return 'gym' end
  return 'trainer'
end
function L.tuning(trainerId,trainerClass)
  if L.movesets[trainerId] or L.lateParties[trainerId] or leaderClasses[trainerClass] then return tuning end
  if trainerId then return trainerTuning end
end
local additions={
  [414]={{species=75,level=14}},
  [415]={{species=60,level=19}},
  [416]={{species=125,level=22},{species=135,level=23}},
  [417]={{species=47,level=26},{species=103,level=28}},
  [418]={{species=24,level=39},{species=49,level=40}},
}
local function addedRow(trainerId,ace,species,level)
  local iv=ace.iv or math.floor((ace.rawIv or 0)*31/255)
  return {
      species=species,level=level,trainerId=trainerId,
      rawIv=ace.rawIv,iv=iv,
      ivs={hp=iv,atk=iv,def=iv,spa=iv,spd=iv,spe=iv},
      evs={hp=0,atk=0,def=0,spa=0,spd=0,spe=0},
  }
end
function L.party(trainerId,rows)
  if not rows or #rows==0 then return rows end
  local team=L.lateParties[trainerId]
  local out={}
  if team then
    local native=1
    for slot,member in ipairs(team)do
      if member.level then
        out[slot]=addedRow(trainerId,rows[#rows],member.dex,member.level)
      else
        local row=rows[native]
        assert(row and (row.kantoOriginalStarter or row.species)==member.dex,'Unexpected native party: '..trainerId..' slot '..native)
        out[slot]=row
        native=native+1
      end
    end
    assert(native==#rows+1,'Unaccounted native boss party member: '..trainerId)
    return out
  end
  local extras=additions[trainerId]
  if not extras then return rows end
  for i,row in ipairs(rows)do out[i]=row end
  for _,extra in ipairs(extras)do
    table.insert(out,#out,addedRow(trainerId,rows[#rows],extra.species,extra.level))
  end
  return out
end
-- Use sixths of a level so averages of one, two or three members stay
-- exact until we round the final boost. Fainted party members still count.
local function scaleSixths(party)
  local levels={}
  for _,mon in ipairs(party) do
    if not Pokemon.isEgg(mon) then levels[#levels+1]=mon.level end
  end
  table.sort(levels)
  local count=math.min(3,#levels)
  if count==0 then return 0 end
  local sum=0
  for i=#levels-count+1,#levels do sum=sum+levels[i] end
  return sum*6/count
end

local function scaleParty(rows,party,full)
  local gap=scaleSixths(party)-scaleSixths(rows)
  if gap<=0 then return rows end
  local boost=math.ceil(gap/(full and 6 or 12))
  -- Never write battle levels back into a trainer template or saved team.
  local scaled={}
  for slot,row in ipairs(rows) do
    local copy={}
    for key,value in pairs(row) do copy[key]=value end
    copy.level=math.min(100,row.level+boost)
    scaled[slot]=copy
  end
  return scaled
end

-- A replacement species needs its own field moves, but keeps the original
-- slot's move count, including duplicate species with different boss kits.
function L.moveCount(id,slot,original)
  local spec=L.lateParties[id] and L.lateParties[id][slot] or (L.movesets[id] or {})[original]
  local moves=spec and (spec.slotMoves and spec.slotMoves[slot] or spec.moves)
  return moves and #moves or 4
end

local function evolveScaled(id,slot,row,baseLevel)
  local original=row.species
  -- Probe normal level-ups with the game's evolution hooks (including
  -- trade alternatives and Everstone), independent of the player's Pokédex.
  local probe={species=original,heldItem=row.heldItem,friendship=0}
  local function target(level)
    probe.level=level
    return Evolution.targetSpecies(probe,Evolution.EVO_MODE_NORMAL,nil,{})
  end
  while probe.species do
    local paths=Pokemon.evolutions(probe.species)
    if #paths==0 then break end
    -- Tyrogue branches according to its stats at the evolution level.
    for _,path in ipairs(paths) do
      if path.method==Evolution.EVO_LEVEL_ATK_GT_DEF then
        local stats=Pokemon.calcStats(probe.species,path.param,row.ivs,row.evs,row.personality)
        probe.attack,probe.defense=stats.attack,stats.defense
      end
    end
    local nextSpecies=target(row.level)
    if nextSpecies==0 or target(baseLevel)~=0 then break end
    for _,path in ipairs(paths) do
      if path.target==nextSpecies and path.method==Evolution.EVO_TRADE_ITEM then
        probe.heldItem,row.heldItem,row.item=nil,nil,nil
      end
    end
    probe.species=nextSpecies
  end
  if probe.species==original then return end
  row.kantoTrainerKit=row.kantoTrainerKit or L.moveCount(id,slot,row.kantoOriginalStarter or original)
  row.species,row.moves,row.nickname=probe.species,nil,nil
end

function L.battleParty(id,rows,party,skill)
  if not rows or not rows[1] then return rows end
  -- The randomizer has already inserted the extra boss members.
  if not rows[1].kantoTrainerKit then rows=L.party(id,rows) end
  local scaled=scaleParty(rows,party,skill=="gym")
  for slot,row in ipairs(scaled) do
    if row.level>rows[slot].level then evolveScaled(id,slot,row,rows[slot].level) end
  end
  return scaled
end

-- Scale before generating stats, moves and EXP. The field bridge also marks
-- Safari encounters as singleWild, and the unrevealed ghost cannot fight.
function L.wildBoss(enc,ghost)
  local foe=enc.foe
  if enc.trainerId or enc.dojo or enc.lab or enc.safari or ghost=="hidden" then return end
  if not (enc.singleWild or foe.legendary or foe.roamer or foe.wildScripted or ghost=="mother") then return end
  local row=scaleParty({foe},enc.party,true)[1]
  if row.roamer and row.level>foe.level then
    local function maxHp(level)
      return Pokemon.calcStats(row.species,level,row.ivs,{},row.personality).maxHp
    end
    row.hp=math.ceil(foe.hp*maxHp(row.level)/maxHp(foe.level))
  end
  return row
end

-- The bridge saves remaining HP but leaves the roaming individual's level
-- alone. Commit both together once the field battle has been accepted.
function L.commitRoamer(session,enc,row)
  if row and row.roamer and row~=enc.foe then
    session.roamer.level,session.roamer.hp=row.level,row.hp
    enc.foe=row
  end
end
return L
