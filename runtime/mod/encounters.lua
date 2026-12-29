-- Early chapter fixtures and owner overrides for scripted encounters.
-- Scripted rivals are coordinate events,
-- so their object identity cannot be inferred through trainer sight data.
local E={}
-- Gym leaders and Giovanni stay at their posts. League opponents stage
-- in the open part of their room, and story rivals retreat alongside Red.
E.stationaryBossClasses={[83]=true,[84]=true}
function E.holdsPosition(trainerClass)return E.stationaryBossClasses[tonumber(trainerClass)]==true end
E.wild={
 FR_ROUTE_1={[16]=true,[19]=true},
 FR_ROUTE_2={[10]=true,[13]=true,[16]=true,[19]=true},
 FR_ROUTE_22={[19]=true,[21]=true,[56]=true},
 FR_VIRIDIAN_FOREST={[10]=true,[11]=true,[13]=true,[14]=true,[25]=true},
}
E.trainers={
 FR_OAKS_LAB={[326]=8,[327]=8,[328]=8},
 FR_ROUTE_22={[329]=1,[330]=1,[331]=1},
 FR_VIRIDIAN_FOREST={[102]=3,[103]=4,[104]=5,[531]=9,[532]=10},
 FR_PEWTER_CITY_GYM={[142]=2,[414]=1},
}

-- Native FireRed IDs; see MISTY_ENCOUNTER_SCOPE.json for source parties/slots.
E.wild.FR_ROUTE_3={[16]=true,[21]=true,[29]=true,[32]=true,[39]=true,[56]=true}
E.trainers.FR_ROUTE_3={[89]=9,[90]=6,[105]=8,[106]=5,[107]=3,[116]=7,[117]=4,[118]=2}
E.wild.FR_MT_MOON_1F={[35]=true,[41]=true,[46]=true,[74]=true}
E.trainers.FR_MT_MOON_1F={[91]=6,[108]=5,[109]=2,[120]=4,[121]=1,[169]=3,[181]=7}
E.wild.FR_MT_MOON_B1F={[46]=true}
E.wild.FR_MT_MOON_B2F={[35]=true,[41]=true,[46]=true,[74]=true}
E.trainers.FR_MT_MOON_B2F={[170]=3,[351]=5,[352]=7,[353]=6,[354]=4}
E.wild.FR_ROUTE_4={[19]=true,[21]=true,[23]=true,[56]=true}
E.trainers.FR_CERULEAN_CITY={[332]=8,[333]=8,[334]=8,[355]=2}
E.wild.FR_ROUTE_24={[10]=true,[11]=true,[13]=true,[14]=true,[16]=true,[43]=true,[63]=true}
E.trainers.FR_ROUTE_24={[92]=4,[110]=6,[122]=3,[123]=5,[143]=7,[144]=2,[356]=1}
E.wild.FR_ROUTE_25={[10]=true,[11]=true,[13]=true,[14]=true,[16]=true,[43]=true,[63]=true}
E.trainers.FR_ROUTE_25={[93]=2,[94]=4,[95]=8,[125]=9,[153]=5,[182]=1,[183]=6,[184]=3,[471]=7}
E.trainers.FR_CERULEAN_CITY_GYM={[150]=2,[234]=1,[415]=3}

-- Surge chapter land encounters. Species and levels are rolled by FireRed.
E.wild.FR_ROUTE_5={[16]=true,[43]=true,[52]=true}
E.wild.FR_ROUTE_6={[16]=true,[43]=true,[52]=true}
E.wild.FR_ROUTE_11={[21]=true,[23]=true,[96]=true}
E.wild.FR_DIGLETTS_CAVE_B1F={[50]=true,[51]=true}

-- S.S. Anne rival variants 426–428 share Blue (local object 1).
E.trainers.FR_ROUTE_11={[97]=1,[98]=3,[99]=8,[100]=4,[221]=7,[222]=10,[258]=2,[259]=5,[260]=9,[261]=6}
E.trainers.FR_ROUTE_6={[111]=1,[112]=4,[145]=2,[146]=6,[151]=3,[152]=5}
E.trainers.FR_SSANNE_1F_ROOM2={[96]=2,[126]=1}
E.trainers.FR_SSANNE_1F_ROOM5={[422]=1}
E.trainers.FR_SSANNE_1F_ROOM7={[421]=1}
E.trainers.FR_SSANNE_2F_CORRIDOR={[426]=1,[427]=1,[428]=1}
E.trainers.FR_SSANNE_2F_ROOM2={[223]=1,[482]=2}
E.trainers.FR_SSANNE_2F_ROOM4={[127]=2,[483]=1}
E.trainers.FR_SSANNE_B1F_ROOM1={[140]=2,[224]=1}
E.trainers.FR_SSANNE_B1F_ROOM2={[138]=1}
E.trainers.FR_SSANNE_B1F_ROOM3={[139]=1}
E.trainers.FR_SSANNE_B1F_ROOM4={[136]=2,[137]=1}
E.trainers.FR_SSANNE_DECK={[134]=4,[135]=1}
E.trainers.FR_VERMILION_CITY_GYM={[141]=3,[220]=2,[416]=1,[423]=5}

