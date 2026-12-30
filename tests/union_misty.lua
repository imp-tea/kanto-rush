-- Real input on two disposable saves. Start with Brock and optional trainers
-- cleared so this run concentrates on the new encounters and story events.
local Flags=require("src.core.game3.scripting.flags")
local Space=require("src.core.game3.scripting.space")
local F=require("src.core.game3.constants.firered.flags").byName
local V=require("src.core.game3.constants.firered.vars").byName
local I=require("src.core.game3.constants.firered.items").byName
local Bag=require("src.core.game3.bag")
local Saves=require("src.core.SaveData")
local M={}
function M.prepare(session,seat)
  assert(Bag.add(session.bag,8,12))
  session.modData.kantoLastBattleItem=8
  if seat==2 then return end
  Flags.setBadge(Space.store,1,true)
  for _,id in ipairs({102,103,104,531,532,142,414,89,90,105,106,107,116,117,118,91,108,109,120,121,169,181,
      351,352,353,354,143,93,94,95,125,153,182,183,184,471}) do
    Flags.setTrainerDefeated(Space.store,nil,id,true)
  end
end

function M.verify(s,seat)
  local host=seat==1
  assert(s.party[3].metLocationName=="ROUTE 3" and Bag.get(s.bag,8)<12)
  assert(Flags.hasBadge(s,2)==host)
  for _,id in ipairs({170,334,110,123,92,122,144,356,355,150,234,415}) do
    assert(Flags.isTrainerDefeated(s,id)==host,id)
  end
  for _,key in ipairs({"SYS_B_DASH","GOT_FOSSIL_FROM_MT_MOON","GOT_HELIX_FOSSIL","GOT_FAME_CHECKER",
      "HELPED_BILL_IN_SEA_COTTAGE","GOT_SS_TICKET","GOT_TM28_FROM_ROCKET","DEFEATED_MISTY","GOT_TM03_FROM_MISTY"}) do
    assert(Flags.getFlag(s,nil,assert(F["FLAG_"..key]))==host,key)
  end
  for _,key in ipairs({"PEWTER_CITY","MT_MOON_B2F","CERULEAN_CITY_RIVAL","ROUTE24","CERULEAN_CITY_ROCKET"}) do
    local v=Flags.getVar(s,nil,assert(V["VAR_MAP_SCENE_"..key]))
    assert(v==(host and (key=="PEWTER_CITY" and 2 or 1) or 0),key)
  end
  for _,item in ipairs({"HELIX_FOSSIL","FAME_CHECKER","NUGGET","SS_TICKET","TM28","TM03"}) do
    assert(Bag.get(s.bag,assert(I["ITEM_"..item]))==(host and 1 or 0),item)
  end
  assert(Bag.get(s.bag,I.ITEM_DOME_FOSSIL)==0)
end

