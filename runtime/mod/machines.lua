local Pokemon=require("src.core.game3.pokemon")
local Items=require("src.core.game3.items_data")
local MoveIds=require("src.core.game3.constants.firered.moves")
local Moves=MoveIds.byName
local Bag=require("src.core.game3.bag")
local TextIR=require("src.core.game3.scripting.text_ir")

return function(mod,lib,loadout,nativeMove,usingKeys,rewards,installItemText,summaries,installDetails)
  local bySpecies={}
  local exampleMoves={}
  local tutorKeys={}
  local tutorFlags={}
  for dex,rows in pairs(lib.fieldMoves)do
    local moves={};bySpecies[dex]=moves
    tutorKeys[dex]={}
    for _,row in ipairs(rows)do
      if lib.moves[row.key] and not lib.moves[row.key].rescueTechnique then
        local id=nativeMove(lib.moves[row.key])
        moves[id]=row.key
        if not exampleMoves[id] or row.key<exampleMoves[id] then exampleMoves[id]=row.key end
        if row.tutor then
          tutorKeys[dex][id]=row.key
          tutorFlags[id]="FLAG_TUTOR_"..MoveIds.byId.MOVE_[id]:sub(6)
        end
      end
    end
  end
  installDetails(exampleMoves)
  installItemText(mod,lib,loadout,exampleMoves,summaries)
  local function tutorKnowledge(session,mon,moveId)
    if not session then return nil end
    local key=(tutorKeys[tostring(Pokemon.national(mon.species))] or {})[moveId]
    if not key then return nil end
    for _,known in ipairs(loadout.available(session,mon)) do
      if known==key then return true,key end
    end
    return false,key
  end
  mod.hooks:wrap("party.tutor_known",function(nextHook,session,mon,moveId)
    local known=tutorKnowledge(session,mon,moveId)
    if known==nil then return nextHook(session,mon,moveId) end
    return known
  end)
  mod.hooks:wrap("party.tutor_unlock",function(nextHook,session,mon,moveId)
    local known,key=tutorKnowledge(session,mon,moveId)
    if not key then return nextHook(session,mon,moveId) end
    if known then return "known" end
    return loadout.learnMachine(session,mon,key)
  end)
  -- Start legacy Cut users at their saved level, before a Day Care withdrawal
  -- or EXP award can change it. Include boxed Pokémon and field-only HMs.
  mod.events:on("save.loaded",function(ev)
    local session=ev.save
    if session.modData.kantoDojo then return end
    local histories=session.modData.kantoLearnedMoves or {}
    require("src.core.game3.save_schema_firered").eachHeldMon(session,function(mon)
      if not mon.personality or Pokemon.isEgg(mon) then return end
      local h=histories[loadout.identity(mon)]
      if h and h.cutLevel then return end
      if h and h.known.MOVE_CUT or Pokemon.knowsMove(mon,Moves.MOVE_CUT) then
        loadout.remember(session,mon)
      end
    end)
  end)
  -- Old tutors wrote a single-use story flag and one native move slot. Recover
  -- only moves still present on an individual at the time this save is upgraded.
  mod.events:on("save.created",function(ev) ev.save.modData.kantoFieldTutorsMigrated=true end)
  mod.events:on("save.loaded",function(ev)
    local session=ev.save
    if session.modData.kantoFieldTutorsMigrated or session.modData.kantoDojo then return end
    local Flags=require("src.core.game3.scripting.flags")
    local redeemed={}
    for id,flag in pairs(tutorFlags) do redeemed[id]=Flags.getFlag(session,nil,flag) end
    require("src.core.game3.save_schema_firered").eachHeldMon(session,function(mon)
      local moves=tutorKeys[tostring(Pokemon.national(mon.species))]
      if not moves or not mon.personality or Pokemon.isEgg(mon) then return end
      for slot=1,4 do
        local id=Pokemon.moveIdAt(mon,slot)
        if redeemed[id] and moves[id] then
          local history=loadout.remember(session,mon)
          history.known[moves[id]:match(":(MOVE_.+)$")]=true
        end
      end
    end)
    session.modData.kantoFieldTutorsMigrated=true
  end)
  mod.hooks:wrap("party.field_moves",function(nextHook,session,mon,native)
    local list=nextHook(session,mon,native)
    local extra={}
    for name in pairs(loadout.taughtMachines(session,mon) or {}) do
      local id=Moves[name]
      if Pokemon.isHmMove(id) and not Pokemon.knowsMove(mon,id) then extra[#extra+1]=id end
    end
    if #extra==0 then return list end
    table.sort(extra)
    local out={unpack(list)}
    for _,id in ipairs(extra) do out[#out+1]=id end
    return out
  end)
  local function applies(session,id,mon)
    if not session or not Items.isTm(id) then return false end
    if not Items.isHm(id) then return true end
    -- Keep native field teaching available for HMs outside the combat pack.
    return mon and (bySpecies[tostring(Pokemon.national(mon.species))] or {})[Pokemon.moveFromTmItem(id)]
  end
  local function box(text)
    return TextIR.toTextBox(TextIR.fromAscii(text),{maxWidth=208})
  end
  local function check(session,mon,id)
    local moveId=Pokemon.moveFromTmItem(id)
    local name=moveId and Pokemon.moveName(moveId) or "That move"
    if not mon then return "none",box("Choose a Pokemon first."),moveId,name end
    if not moveId then return "invalid",box("That TM can't be used."),moveId,name end
    local dex=tostring(Pokemon.national(mon.species))
    local key=(bySpecies[dex] or {})[moveId]
    if Pokemon.isEgg(mon) or not Pokemon.canLearnTmItem(mon.species,id)then
      return "incompatible",box(Pokemon.displayMonName(mon).." can't learn "..name.."."),moveId,name
    end
    if not key then
      return "unsupported",box(name.." isn't supported for this Pokemon in field battles yet."),moveId,name
    end
    local known=false
    if Items.isHm(id) then
      local taught=loadout.taughtMachines(session,mon)
      known=Pokemon.knowsMove(mon,moveId) or taught and taught[key:match("(MOVE_.+)$")]
    else
      for _,available in ipairs(loadout.available(session,mon))do
        if available==key then known=true;break end
      end
    end
    if known then
      return "knows",box(Pokemon.displayMonName(mon).." already knows "..name.."!"),moveId,name,key
    end
    return "ok",nil,moveId,name,key
  end
  mod.hooks:wrap("item.tm_check",function(nextHook,session,mon,id)
    if not applies(session,id,mon)then return nextHook(session,mon,id)end
    return check(session,mon,id)
  end)
  mod.hooks:wrap("item.tm_use",function(nextHook,session,bag,id,slot)
    local mon=session and session.party and session.party[slot]
    if not applies(session,id,mon)then return nextHook(session,bag,id,slot)end
    local status,text,moveId,name,key=check(session,mon,id)
    if status~="ok"then return {ok=false,kind=status,text=text}end
    if not bag or Bag.get(bag,id)<1 then
      return {ok=false,kind="missing",text=box("You don't have that TM.")}
    end
    -- An older save may already have taught the native move. Import its
    -- knowledge without charging a second TM; field knowledge is authoritative.
    local nativeKnown=Pokemon.knowsMove(mon,moveId)
    if not loadout.learnMachine(session,mon,key)then
      return {ok=false,kind="unsupported",text=box("That move can't be learned right now.")}
    end
    if not nativeKnown then
      if not Items.isHm(id) then Bag.remove(bag,id,1) end
      Pokemon.adjustFriendship(mon,Pokemon.FRIENDSHIP_EVENT_LEARN_TMHM,
        {mapSec=Pokemon.currentMapSec(session)})
      require("src.core.game3.quest_log_recorder").event(session,Items.isHm(id) and "MonLearnedMoveFromHM" or "MonLearnedMoveFromTM",
        {Pokemon.displayMonName(mon),name})
    end
    -- Native combat/field systems may still consult these slots. Fill a spare
    -- one, but never ask to forget or overwrite a move to unlock a field move.
    if not nativeKnown and Pokemon.moveSlotCount(mon)<4 then Pokemon.teachMove(mon,moveId)end
    return {ok=true,kind="tm",text=box(Pokemon.displayMonName(mon).." learned "..name.."!"),
      afterMessage=function(done)
        rewards.prompt(session,session.party,slot,key,function()
          if session.modData.kantoMoveTutorialSeen or session.modData.kantoDojo then return done()end
          local PartyMenu=require("src.ui.game3.party_menu")
          PartyMenu.showMessage(box("Open SUMMARY, then KNOWN MOVES to assign battle moves."),function()
            PartyMenu.showMessage(box(usingKeys() and "In the field, press M to open your lead Pokemon's moves." or
              "In the field, press the left bumper to open your lead Pokemon's moves."),function()
              session.modData.kantoMoveTutorialSeen=true
              done()
            end)
          end)
        end)
      end}
  end)
end
