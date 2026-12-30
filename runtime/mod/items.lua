local Bag=require("src.core.game3.bag")
local Items=require("src.core.game3.items_data")
local ItemUse=require("src.core.game3.item_use")
local Catching=require("src.core.game3.battle.catching")
local Pokemon=require("src.core.game3.pokemon")
local Screens=require("src.ui.game3.screens")
local ID=require("src.core.game3.constants.firered.items").byName
local pockets={"POKE_BALLS","ITEMS","BERRY_POUCH","KEY_ITEMS"}
local escapeItems={[ID.ITEM_POKE_DOLL]=true,[ID.ITEM_FLUFFY_TAIL]=true}
local boostStats={[ID.ITEM_X_ATTACK]='attack',[ID.ITEM_X_DEFEND]='defense',[ID.ITEM_X_SPECIAL]='spAtk'}
local boostStatuses={[ID.ITEM_X_SPEED]='haste',[ID.ITEM_X_ACCURACY]='sure_shot',
  [ID.ITEM_GUARD_SPEC]='mist',[ID.ITEM_DIRE_HIT]='dire_hit'}
local staminaAmounts={[ID.ITEM_ETHER]=25,[ID.ITEM_LEPPA_BERRY]=25,[ID.ITEM_ELIXIR]=50,
  [ID.ITEM_MAX_ETHER]=100,[ID.ITEM_MAX_ELIXIR]=100}
local cureBits={{1,'confuse'},{2,'numb'},{2,'paralyze'},{4,'freeze'},{8,'burn'},{16,'poison'},{16,'toxic'},{32,'sleep'}}
local function hasBit(byte,mask)return math.floor((byte or 0)/mask)%2==1 end
local potionOrder={[ID.ITEM_POTION]=1,[ID.ITEM_SUPER_POTION]=2,[ID.ITEM_HYPER_POTION]=3,
  [ID.ITEM_MAX_POTION]=4,[ID.ITEM_FULL_RESTORE]=5}

local labItems={ID.ITEM_POTION,ID.ITEM_SUPER_POTION,ID.ITEM_ANTIDOTE,ID.ITEM_PARALYZE_HEAL,
  ID.ITEM_AWAKENING,ID.ITEM_BURN_HEAL,ID.ITEM_ICE_HEAL,ID.ITEM_FULL_HEAL,ID.ITEM_X_ATTACK,
  ID.ITEM_X_DEFEND,ID.ITEM_X_SPECIAL,ID.ITEM_X_SPEED,ID.ITEM_X_ACCURACY,ID.ITEM_GUARD_SPEC,ID.ITEM_DIRE_HIT}

local function sortPosition(id,info)
  if potionOrder[id] then return 1,potionOrder[id] end
  if Catching.isBall(id) then return 2,Catching.BALL_BONUS[id] or 10 end
  if info.pocket=='BERRY_POUCH' then return 6,id end
  if info.fieldUse=='heal' then return 3,1 end
  if info.fieldUse=='revive' then return 3,2 end
  if staminaAmounts[id] then return 3,3 end
  if info.fieldUse=='status' or ItemUse.isFlute(id) or id==ID.ITEM_POKE_FLUTE then return 4,id end
  if boostStats[id] or boostStatuses[id] then return 5,id end
  return 7,id
end

return function(Behaviors,Conditions)
local ItemsBar={cooldown=1.35,masterBall=ID.ITEM_MASTER_BALL}
function ItemsBar.isEscape(id)return escapeItems[id]==true end
local function eligible(id,s,info)
  info=info or Items.info(id)
  if not info or (tonumber(info.battleUsage) or 0)==0 then return false end
  if s.towerGhost=='hidden' then return ItemsBar.isEscape(id) end
  if Catching.isBall(id) then return not s.trainerId and not s.towerGhost end
  return not (s.trainerId and escapeItems[id])