-- Find a path on the installed terrain. Every step still uses field input,
-- including the two-tile ledges on the way out of Mt. Moon.
local function route(a,x,y,ex,ey)
  local q,seen={{x=x,y=y}}
  seen={[y*256+x]=true}
  local i=1
  while i<=#q do
    local p=q[i];i=i+1
    if p.x==ex and p.y==ey then
      local moves={}
      while p.dir do table.insert(moves,1,p);p=p.prev end
      return moves
    end
    for _,step in ipairs({{0,-1,"up"},{-1,0,"left"},{1,0,"right"},{0,1,"down"}}) do
      local dx,dy,dir=unpack(step)
      local tx,ty=p.x+dx,p.y+dy
      if a.ledge(tx,ty,dir) then tx,ty=tx+dx,ty+dy end
      local key=ty*256+tx
      if not seen[key] and a.open(tx,ty) then
        seen[key]=true
        q[#q+1]={x=tx,y=ty,prev=p,dir=dir}
      end
    end
  end
end

function M.play(game,seat,t,session,d,fight,capture)
  local w,host=t.walk,seat==1
  local function walk(x,y)
    if not host then return end
    local a=w.me
    local path=assert(route(w.area,a.x,a.y,x,y),w.area.id.." no path to "..x..","..y)
    for _,p in ipairs(path) do
      assert(t.stage=="walking",w.area.id.." at "..a.x..","..a.y.." "..t.stage)
      local run=w.shoes and w.area.canRun
      -- Keep both inputs on the keyboard. Polling an attached controller
      -- can release a synthetic B press before the field takes its step.
      if run then game:keypressed("x") end
      game:keypressed(p.dir)
      d.wait(1)
      game:keyreleased(p.dir)
      if run then game:keyreleased("x") end
      local hop=math.abs(p.x-a.x)+math.abs(p.y-a.y)==2
      assert(a.frames==(hop and 32 or run and 8 or 16),
        ("%s at %d,%d going %s took %d frames"):format(w.area.id,a.x,a.y,p.dir,a.frames))
      d.wait(a.frames)
      assert(a.x==p.x and a.y==p.y,w.area.id.." stuck at "..a.x..","..a.y.." going "..p.dir)
    end
  end
  local function cross(x,y,dir,i)
    walk(x,y)
    if host then d.exit(dir,i) end
    d.area(i)
  end
  local function talk()
    if not host then return end
    game:keypressed("up");d.wait(2);game:keyreleased("up")
    d.tap()
  end
  local function resume()
    d.untilReady("back to field",function() assert(t.walk==w,t.message);return t.stage=="walking" end,function()
      if t.stage=="rewards" then d.tap("b") else d.wait(1) end
    end)
    w.grace=10000
    return Saves.decode(d.save())
  end
  local function scene(id,key)
    d.stage("scene")
    if id==2 then
      if host then d.tap("dpdown");assert(t.cursor==2) end
      capture("fossils.png")
    end
    d.both("event "..id)
    if host then d.tap() end
    resume()
    assert(w[key],key)
    d.both("shared "..key)
  end

  cross(22,0,"up",5)
  cross(5,52,"up",6)
  cross(7,2,"up",7)
  cross(5,10,"up",8)
  cross(7,2,"up",5)
  cross(9,0,"up",9)
  walk(45,22);walk(46,22)
  scene(1,"shoes")
  cross(47,22,"right",11)
  walk(36,13)
  if host then
    w.grace=0
    for i=1,160 do
      walk(36+i%2,13)
      if t.stage~="walking" then break end
    end
  end
  game.driverSpeed=1
  d.stage("battle")
  local m=t.match
  local s=m.state
  assert(not s.coopTrainer and #s.opponents==2 and s.game.session.map=="FR_ROUTE_3")
  d.untilReady("Route 3 countdown",function() return m.tick>365 end)
  d.untilReady("two catches",function() return t.stage~="battle" end,function()
    if m.result or s.ball or s.sides[seat].bag.free<2 then d.wait(1) else d.tap("x") end
  end)
  assert(m.result==m.peerResult and m.winner==1)
  local save=resume()
  assert(save.party[3].metLocationName=="ROUTE 3")
  d.both("Route 3 caught")
  game.driverSpeed=4
  cross(70,0,"up",12)
  cross(19,6,"up",13)
  cross(5,7,"up",14)
  -- Have the guest attract a pair on cave floor, then retreat together.
  if not host then
    w.grace=0
    local a=w.me
    assert(w.area.wild(a.x,a.y) and w.area.wild(a.x,a.y+1))
    for i=1,300 do
      local dir=i%2==1 and "down" or "up"
      game:keypressed(dir);d.wait(1);game:keyreleased(dir);d.wait(16)
      if w.grace>0 or t.stage~="walking" then break end
    end
  end
  game.driverSpeed=1
  d.stage("battle")
  local cave=t.match
  assert(not cave.state.coopTrainer and #cave.state.opponents==2 and cave.state.game.session.map=="FR_MT_MOON_B1F")
  d.untilReady("cave countdown",function() return cave.tick>365 end)
  if not host then game:keypressed("r") end
  d.untilReady("cave escape",function() return t.stage~="battle" end)
  if not host then game:keyreleased("r") end
  resume()
  assert(cave.reason=="forfeit" and cave.result==cave.peerResult and not cave.failed)
  d.both("Mt. Moon wild pair")
  game.driverSpeed=4
  cross(22,17,"down",15)
  walk(14,11)
  fight(170,3)
  walk(14,8);talk()
  scene(2,"fossil")
  assert(w.helix)
  cross(5,11,"up",14)
  cross(45,5,"up",12)
  cross(107,10,"right",16)
  walk(22,7);walk(22,6)
  fight(334,4)
  cross(21,0,"up",18)
  for i,row in ipairs({{110,4},{123,3},{92,2},{122,2},{144,1}}) do
    walk(9,34-3*i)
    fight(row[1],row[2])
  end
  walk(9,17)
  fight(356,2)
  cross(23,8,"right",19)
  cross(51,5,"up",20)
  walk(10,7);talk()
  scene(3,"helped")
  walk(7,6);talk()
  scene(4,"ticket")
  cross(7,8,"down",19)
  cross(0,8,"left",18)
  cross(9,39,"down",16)
  cross(30,12,"up",21)
  cross(4,2,"up",16)
  walk(33,7)
  fight(355,2)
  cross(31,7,"down",21)
  cross(3,6,"down",16)
  cross(31,22,"up",17)
  walk(15,4)
  fight(150,1)
  walk(1,6)
  fight(234,2)
  walk(8,10);talk()
  fight(415,3)
  M.verify(Saves.decode(d.save()),seat)
end
return M
