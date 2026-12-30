-- The only bridge from a confirmed co-op result to the local story slot.
-- Persist an intent first. Continue can replay it against the original party
-- until one save replaces both the intent and the original party together.
local Bag=require("src.core.game3.bag")
local Catching=require("src.core.game3.battle.catching")
local Dex=require("src.core.game3.dex")
local Items=require("src.core.game3.items_data")
local Message=require("src.ui.game3.message")
local Party=require("src.core.game3.party")
local Pokemon=require("src.core.game3.pokemon")
local Prize=require("src.core.game3.battle.prize")
local Stack=require("src.ui.game3.stack")
local TextIR=require("src.core.game3.scripting.text_ir")
local layer="kanto_coop_rewards"

return function(api)
  local R={}
  function R.record(match,id,session)
    assert(match.result and match.result==match.peerResult and not match.failed and match.state.coop)
    local s,i=match.state,match.seat
    local side=s.sides[i]
    -- Use disjoint parts of the agreed result for independent personal rolls.
    -- Freeze sharing too, since options can change before Continue.
    local seed=tonumber(match.result:sub(7*i-6,7*i),16)+1
    local r={id=id,proof=match.result,win=match.winner==1,coins=s.world.coinsCollected[i],
      map=s.game.session.map,trainer=s.coopTrainer,host=i==1,seen={},seed=seed,partyShare=session.options.kantoExpShare==true,team={},expenses={},foes={}}
    for slot=1,s.deployed do r.seen[slot]=s.opponents[slot].species end
    for _,mon in ipairs(side.team) do r.team[#r.team+1]=api.loadout.identity(mon) end
    r.health,r.reviveSlot=api.health.changes(side,s.world.actors[i],r.win)
    r.lastItem,r.itemEffects=side.bag.last,side.bag.effects
    for item,n in pairs(side.bag.used) do r.expenses[#r.expenses+1]={item,n} end
    table.sort(r.expenses,function(a,b) return a[1]<b[1] end)
    for _,entry in ipairs(s.cleared) do
      local mon=s.opponents[entry.slot]
      local row={species=mon.species,level=mon.level,participants=entry.participants[i]}
      if entry.owner==i then
        row.ball,row.hp,row.status=entry.ball,entry.hp,entry.status
        row.personality,row.ivs,row.isShiny=mon.personality,mon.ivs,mon.isShiny
        if mon.fieldMaxHp then
          row.hp=math.ceil(row.hp*mon.fieldMaxHp/mon.maxHp)
          row.level=mon.metLevel
        end
      end
      r.foes[#r.foes+1]=row
    end
    return r
  end

  local function deliver(session,row,map)
    -- Construct an ordinary, fully populated Gen III record. Never store
    -- battle hooks, transient moves, or the Union Room as the met location.
    local route={map=map or "FR_ROUTE_1",party={},version=session.version,name=session.name,
      gender=session.gender,trainerId=session.trainerId,secretId=session.secretId}
    local ok,_,mon=Party.giveMon(route,row.species,row.level,"",{fixedPersonality=row.personality})
    assert(ok)
    mon.ivs,mon.hp,mon.status,mon.item,mon.isShiny=row.ivs,row.hp,row.status,0,row.isShiny
    Pokemon.applyStats(mon)
    route.party,route.dex,route.storage=session.party,session.dex,session.storage
    local result=Catching.storeCaught(route,{mon=mon,species=mon.species},row.ball)
    assert(result.success,"Lost a reserved capture slot")
    session.storage,session.dex=route.storage,route.dex
    api.loadout.remember(session,result.mon)
    return result.location
  end

  local function participated(mask,slot)
    return math.floor(mask/2^(slot-1))%2==1
  end
  local function apply(game,r,view)
    local session=game.session
    local s={game=game,coop=true,trainerId=r.trainer,partyShare=r.partyShare,team={},teamSlots={},slot=1,
      keepLoadouts={},fighters={},fieldViewOptions=view}
    local pages={}
    local function say(text) pages[#pages+1]={text=text} end
    if r.scene then
      assert(r.host)
      api.trainers.story.apply(game,r.scene,r.choice,say)
      return nil,pages
    end
    if not r.journey and r.map and r.host and not r.trainer then
      api.trainers.habitats.record(api.trainers.policy,session,r.map,r.seen)
    end
    for index,mon in ipairs(session.party) do
      local slot=#s.team+1
      if r.team[slot] and api.loadout.identity(mon)==r.team[slot] then
        s.team[slot],s.teamSlots[index]=mon,slot
      end
    end
    assert(#s.team==#r.team,"Party changed during a co-op reward")
    -- Do this before awarding EXP so fainted teammates and level-up HP
    -- follow the same rules as solo. Older pending saves omit health.
    if r.health then api.health.apply(s.team,r.health) end
    s.mon=s.team[1]
    api.flow.attach(s)
    if r.lastItem then api.items.remember(s,r.lastItem) end
    for _,effect in ipairs(r.itemEffects or {}) do
      api.items.afterUse(s,effect[1],s.team[effect[2]])
    end
    for _,expense in ipairs(r.expenses) do
      assert(Bag.remove(session.bag,expense[1],expense[2]))
      say("Used "..expense[2].." x "..Items.displayName(expense[1])..".")
    end
    -- Earlier Route 1 journals predate the list of deployed opponents.
    for _,species in ipairs(r.seen or {16,19}) do Dex.registerEncounter(session.dex,species,session) end
    local bonus,amulet=0,false
    for _,row in ipairs(r.foes) do
      s.foe,s.participants=row,{}
      for slot,mon in ipairs(s.team) do
        if participated(row.participants,slot) then
          s.participants[slot]=true
          if (mon.item or mon.heldItem)==api.amulet then amulet=true end
        end
      end
      for _,page in ipairs(api.award(s,api.library,api.loadout)) do pages[#pages+1]=page end
      bonus=bonus+row.level*10
    end
    if r.win then
      -- Resolve this after EXP and Level Sync, on the original party.
      -- Fainted members stay ineligible for EXP, and 1 HP stays exactly 1.
      if r.reviveSlot then
        local lead=s.team[r.reviveSlot]
        lead.hp,lead.status,lead.sleep,lead.statusNum=1,nil,0,0
        say(Pokemon.displayMonName(lead).." got back up with 1 HP!")
      end
      if r.trainer then
        if not r.tower then say(api.trainers.after(r.trainer,r.host)) end
        local base=r.tower and 0 or Prize.calc(r.trainer,{double=r.pair})
        bonus=math.floor(base*(r.host and 1 or .75))*(amulet and 2 or 1)
        if r.host then
          -- The story bridge pays the host's base prize on completion.
          if r.journey then bonus=bonus-base else api.trainers.victory(game,r.trainer,say) end
        end
      end
      local money=Prize.apply(session,bonus+r.coins*(amulet and 2 or 1))
      if money>0 then say("You earned $"..money.."!") end
      -- Each seat has its own reproducible drop roll, including on Continue.
      local seed=r.seed
      local function roll()
        seed=seed*48271%2147483647
        return math.floor(seed*65536/2147483647)
      end
      if not r.trainer and roll()%4==0 and Bag.add(session.bag,api.potion,1) then say("Wild battle bonus! You found a Potion.") end
      for _,pick in ipairs(Prize.pickup(s.team,roll)) do
        say(Pokemon.displayMonName(s.team[pick.slot]).." picked up "..Items.displayName(pick.item).."!")
      end
    end
    -- New catches never share EXP from the battle that awarded them.
    for _,row in ipairs(r.foes) do
      if row.ball then
        local location=deliver(session,row,r.map)
        say(Pokemon.name(row.species)..(location=="party" and " joined your party!" or " was sent to your PC!"))
      end
    end
    return s,pages
  end

  function R.start(game,r,view,done)
    local session=game.session
    local md=session.modData
    if not r.scene and not r.lastItem and #r.foes==0 and #r.expenses==0 and not (r.health and r.health[1]) then return done() end
    if md.kantoCoopReceipt==r.id then return done() end
    assert(not R.active and (not md.kantoCoopPending or md.kantoCoopPending==r))
    R.active=session
    local ui={fieldViewOptions=view}
    function ui.update() Message.tick() end
    function ui.handleInput(input)
      if input:wasPressed("a") or input:wasPressed("b") then Message.advance() end
    end
    Stack.push(layer,ui,{isMenu=true,hideBelow=false})
    game.input:reset()
    local function say(text,nextPage)
      local box=TextIR.toTextBox(TextIR.fromAscii(text),{maxWidth=208})
      Message.show(box,{session=session,speed=0,done=nextPage})
    end
    local function persist(nextStep)
      R.writing=true
      local ok,written=pcall(game.saveGame,game)
      R.writing=nil
      if ok and written==true then return nextStep() end
      -- Keep exactly this state. A failed write must not reroll a catch,
      -- subtract a second ball or pay out an award twice.
      say("Save failed. Press A to retry. Keep the game open.",function() persist(nextStep) end)
    end
    local function finish()
      md.kantoCoopReceipt,md.kantoCoopPending=r.id,nil
      persist(function()
        R.active=nil
        Stack.pop(layer)
        game.input:reset()
        done()
      end)
    end
    local function award()
      local s,pages=apply(game,r,view)
      local index=0
      local function advance()
        index=index+1
        local page=pages[index]
        if not page then
          if not s then return finish() end
          return s.rewardFlow.afterRewards(finish,true)
        end
        say(page.text,function()
          if page.learnedMove then s.rewardFlow.assign(page,advance) else advance() end
        end)
      end
      advance()
    end
    if md.kantoCoopPending then return award() end
    md.kantoCoopPending=r
    persist(award)
  end
  return R
end
