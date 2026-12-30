-- LÖVE story driver. Uses the imported FireRed tables from a disposable profile.
return function(game)
  assert(love.filesystem.getIdentity():match("^kanto%-rush%-verify%-"))
  local function module(name)
    return assert(love.filesystem.load("mods/kanto_field/"..name..".lua"))()
  end
  local Pokemon = require("src.core.game3.pokemon")
  local Sections = require("src.import.gba.map_sections_extract")
  local encode = require("src.core.SaveSerializer").encode
  local policy = module("encounters")
  policy.rescueSpecies = module("library").rescueScales
  policy.eachWildPool = module("wild_pools")
  local shuffle = module("wild_shuffle")
  local opening = {FR_VIRIDIAN_FOREST=true, FR_ROUTE_1=true, FR_ROUTE_2=true, FR_ROUTE_22=true, FR_ROUTE_3=true}
  local pools = {}
  policy.eachWildPool(function(pool, variant)
    policy.addHabitats(pool, {omitWildVictreebel=true, pairedHabitats=true})
    pool.section = Sections.getInfo(game.data.maps[pool.map].regionMapSectionId, pool.map).id
    pool.locked = variant or pool.map:find("_CHAMBER$") or pool.map:find("POKEMON_TOWER") or pool.map:find("SSANNE")
    pools[#pools+1] = pool
  end)
  local function size(t)
    local n = 0
    for _ in pairs(t) do n = n+1 end
    return n
  end
  local function inspectResidents(plan)
    local areas, reachable, maps, methods, early, odds = {}, {}, {}, {}, {}, {}
    local function mark(index, id, place)
      index[id] = index[id] or {}
      index[id][place] = true
    end
    local cut, surf, strength = false, false, false
    for _, native in ipairs(pools) do
      local p = {map=native.map, method=native.method, slots=native.slots, weights=native.weights}
      local mountain=p.method=="land" and (p.map:find("MT_MOON") or p.map:find("ROCK_TUNNEL"))
      local place=mountain and native.section or p.map
      shuffle.apply(p, plan)
      assert(#p.slots == #native.slots and p.weights == native.weights)
      local from, to, shares, sum = {}, {}, {}, 0
      for i, row in ipairs(p.slots) do
        local orig, id = native.slots[i], row.species
        assert(row.minLevel == orig.minLevel and row.maxLevel == orig.maxLevel)
        if native.locked then assert(id == orig.species) end
        if id ~= orig.species then assert(policy.wildAllowed(p.map, Pokemon.national(id))) end
        assert((from[orig.species] or id) == id and (to[id] or orig.species) == orig.species)
        from[orig.species], to[id] = id, orig.species
        if p.weights[i] > 0 then
          shares[id] = (shares[id] or 0) + p.weights[i]
          sum = sum + p.weights[i]
          mark(areas, id, native.section)
          -- Both halves of Route 21 have a land table. Only the northern
          -- half has grass. Count the actual named habitat separately.
          if p.map ~= "FR_ROUTE_21_SOUTH" or p.method ~= "land" then
            mark(reachable, id, native.section)
          end
          mark(maps, id, place)
          mark(methods, id, place.."/"..p.method)
          if opening[p.map] and p.method == "land" then early[id] = true end
          if p.map == "FR_ROUTE_25" and p.method == "land" then cut = cut or Pokemon.canLearnTmIndex(id,50) end
          if p.map == "FR_ROUTE_6" and p.method == "land" then
            surf = surf or Pokemon.canLearnTmIndex(id,52)
            strength = strength or Pokemon.canLearnTmIndex(id,53)
          end
        end
      end
      for id, share in pairs(shares) do
        local key = id.."/"..p.method
        odds[key] = odds[key] or {}
        local group=odds[key][place] or {total=0,count=0}
        group.total,group.count=group.total+share/sum,group.count+1
        odds[key][place]=group
      end
    end
    for key, groups in pairs(odds) do
      local shares={}
      for _,group in pairs(groups) do shares[#shares+1]=group.total/group.count end
      table.sort(shares)
      odds[key]=shares
    end
    assert(cut and surf and strength)
    local coverage = {}
    for id in pairs(areas) do
      coverage[id] = {size(areas[id]), size(reachable[id] or {}), size(maps[id]), size(methods[id])}
    end
    return encode(coverage), size(early), size(areas), odds
  end
  -- Read an encounter through the game's real slot hook and cross-check the
  -- actual Pokédex provider across two profiles, then switch back to vanilla.
  local function verifyLivePools(plan)
    local Runtime = require("src.core.game3.runtime")
    local Encounters = require("src.core.game3.encounters")
    local Data = require("src.core.game3.pokedex_data")
    local session = {modData={kantoWildShuffle=plan}}
    Runtime.session, game.session = session, session
    for _,map in ipairs({"FR_VIRIDIAN_FOREST","FR_MT_MOON_1F","FR_MT_MOON_B1F","FR_MT_MOON_B2F"}) do
      local actual = assert(Encounters.rollSweetScent(map, "land").wildPool)
      if plan and map=="FR_VIRIDIAN_FOREST" then
        local shares = {}
        for i,row in ipairs(actual.slots) do
          local id = row.species
          local entry = shares[id] or {weight=0, lo=100, hi=0}
          entry.weight = entry.weight + actual.weights[i]
          entry.lo,entry.hi = math.min(entry.lo,row.minLevel),math.max(entry.hi,row.maxLevel)
          shares[id] = entry
        end
        for id=1,251 do
          local entry=shares[id]
          if entry then print("Forest",plan.seed,Pokemon.name(id),entry.weight,entry.lo,entry.hi) end
        end
      end
      local native = Encounters.tableFor(map).land.slots
      local expected = {}
      for i, row in ipairs(native) do
        local swaps = plan and plan.maps[map] or {}
        local id = swaps[tostring(row.species)] or row.species
        assert(actual.slots[i].species == id and actual.slots[i].minLevel == row.minLevel)
        expected[id] = true
      end
      local extra={map=map,method="land",slots=native,weights={20,20,10,10,10,10,5,5,4,4,1,1}}
      policy.addHabitats(extra,plan)
      shuffle.apply(extra,plan)
      assert(#actual.slots==#extra.slots)
      for i,row in ipairs(extra.slots) do
        assert(actual.slots[i].species==row.species)
        expected[row.species]=true
      end
      for id, entry in pairs(Data.habitatProvider()) do
        assert((entry.maps[map] == true) == (expected[id] == true))
        expected[id] = nil
      end
      assert(not next(expected))
    end
    local victreebel = Data.habitatProvider()[Pokemon.speciesFromNational(71)]
    if plan and plan.omitWildVictreebel then
      assert(not victreebel, "Unexpected wild Victreebel habitat")
    elseif not plan or not next(plan.maps) then
      assert(victreebel and victreebel.maps.FR_SAFARI_ZONE_EAST)
    end
  end
  -- Compare the transmitted pairs with the game's actual land pools.
  -- The receiver has no access to the host's shuffle or clock.
  local function verifyCoop(plan)
    local H=module("union_habitats")
    local clock=module("world_clock")
    local Runtime=require("src.core.game3.runtime")
    local Encounters=require("src.core.game3.encounters")
    local session={modData={kantoWildShuffle=plan}}
    Runtime.session,game.session=session,session
    local function ignore() end
    policy.frequency=module("wild_frequency")({hooks={wrap=ignore},events={on=ignore}},policy)
    function policy.resolvePool(pool,s)
      policy.addHabitats(pool,s.modData.kantoWildShuffle)
      shuffle.apply(pool,s.modData.kantoWildShuffle)
    end
    function policy.activeWeights(pool,s)
      return policy.periodWeights(pool,clock.isDay(s) and "Day" or "Night")
    end
    for _,hour in ipairs({11,22}) do
      session.modData.kantoTime=hour*3600
      for _,area in ipairs({"ROUTE_1","ROUTE_2","VIRIDIAN_FOREST","ROUTE_3","ROUTE_4","MT_MOON_1F",
          "MT_MOON_B1F","MT_MOON_B2F","ROUTE_24","ROUTE_25"}) do
        local map="FR_"..area
        local live=assert(Encounters.rollSweetScent(map,"land").wildPool)
        for roll=1,16 do
          local wire=H.roll(policy,session,map)
          local pair=assert(H.decode(wire,policy,map),map.." "..wire)
          assert(#pair==2 and pair.shuffled==(plan~=nil))
          for _,mon in ipairs(pair) do
            local found=false
            for i,row in ipairs(live.slots) do
              if live.weights[i]>0 and row.species==mon.species and row.minLevel<=mon.level and row.maxLevel>=mon.level then
                found=true
              end
            end
            assert(found,map.." invalid encounter "..wire)
          end
          H.record(policy,session,map,pair.species)
        end
      end
    end
    for _,wire in ipairs({"10031304","100313042","ff0313040","106413041","960313040"}) do
      assert(not H.decode(wire,policy,"FR_ROUTE_1"))
    end
    assert(not H.decode("100313040",policy,"FR_CERULEAN_CITY_GYM"))
    print("PASS co-op wild doubles through Misty, day and night",plan and "shuffled" or "regular")
  end
  local function verifyPeriods()
    local Events = require("src.mods.Runtime")
    local Runtime = require("src.core.game3.runtime")
    local Encounters = require("src.core.game3.encounters")
    local map = "FR_ROUTE_2"
    local misses = {["163"]=20000}
    local session = {modData={kantoWildMisses={[map]=misses}}}
    Runtime.session,game.session=session,session
    for _,case in ipairs({{21599,true},{21600,false},{64799,false},{64800,true}}) do
      session.modData.kantoTime=case[1]
      local enc = assert(Encounters.rollSweetScent(map,"land"))
      assert((enc.species==163)==case[2])
      local pool = enc.wildPool
      local enabled={}
      for i,slot in ipairs(pool.slots) do
        if pool.weights[i]>0 then enabled[slot.species]=true end
      end
      assert(enabled[16] and (enabled[163] or false)==case[2] and enabled[167]==enabled[163])
      local before=misses["163"]
      Events.emit("encounter.pool_seen",{session=session,pool=pool,seen={16}})
      assert(misses["163"]==before+(case[2] and 1 or 0))
    end
    print("PASS Sweet Scent, nighttime residents and streaks across both boundaries")
  end
  local function verifyCatchRates()
    local Catching = require("src.core.game3.battle.catching")
    local Schema = require("src.core.game3.save_schema_firered")
    local shuffled = Schema.newGame({name="LEAF"})
    require("src.mods.Runtime").emit("save.created",{game=game,save=shuffled,shuffleWild=true})
    shuffled = Schema.fromSaveTable(Schema.toSaveTable(shuffled))
    local regular = {modData={kantoTrainerTeams={},kantoStarters={1,4,7}}}
    local wild = {wild=true}
    local mon = {species=214,level=4,hp=1,maxHp=20} -- Heracross
    local target = {species=mon.species,mon=mon}
    local function odds(session, state, ball)
      return Catching.catchOdds(ball or 4, target, state or wild, session)
    end
    assert(odds(regular)==43 and odds(shuffled)==116)
    assert(odds(nil,{wild=true,session=shuffled})==116)
    -- A roll between the two shake thresholds fails only on the regular save.
    local function roll() return 48000 end
    assert(not Catching.tryCatch(4,target,{wild=true},regular,roll))
    assert(Catching.tryCatch(4,target,{wild=true},shuffled,roll))
    assert(odds(shuffled,wild,3)==174 and odds(shuffled,wild,2)==232)
    target.status="SLP"
    assert(odds(shuffled)==232 and odds(shuffled,wild,3)==255)
    target.status=nil
    for _,flag in ipairs({"singleWild","wildScripted","legendary","roamer","safari"}) do
      assert(odds(shuffled,{wild=true,[flag]=true})==43,flag)
    end
    assert(odds(shuffled,{wild=false})==43)
    -- A Great Ball at half HP cancels the HP factor, exposing the exact base rate.
    mon.hp=mon.maxHp/2
    for _,case in ipairs({{1,45},{2,120},{5,120},{6,100},{10,100},{11,80},{15,80},{16,60},{20,60},{21,45}}) do
      mon.level=case[1]
      assert(odds(shuffled,wild,3)==case[2] and odds(regular,wild,3)==45, "Heracross Lv. "..mon.level)
    end
    assert(Pokemon.speciesMeta(214).catchRate==45)
    mon.species,target.species,mon.level=16,16,4 -- Pidgey's natural rate is higher.
    assert(odds(shuffled)==170 and odds(regular)==170)
    print("PASS shuffled catch rates, level boundaries, special encounters and ordinary saves")
  end
  local function verifyEarlyCatches()
    local Schema = require("src.core.game3.save_schema_firered")
    local Runtime = require("src.core.game3.runtime")
    local Dex = require("src.core.game3.dex")
    local Encounters = require("src.core.game3.encounters")
    local Battle = require("src.core.game3.battle")
    local Catching = require("src.core.game3.battle.catching")
    local session = Schema.newGame({name="LEAF"})
    require("src.mods.Runtime").emit("save.created",{game=game,save=session,shuffleWild=false})
    assert(Dex.nationalEnabled(session) and Dex.countCaught(session.dex,"national")==0)
    Runtime.session, game.session = session, session
    local caught = {}
    for _,map in ipairs({"FR_ROUTE_1","FR_ROUTE_6","FR_POKEMON_MANSION_B1F"}) do
      session.map=map
      local pool = assert(Encounters.rollSweetScent(map,"land").wildPool)
      for _,row in ipairs(pool.slots) do
        local dex = Pokemon.national(row.species)
        assert(dex<=251)
        local region = dex>151 and map
        if region and not caught[region] then
          local mon = Battle.makeFieldFoe({species=row.species,level=row.minLevel},session)
          local target = {species=row.species,mon=mon}
          Dex.registerEncounter(session.dex,row.species,session)
          assert(Dex.isSeen(session.dex,row.species))
          assert(Catching.tryCatch(4,target,{wild=true},session,function() return 0 end))
          assert(Catching.storeCaught(session,target,4).firstTimeCaught)
          caught[region]=row.species
        end
      end
    end
    local restored = Schema.fromSaveTable(Schema.toSaveTable(session))
    assert(size(caught)==3 and #restored.party==3 and Dex.nationalEnabled(restored))
    local stamina=module("stamina")
    for _,mon in ipairs(restored.party) do
      assert(mon.metLevel==mon.level)
      local atCatch=stamina.stats(mon,mon.level)
      mon.level=mon.level+1
      assert(stamina.stats(mon)==atCatch+1)
    end
    for _,species in pairs(caught) do assert(Dex.isCaught(restored.dex,species)) end
  end
  local function verifyRoster()
    local Saves = require("src.core.SaveData")
    local Roster = require("kanto_roster")
    local Schema = require("src.core.game3.save_schema_firered")
    local Party = require("src.core.game3.party")
    local Dex = require("src.core.game3.dex")
    local Breeding = require("src.core.game3.breeding")
    local Evolution = require("src.core.game3.evolution")
    local session = Schema.newGame({name="LEAF"})
    local events = require("src.mods.Runtime")
    events.emit("save.created",{game=game,save=session})
    local eevee = {species=133, level=20, friendship=220, happiness=220}
    local runtime = require("src.core.game3.runtime")
    runtime.session, game.session = session, session
    local command = "kanto_field:forest_celebi"
    local action = assert(game.data.commands[command])
    local trigger = type(action)=="table" and action.fn or action
    local flags = require("src.core.game3.constants.firered.flags").byName
    local ctx = {runner={store=session,ctx={}}}
    local scripts = require("src.core.game3.scripting.space").ensureBundle(nil).scripts
    assert(scripts["g3:08163d31"][1].op==command and scripts["g3:08165271"][1].op=="end")
    assert(not trigger(ctx))
    session.flags[flags.FLAG_RESCUED_LOSTELLE] = true
    assert(not trigger(ctx))
    session.flags[flags.FLAG_SYS_CAN_LINK_WITH_RS] = true
    assert(trigger(ctx)==command and scripts[command][7].species==251 and scripts[command][7].level==50)
    Dex.setCaught(session.dex,251)
    assert(not trigger(ctx))
    local complete = require("src.core.game3.scripting.natives_queries").BY_NAME.HasAllMons
    local diplomaDex = session.dex
    session.dex = Dex.new()
    for id=1,250 do Dex.setCaught(session.dex,id) end
    Dex.setCaught(session.dex,Pokemon.speciesFromNational(252))
    assert(select(2,complete({}))==0 and Dex.countCaught(session.dex,"national")==250)
    Dex.setCaught(session.dex,251)
    assert(select(2,complete({}))==1 and Dex.countCaught(session.dex,"national")==251)
    session.dex = diplomaDex
    for _,id in ipairs({138,139,140,141,142}) do
      assert(Breeding.compatibility({{species=id,personality=0},{species=132,personality=1}},session)==0)
    end
    local clock = module("world_clock")
    assert(clock.label(session)=="8:00 AM")
    for _,case in ipairs({
      {0,197,"12:00 AM"}, {6*3600-1,197,"5:59 AM"}, {6*3600,196,"6:00 AM"},
      {12*3600,196,"12:00 PM"}, {18*3600-1,196,"5:59 PM"}, {18*3600,197,"6:00 PM"},
    }) do
      session.modData.kantoTime=case[1]
      assert(clock.label(session)==case[3])
      assert(Evolution.levelTarget(eevee,session)==case[2], "Eevee at "..case[3])
    end
    eevee.friendship,eevee.happiness=219,219
    assert(not Evolution.levelTarget(eevee,session))
    session.modData.kantoTime=86399
    local decode=require("src.core.SaveSerializer").decode
    local restored=Schema.fromSaveTable(assert(decode(encode(Schema.toSaveTable(session)))))
    assert(restored.modData.kantoTime==86399)
    clock.step({phase="field",session=restored})
    assert(restored.modData.kantoTime==0 and session.modData.kantoTime==86399)
    for _,h in ipairs({5,5.5,6,6.5,7}) do
      session.modData.kantoTime=h*3600
      local night,warm=clock.light(session)
      session.modData.kantoTime=(24-h)*3600
      local sunset,glow=clock.light(session)
      assert(night==sunset and warm==glow)
      if h==5 then assert(night==1 and warm==0)
      elseif h==7 then assert(night==0 and warm==0)
      else assert(night>0 and night<1 and warm>0) end
    end
    print("PASS game clock, save, midnight, twilight and friendship evolution boundaries")
    assert(Breeding.eggSpecies(184)==183 and Breeding.eggSpecies(202)==202)
    local old = Pokemon.speciesFromNational(252)
    assert(not Party.giveMon(session,old,5))
    local ok,_,mon = Party.giveMon(session,152,23,"BUDDY")
    assert(ok and not Roster.inspect(Schema.toSaveTable(session)))
    mon.species,mon.speciesId,mon.name,mon.heldItem = old,old,Pokemon.name(old),13
    local box = assert(select(3, Party.giveMon(session,4,8)))
    box.species,box.speciesId = Pokemon.speciesFromNational(255),Pokemon.speciesFromNational(255)
    session.storage.boxes[3].mons[12],session.party[2]=box,nil
    local daycare = require("src.core.game3.daycare")
    local deposited = assert(select(3,Party.giveMon(session,7,14,"SURF")))
    local mudkip = Pokemon.speciesFromNational(258)
    deposited.species,deposited.speciesId = mudkip,mudkip
    daycare.setMon(daycare.stateOf(session),1,deposited)
    session.party[2] = nil
    local egg = assert(select(3,Party.giveEgg(session,1)))
    egg.species,egg.speciesId = old,old
    session.dex.caught[old],session.dex.owned[old]=true,true
    assert(not Dex.isCaught(session.dex,old))
    session.modData.kantoStarters = {152,old,box.species}
    session.modData.kantoWildShuffle = {maps={},seed=17,guests={}}
    local slot = assert(Saves.createSlot("firered",true))
    assert(Saves.writeSlot("firered",slot,Schema.toSaveTable(session)))
    local original = assert(Saves.readSlotSource("firered",slot))
    local report = assert(Roster.inspect(Roster.read(slot)))
    assert(report.shuffle and report.map[old]~=152 and report.map[box.species]~=report.map[old])
    local profiles = require("kanto_profiles")
    local state = {}
    profiles.refresh(state)
    profiles.open(state)
    local function press(key)
      return profiles.update(state,{wasPressed=function(_,button) return button==key end})
    end
    press("a")
    press("a")
    assert(state.picker.screen=="migrate" and Saves.activeSlot("firered")==slot)
    press("b")
    assert(state.picker.screen=="actions")
    press("a")
    assert(press("a")=="continue")
    local updated = Saves.activeSlot("firered")
    assert(updated~=slot and Saves.activeSlot("firered")==updated and original==Saves.readSlotSource("firered",slot))
    local copy = assert(Roster.read(updated))
    events.emit("save.loading",{raw=copy})
    assert(not Roster.inspect(copy) and copy.modData.kantoWildShuffle.seed==17)
    assert(copy.party[1].species==report.map[old] and copy.party[1].nickname=="BUDDY" and copy.party[1].level==23 and copy.party[1].heldItem==13)
    assert(copy.storage.boxes[3].mons[12].species==report.map[box.species] and Dex.isCaught(copy.dex,report.map[old]) and not copy.dex.caught[old])
    assert(copy.party[2].isEgg and copy.party[2].species==report.map[old])
    local resident = daycare.mon(daycare.stateOf(copy),1)
    assert(resident.species==report.map[mudkip] and resident.nickname=="SURF")
    print("PASS legacy party, box, egg and Day Care migration, friendship evolutions and diploma")
  end
  verifyRoster()
  local function verifyInstalledRoster()
    local root = "firered/data/generated/gba/"
    local function pack(rel)
      return assert(love.filesystem.load(root..rel..".lua"))()
    end
    local lib = module("library")
    for _,file in ipairs(lib.parts) do
      if file:match("^field%-bodies%-") then
        local rows = module(file:sub(1,-5)).bodies
        for id,body in pairs(rows) do lib.bodies[id]=body end
      end
    end
    local catalog = module("lab/catalog").species
    assert(size(lib.bodies)==251 and size(catalog)==251)
    local dex,levels = pack("pokemon/dex"),pack("pokemon/learnsets")
    for id=1,251 do
      assert(lib.bodies[tostring(id)] and catalog[tostring(id)] and dex[id] and levels[id])
    end
    for id in pairs(dex) do assert(id<=251) end
    for id in pairs(levels) do assert(id<=251) end
    local gifts = require("src.core.game3.mystery_gift")
    for _,id in ipairs({138,139,140,141,142,277,410}) do
      local card={gift={kind="mon",species=id,level=20}}
      assert(gifts.deliverGift({},card)==gifts.DELIVER_NOTHING)
    end
    local cries = pack("audio/index")
    assert(cries.cryCount==251)
    local treecko = Pokemon.speciesFromNational(252)
    assert(not love.filesystem.getInfo(root.."pokemon/front/"..treecko..".rgba"))
    local sprites = assert(love.filesystem.load("asset_packs/pmd_red/sprites/pack.lua"))().entries
    assert(sprites.celebi and not sprites.treecko and not sprites.deoxys)
    local function checkTeam(node)
      if type(node)~="table" then return end
      if node.species then assert(node.species<=251) end
      for _,value in pairs(node) do if type(value)=="table" then checkTeam(value) end end
    end
    checkTeam(pack("trainers").trainers)
    checkTeam(pack("trainer_tower").floors)
    print("PASS installed sprites, cries, Pokédex, Combat Lab, story trainers and Trainer Tower")
  end
  verifyInstalledRoster()
  -- Check every authored share and trace the acquisition graph through the ROM evolutions.
  local function shares(p)
    local result,total={},0
    for i,row in ipairs(p.slots) do
      result[row.species]=(result[row.species] or 0)+p.weights[i]
      total=total+p.weights[i]
    end
    for id,w in pairs(result) do result[id]=w*100/total end
    return result
  end
  local pairsById={[23]=27,[24]=28,[43]=69,[44]=70,[58]=37,[54]=79,[55]=80,[90]=120,[123]=127}
  local paired={}
  for a,b in pairs(pairsById) do paired[a],paired[b]=true,true end
  local caught = {}
  policy.eachWildPool(function(pool)
    local legacy={map=pool.map,method=pool.method,slots=pool.slots,weights=pool.weights}
    policy.addHabitats(legacy,{})
    policy.addHabitats(pool)
    local before,after=shares(legacy),shares(pool)
    for a,b in pairs(pairsById) do
      assert(after[a]==after[b] and (after[a] or 0)*2==(before[a] or 0)+(before[b] or 0),pool.map.." "..a)
    end
    if pool.map=="FR_ROUTE_24" and pool.method=="land" then
      assert(before[69]==4 and after[69]==14.5)
    end
    if after[125] or after[126] then assert((after[125] or after[126])==5) end
    for i,row in ipairs(pool.slots) do
      assert(row.species<=251 and pool.weights[i]>0)
      caught[row.species]=true
    end
    for _,entry in ipairs((policy.habitats[pool.map] or {})[pool.method] or {}) do
      assert(before[entry.species]==entry.weight, pool.map.." "..entry.species)
      if not paired[entry.species] then assert(after[entry.species]==entry.weight) end
    end
  end)
  assert(size(caught)==161)
  for _,id in ipairs({138,140,142}) do assert(not caught[id]); caught[id]=true end
  for id=243,245 do caught[id]=true end -- Celio's roaming beasts
  for _,mons in pairs(policy.stationary) do for id in pairs(mons) do caught[id]=true end end
  caught[137]=true -- Power Plant terminal
  for pass=1,3 do
    for id=1,251 do
      if caught[id] then
        for _,e in ipairs(Pokemon.evolutions(id)) do caught[e.target]=true end
      end
    end
  end
  for id=1,251 do assert(caught[id],"Missing acquisition path for "..Pokemon.name(id)) end
  print("PASS 161 ordinary wild species and paths to all 251 entries")
  local baseline, original, species, nativeOdds = inspectResidents(nil)
  local layouts={}
  local function checkMoon(plan)
    local upper=plan.maps.FR_MT_MOON_1F or {}
    local tunnel=plan.maps.FR_MT_MOON_B1F or {}
    local lower=plan.maps.FR_MT_MOON_B2F or {}
    assert(upper["41"] or upper["74"] or upper["46"],"Only rare Mt. Moon slots shuffled")
    for _,id in ipairs({"41","74","46","35"}) do assert(upper[id]==lower[id]) end
    assert(upper["46"]==tunnel["46"])
    layouts[encode(upper)]=true
  end
  local previous={roster=251,seed=17,omitWildVictreebel=true,maps={
    FR_MT_MOON_1F={["173"]=202},FR_ROCK_TUNNEL_1F={["202"]=173}}}
  local save={modData={kantoWildShuffle=previous}}
  local events=require("src.mods.Runtime")
  events.emit("save.loading",{raw=save})
  checkMoon(previous)
  local upgraded=encode(previous)
  assert(previous.maps.FR_MT_MOON_1F["173"]==202 and previous.maps.FR_ROCK_TUNNEL_1F["202"]==173)
  assert(previous.mountainShuffle and inspectResidents(previous)==baseline)
  events.emit("save.loading",{raw=save})
  assert(encode(previous)==upgraded)
  local total, lowest, highest = 0, math.huge, 0
  for seed = 1,256 do
    local plan = shuffle.roll(game, policy, seed)
    checkMoon(plan)
    local coverage, early, _, odds = inspectResidents(plan)
    for key, shares in pairs(nativeOdds) do
      assert(odds[key] and #odds[key] == #shares, "Changed encounter method for "..key)
      for i, share in ipairs(shares) do
        local ratio = odds[key][i]/share
        assert(ratio >= 0.5 and ratio <= 2, "Rarity outside tolerance for "..key)
      end
    end
    assert(coverage == baseline, "Lost or merged habitat on seed "..seed)
    assert(early >= original, "Opening routes lost variety on seed "..seed)
    assert(next(plan.maps), "Empty shuffle")
    if seed <= 3 then
      assert(encode(plan) == encode(shuffle.roll(game,policy,seed)))
      verifyLivePools(plan)
      if seed==1 then verifyCoop(plan) end
    end
    total, lowest, highest = total + early, math.min(lowest,early), math.max(highest,early)
  end
  assert(size(layouts)>10)
  print("PASS Mt. Moon common residents, floor consistency and prior saves",size(layouts),"layouts")
  verifyPeriods()
  verifyCatchRates()
  verifyEarlyCatches()
  verifyLivePools(nil)
  verifyCoop(nil)
  assert(total/256 > original)
  assert(inspectResidents(nil) == baseline, "Modified the original pools")
  print("PASS 256 seeds", #pools.." pools", species.." original wild species", "opening baseline", original,
    "shuffled mean", total/256, "range", lowest, highest)
  assert(love.filesystem.write("wild_shuffle-verified.txt","ok"))
  love.event.quit(0)
end
