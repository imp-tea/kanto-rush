-- A battle owns a separate inventory per seat. Both peers (including their
-- prediction worlds) reconstruct it from the same validated party packet.
local Bar=...
local Bag=require("src.core.game3.bag")
local Items=require("src.core.game3.items_data")
local Catching=require("src.core.game3.battle.catching")
local Dex=require("src.core.game3.dex")
local Pokemon=require("src.core.game3.pokemon")
local Storage=require("src.core.game3.storage")
local ID=require("src.core.game3.constants.firered.items").byName
local Supplies={}

local function context(trainer,wild)
  return {trainerId=trainer,towerGhost=wild and wild.uncatchable}
end
function Supplies.pack(session,walk)
  local s=context(walk.trainer,walk.wild)
  s.game={session=session}
  local free=6-#session.party+Storage.TOTAL_BOXES_COUNT*Storage.IN_BOX_COUNT-Storage.countTotalMons(session.storage)
  local data={math.min(2,free),0,0,0}
  for i,dex in ipairs(walk.wild and walk.wild.species or {}) do
    if dex>0 and Dex.isCaught(session.dex,Pokemon.speciesFromNational(dex)) then data[i+1]=1 end
  end
  for _,id in ipairs(Bar.list(s)) do
    if id~=ID.ITEM_SAFARI_BALL then
      data[#data+1]=id
      data[#data+1]=math.min(999,Bag.get(session.bag,id))
      if id==session.modData.kantoLastBattleItem then data[4]=id end
    end
  end
  return data
end

function Supplies.read(data,rules)
  assert(type(data)=="table" and #data>=4 and #data%2==0)
  for k,v in pairs(data) do
    assert(type(k)=="number" and k>=1 and k<=#data and k%1==0)
    assert(type(v)=="number" and v%1==0 and v>=0 and v<=999)
  end
  assert(data[1]<=2 and data[2]<=1 and data[3]<=1)
  local bag={free=data[1],kit={},count={},used={},dex=Dex.new(),index=1,effects={}}
  local s=context(rules.encounter,rules.wild)
  for k=5,#data,2 do
    local id,n=data[k],data[k+1]
    assert(id>0 and n>0 and not bag.count[id] and id~=ID.ITEM_SAFARI_BALL and Bar.eligible(id,s))
    bag.kit[#bag.kit+1]=id
    bag.count[id]=n
    if id==data[4] then bag.index=#bag.kit end
  end
  assert(data[4]==0 or bag.count[data[4]])
  for i,dex in ipairs(rules.wild and rules.wild.species or {}) do
    if data[i+1]==1 and dex>0 then Dex.setCaught(bag.dex,Pokemon.speciesFromNational(dex)) end
  end
  return bag
end

local function message(s,side,text)
  side.notice,side.untilAge=text,s.age+1.6
end
local function spend(s,side,id,consume)
  local bag=side.bag
  if consume then
    bag.count[id]=bag.count[id]-1
    bag.used[id]=(bag.used[id] or 0)+1
    if bag.count[id]==0 then
      table.remove(side.kit,side.index)
      side.index=1
    end
  end
  side.itemReady=s.world.time+Bar.cooldown
  bag.last=id
end

local function prompt(s,i,kind,choices)
  if #s.throws>0 then return end
  s.pausedBy,s.pauseMode=i,"item"
  s.itemPrompt={kind=kind,choices=choices,index=1}
end

local function use(s,api,i,choice)
  local side,a=s.sides[i],s.world.actors[i]
  if a.hp<=0 or a.withdrawn or s.world.time<side.itemReady then return end
  local id=side.kit[side.index]
  if not id then return message(s,side,"No usable item selected.") end
  if Catching.isBall(id) then
    if id==Bar.masterBall and not choice then
      return prompt(s,i,"master",{false,true})
    end
    if api.coop.attempt(s,api,i) then spend(s,side,id,true) end
    return
  end
  if id==ID.ITEM_BERRY_POUCH then
    for index,berry in ipairs(side.kit) do
      if Items.pocketOf(berry)=="BERRY_POUCH" then side.index=index;return end
    end
    return message(s,side,"No battle berries in the pouch.")
  end
  if Bar.isEscape(id) then
    if #s.throws==0 then spend(s,side,id,true);return true end
    return
  end
  local result
  if Items.info(id).fieldUse=="revive" then
    if not choice then
      local fainted={}
      for slot,mon in ipairs(side.team) do
        if mon.hp==0 then fainted[#fainted+1]=slot end
      end
      if #fainted==0 then return message(s,side,"No fainted Pokemon.") end
      if #fainted>1 then return prompt(s,i,"revive",fainted) end
      choice=fainted[1]
    end
    result=Bar.reviveMon(s,id,side.team[choice])
    if result and not side.selected then side.selected=choice end
  else
    result=Bar.applyActor(s,id,a)
  end
  if not result then return message(s,side,"It won't have any effect.") end
  if result.guard then side.guardUntil=s.world.time+10 end
  if Bar.affectsFriendship(id) then
    local effects=side.bag.effects
    effects[#effects+1]={id,choice or side.slot}
  end
  spend(s,side,id,result.consume)
  message(s,side,result.message)
end

-- Keep decisions on the existing input timeline. A target or confirmation
-- pause freezes both simulations and never calls native menus during replay.
function Supplies.choose(s,api,commands)
  local p,i=s.itemPrompt,s.pausedBy
  local c=commands[i]
  local delta=c.item==1 and -1 or c.item==2 and 1 or c.cycle
  if c.pause or c.nextTarget then
    s.pausedBy,s.pauseMode,s.itemPrompt=nil,nil,nil
  elseif c.dodge or c.item==3 then
    s.pausedBy,s.pauseMode,s.itemPrompt=nil,nil,nil
    local choice=p.choices[p.index]
    if choice then use(s,api,i,choice) end
  elseif delta~=0 then
    p.index=(p.index-1+delta)%#p.choices+1
  end
end

function Supplies.actions(s,api,commands)
  -- Resolve simultaneous throws in seeded order. A prompt takes exclusive
  -- input, so don't open a second one over an in-flight throw.
  for _,i in ipairs({s.throwPriority,3-s.throwPriority}) do
    if commands[i].item==3 then
      if use(s,api,i) then return true end
      if s.itemPrompt then return end
    end
  end
end
return Supplies
