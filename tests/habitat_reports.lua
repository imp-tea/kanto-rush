-- LÖVE story driver for the Cerulean surveyor, Pokédex AREA and Oak's review.
return function(game)
  assert(love.filesystem.getIdentity():match("^kanto%-rush%-verify%-"))
  io.stdout:setvbuf("no")
  local Ctx = require("src.core.game3.scripting.ctx")
  local Events = require("src.mods.Runtime")
  local Runtime = require("src.core.game3.runtime")
  local Pokemon = require("src.core.game3.pokemon")
  local Dex = require("src.core.game3.dex")
  local Data = require("src.core.game3.pokedex_data")
  local Schema = require("src.core.game3.save_schema_firered")
  local Space = require("src.core.game3.scripting.space")
  local Text = require("src.core.game3.scripting.text_ir")
  local Flags = require("src.core.game3.scripting.flags")
  local Menu = require("src.core.game3.scripting.natives_listmenu").Menu
  local Pokedex = require("src.ui.game3.pokedex")
  local Chrome = require("src.ui.game3.pokedex_chrome")
  local Font = require("src.ui.game3.frlg_font")
  local bundle = Space.ensureBundle(nil)
  local function module(name)
    return assert(love.filesystem.load("mods/kanto_field/"..name..".lua"))()
  end
  local policy = module("encounters")
  policy.eachWildPool = module("wild_pools")
  local shuffle = module("wild_shuffle")

  local function activate(session)
    Runtime.session, game.session, Space.store = session, session, session
  end
  local function newSave(seed)
    local session = Schema.newGame({name="LEAF"})
    Events.emit("save.created", {game=game, save=session})
    if seed then session.modData.kantoWildShuffle = shuffle.roll(game, policy, seed) end
    return session
  end

  local forest = "FR_VIRIDIAN_FOREST"
  local function checkIndex(session)
    activate(session)
    local expected = {}
    local function mark(map, id)
      expected[id] = expected[id] or {}
      expected[id][map] = true
    end
    -- The Area list covers both windows, even for a species asleep now.
    local previous=session.modData.kantoTime
    for _,period in ipairs({"Day","Night"}) do
      session.modData.kantoTime=(period=="Day" and 6 or 18)*3600
      policy.eachWildPool(function(pool)
        Events.call("encounter.pick_slot", function() return pool.slots[1] end, pool)
        if pool.map == "FR_ROUTE_21_SOUTH" and pool.method == "land" then return end
        for i, slot in ipairs(pool.slots) do
          local when=policy.period[slot.species]
          assert((pool.weights[i]>0)==(not when or when==period),pool.map.." "..slot.species)
          if pool.weights[i] > 0 then mark(pool.map, slot.species) end
        end
      end)
    end
    session.modData.kantoTime=previous
    for map, residents in pairs(policy.stationary) do
      for id in pairs(residents) do mark(map, Pokemon.speciesFromNational(id)) end
    end
    mark("FR_POWER_PLANT", 137)
    for id = 1, 251 do
      local maps, entry = expected[id], Data.habitatProvider(id)
      assert((maps == nil) == (entry == nil), Pokemon.name(id))
      if maps then
        for _, location in ipairs(entry.locations) do
          assert(maps[location.map] and entry.maps[location.map], Pokemon.name(id).." "..location.map)
          if policy.period[id] then assert(location.name:find(" - "..policy.period[id],1,true)) end
          maps[location.map] = nil
        end
        assert(not next(maps), "Missing habitat for "..Pokemon.name(id))
      end
    end
  end

  local shop = "kanto_field:habitat_survey"
  local function command(name)
    local action = assert(game.data.commands[name])
    return type(action) == "table" and action.fn or action
  end
  local survey = command(shop)
  do
    local Bag = require("src.core.game3.bag")
    local items = require("src.core.game3.constants.firered.items").byName
    local session = newSave()
    activate(session)
    local ctx = {runner={ctx=Ctx.new(), store=session}}
    Flags.setFlag(session,nil,Flags.IDS.SYS_POKEDEX_GET,true)
    session.modData.kantoVisitedMaps = {FR_VERMILION_CITY=true, FR_ROUTE_6=true}
    local function offers()
      assert(not survey(ctx,"start"))
      assert(not survey(ctx,"list") and Menu.isOpen())
      local names = {}
      for _,name in ipairs(Menu.labels) do names[name]=true end
      Menu.cancel()
      return function(id) return names[Pokemon.name(id)] end
    end
    local has = offers()
    assert(has(69) and not has(183) and not has(223) and not has(120) and not has(54))
    session.modData.kantoVisitedMaps.FR_SAFARI_ZONE_EAST = true
    assert(offers()(54)) -- Swimmers can be caught from shore.
    session.modData.kantoVisitedMaps.FR_SAFARI_ZONE_EAST = nil
    assert(Bag.add(session.bag,items.ITEM_OLD_ROD,1))
    has = offers()
    assert(has(223) and not has(120) and not has(54))
    assert(Bag.add(session.bag,items.ITEM_GOOD_ROD,1))
    assert(offers()(120))
    assert(Bag.remove(session.bag,items.ITEM_GOOD_ROD,1))
    session.money = 500
    ctx.runner.ctx.surveyChoice = 120
    assert(survey(ctx,"buy")==shop.."-list" and session.money==500 and not Dex.isSeen(session.dex,120))
    assert(Bag.add(session.bag,items.ITEM_SUPER_ROD,1))
    has = offers()
    assert(has(120) and has(54) and not has(183))
    assert(require("src.core.game3.party").giveMon(session,7,30))
    Pokemon.replaceMove(session.party[1],4,57)
    assert(not offers()(183))
    Flags.setFlag(session,nil,Flags.IDS.FLAG_BADGE05_GET,true)
    assert(offers()(183))
    session.party = {}
    assert(not offers()(183))
    print("PASS survey reports follow each rod, alternate methods, Surf user and badge")
  end

  local function purchase(session, species)
    activate(session)
    local ctx = {runner={ctx=Ctx.new(), store=session}}
    assert(survey(ctx, "start") == shop.."-bye")
    Flags.setFlag(session, nil, Flags.IDS.SYS_POKEDEX_GET, true)
    assert(not survey(ctx, "start"))
    session.modData.kantoVisitedMaps = {}
    assert(survey(ctx, "list") == shop.."-bye")
    Events.emit("map.entered", {mapId=forest})
    local residents = {}
    for _, slot in ipairs(require("src.core.game3.encounters").rollSweetScent(forest,"land").wildPool.slots) do
      residents[Pokemon.name(slot.species)] = true
    end
    survey(ctx, "list")
    assert(Menu.isOpen())
    local choice
    for i, label in ipairs(Menu.labels) do
      if label ~= "Exit" then assert(residents[label]); residents[label] = nil end
      if label == Pokemon.name(species) then choice = i end
    end
    assert(not next(residents) and choice, "Wrong offers for the current forest")
    for i = 2, choice do Menu.move(1) end
    Menu.confirm()
    assert(survey(ctx, "selection") == shop.."-offer")
    session.money = 499
    assert(survey(ctx, "buy") == shop.."-bye" and session.money == 499 and not Dex.isSeen(session.dex,species))
    session.money = 1000
    assert(survey(ctx, "buy") == shop.."-again" and session.money == 500)
    local receipt = Text.toPlain(bundle.text[shop.."-reply"], {})
    assert(receipt:find("VIRIDIAN FOREST", 1, true) and receipt:find(Pokemon.name(species), 1, true))
    assert(Dex.isSeen(session.dex,species) and not Dex.isCaught(session.dex,species))
    assert(survey(ctx, "buy") == shop.."-list" and session.money == 500)
    survey(ctx, "list")
    for _, label in ipairs(Menu.labels) do assert(label ~= Pokemon.name(species)) end
    Menu.cancel()
    print("PASS Cerulean report", Pokemon.name(species), receipt)
  end

  local function press(key)
    Pokedex.handleInput({wasPressed=function(_, button) return button == key end})
  end
  local function viewArea(session, species)
    activate(session)
    Pokedex.show(session.dex, {session=session,mode="national"})
    local list = Data.getOrderList(Pokedex.currentOrder, session.dex)
    for i, id in ipairs(list) do if id == species then Pokedex.listCursor = i; break end end
    press("a")
    assert(Pokedex.selectedSpecies == species and Pokedex.screen == "data")
    press("a")
    assert(Pokedex.dataPage == 2)
    local maps, markers, words = {}, {}, {}
    local oldMap, oldMarker, oldFont = Chrome.drawMap, Chrome.drawAreaMarker, Font.draw
    local thisMap
    Chrome.drawMap = function(key, ...)
      thisMap, maps[key] = key, true
      return oldMap(key, ...)
    end
    Chrome.drawAreaMarker = function(shape, x, y)
      markers[thisMap.."/"..x.."/"..y] = true
      return oldMarker(shape, x, y)
    end
    Font.draw = function(line, ...)
      words[#words+1] = line
      return oldFont(line, ...)
    end
    Pokedex.draw()
    local pages = tonumber(table.concat(words," "):match("1/(%d+)")) or 1
    for page = 2, pages do press("right"); Pokedex.draw() end
    Chrome.drawMap, Chrome.drawAreaMarker, Font.draw = oldMap, oldMarker, oldFont
    Pokedex.close()
    return maps, markers, table.concat(words, " ")
  end

  -- Buy a night-only report and an all-day one from two different layouts.
  local normal, first, second = newSave(), newSave(1), newSave(2)
  for _, example in ipairs({{normal,165}, {first,163}, {second,69}}) do
    local session, id = unpack(example)
    checkIndex(session)
    purchase(session, id)
    local maps, markers, names = viewArea(session,id)
    assert(maps.kanto and next(markers) and names:find("VIRIDIAN FOREST",1,true))
    if id==165 then assert(names:find("Day",1,true)) end
    if id==163 then assert(names:find("Night",1,true)) end
    local restored = Schema.fromSaveTable(Schema.toSaveTable(session))
    activate(restored)
    assert(restored.money == 500 and Dex.isSeen(restored.dex,id) and Data.habitatProvider(id).maps[forest])
    -- Visiting an exclusively legendary site adds no stock to the surveyor.
    restored.modData.kantoVisitedMaps = {FR_NAVEL_ROCK_BASE=true,FR_NAVEL_ROCK_SUMMIT=true}
    local ctx = {runner={ctx=Ctx.new(),store=restored}}
    assert(not survey(ctx,"start") and survey(ctx,"list") == shop.."-bye")
  end
  for _, variant in ipairs({0,1,0}) do
    activate(first)
    Flags.setVar(first,nil,Flags.VAR_IDS.VAR_ALTERING_CAVE_WILD_SET,variant)
    checkIndex(first)
  end
  checkIndex(normal)
  assert(Data.habitatProvider(165).maps[forest] and not Data.habitatProvider(163).maps[forest])
  Dex.setSeen(normal.dex, 251)
  local maps, markers, names = viewArea(normal,251)
  assert(maps.three_island and markers["three_island/173/92"] and names:find("BERRY FOREST",1,true))
  Dex.setSeen(normal.dex, 249)
  local _, _, rock = viewArea(normal,249)
  assert(rock:find("NAVEL ROCK",1,true))
  Dex.setSeen(normal.dex, 138)
  local _, unknown, fossil = viewArea(normal,138)
  assert(not next(unknown) and fossil:upper():find("AREA UNKNOWN",1,true))
  print("PASS active save habitats and rendered Kanto, Sevii, Navel Rock and fossil AREA pages")

  local Roamer = require("src.core.game3.roamer")
  for _, session in ipairs({normal, first}) do
    activate(session)
    assert(Roamer.init(session,1))
    local beast = session.roamer
    Dex.setSeen(session.dex,beast.species)
    local originalMap = beast.map
    assert(Data.habitatProvider(beast.species).maps[originalMap])
    Roamer.moveToOtherSet(session)
    local entry = Data.habitatProvider(beast.species)
    assert(beast.map ~= originalMap and entry.maps[beast.map] and not entry.maps[originalMap])
    local regions, dots, places = viewArea(session,beast.species)
    assert(regions.kanto and next(dots) and places:find(entry.locations[1].name,1,true))
    beast.active = false
    assert(not Data.habitatProvider(beast.species))
  end
  print("PASS moving beast updates its rendered route on regular and shuffled saves")

  local story = require("src.core.game3.constants.firered.flags").byName
  local reviewed = "kanto_field:oak_reviewed_pokedex"
  for _, session in ipairs({normal, first}) do
    activate(session)
    assert(Dex.nationalEnabled(session))
    local ctx = {runner={ctx=Ctx.new(),store=session}}
    local function reviewedValue()
      command(reviewed)(ctx, 0x800d)
      return Flags.getVar(session, ctx.runner.ctx, 0x800d)
    end
    Flags.setFlag(session,nil,story.FLAG_SYS_GAME_CLEAR,true)
    assert(reviewedValue() == 0)
    for _, key in ipairs({"g3:08164d2c","g3:08164d60","g3:0816ea65","g3:0816ea8a","g3:08170ec5","g3:081a651a"}) do
      local guarded = false
      for _, row in ipairs(bundle.scripts[key]) do if row.op == reviewed then guarded = true end end
      assert(guarded, key)
    end
    for _, key in ipairs({"g3:081654d8","g3:081698d6","g3:0816f67f","g3:0816fc65",
                          "g3:0816fdd8","g3:081700b9","g3:081702e3"}) do
      local script, count = bundle.scripts[key], nil
      for i, row in ipairs(script) do
        if row.op == "specialvar" and row[2] == 212 then count = script[i-1].value end
      end
      assert(count == 1, key)
    end
    for id = 1, 30 do Dex.setCaught(session.dex,id); Dex.setCaught(session.dex,id+151) end
    Flags.setVar(session,ctx.runner.ctx,0x8004,1)
    local natives = require("src.core.game3.scripting.natives")
    natives.special(ctx.runner.ctx,212,{})
    assert(Flags.getVar(session,ctx.runner.ctx,0x8006) == 60)
    local card = require("src.ui.game3.trainer_card")
    local link = require("src.core.game3.link")
    assert(card.cardData(session).caughtMonsCount == 60 and link.cardCaught(session) == 60)
    natives.special(ctx.runner.ctx,367,{})
    assert(reviewedValue() == 1 and Dex.countCaught(session.dex,"national") == 60)
    for id = 1,250 do Dex.setCaught(session.dex,id) end
    assert(card.cardData(session).stars == 1 and link.cardStars(session) == 1)
    Dex.setCaught(session.dex,251)
    assert(card.cardData(session).stars == 2 and link.cardStars(session) == 2)
  end
  print("PASS early full Pokédex, mixed-region 60-catch qualification and post-League story flag")
  -- Speak to Oak at the lab after catching exactly 30 species in each region.
  local session = newSave()
  Flags.setFlag(session,nil,story.FLAG_SYS_GAME_CLEAR,true)
  Flags.setFlag(session,nil,story.FLAG_WORLD_MAP_ONE_ISLAND,true)
  Flags.setFlag(session,nil,story.FLAG_SYS_POKEDEX_GET,true)
  Flags.setVar(session,nil,0x4055,6)
  session.map,session.x,session.y,session.facing = "FR_OAKS_LAB",6,5,"up"
  assert(require("src.core.game3.party").giveMon(session,1,50))
  for id = 1,30 do Dex.setCaught(session.dex,id); Dex.setCaught(session.dex,id+151) end
  game:_enterField(session,"continue")
  local function frames(n) for i = 1,n do coroutine.yield() end end
  frames(40)
  assert(not Flags.getFlag(Space.store,nil,story.FLAG_SYS_NATIONAL_DEX))
  local function hallOfFame(expected)
    Flags.setVar(Space.store,nil,0x4050,3)
    assert(Space.startScript("g3:081a651a",0))
    frames(4)
    assert(Flags.getVar(Space.store,nil,0x4050) == expected, "Wrong Pallet return scene")
  end
  hallOfFame(2)
  assert(Space.startScript("g3:08169595",4,2))
  local Message = require("src.ui.game3.message")
  for i = 1,3600 do
    if not Space.vm:isRunning() then break end
    if Message.isOpen() then
      game:gamepadpressed(nil,"a")
      frames(1)
      game:gamepadreleased(nil,"a")
    end
    frames(2)
  end
  assert(Flags.getFlag(Space.store,nil,story.FLAG_SYS_NATIONAL_DEX), "Oak did not record the review")
  assert(Flags.getVar(Space.store,nil,0x4055) == 8 and not Space.vm:isRunning())
  assert(Dex.countCaught(session.dex,"national") == 60)
  hallOfFame(3)
  print("PASS played Oak's lab review to completion with 30 Kanto and 30 Johto catches")
  assert(love.filesystem.write("habitat_reports-verified.txt","ok"))
  love.event.quit(0)
end