end
ItemsBar.eligible=eligible
function ItemsBar.list(s)
  local list,seen={},{}
  for _,pocket in ipairs(pockets) do
    for _,row in ipairs(Bag.listPocket(s.game.session.bag,pocket)) do
      local id=Items.toNumericId(row.id)
      local info=id and Items.info(id)
      if info and row.qty>0 and not seen[id] and eligible(id,s,info) then
        local group,rank=sortPosition(id,info)
        list[#list+1]={id=id,group=group,rank=rank}
        seen[id]=true
      end
    end
  end
  table.sort(list,function(a,b)
    if a.group~=b.group then return a.group<b.group end
    if a.rank~=b.rank then return a.rank<b.rank end
    return a.id<b.id
  end)
  for i,row in ipairs(list) do list[i]=row.id end
  return list
end
function ItemsBar.select(s,delta)
  local list=s.lab and labItems or ItemsBar.list(s)
  local index=not s.lab and delta<0 and #list or 1
  for i,id in ipairs(list) do
    if id==s.item then index=(i-1+delta)%#list+1;break end
  end
  s.item=list[index]
end
function ItemsBar.remember(s,id)
  local session=s.game.session
  session.modData=session.modData or {}
  session.modData.kantoLastBattleItem=id
end
function ItemsBar.label(s)
  if s.lab then return Items.displayName(s.item).." (unlimited)" end
  local count=s.item and Bag.get(s.game.session.bag,s.item)
  if not count or count==0 then
    ItemsBar.select(s,0)
    count=s.item and Bag.get(s.game.session.bag,s.item)
  end
  if not s.item then return "Empty" end
  return Items.displayName(s.item).." x"..count
end

local function cured(a,keys)
  local changed=false
  for _,key in ipairs(keys) do
    if a.statuses[key] or (key=='sleep' and a.sleep>0) then changed=true end
  end
  if changed then Behaviors.cleanse(a,keys);Conditions.sync(a) end
  return changed
end
function ItemsBar.affectsFriendship(id)
  return boostStats[id] or boostStatuses[id] or ItemUse.BITTER_MEDICINE_FRIENDSHIP[id]
end
function ItemsBar.afterUse(s,id,mon)
  local session=s.game.session
  if boostStatuses[id] or boostStats[id] then
    Pokemon.itemFriendship(mon,Pokemon.STAT_BOOST_FRIENDSHIP_CHANGE,{mapSec=Pokemon.currentMapSec(session)})
  end
  if ItemUse.BITTER_MEDICINE_FRIENDSHIP[id] then
    Pokemon.itemFriendship(mon,ItemUse.BITTER_MEDICINE_FRIENDSHIP[id],{mapSec=Pokemon.currentMapSec(session)})
  end
end
local function complete(s,id,notice,message,mon)
  local session=s.game.session
  ItemsBar.afterUse(s,id,mon)
  if not s.lab and not ItemUse.isFlute(id) and id~=ID.ITEM_POKE_FLUTE then
    assert(Bag.remove(session.bag,id,1),'Battle item missing during use')
  end
  ItemsBar.remember(s,id)
  s.itemReady=s.world.time+ItemsBar.cooldown
  notice(s,message)
  ItemsBar.select(s,0)
end
local function revive(s,id,notice)
  local function valid(mon)return mon and not Pokemon.isEgg(mon) and mon.hp==0 end
  local function apply(index)
    local mon=s.partyRoster[index]
    if not valid(mon) or Bag.get(s.game.session.bag,id)<1 then return false end
    local result=ItemsBar.reviveMon(s,id,mon)
    if not result then return false end
    local slot=s.teamSlots[index]
    if not slot and s.world.library.bodies[tostring(Pokemon.national(mon.species))] then
      slot=#s.team+1;s.team[slot]=mon;s.teamSlots[index]=slot
    end
    local actor=slot and s.fighters[slot]
    if actor then
      actor.hp=mon.hp;actor.sleep=0;actor.nativeCondition=nil;actor.battler.status=nil
      Behaviors.cleanse(actor)
    end
    if slot and not s.selectedSlot then s.selectedSlot=slot end
    complete(s,id,notice,Pokemon.displayMonName(mon)..' was revived!',mon)
    return true
  end
  local choices={}
  for index,mon in ipairs(s.partyRoster) do if valid(mon) then choices[#choices+1]=index end end
  if #choices==0 then notice(s,'No fainted Pokemon.');return end
  if #choices==1 then apply(choices[1]);return end
  local menu=Screens.get('party',s.game.session)
  s.itemPartyOpen=true
  s.attack,s.pendingChannel,s.dodge=nil,nil,nil
  s.held,s.keys={},{}
  s.game.input:reset()
  menu.show(s.partyRoster,nil,{session=s.game.session,battle=true,mode='use',item=id,
    onClose=function()s.itemPartyOpen=nil;s.game.input:reset()end,
    onSelect=function(index)
      if not index or apply(index) then menu.close()
      else menu.showMessage("Choose a fainted Pokemon.",function()menu.mode='use' end) end
    end})
end
-- Read-only native payload description. Inventory, targeting and decision
-- timing belong to the caller; this never probes or mutates opposing actors.
function ItemsBar.describe(s,id,a)
  local info=Items.info(id)
  if not info or (tonumber(info.battleUsage) or 0)==0 or Catching.isBall(id) or escapeItems[id] or id==ID.ITEM_BERRY_POUCH then return end
  local d={id=id,name=Items.displayName(id),consume=not ItemUse.isFlute(id) and id~=ID.ITEM_POKE_FLUTE,
    potency=s.world.itemEffectScale and a and s.world.itemEffectScale(a) or 1,cures={}}
  if info.fieldUse=='revive' then d.kind='revive';d.fraction=id==ID.ITEM_REVIVE and .5 or 1
  elseif id==ID.ITEM_POKE_FLUTE then d.kind='flute';d.cures={'sleep'}
  elseif staminaAmounts[id] then d.kind='stamina';d.stamina=staminaAmounts[id]*d.potency
  elseif boostStats[id] then d.kind='stat';d.stat=boostStats[id];d.duration=10
  elseif boostStatuses[id] then d.kind='status';d.status=boostStatuses[id];d.duration=10
  else
    local effect=ItemUse.effect(id,s.game.session)
    if not effect then return end
    for _,pair in ipairs(cureBits)do if hasBit(effect[4],pair[1])then d.cures[#d.cures+1]=pair[2]end end
    if hasBit(effect[1],128)then d.cures[#d.cures+1]='q_attract' end
    if hasBit(effect[5],4)then
      local amount=effect[7] or 0;d.fullHeal=amount==255
      d.heal=(d.fullHeal and a and a.maxHP or amount)*d.potency
    end
    if not d.heal and #d.cures==0 then return end
    d.kind='medicine'
  end
  return d
end
function ItemsBar.applyActor(s,id,a)
  if not a or a.hp<=0 or a.withdrawn then return end
  local d=ItemsBar.describe(s,id,a);if not d or d.kind=='revive' then return end
  local label=a.id==1 and s.playerName or s.world.library.bodies[tostring(a.species)].name
  local result={id=id,consume=d.consume,kind=d.kind}
  if d.kind=='flute' then
    for _,actor in ipairs(s.world.actors)do
      if cured(actor,{'sleep'})then result.message='The Poke Flute woke the sleeping Pokemon!' end
    end
  elseif d.kind=='stamina' then
    local gain=math.min(a.maxStamina-a.stamina,d.stamina)
    if gain>0 then a.stamina=a.stamina+gain;result.stamina=gain;result.message=label..' recovered stamina.' end
  elseif d.kind=='stat' then
    local stats=s.world.mistyStats;local source='item:'..d.stat
    if stats.stage(a,d.stat)<6 then
      local prev=(a.mistyStatContributions or {})[source]
      local stages=math.min(6,1+(prev and prev.stages[d.stat] or 0))
      stats.set(a,source,10,{stages={[d.stat]=stages},label=d.name})
      result.message='Used '..d.name..'!'
    end
  elseif d.kind=='status' then
    if not a.statuses[d.status]then
      a.statuses[d.status]={fromBag=true,remaining=10,duration=10,multiplier=d.status=='haste' and 1.5 or 1}
      result.guard=d.status=='mist';result.message='Used '..d.name..'!'
    end
  else
    result.cured=cured(a,d.cures)
    local healed=d.heal and Behaviors.heal(a,d.heal) or 0
    if healed>0 then
      a.potionHeal=healed;a.battler.mon.hp=a.hp;result.healed=healed
      if d.potency>1 and s.world.passiveUsed then s.world.passiveUsed(a)end
      result.message=label..' recovered '..healed..' HP.'
    elseif result.cured then result.message=label..' recovered from status conditions.' end
  end
  return result.message and result or nil
end
function ItemsBar.reviveMon(s,id,mon,actor)
  local d=ItemsBar.describe(s,id)
  if not d or d.kind~='revive' or not mon or Pokemon.isEgg(mon) or mon.hp~=0 then return end
  if not ItemUse.revive(mon,d.fraction==1)then return end
  mon.statusNum=0
  if actor then
    actor.hp=mon.hp;actor.sleep=0;actor.nativeCondition=nil;actor.battler.status=nil
    Behaviors.cleanse(actor)
  end
  return {id=id,consume=d.consume,kind='revive',message=Pokemon.displayMonName(mon)..' was revived!'}
end
function ItemsBar.use(s,throwBall,notice)
  if s.world.time<(s.itemReady or 0) then return end
  local id=s.item
  if not id or not eligible(id,s) or not s.lab and Bag.get(s.game.session.bag,id)<1 then
    ItemsBar.select(s,0);notice(s,"No usable item selected.");return
  end
  if Catching.isBall(id) then throwBall(s,id);return end
  if id==ID.ITEM_BERRY_POUCH then
    for _,row in ipairs(Bag.listPocket(s.game.session.bag,'BERRY_POUCH')) do
      local berry=Items.toNumericId(row.id)
      if berry and eligible(berry,s) then s.item=berry;return end
    end
    notice(s,'No battle berries in the pouch.');return
  end
  if Items.info(id).fieldUse=='revive' then revive(s,id,notice);return end
  local a=s.world.actors[1]
  local message
  if escapeItems[id]then
    s.outcome,s.resultText='run','Got away safely!';message=s.resultText
  else
    local result=ItemsBar.applyActor(s,id,a)
    message=result and result.message
    if result and result.guard then s.guardSpecUntil=s.world.time+10 end
  end
  if not message then notice(s,"It won't have any effect.");return end
  complete(s,id,notice,message,s.mon)
end
return ItemsBar
end