-- A shared native trainer record, with a distinct overworld owner for each roster slot.
E.pairs={
  FR_ROUTE_8={[484]={12,13}},  -- Clefairy, Jigglypuff
  FR_ROUTE_16={[489]={9,8}},   -- Jed's Rapidash, Lea's Ninetales
}
-- Road through Rock Tunnel to the Rainbow Badge.
E.trainers.FR_ROUTE_9={[114]=5,[115]=6,[148]=4,[149]=9,[154]=1,[155]=8,[185]=3,[186]=7,[465]=2}
E.wild.FR_ROUTE_9={[19]=true,[21]=true,[23]=true}
E.trainers.FR_ROUTE_10={[156]=6,[157]=1,[162]=5,[163]=3,[187]=2,[188]=4}
E.wild.FR_ROUTE_10={[21]=true,[23]=true,[100]=true}
E.trainers.FR_ROCK_TUNNEL_1F={[168]=7,[192]=6,[193]=5,[194]=4,[474]=1,[475]=2,[476]=3}
E.wild.FR_ROCK_TUNNEL_1F={[41]=true,[56]=true,[66]=true,[74]=true,[95]=true}
E.trainers.FR_ROCK_TUNNEL_B1F={[158]=3,[159]=7,[164]=1,[165]=6,[166]=8,[189]=2,[190]=4,[191]=5}
E.wild.FR_ROCK_TUNNEL_B1F={[41]=true,[56]=true,[66]=true,[74]=true,[95]=true}
E.trainers.FR_ROUTE_8={[128]=4,[129]=6,[130]=7,[131]=1,[171]=9,[172]=3,[173]=5,[262]=8,[264]=2,[535]=14,[536]=15}
E.wild.FR_ROUTE_8={[16]=true,[23]=true,[52]=true,[58]=true}
E.wild.FR_ROUTE_7={[16]=true,[43]=true,[52]=true,[58]=true}
-- Grass on the Fly-house detour: Rattata, Raticate, Spearow and Doduo.
E.wild.FR_ROUTE_16={[19]=true,[20]=true,[21]=true,[84]=true}
E.trainers.FR_CELADON_CITY_GYM={[132]=1,[133]=6,[160]=3,[265]=2,[266]=4,[267]=5,[402]=8,[417]=7}

-- Silph Scope quest. Object IDs refer to the native scripts on each floor.
E.trainers.FR_CELADON_CITY_GAME_CORNER={[357]=11}
E.trainers.FR_ROCKET_HIDEOUT_B1F={[358]=2,[359]=1,[360]=4,[361]=3,[362]=5}
E.trainers.FR_ROCKET_HIDEOUT_B2F={[363]=1}
E.trainers.FR_ROCKET_HIDEOUT_B3F={[364]=2,[365]=1}
E.trainers.FR_ROCKET_HIDEOUT_B4F={[348]=1,[366]=6,[367]=5,[368]=3}
E.trainers.FR_POKEMON_TOWER_2F={[429]=1,[430]=1,[431]=1}
E.trainers.FR_POKEMON_TOWER_3F={[441]=1,[442]=2,[443]=3}
E.trainers.FR_POKEMON_TOWER_4F={[444]=3,[445]=1,[446]=2}
E.trainers.FR_POKEMON_TOWER_5F={[447]=2,[448]=1,[449]=3,[450]=4}
E.trainers.FR_POKEMON_TOWER_6F={[451]=1,[452]=3,[453]=2}
E.trainers.FR_POKEMON_TOWER_7F={[369]=2,[370]=3,[371]=4}
for floor=3,7 do E.wild['FR_POKEMON_TOWER_'..floor..'F']={[92]=true,[93]=true,[104]=true} end

