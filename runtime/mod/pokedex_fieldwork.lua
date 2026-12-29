local Runtime = require("src.core.game3.runtime")
local Objects = require("src.core.game3.objects")
local Space = require("src.core.game3.scripting.space")
local Flags = require("src.core.game3.scripting.flags")
local Text = require("src.core.game3.scripting.text_ir")
local Menu = require("src.core.game3.scripting.natives_listmenu")
local Dex = require("src.core.game3.dex")
local Data = require("src.core.game3.pokedex_data")
local Pokemon = require("src.core.game3.pokemon")
local Bag = require("src.core.game3.bag")
local Items = require("src.core.game3.constants.firered.items").byName
local Moves = require("src.core.game3.field_moves")
local gfx = require("src.core.game3.constants.firered.event_objects").byName

local mansion, center = "FR_POKEMON_MANSION_B1F", "FR_CERULEAN_CITY_POKEMON_CENTER_1F"
local mew, shop = "kanto_field:mansion_mew", "kanto_field:habitat_survey"
local price, pageSize = 500, 60
local function excluded(n)
  return not n or n >= 144 and n <= 146 or n == 150 or n == 151
    or n >= 243 and n <= 245 or n >= 249 and n <= 251 or n > 251
end

local function visits(session)
  local data = session.modData
  if data.kantoVisitedMaps then return data.kantoVisitedMaps end
  local maps = {}
  for map in pairs(data.kantoWildMisses or {}) do maps[map] = true end
  for _, scene in ipairs(session.questLog and session.questLog.scenes or {}) do
    if scene.map then maps[scene.map] = true end
  end
  for name, flag in pairs(Flags.IDS) do
    local map = name:match("^FLAG_WORLD_MAP_(.+)")
    if map and Flags.getFlag(session,nil,flag) then
      maps["FR_"..map] = true
      local route = map:match("^ROUTE(%d+)_POKEMON_CENTER_1F$")
      if route then maps["FR_ROUTE_"..route] = true end
    end
  end
  data.kantoVisitedMaps = maps
  return maps
end

