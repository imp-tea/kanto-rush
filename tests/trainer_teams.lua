-- Run inside a disposable, ROM-backed LÖVE profile with play.py verify --encounters.
return function(game)
  assert(love.filesystem.getIdentity():match("^kanto%-rush%-verify%-"))
  io.stdout:setvbuf("no")
  love.math.setRandomSeed(92351)
  local function module(name,...)
    return assert(love.filesystem.load("mods/kanto_field/"..name..".lua"))(...)
  end
  local Trainers = require("src.core.game3.scripting.trainers")
  local Pokemon = require("src.core.game3.pokemon")
  local Types = require("src.core.game3.battle.types")
  local Battle = require("src.core.game3.battle")
  local Starters = require("kanto_starters")
  local Events = require("src.mods.Runtime")
  local Runtime = require("src.core.game3.runtime")
  local Schema = require("src.core.game3.save_schema_firered")
  local Space = require("src.core.game3.scripting.space")
  local Text = require("src.core.game3.scripting.text_ir")
  local Tower = require("src.core.game3.trainer_tower")
  local leaders = module("leaders")
  leaders.movesets, leaders.lateParties = module("gym_movesets"), module("late_boss_parties")
  local bst = module("wild_shuffle").statTotal
  local randomizer = module("trainer_teams")(leaders,bst)
  local lib = module("library")
  for _, file in ipairs(lib.parts) do
    local part = assert(love.filesystem.load("mods/kanto_field/"..file))()
    for group, rows in pairs(part) do for key, value in pairs(rows) do lib[group][key] = value end end
  end
  local loadout = module("loadout")(lib,module("native_move"))
  local function activate(s)
    Runtime.session, game.session, Space.store = s, s, s
  end
  local regular = Schema.newGame({name="RED"})
  activate(regular)
  Events.emit("save.created",{game=game,save=regular})
  assert(not regular.modData.kantoTrainerTeams)
  local baseline, count, slots = {}, 0, 0
  for id, trainer in pairs(Trainers.pack().trainers) do
    if id>0 and #trainer.party>0 then
      local foe = Trainers.foeFromId(id)
      baseline[id] = leaders.party(id,foe.party)
      assert(not foe.party[1].kantoTrainerKit)
      slots, count = slots+#baseline[id], count+1
    end
  end
  assert(count>=700)
  do
    local player={{level=3},{level=21,hp=0},{level=100,isEgg=true},{level=19},{level=20}}
    local natural={{level=12},{level=2},{level=14},{level=13}}
    local ordinary=leaders.battleParty(142,natural,player,leaders.aiSkill(142,Trainers.get(142).class))
    for slot,level in ipairs({16,6,18,17}) do assert(ordinary[slot].level==level) end
    for _,id in ipairs({348,410,414,332,440,545,735,738}) do
      assert(leaders.aiSkill(id,Trainers.get(id).class)=="gym",id)
    end
    local boss=leaders.battleParty(348,natural,player,"gym")
    for slot,level in ipairs({19,9,21,20}) do assert(boss[slot].level==level) end
    assert(natural[1].level==12 and player[1].level==3)
    assert(leaders.battleParty(348,natural,{{level=12}},"gym")==natural)
    assert(leaders.battleParty(142,natural,{{level=13}},"trainer")==natural)
    local small=leaders.battleParty(142,{{level=9},{level=12}},{{level=15}},"trainer")
    assert(small[1].level==12 and small[2].level==15)
    local capped=leaders.battleParty(348,{{level=99},{level=91}},{{level=100}},"gym")
    assert(capped[1].level==100 and capped[2].level==96)
    local brock=leaders.battleParty(414,Trainers.foeFromId(414).party,player,"gym")
    assert(#brock==3 and brock[1].level==19 and brock[2].level==21 and brock[3].level==21)
    print("PASS trainer and boss scaling, top three, short parties, natural floors and level cap")
  end
  do
    local Catching=require("src.core.game3.battle.catching")
    local Experience=require("src.core.game3.battle.experience")
    local save=Schema.newGame({name="RED"})
    save.map="FR_POWER_PLANT"
    local enc={foe={species=145,level=50},party={{level=60},{level=61}}}
    assert(not leaders.wildBoss(enc))
    enc.singleWild,enc.safari=true,true
    assert(not leaders.wildBoss(enc))
    enc.singleWild,enc.safari=nil,nil
    enc.foe={species=105,level=30,wildScripted=true,ghost=true}
    assert(not leaders.wildBoss(enc,"hidden"))
    assert(leaders.wildBoss(enc,"mother").level==61)
    enc.foe={species=145,level=50,legendary=true}
    local mon=Battle.makeFieldFoe(leaders.wildBoss(enc),save)
    assert(mon.level==61 and mon.hp==mon.maxHp and enc.foe.level==50)
    assert(Catching.storeCaught(save,{species=mon.species,mon=mon},1).success)
    local caught=Schema.fromSaveTable(Schema.toSaveTable(save)).party[1]
    assert(caught.level==61 and caught.metLevel==61 and caught.maxHp==mon.maxHp)
    assert(caught.exp==Experience.expForLevel(caught,61))
    local Roamer=require("src.core.game3.roamer")
    assert(Roamer.init(save,1))
    enc.foe=Roamer.instance(save)
    enc.foe.hp=math.floor(enc.foe.hp/2)
    local beast=leaders.wildBoss(enc)
    local wild=Battle.makeFieldFoe(beast,save)
    assert(wild.level==61 and math.abs(wild.hp-wild.maxHp/2)<=2)
    leaders.commitRoamer(save,enc,beast)
    assert(Roamer.instance(save).level==61 and save.roamer.hp==wild.hp)
    print("PASS wild boss scaling, capture and reload, roaming HP and Safari exclusion")
  end
  do
    local items=require("src.core.game3.constants.firered.items").byName
    local function raised(species,level,scaled,item,ivs)
      local row={species=species,level=level,heldItem=item,ivs=ivs,personality=0}
      local result=leaders.battleParty(348,{row},{{level=scaled}},"gym")[1]
      assert(row.species==species and row.level==level and row.heldItem==item)
      return result
    end
    assert(raised(4,5,15).species==4 and raised(4,5,16).species==5)
    assert(raised(4,5,36).species==6 and raised(4,5,60,items.ITEM_EVERSTONE).species==4)
    assert(raised(25,10,70).species==25 and raised(133,5,70).species==133)
    assert(raised(74,12,39).species==75 and raised(74,12,40).species==76)
    assert(raised(95,14,50).species==95)
    local steel=raised(95,14,40,items.ITEM_METAL_COAT)
    assert(steel.species==208 and not steel.heldItem)
    assert(raised(236,5,25,nil,{atk=31,def=0}).species==106)
    assert(raised(236,5,25,nil,{atk=0,def=31}).species==107)
    assert(raised(236,5,25).species==237)
    assert(raised(19,25,25).species==19 and raised(19,25,30).species==19)
    local wild=leaders.wildBoss({foe={species=4,level=5,wildScripted=true},party={{level=60}}})
    assert(wild.species==4 and wild.level==60)
    print("PASS trainer evolution thresholds, multiple stages, held items, stat branches and wild exclusion")
  end
  local misty=baseline[415]
  assert(#misty==3 and misty[1].species==120 and misty[1].level==18)
  assert(misty[2].species==60 and misty[2].level==19)
  assert(misty[3].species==121 and misty[3].level==21)
  assert(#leaders.moves(lib,415,60,2)==4)
  local legacy={teams={["415"]={54,131,55}}}
  local oldTeam=randomizer.party(legacy,Trainers.foeFromId(415).party,415)
  assert(#oldTeam==3 and oldTeam[1].species==54 and oldTeam[2].species==131 and oldTeam[3].species==55)
  legacy={seed=10,themes={["415"]=Types.ID.WATER},teams={["415"]={54,55}}}
  local filled=randomizer.party(legacy,Trainers.foeFromId(415).party,415)
  assert(filled[1].species==54 and filled[3].species==55 and filled[2].kantoTrainerKit==4)
  assert(filled[2].species==randomizer.party(legacy,Trainers.foeFromId(415).party,415)[2].species)
  local bosses = {414,415,416,417,418,420,419,350,410,411,412,413}
  local legendary = {[144]=true,[145]=true,[146]=true,[150]=true,[151]=true,
    [243]=true,[244]=true,[245]=true,[249]=true,[250]=true,[251]=true}
  local function rival(id)
    local class = Trainers.get(id).class
    return class==81 or class==89 or class==90
  end
  local function evolves(from,to)
    for _,e in ipairs(Pokemon.evolutions(from)) do if e.target==to then return true end end
  end
  local parent = {}
  for dex=1,251 do
    for _,e in ipairs(Pokemon.evolutions(dex)) do parent[e.target] = dex end
  end
  local function checkRoll(plan)
    local types, partners = {}, {}
    for _, id in ipairs(bosses) do
      local t = assert(plan.themes[tostring(id)])
      assert(not types[t] and t~=Types.ID.MYSTERY)
      types[t] = true
    end
    for _, pair in ipairs({{414,142},{350,348},{350,349},{410,735},{411,736},{412,737},{413,738}}) do
      assert(plan.themes[tostring(pair[1])]==plan.themes[tostring(pair[2])])
    end
    for id, original in pairs(baseline) do
      local rolled = assert(plan.teams[tostring(id)])
      assert(#rolled==#original)
      for slot, species in ipairs(rolled) do
        local before = original[slot].species
        assert(species>=1 and species<=251 and not legendary[species])
        local kind = plan.themes[tostring(id)]
        if kind then
          local member = Pokemon.types(species)
          assert(member[1]==kind or member[2]==kind)
        end
        if rival(id) then
          if slot==#rolled then assert(before==species)
          else
            assert(math.abs(bst(before)-bst(species))<=50, "rival BST outside tolerance on this seed")
            assert(not partners[before] or partners[before]==species)
            partners[before]=species
          end
        else assert(math.abs(bst(before)-bst(species))<=50) end
      end
    end
    local families = {}
    for _,original in ipairs({16,63,248,19,58,102,111,130,214}) do
      local root = assert(partners[original])
      while parent[root] do root = parent[root] end
      assert(not families[root])
      families[root] = true
    end
    for _,line in ipairs({{16,17,18},{63,64,65},{19,20},{58,59},{102,103},{111,112}}) do
      for i=2,#line do assert(evolves(partners[line[i-1]],partners[line[i]])) end
    end
  end
  -- Blue still needs a distinct partner for Tyranitar when all of the
  -- closest families are reserved as possible starter choices.
  local scarce = randomizer.roll(game,{58,147,246},1)
  local rematch = baseline[739]
  for slot, row in ipairs(rematch) do
    if row.species==248 then
      local substitute = scarce.teams["739"][slot]
      assert(bst(substitute)==540 and substitute~=248)
    end
  end
  local seen, nThemes = {}, 0
  for seed=1,128 do
    local plan = randomizer.roll(game,nil,seed)
    checkRoll(plan)
    local kind = plan.themes["414"]
    if not seen[kind] then seen[kind],nThemes = true,nThemes+1 end
  end
  assert(nThemes>3)
  print(("PASS %d trainer records, %d slots per seed, 128 seeds, distinct specialties and returning rival partners"):format(count,slots))

  local shuffled = Schema.newGame({name="LEAF"})
  -- A branching line, a non-evolving Pokémon and a baby exercise all rival branches.
  local balls = {133,132,172}
  shuffled.modData.kantoStarters = balls
  activate(shuffled)
  local guideKey = "g3:081925ac"
  local function advice() return Text.toPlain(Space.ensureBundle(nil).text[guideKey],{}) end
  local regularAdvice = advice()
  Events.emit("save.created",{game=game,save=shuffled,randomTrainers=true})
  local plan = assert(shuffled.modData.kantoTrainerTeams)
  assert(advice()~=regularAdvice and advice():find(Types.name(plan.themes["415"]),1,true),advice())
  do
    -- Rebuild both kinds of host team while the local game has a different
    -- plan. No local randomizer or flags should affect this encounter.
    local T=module("union_trainers")
    local api={leaders=leaders,trainerTeams=randomizer,
      trainerMoves=function(s,mon) return loadout.enemy(mon,s.trainerId) end}
    local area={}
    local groups=module("encounters").trainers
    local ids={}
    for _,map in ipairs({"VIRIDIAN_FOREST","PEWTER_CITY_GYM","ROUTE_3","MT_MOON_1F","MT_MOON_B2F",
        "CERULEAN_CITY","ROUTE_24","ROUTE_25","CERULEAN_CITY_GYM"}) do
      for id in pairs(groups["FR_"..map]) do ids[#ids+1]=id end
    end
    assert(#ids==50)
    for _,id in ipairs(ids) do
      local walk={area=area,ticket=true,trainers={[id]={area=area}}}
      if id==356 then
        for _,tid in ipairs({110,123,92,122,144}) do walk.trainers[tid]={beaten=true} end
      end
      for _,host in ipairs({regular,{modData={kantoTrainerTeams=scarce}}}) do
        local wire=T.encode(host,id)
        local info=assert(T.decode(walk,wire))
        local rows=T.roster(info,api,32)
        if id==414 then
          local raised=T.roster(info,api,32,{{level=20}})
          assert(raised[1].level==21 and raised[2].level==23 and raised[3].level==23)
        end
        local expected=scarce.teams[tostring(id)]
        assert(#rows==#baseline[id])
        for slot,row in ipairs(rows) do
          local base=baseline[id][slot]
          assert(row.species==(host==regular and base.species or expected[slot]))
          assert(row.level==base.level+((id==414 or id==415 or rival(id) or #rows==1) and 2 or 1))
          assert(row.maxHp>0 and row.hp==row.maxHp and #row.unionMoves>0)
        end
        assert(not T.decode(walk,wire:sub(1,3).."ff00000000"))
        assert(not T.decode(walk,wire:sub(1,3).."0000010000"))
        walk.trainers[id].beaten=true
        assert(not T.decode(walk,wire))
        walk.trainers[id].beaten=false
        assert(not T.decode({area={},trainers=walk.trainers},wire))
      end
    end
    for id=332,334 do
      local walk={area=area,trainers={[id]={area=area}}}
      local rows=T.roster(assert(T.decode(walk,T.encode(shuffled,id))),api,53)
      assert(rows[4].species==Starters.rival(balls,baseline[id][4].species))
    end
    print("PASS co-op rosters through Misty, host shuffle, rival starters, levels and unavailable trainer rejection")
  end
  local reroll = randomizer.roll(game,balls,plan.seed)
  for id,team in pairs(plan.teams) do
    assert(table.concat(team,",")==table.concat(reroll.teams[id],",") and plan.themes[id]==reroll.themes[id])
  end
  local restored = Schema.fromSaveTable(Schema.toSaveTable(shuffled))
  activate(restored)
  Events.emit("save.loaded",{game=game,save=restored})
  local function checkMoves(row,slot,id,facility)
    local mon = Battle.makeFieldFoe(row)
    mon.fieldTrainerSlot, mon.kantoTrainerKit, mon.kantoOriginalStarter = slot, row.kantoTrainerKit, row.kantoOriginalStarter
    local moves = loadout.enemy(mon,id,facility)
    assert(#moves>0 and #moves<=row.kantoTrainerKit, ("loadout %d/%d"):format(id,slot))
    local used = {}
    for _,key in ipairs(moves) do
      assert(not used[key] and tonumber(key:match("^(%d+):"))==row.species,key)
      used[key] = true
    end
  end
  for id, original in pairs(baseline) do
    local foe = Trainers.foeFromId(id)
    assert(#foe.party==#original and foe.species==foe.party[1].species)
    for slot, row in ipairs(foe.party) do
      local before = original[slot]
      local expected = plan.teams[tostring(id)][slot]
      if rival(id) and slot==#original then expected = Starters.rival(balls,before.species) end
      assert(row.species==expected and row.level==before.level and row.heldItem==before.heldItem and row.iv==before.iv)
      checkMoves(row,slot,id)
    end
  end
  -- Verify the reliable Full Story descriptor against each native and
  -- randomized roster while the local profile has different trainer rolls.
  local formation=module("union_formation",module("conditions"))
  local coop=module("union_trainers")
  local api={leaders=leaders,trainerMoves=function(s,mon)
    if not mon.kantoTrainerKit and not mon.kantoOriginalStarter then
      local list=leaders.moves(lib,s.trainerId,Pokemon.national(mon.species),mon.fieldTrainerSlot)
      if list then return list end
    end
    return loadout.enemy(mon,s.trainerId,s.trainerTower)
  end}
  local walk={visit=4,index=1042,round=0,area={width=3,height=2,inside=function(x,y)return x<3 and y<2 end,
    battleTile=function()return 1 end,behaviorAt=function()return 8 end}}
  do
    local mon=Battle.makeFieldFoe({species=145,level=50},regular)
    mon.isShiny,mon.hp,mon.status=true,12,"PAR"
    local function wild(foe,rows,ghost)
      return formation.decode(walk,formation.encode(walk,regular,{foe=foe},rows,ghost))
    end
    for _,foe in ipairs({{legendary=true},{roamer=true}}) do
      local info=assert(wild(foe,{mon}))
      assert(info.unique and info.legendary and not info.uncatchable and info[1].isShiny)
      assert(info[1].personality==mon.personality and info[1].hp==12 and info[1].status=="PAR")
      for stat,iv in pairs(mon.ivs) do assert(info[1].ivs[stat]==iv) end
      assert(not wild(foe,{mon,mon}))
    end
    local ghost=assert(wild({wildScripted=true},{mon},"mother"))
    assert(ghost.unique and not ghost.legendary and ghost.uncatchable)
    local pair=assert(wild({wildPool={method="water"}},{mon,mon}))
    assert(#pair==2 and pair.wet and not pair.unique and not pair.uncatchable)
    print("PASS Full Story wild pairs, unique opponents, shininess, status, IVs and Tower restrictions")
  end
  local function verifyParty(id,party)
    local wire=formation.encode(walk,regular,{trainerId=id,trainerTower=id==0},party)
    local info=assert(formation.decode(walk,wire),id.." "..wire)
    assert(not formation.decode(walk,wire:sub(1,-2)))
    assert(not formation.decode(walk,"00000003"..wire:sub(9)))
    assert(info.behaviorAt(1,1)==8 and info.battleTile(1,1)==1)
    local rows=coop.roster(info,api,53)
    local again=coop.roster(info,api,53,{{level=100}}) -- already scaled by the host
    assert(#rows==#party and #again==#party)
    for i,row in ipairs(rows) do
      assert(row~=again[i] and row.species==party[i].species and row.level==again[i].level)
      assert(row.level>=party[i].level and row.level<=100 and row.maxHp>0 and #row.unionMoves>0,id.."/"..i)
    end
  end
  for id,party in pairs(baseline) do
    verifyParty(id,party)
    verifyParty(id,Trainers.foeFromId(id).party)
  end
  do
    local function evolvedParty(id)
      local natural=baseline[id]
      local rows=leaders.battleParty(id,Trainers.get(id).party,{{level=70}},"gym")
      for slot,row in ipairs(rows) do
        if row.species~=natural[slot].species then
          assert(row.kantoTrainerKit==8 and not row.moves)
          checkMoves(row,slot,id)
        end
      end
      verifyParty(id,rows)
      return rows
    end
    local brock=evolvedParty(414)
    assert(brock[1].species==76 and brock[2].species==76 and brock[3].species==95)
    local lance=evolvedParty(413)
    assert(lance[2].species==149 and lance[3].species==149)
    print("PASS evolved Gym and League moves, slot order and shared co-op rosters")
  end
  print(("PASS Full Story co-op formations for %d regular and shuffled rosters"):format(count))
  do
    -- A guest can enter even the maps they never unlocked. Loading their
    -- art and applying a switch must not run a single arrival script.
    local motion={advance=function() end}
    local makeWalk=module("union_walk")(function()end,coop,nil,module("union_journey",module("union_visit")))
    local visitor=makeWalk(game,2,"guest","RED",motion,"journey")
    local keys={}
    for key in pairs(game.data.maps) do keys[#keys+1]=key end
    table.sort(keys)
    local initial=game.session.map
    local total,shops,nurses,talk=0,0,0,0
    for i,key in ipairs(keys) do
      if not key:find("UNION_ROOM") then
        local p={area=999+i,walk="guest",visit=i,serial=i,field="0001001e000000000000107",
          face="up",x=0,y=0,tx=0,ty=0}
        motion.fieldPose=p
        visitor.sync()
        local a=visitor.area
        assert(a and a.id==key and a.width<=160 and a.height<=160,key)
        for _,service in ipairs(a.services) do
          if service.nurse then nurses=nurses+1
          elseif service.mart then
            assert(#require("src.core.game3.marts").itemsFor(service.mart)>0,key)
            shops=shops+1
          elseif service.lines then talk=talk+1 end
        end
        for _,npc in ipairs(game.data.maps[key].objects or {}) do
          local index=a.services.index(npc.scriptKey)
          assert(index==0 or a.services[index],key)
        end
        assert(a.layout:midAt(0,0)==1 and a.layout:collAt(0,0)==7 and not a.open(0,0))
        p.serial,p.field=i+1000,"0000001e00000"
        visitor.sync()
        assert(a.layout:midAt(0,0)==game.data.maps[key].midLayout:midAt(0,0))
        assert(game.session.map==initial)
        total=total+1
      end
    end
    print(("Personal interactions: %d vendors, %d nurses and %d dialogue paths"):format(shops,nurses,talk))
    assert(shops>=19 and nurses>=20 and talk>=300)
    assert(total>=420)
    local indices={}
    for i,key in ipairs(keys) do indices[key]=999+i end
    local sent
    function motion.publish(p) sent=p end
    local function pose(map,x,y,visit,field)
      local p={area=indices[map],visit=visit,walk="guest",serial=motion.fieldPose.serial+1,frames=0,
        x=x,y=y,tx=x,ty=y,face="down",field=field or "0000001e00000"}
      motion.fieldPose=p
      visitor.sync()
      assert(visitor.lastHost==p)
    end
    local city,route="FR_VIRIDIAN_CITY","FR_ROUTE_1"
    pose(city,19,39,900,"0000011e00000".."242401400014010")
    local npc=visitor.area.trainers[1]
    assert(npc.px==64 and npc.tx==80)
    visitor.update(1/60)
    assert(npc.px>64 and npc.px<80)
    for i=1,22 do visitor.update(1/60) end
    assert(npc.px==80)
    -- Same identity, now correcting in the opposite direction. There is
    -- no walk past the last announced target when packets stop.
    pose(city,19,39,900,"0000011e00000".."252401300013010")
    visitor.update(1/60)
    assert(visitor.area.trainers[1].px<80 and visitor.area.trainers[1].px>64)
    local n=assert(visitor.area.link(route))
    local x,y=n.ox+7,n.oy-2
    while x<n.ox+17 and not visitor.area.walkable(x,y) do x=x+1 end
    assert(visitor.area.walkable(x,y))
    visitor.me={x=x,y=y,tx=x,ty=y,px=x*16,py=y*16,face="up",frames=0}
    pose(route,19-n.ox,0,901)
    visitor.update(1/60)
    assert(sent.area==indices[city] and sent.x==x and sent.y==y and sent.visit==901)
    assert(visitor.me.py==-32 and visitor.localArea.id==city and visitor.area.id==route)
    assert(game.session.map==initial)
    print("PASS predicted NPC steps, correction and independent walking across connected maps")
    -- Exercise the visitor renderer with the real atlases and draw order.
    local Client=require("src.online.Client")
    local Sprites=require("src.core.game3.ow_sprites")
    local Tiles=require("src.core.game3.tileset_native")
    local plaza,draw,slot=Client.plaza,Sprites.draw,Tiles.slotFor
    function Client.plaza() return {members={{slot=10,avatar={gender=1}}}} end
    module("union_walk_view")(visitor,game,2)
    Client.plaza=plaza
    local sprites,tiles={},{}
    function Sprites.draw(_,px,py) sprites[#sprites+1]={px,py} end
    function Tiles.slotFor(ts,mid)
      tiles[#tiles+1]=mid
      return slot(ts,mid)
    end
    love.graphics.push("all")
    local function viewAt(map,x,y,visit)
      pose(map,x,y,visit)
      visitor.me={x=x,y=y,tx=x,ty=y,px=x*16,py=y*16,face="down",frames=0}
      visitor.peer={x=x-1,y=y,px=(x-1)*16,py=y*16,facing="right"}
      visitor.approach={lead=2,{x=(x-1)*16,y=y*16},{x=x*16,y=y*16}}
      sprites,tiles={},{}
    end
    viewAt(route,4,4,902)
    visitor.area.trainers={{x=4,y=5,sprite=1,face="up"}}
    visitor.fieldViewOptions().drawWorld(game,160,112)
    assert(sprites[3][2]==80,"foreground NPC must cover both trainers' feet")
    local a=visitor.me
    a.ty,a.jumping,a.frames=6,true,32
    for _=1,16 do visitor.advanceStep(a) end
    sprites={}
    visitor.fieldViewOptions().drawWorld(game,160,112)
    assert(a.py==80 and sprites[3][2]==68,"jump lifts only the sprite above the ledge")
    for _=1,16 do visitor.advanceStep(a) end
    sprites={}
    visitor.fieldViewOptions().drawWorld(game,160,112)
    assert(not a.jumping and sprites[3][2]==96,"trainer returns to field depth on landing")
    print("PASS guest sprite depth and ledge arc")
    local wild=module("union_wild")
    local kernel=module("kernel")
    local stageApi={kernel=kernel,library=lib,bind=function()return "Foe" end,
      wild={new=function()return {} end},trainers={roster=function()return {{},{}} end}}
    for i,row in ipairs({{"FR_MT_MOON_B2F",14,11,170},{"FR_CERULEAN_CITY_GYM",8,10,415}}) do
      local map,x,y,id=unpack(row)
      viewAt(map,x,y,902+i)
      local area=visitor.area
      local wire=formation.encode(visitor,regular,{trainerId=id},baseline[id])
      local info=assert(formation.decode(visitor,wire))
      local s={world=kernel.sim.new(lib),game={session={}},sides={},ground={},fieldCanvas={width=320,height=240}}
      wild.stage(s,stageApi,1,{map=map,encounter=info})
      local g=s.ground
      for _,p in ipairs(g.posts) do
        assert(area.battleTile(math.floor((g.ox+p.x)/16),math.floor((g.oy+p.y)/16))==1,map)
      end
      for _,p in ipairs(g.spawns) do
        assert(not kernel.sim.wallTime(s.world,p.x,p.y,0,0,7),map)
      end
      for j=0,g.rows-1 do for k=0,g.columns-1 do
        local tx,ty=g.ox/16+k,g.oy/16+j
        assert(g.behaviorAt(tx,ty)==area.behaviorAt(tx,ty))
        assert(info.battleTile(tx,ty)==area.battleTile(tx,ty))
      end end
      visitor.fieldViewOptions().drawWorld(game,320,240)
      local field=tiles
      tiles,visitor.trainer={},info
      visitor.battleView(s,{cameraX=x*16+8-160,cameraY=y*16+8-120,collectActors=function()end},360).drawWorld(game,320,240)
      assert(#tiles==#field and #tiles>0)
      for j,mid in ipairs(tiles) do assert(mid==field[j],map.." changed tile "..j.." during battle") end
      visitor.trainer=nil
    end
    -- The Power Plant wall has a passage around its far end. Merely
    -- testing flood-fill reachability can put Zapdos on the wrong side.
    viewAt("FR_POWER_PLANT",6,9,905)
    local mon=Battle.makeFieldFoe({species=145,level=50},regular)
    local wire=formation.encode(visitor,regular,{foe={legendary=true}},{mon})
    local info=assert(formation.decode(visitor,wire))
    local s={world=kernel.sim.new(lib),game={session={}},sides={},ground={}}
    function stageApi.enemyMoves() return {} end
    wild.stage(s,stageApi,1,{map=visitor.area.id,wild=info})
    local foe=s.ground.spawns[3]
    assert(#s.world.walls>0)
    for i=1,2 do
      local lead=s.ground.spawns[i]
      assert(not kernel.sim.wallTime(s.world,lead.x,lead.y,foe.x-lead.x,foe.y-lead.y,7))
    end
    love.graphics.pop()
    Sprites.draw,Tiles.slotFor=draw,slot
    print("PASS identical field and battle tiles at Mt. Moon and Cerulean Gym")
    print(("PASS mirrored %d field layouts and tile changes without moving the story player"):format(total))
  end
  local function towerTeam(session,mode,floor,opponent)
    activate(session)
    Tower.setChallengeId(session,mode)
    Tower.record(session).floorsCleared = floor
    return Tower.battleFoe(session,Tower.floor(mode,floor),opponent)
  end
  local Party = require("src.core.game3.party")
  for _,s in ipairs({restored,regular}) do assert(Party.giveMon(s,25,35)) end
  local towerCount = 0
  for mode=0,Tower.NUM_CHALLENGE_TYPES-1 do
    for floor=0,Tower.MAX_FLOORS-1 do
      local row = assert(Tower.floor(mode,floor))
      local opponents = row.challengeType==Tower.CHALLENGE_TYPE.KNOCKOUT and #row.trainers or 1
      for op=0,opponents-1 do
        local before = towerTeam(regular,mode,floor,op)
        local after = towerTeam(restored,mode,floor,op)
        local repeatFoe = towerTeam(restored,mode,floor,op)
        assert(#before.party==#after.party and before.doubleBattle==after.doubleBattle and after.species==after.party[1].species)
        for slot, mon in ipairs(after.party) do
          assert(mon.level==35 and mon.species==repeatFoe.party[slot].species)
          assert(math.abs(bst(mon.species)-bst(before.party[slot].species))<=50)
          checkMoves(mon,slot,0,true)
        end
        verifyParty(0,before.party)
        verifyParty(0,after.party)
        towerCount = towerCount+1
      end
    end
  end
  activate(regular)
  Events.emit("save.loaded",{game=game,save=regular})
  assert(advice()==regularAdvice and not Trainers.foeFromId(414).party[1].kantoTrainerKit)
  print(("PASS reloaded trainer parties, field moves, rival starter branches, profile switching and %d Trainer Tower fights"):format(towerCount))

  -- Talk to Brock and inspect the opponents actually staged in the field battle.
  activate(restored)
  local gym = game.data.maps.FR_PEWTER_CITY_GYM
  local brock
  for _,npc in ipairs(gym.objects) do if npc.localId==1 then brock=npc end end
  assert(brock,"Brock missing")
  restored.map,restored.x,restored.y,restored.facing = "FR_PEWTER_CITY_GYM",brock.x,brock.y+1,"up"
  game:_enterField(restored,"continue")
  local function frames(n) for _=1,n do coroutine.yield() end end
  frames(45)
  local battle
  for i=1,720 do
    if i%12==1 then game:gamepadpressed(nil,"a") end
    if i%12==2 then game:gamepadreleased(nil,"a") end
    frames(1)
    for _,layer in ipairs(require("src.ui.game3.stack")._layers) do
      if layer.id=="kanto_field_battle" then battle=layer.mod end
    end
    if battle then break end
  end
  assert(battle and battle.trainerId==414,"Brock field battle did not start")
  assert(#battle.opponents==#baseline[414] and #battle.world.actors[2].moves>0)
  -- Level 35 versus Brock’s 12/14/14 gives a uniform +22.
  local expected=leaders.battleParty(414,Trainers.foeFromId(414).party,restored.party,"gym")
  for slot,mon in ipairs(battle.opponents) do
    assert(mon.species==expected[slot].species and mon.level==baseline[414][slot].level+22 and mon.kantoTrainerKit)
  end
  print("PASS talked to Brock and entered the randomized multi-member Gym battle")
  assert(love.filesystem.write("trainer_teams-verified.txt","ok"))
  love.event.quit(0)
end