-- Restrictions follow the resident species through a shuffle. Keep every slot
-- in the habitat index, but give sleeping residents no tickets in a live roll.
E.period={
  [161]="Day",   -- Sentret
  [163]="Night", -- Hoothoot
  [165]="Day",   -- Ledyba
  [167]="Night", -- Spinarak
  [179]="Day",   -- Mareep
  [187]="Day",   -- Hoppip
  [191]="Day",   -- Sunkern
  [198]="Night", -- Murkrow
  [200]="Night", -- Misdreavus
  [228]="Night", -- Houndour
}
function E.periodWeights(pool,period)
  local weights=pool.weights
  for i,row in ipairs(pool.slots) do
    local when=E.period[row.species or row[1]]
    if when and when~=period then
      -- Native weights can be shared between every map of this type.
      if weights==pool.weights then
        weights={}
        for j=1,#pool.slots do weights[j]=pool.weights[j] or 1 end
      end
      weights[i]=0
    end
  end
  return weights
end

-- Shares are percentage points of the existing native pool for that method.
local function habitat(species,low,high,weight)
  return {species=species,minLevel=low,maxLevel=high,weight=weight}
end
E.habitats={
  FR_ROUTE_4           ={land={habitat(4,8,10,4)}},
  FR_ROUTE_6           ={land={habitat(7,12,14,4)}},
  FR_ROUTE_11          ={land={habitat(27,12,15,4)}},
  FR_ROUTE_24          ={land={habitat(69,10,12,4)}},
  FR_ROUTE_25          ={land={habitat(1,10,12,4)}},
  FR_ROUTE_7           ={land={habitat(133,18,20,4)}}, -- Eevee
  FR_ROUTE_8           ={land={habitat(37,16,18,4)}},  -- Vulpix
  FR_POKEMON_MANSION_3F={land={habitat(38,32,36,2)}},  -- Ninetales
  FR_ROUTE_13          ={land={habitat(70,24,27,2)}},  -- Weepinbell
  FR_SAFARI_ZONE_EAST  ={land={habitat(127,23,28,4),habitat(71,28,32,2)}}, -- Pinsir, Victreebel
  FR_ROUTE_23          ={land={habitat(28,38,42,2)}},  -- Sandslash
  FR_MT_EMBER_EXTERIOR ={land={habitat(126,34,38,5)}}, -- Magmar
  FR_FUCHSIA_CITY      ={rod1={habitat(79,15,20,4)}},  -- Slowpoke, Good Rod
  FR_SEAFOAM_ISLANDS_B4F={water={habitat(80,37,40,2)}}, -- Slowbro
  FR_VERMILION_CITY    ={rod1={habitat(120,15,20,4)}}, -- Staryu, Good Rod
  FR_CINNABAR_ISLAND   ={rod2={habitat(121,30,35,2)}}, -- Starmie, Super Rod
  FR_ROUTE_5           ={land={habitat(122,12,15,3)}}, -- Mr. Mime
  FR_ROUTE_12          ={land={habitat(83,23,26,4)}},  -- Farfetch'd
  FR_THREE_ISLAND_BERRY_FOREST={land={habitat(108,32,36,4)}}, -- Lickitung
  FR_SEAFOAM_ISLANDS_B3F={land={habitat(124,30,34,3)}}, -- Jynx
  FR_VICTORY_ROAD_1F   ={land={habitat(107,40,44,2)}}, -- Hitmonchan
  FR_VICTORY_ROAD_2F   ={land={habitat(106,40,44,2)}}, -- Hitmonlee
}
-- The additions share the native pool's 100 percentage points.
local function add(map, method, entries)
  E.habitats[map] = E.habitats[map] or {}
  local slots = E.habitats[map][method] or {}
  E.habitats[map][method] = slots
  for _, entry in ipairs(entries) do slots[#slots+1] = entry end
end
add("FR_ROUTE_1", "land", {habitat(161,2,4,15)}) -- Sentret
add("FR_ROUTE_2", "land", {habitat(163,3,5,10), habitat(167,3,5,8)}) -- Hoothoot, Spinarak
add("FR_VIRIDIAN_FOREST", "land", {habitat(172,3,5,5), habitat(165,3,6,10)}) -- Pichu, Ledyba
add("FR_ROUTE_3", "land", {habitat(174,3,6,5), habitat(231,5,8,7)}) -- Igglybuff, Phanpy
add("FR_MT_MOON_1F", "land", {habitat(173,7,9,5)}) -- Cleffa
add("FR_MT_MOON_B1F", "land", {habitat(206,7,10,6)}) -- Dunsparce
add("FR_ROUTE_4", "land", {habitat(187,7,12,10)}) -- Hoppip
add("FR_ROUTE_24", "land", {habitat(191,8,12,10)}) -- Sunkern
add("FR_ROUTE_25", "land", {habitat(152,9,13,5), habitat(204,9,13,6), habitat(193,10,14,7)}) -- Chikorita, Pineco, Yanma
add("FR_ROUTE_5", "land", {habitat(175,10,13,5)}) -- Togepi
add("FR_ROUTE_6", "land", {habitat(179,11,15,10), habitat(194,10,14,8)}) -- Mareep, Wooper
add("FR_ROUTE_6", "water", {habitat(183,20,25,12)}) -- Marill
add("FR_VERMILION_CITY", "rod0", {habitat(223,5,5,12)}) -- Remoraid
add("FR_ROUTE_9", "land", {habitat(185,13,16,6), habitat(177,12,16,8)}) -- Sudowoodo, Natu
add("FR_ROCK_TUNNEL_B1F", "land", {habitat(207,14,17,8)}) -- Gligar
add("FR_ROCK_TUNNEL_1F", "land", {habitat(202,13,17,5)}) -- Wobbuffet
add("FR_ROUTE_7", "land", {habitat(190,17,21,8)}) -- Aipom
add("FR_ROUTE_8", "land", {habitat(209,16,20,8), habitat(198,16,20,8)}) -- Snubbull, Murkrow
add("FR_ROUTE_11", "land", {habitat(214,13,16,6)}) -- Heracross
add("FR_ROUTE_16", "land", {habitat(228,19,23,8)}) -- Houndour
add("FR_ROUTE_13", "land", {habitat(241,23,27,8)}) -- Miltank
add("FR_SAFARI_ZONE_EAST", "land", {habitat(203,24,28,8)}) -- Girafarig
add("FR_SAFARI_ZONE_NORTH", "land", {habitat(234,24,29,8)}) -- Stantler
add("FR_SAFARI_ZONE_WEST", "water", {habitat(158,20,25,6)}) -- Totodile
add("FR_ROUTE_12", "rod2", {habitat(211,20,30,10)}) -- Qwilfish
add("FR_POWER_PLANT", "land", {habitat(239,22,27,6)}) -- Elekid
add("FR_ROUTE_19", "water", {habitat(222,15,25,10)}) -- Corsola
add("FR_ROUTE_20", "rod2", {habitat(170,20,30,10)}) -- Chinchou
add("FR_ROUTE_20", "water", {habitat(226,20,30,8)}) -- Mantine
add("FR_SEAFOAM_ISLANDS_B1F", "land", {habitat(238,22,27,6)}) -- Smoochum
add("FR_SEAFOAM_ISLANDS_1F", "land", {habitat(220,22,28,10)}) -- Swinub
add("FR_SEAFOAM_ISLANDS_B2F", "land", {habitat(215,25,30,8)}) -- Sneasel
add("FR_POKEMON_MANSION_B1F", "land", {habitat(240,26,29,6)}) -- Magby
add("FR_POKEMON_MANSION_2F", "land", {habitat(200,27,33,8)}) -- Misdreavus
add("FR_MT_EMBER_EXTERIOR", "land", {habitat(155,30,34,6)}) -- Cyndaquil
add("FR_MT_EMBER_SUMMIT_PATH_1F", "land", {habitat(218,29,35,10)}) -- Slugma
add("FR_THREE_ISLAND_BERRY_FOREST", "land", {habitat(216,30,35,8)}) -- Teddiursa
add("FR_VICTORY_ROAD_1F", "land", {habitat(236,32,38,6)}) -- Tyrogue
add("FR_ROUTE_23", "land", {habitat(227,36,42,7)}) -- Skarmory
add("FR_VICTORY_ROAD_2F", "land", {habitat(246,35,40,5)}) -- Larvitar
add("FR_SEVEN_ISLAND_SEVAULT_CANYON", "rockSmash", {habitat(213,25,35,12)}) -- Shuckle
add("FR_SEVEN_ISLAND_SEVAULT_CANYON_ENTRANCE", "land", {habitat(235,20,30,8)}) -- Smeargle

-- Include authored habitat additions in the early chapter reference tables.
for map,methods in pairs(E.habitats) do
  if E.wild[map] then
    for _,entries in pairs(methods) do
      for _,entry in ipairs(entries) do E.wild[map][entry.species]=true end
    end
  end
end

local function addKantoHabitats(pool, plan)
  local methods=E.habitats[pool.map]
  local entries=methods and methods[pool.method=="grass" and "land" or pool.method=="rocks" and "rockSmash" or pool.method]
  if not entries then return end
  local slots,weights,present={},{},{}
  local total=0
  for i,row in ipairs(pool.slots) do
    slots[i],weights[i]=row,pool.weights[i] or 1
    total=total+weights[i]
    present[row.species or row[1]]=true
  end
  if total~=100 then return end
  for _,entry in ipairs(entries) do
    -- Older saves can reference this Safari slot by index.
    local omit = entry.species==71 and plan and plan.omitWildVictreebel
    if not omit and not present[entry.species] then
      for point=1,entry.weight do
        local donor=1
        for i=2,#pool.slots do if weights[i]>weights[donor] then donor=i end end
        assert(weights[donor]>1, "Insufficient native encounter weight on "..pool.map)
        weights[donor]=weights[donor]-1
      end
      slots[#slots+1],weights[#weights+1]=entry,entry.weight
      present[entry.species]=true
    end
  end
  pool.slots,pool.weights=slots,weights
end
-- The two versions use identical level rolls in these slots. Indices for
-- fishing are relative to the rod's five-slot window, as passed by the engine.
local function pairing(original, guest, ...)
  return {original=original, guest=guest, slots={...}}
end
local remoraid=pairing(211,223,2) -- Qwilfish, Super Rod
local mantine=pairing(72,226,3)   -- Tentacool, Surf
local sneasel=pairing(225,215,7)  -- Delibird, cave floor
local sevii={
  FR_FOUR_ISLAND={water=pairing(194,183,1,3,4,5)}, -- Wooper / Marill
  FR_FOUR_ISLAND_ICEFALL_CAVE_ENTRANCE={water=pairing(194,183,4,5)},
  FR_SIX_ISLAND_RUIN_VALLEY={land=pairing(194,183,4),water=pairing(194,183,1,2,3,4,5)},
  FR_FOUR_ISLAND_ICEFALL_CAVE_1F={land=sneasel},
  FR_FOUR_ISLAND_ICEFALL_CAVE_B1F={land=sneasel},
  FR_FIVE_ISLAND_RESORT_GORGEOUS={rod2=remoraid},
  FR_FIVE_ISLAND_WATER_LABYRINTH={rod2=remoraid},
  FR_FIVE_ISLAND_MEADOW={rod2=remoraid},
  FR_FIVE_ISLAND_MEMORIAL_PILLAR={rod2=remoraid},
  FR_SIX_ISLAND_OUTCAST_ISLAND={rod2=remoraid},
  FR_SIX_ISLAND_GREEN_PATH={rod2=remoraid},
  FR_SIX_ISLAND_WATER_PATH={rod2=remoraid},
  FR_SEVEN_ISLAND_TRAINER_TOWER={rod2=remoraid,water=mantine},
  FR_SEVEN_ISLAND_TANOBY_RUINS={rod2=remoraid,water=mantine},
}
local outerCave=pairing(198,200,10,12) -- Murkrow / Misdreavus
local innerCave=pairing(198,200,6,7,10,12)
for room=1,14 do
  sevii["FR_FIVE_ISLAND_LOST_CAVE_ROOM"..room]={land=room<=10 and outerCave or innerCave}
end

-- Split the combined share of each pair, including any authored bonus slots.
-- Keep original indices stable for saved Safari residents.
local counterpart={}
for original,guest in pairs({
  [23]=27, [24]=28, -- Ekans, Arbok
  [43]=69, [44]=70, -- Oddish, Gloom
  [58]=37,          -- Growlithe
  [54]=79, [55]=80, -- Psyduck, Golduck
  [90]=120,         -- Shellder
  [123]=127,        -- Scyther
}) do
  counterpart[original],counterpart[guest]=guest,original
end

local function seviiGuests(pool)
  local methods=sevii[pool.map]
  local pair=methods and methods[pool.method=="grass" and "land" or pool.method=="rocks" and "rockSmash" or pool.method]
  if not pair then return end
  for _,row in ipairs(pool.slots) do
    if (row.species or row[1])==pair.guest then return end
  end

  -- A custom fishing pool can have different slots at the same location.
  for _,i in ipairs(pair.slots) do
    local row=pool.slots[i]
    if not row or (row.species or row[1])~=pair.original then return end
  end

  local guests={}
  for _,i in ipairs(pair.slots) do guests[i]=pair.guest end
  return guests
end

function E.addHabitats(pool, plan)
  addKantoHabitats(pool, plan)
  local guests=seviiGuests(pool) or {}
  -- Old shuffles only assigned residents from their original habitat list.
  if not plan or plan.pairedHabitats then
    for i,row in ipairs(pool.slots) do
      guests[i]=guests[i] or counterpart[row.species or row[1]]
    end
  end
  if not next(guests) then return end
  -- Double the denominator so even a native 1% slot can be divided exactly
  -- by the integer RNG. Never edit the cached FireRed rows or weight arrays.
  local slots,weights={},{}
  for i,row in ipairs(pool.slots) do
    slots[i],weights[i]=row,pool.weights[i]*2
  end
  for i=1,#pool.slots do
    if guests[i] then
      local guest={}
      for key,value in pairs(slots[i]) do guest[key]=value end
      if guest.species then guest.species=guests[i] else guest[1]=guests[i] end
      weights[i]=pool.weights[i]
      slots[#slots+1],weights[#weights+1]=guest,weights[i]
    end
  end
  pool.slots,pool.weights=slots,weights
end
-- Coordinate and map scripts can start a fight without a current talking NPC.
E.trainers.FR_ROUTE_22[435],E.trainers.FR_ROUTE_22[436],E.trainers.FR_ROUTE_22[437]=1,1,1
E.trainers.FR_SILPH_CO_7F={[432]=1,[433]=1,[434]=1}
E.trainers.FR_SILPH_CO_11F={[349]=3}
E.trainers.FR_POKEMON_LEAGUE_CHAMPIONS_ROOM={[438]=1,[439]=1,[440]=1,[739]=1,[740]=1,[741]=1}
E.trainers.FR_THREE_ISLAND={[527]=5,[528]=7,[529]=4,[742]=3}
E.trainers.FR_FOUR_ISLAND_ICEFALL_CAVE_BACK={[539]=2}
E.trainers.FR_FIVE_ISLAND_LOST_CAVE_ROOM10={[606]=1}

-- Only hide an overworld object that represents the actual wild opponent.
-- The Power Plant terminal and Lostelle remain visible during their battles.
function E.hasMewDexEntries(session)
  return require("src.core.game3.dex").countCaught(session.dex,"national") >= 100
end
local stationary={
  FR_CERULEAN_CAVE_B1F={[150]={3}}, FR_MT_EMBER_SUMMIT={[146]={1}},
  FR_SEAFOAM_ISLANDS_B4F={[144]={3}}, FR_POWER_PLANT={[145]={6},[101]={7,8}},
  FR_ROUTE_12={[143]={5}}, FR_ROUTE_16={[143]={10}},
  FR_POKEMON_MANSION_B1F={[151]={}}, -- local ID assigned when Mew appears
  FR_NAVEL_ROCK_BASE={[249]={1}}, FR_NAVEL_ROCK_SUMMIT={[250]={1}},
  FR_THREE_ISLAND_BERRY_FOREST={[251]={}},
}
E.stationary=stationary
function E.wildObject(map,dex,objects,x,y)
  local ids=stationary[map] and stationary[map][dex]
  local best,distance
  for _,id in ipairs(ids or {}) do
    local npc=objects.find(id)
    if npc and npc.visible and not npc.hidden then
      local d=(npc.cellX-x)^2+(npc.cellY-y)^2
      if d<=36 and (not distance or d<distance) then best,distance=npc,d end
    end
  end
  return best
end
function E.objectId(map,trainer,talking,objects,sight)
  local fixed=E.trainers[map] and E.trainers[map][trainer]
  if fixed or trainer==0 then return fixed or talking end
  if talking and talking>0 and sight.getTrainerId(objects.find(talking))==trainer then return talking end
  -- A quiz machine or floor script can start an NPC's battle with no speaker.
  for _,id in ipairs(objects.listActive()) do
    local npc=objects.find(id)
    if npc and npc.visible~=false and not npc.hidden and sight.getTrainerId(npc)==trainer then return id end
  end
  return talking
end
function E.pairOwners(map,tid,objects,sight)
  local fixed=E.pairs[map] and E.pairs[map][tid]
  if fixed then return fixed end
  local owners={}
  for _,id in ipairs(objects.listActive()) do
    if sight.getTrainerId(objects.find(id))==tid then owners[#owners+1]=id end
  end
  if #owners==2 then table.sort(owners);return owners end
end
function E.wildAllowed(map,dex,session)
  return type(map)=="string" and dex and dex>=1 and dex<=251
end
return E