local function addObject(game, bundle, map, id, x, y, graphics, script)
  local objects = bundle.events[map].objects
  for _, object in ipairs(objects) do
    if object.scriptKey == script then return object end
    assert(object.localId ~= id, "Occupied field object slot in "..map)
  end
  local object = {localId=id, index=id, x=x, y=y, elevation=3, graphicsId=graphics,
    graphics=graphics, movementType=8, movement="STAY", range="DOWN", flag=0,
    trainerType=0, scriptKey=script}
  objects[#objects+1] = object
  game.data.maps[map].objects = objects
  return object
end

return function(mod, policy, makeIndex)
  local bundle, index, away
  local function syncMew()
    local session = Runtime.getSession()
    local present = session and session.map == mansion and away ~= session
      and not Dex.isCaught(session.dex,151) and policy.hasMewDexEntries(session)
    local ids = policy.stationary[mansion][151]
    -- Only an eligible save gets an object. A saved facing/position for the
    -- former mansion template cannot bring it back before the 100th catch.
    for _, object in ipairs(Objects.runtimeByMap[mansion] or {}) do
      if object.scriptKey == mew then
        if present then
          ids[1] = object.localId
        else
          Objects.removeRuntimeObject(object.id,"kanto_field")
          ids[1] = nil
        end
        return present
      end
    end
    if present then
      local id = assert(Objects.addRuntimeObject(mansion,{
        x=8,y=10,elevation=3,graphicsId=gfx.OBJ_EVENT_GFX_MEW,
        movementType=8,scriptKey=mew,
      },"kanto_field"))
      for _, object in ipairs(Objects.runtimeByMap[mansion]) do
        if object.id == id then ids[1] = object.localId; break end
      end
    end
    return present
  end
  local function visit(map, session)
    if session and map then visits(session)[map] = true end
  end
  mod.events:on("map.entered", function(ev)
    away = nil
    visit(ev.mapId,Runtime.getSession())
    syncMew()
  end)
  mod.events:on("map.reloaded", function(ev) visit(ev.mapId,Runtime.getSession()); syncMew() end)
  mod.events:on("save.loaded", function(ev) away=nil; visit(ev.save.map,ev.save); syncMew() end)
  mod.events:on("pokemon.caught", syncMew)
  mod.events:on("pokemon.evolved", syncMew)
  mod.events:on("pokemon.received", syncMew)

  local function access(session)
    return {
      rod0 = Bag.has(session.bag, Items.ITEM_OLD_ROD),
      rod1 = Bag.has(session.bag, Items.ITEM_GOOD_ROD),
      rod2 = Bag.has(session.bag, Items.ITEM_SUPER_ROD),
      water = Moves.hasBadge(session, "SURF") and
        Moves.partyMoveUser(session.party, "SURF", {session=session}) ~= nil,
      land = true, rockSmash = true, stationary = true,
    }
  end
  local function eligible(session, species, entry, national, usable)
    local number = Pokemon.national(species)
    if excluded(number) or number > 151 and not national
      or Dex.isSeen(session.dex,species) or Dex.isCaught(session.dex,species) then return end
    local visited = visits(session)
    for _, location in ipairs(entry.locations) do
      if visited[location.map] then
        -- Safari swimmers from both water and rod pools can be caught from shore.
        if location.map:match("^FR_SAFARI_ZONE_") then return location end
        for method in pairs(entry.methods[location.map]) do
          if usable[method] then return location end
        end
      end
    end
  end
  local function knownNational(session)
    return Dex.nationalEnabled(session) or Data.isNationalUnlocked(session,session.dex)
  end
  local function say(key, line)
    bundle.text[key] = Text.fromAscii(line)
  end
  mod.events:on("game.ready", function(ev)
    bundle = Space.ensureBundle(nil)
    index = makeIndex(ev.game,policy)
    Data.habitatProvider = index
    addObject(ev.game,bundle,center,8,10,4,gfx.OBJ_EVENT_GFX_SCIENTIST,shop)
    local scripts = bundle.scripts
    scripts[mew] = {{op="lock"}, {op=mew,"check"}, {op="faceplayer"},
      {op="setwildbattle",species=151,level=50,item=0}, {op="special",id=312},
      {op="waitstate"}, {op=mew,"retire"}, {op="release"}, {op="end"}}
    scripts[mew.."-done"] = {{op="release"},{op="end"}}
    scripts[shop] = {{op="lock"}, {op="faceplayer"}, {op=shop,"start"},
      {op="loadword",dest=0,value=shop}, {op="callstd",std=4}, {op="goto",target=shop.."-list"}}
    scripts[shop.."-list"] = {{op="closemessage"}, {op=shop,"list"}, {op="waitstate"}, {op=shop,"selection"}}
    scripts[shop.."-offer"] = {{op="loadword",dest=0,value=shop.."-offer"}, {op="callstd",std=5},
      {op="compare_var_to_value",var=0x800D,value=0},{op="goto_if",cond=1,target=shop.."-list"},
      {op=shop,"buy"}}
    scripts[shop.."-again"] = {{op="loadword",dest=0,value=shop.."-reply"}, {op="callstd",std=4},
      {op="goto",target=shop.."-list"}}
    scripts[shop.."-bye"] = {{op="loadword",dest=0,value=shop.."-reply"}, {op="callstd",std=4},
      {op="release"},{op="end"}}
    scripts[shop.."-done"] = {{op="release"},{op="end"}}
    say(shop,"I survey wild POKéMON. For ¥500 each, I can add a habitat report to your POKéDEX.\\pI have reports on places you've visited. Which species are you looking for?")
  end)
  mod.commands:register(mew,function(ctx, action)
    if action == "retire" then away = Runtime.getSession() end
    if not syncMew() then return mew.."-done" end
  end)

  mod.commands:register(shop,function(ctx, action)
    local session, state = Runtime.getSession(), ctx.runner.ctx
    local function reply(line, again)
      say(shop.."-reply",line)
      return shop..(again and "-again" or "-bye")
    end
    if action == "start" then
      state.surveyPage = 1
      if not Flags.getFlag(ctx.runner.store,state,Flags.IDS.SYS_POKEDEX_GET) then
        return reply("Come see me when you have a POKéDEX. I can help you find wild POKéMON.")
      end
    elseif action == "list" then
      local offers, national, usable = {}, knownNational(session), access(session)
      for species, entry in pairs(index()) do
        if eligible(session,species,entry,national,usable) then offers[#offers+1] = species end
      end
      if #offers == 0 then return reply("No new reports! Visit more places or come back with a rod or SURF.") end
      table.sort(offers,function(a,b) return Pokemon.name(a) < Pokemon.name(b) end)
      local page = math.min(state.surveyPage,math.ceil(#offers/pageSize))
      local labels, choices = {}, {}
      local function row(label, choice)
        labels[#labels+1], choices[#choices+1] = label, choice
      end
      if page > 1 then row("Previous page","prev") end
      for i=(page-1)*pageSize+1,math.min(page*pageSize,#offers) do row(Pokemon.name(offers[i]),offers[i]) end
      if page*pageSize < #offers then row("Next page","next") end
      row("Exit","exit")
      state.surveyPage, state.surveyChoice = page, nil
      Menu.presentItems(state,shop,labels,{count=#labels,maxShowed=7,left=2,top=1},function(offset)
        state.surveyChoice = choices[offset+1]
      end)
    elseif action == "selection" then
      local choice = state.surveyChoice
      if choice == "prev" or choice == "next" then
        state.surveyPage = state.surveyPage + (choice == "next" and 1 or -1)
        return shop.."-list"
      end
      if type(choice) ~= "number" then return shop.."-done" end
      say(shop.."-offer",("Buy the %s report for ¥%d? You have ¥%d."):format(Pokemon.name(choice),price,session.money or 0))
      return shop.."-offer"
    elseif action == "buy" then
      local species = state.surveyChoice
      local entry = species and index(species)
      local location = entry and eligible(session,species,entry,knownNational(session),access(session))
      if not location then return shop.."-list" end
      if (session.money or 0) < price then return reply("You need ¥500 for a report. Come back anytime!") end
      Dex.setSeen(session.dex,species)
      session.money = session.money - price
      return reply(("%s lives in %s! Check AREA in your POKéDEX for its habitats."):format(Pokemon.name(species),location.name),true)
    end
  end)
end
