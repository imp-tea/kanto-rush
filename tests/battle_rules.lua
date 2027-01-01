-- ROM-backed regression for the southern Route 6 trainer and combat rules.
return function(game)
  assert(love.filesystem.getIdentity():match("^kanto%-rush%-verify%-"))
  io.stdout:setvbuf("no")
  love.math.setRandomSeed(146)
  local function module(name,...)
    return assert(love.filesystem.load("mods/kanto_field/"..name..".lua"))(...)
  end
  do
    -- The rival's Fire starter may resize its flame canvas between an
    -- input prediction and a late correction. The canvas is display state.
    local shadow={world={library={},rules={},metronomePool={},mistyStats={},oContactMoves={}},
      ground={passable={}},hud={},surfaces={rng=love.math.newRandomGenerator(3)},vfx={},ticks=0,
      flameFields={{frame=love.graphics.newCanvas(8,8)}}}
    function shadow.tick() shadow.ticks=shadow.ticks+1 end
    local m={seat=1,window=4,state={ticks=2}}
    local rollback=module("union_rollback")(m,shadow,{decode=function()return {}end},function(s)return s.ticks end)
    rollback.predict(180,181,{[181]={}},{})
    local field=shadow.flameFields[1]
    field.frame:release()
    field.frame=love.graphics.newCanvas(16,16)
    assert(rollback.confirm(181,"807f7f7f0000",{}))
    assert(rollback.count==1 and field.frame:getWidth()==16)
    rollback.predict(181,182,{[182]={}},{})
    field.frame:release()
    shadow.flameFields=nil
    m.state.ticks=4
    assert(rollback.confirm(182,"7f7f7f7f0000",{}))
    assert(rollback.count==2 and not shadow.flameFields)
    print("PASS late Union inputs preserve resized and retired flame canvases")
  end
  local S,ground,damage=module("kernel").sim,module("ground"),module("damage")
  local Pokemon=require("src.core.game3.pokemon")
  local State=require("src.core.game3.battle.state")
  local pace=damage.walkSpeed
  local function individual(id,level,iv,ev,personality)
    return State.makeBattler({species=Pokemon.speciesFromNational(id),level=level,
      personality=personality or 25,ivs={spe=iv or 15},evs={spe=ev or 0}},"player").mon
  end
  local stamina=module("stamina")
  do
    local conditions=module("conditions")
    local health=module("union_health",conditions)
    local side={slot=1,team={{hp=15,maxHp=30},{hp=1,maxHp=30},{hp=0,maxHp=30},{hp=30,maxHp=30}}}
    local actor={hp=15,sleep=0,statuses={confuse={}}}
    health.start(side)
    assert(#health.changes(side,actor)==0)
    actor.statuses.poison={}
    health.withdraw(side,actor)
    side.slot=2
    actor.hp,actor.statuses=0,{}
    side.team[3].hp=15
    local real={{hp=51,maxHp=101},{hp=3,maxHp=101},{hp=0,maxHp=101},{hp=99,maxHp=101}}
    local delta=health.changes(side,actor)
    assert(#delta==3)
    health.apply(real,delta)
    assert(real[1].hp==51 and real[1].status=="PSN" and real[2].hp==0)
    assert(real[3].hp==51 and real[4].hp==99)
    for key,code in pairs({burn="BRN",toxic="TOX",numb="PAR",paralyze="PAR",freeze="FRZ",sleep="SLP"}) do
      actor.statuses,actor.sleep={[key]={}},key=="sleep" and 1.2 or 0
      local _,status,sleep=health.read(side,actor,2)
      assert(status==code and (code~="SLP" or sleep==2))
    end
    side.slot=1
    health.start(side)
    actor.hp,actor.statuses,actor.sleep=1,{},0
    health.apply(real,health.changes(side,actor))
    assert(real[1].hp==3 and not real[1].status and real[1].sleep==0)
    print("PASS co-op major conditions, cure, bench, KO, Revive and unchanged Level Sync rounding")

    -- The opening lead may be neither the first party slot nor the last
    -- fighter. A living reserve or a non-winning result prevents recovery.
    side={slot=2,team={{hp=0,maxHp=30},{hp=15,maxHp=30},{hp=30,maxHp=30}}}
    health.start(side)
    actor.hp=0
    local _,revive=health.changes(side,actor,true)
    assert(not revive)
    health.withdraw(side,actor)
    side.slot=3
    local changes,lead=health.changes(side,actor,true)
    assert(lead==2 and #changes==2 and changes[1].hp==0 and changes[2].hp==0)
    assert(not select(2,health.changes(side,actor,false)))
    actor.hp=1
    assert(not select(2,health.changes(side,actor,true)))
    print("PASS only a full wipe on a shared win recovers the opening lead")
  end
  do
    local wild=module("union_wild")
    local items=module("items")(module("kernel").behaviors,module("conditions"))
    local supplies=module("union_items",items)
    local api={coop=wild,kernel={behaviors={random=function() return .9999 end}},
      conditions=module("conditions"),items=items}
    local function fight(id)
      local a,b=individual(16,3),individual(19,4)
      local s={age=1,ground={posts={{x=16,y=42},{x=16,y=102}}},world={time=1,actors={}},opponents={a,b},
        throws={},cleared={},throwPriority=2,sides={},playerName="Lead",game={session={}}}
      for i=1,4 do
        s.world.actors[i]={id=i,hp=10,maxHP=30,selectedTarget=3,sleep=0,statuses={},battler={mon={}}}
        s.sides[i]={kit={id},index=1,itemReady=0,participants=1,
          bag={count={[id]=2},used={},free=1,dex={},effects={}}}
      end
      return s
    end
    local both={{item=3},{item=3}}
    local function capture(s,edge)
      if edge then supplies.actions(s,api,both) end
      return wild.capture(s)
    end
    local s=fight(4)
    assert(capture(s,true) and s.ball.owner==2 and #s.throws==1)
    assert(not s.ball.caught and s.sides[2].bag.used[4]==1 and not s.sides[1].bag.used[4])
    s.age=6
    assert(capture(s,false) and not s.ball and #s.cleared==0)
    assert(s.world.actors[3].hp==10 and s.sides[2].bag.free==1)
    s.sides[1].bag.free=0
    assert(not capture(s,true) and not s.sides[1].bag.used[4]) -- other seat on cooldown
    s=fight(8)
    s.world.actors[2].selectedTarget=4
    assert(capture(s,true) and #s.throws==2)
    for i=1,2 do
      assert(capture(s,false))
      s.age=s.age+4
      local busy,winner=capture(s,false)
      assert(busy and winner==(i==2 and 1 or nil))
    end
    assert(s.cleared[1].owner==2 and s.cleared[2].owner==1)
    assert(s.sides[1].bag.free==0 and s.sides[2].bag.free==0)
    s=fight(8)
    s.unique=true
    s.uncatchable=true
    assert(not capture(s,true))
    assert(not next(s.sides[1].bag.used) and not next(s.sides[2].bag.used))
    s.uncatchable=false
    assert(capture(s,true) and s.ball.owner==1 and #s.throws==1)
    assert(not next(s.sides[2].bag.used))
    print("PASS host-only unique throws and uncatchable story opponent")
    print("PASS contested throw, failed capture, full storage and simultaneous catches")

    local ID=require("src.core.game3.constants.firered.items").byName
    local potion,revive,master=ID.ITEM_POTION,ID.ITEM_REVIVE,ID.ITEM_MASTER_BALL
    local trainer={encounter={}}
    local bag=supplies.read({1,0,0,revive,potion,2,revive,1},trainer)
    assert(bag.index==2 and bag.count[potion]==2)
    for _,bad in ipairs({{potion,0},{potion,-1},{potion,1,potion,2},{potion,1.5},{master,1},
        {ID.ITEM_POKE_DOLL,1},{ID.ITEM_SAFARI_BALL,1},{0,1}}) do
      assert(not pcall(supplies.read,{1,0,0,0,unpack(bad)},trainer))
    end
    local first={{item=3},{item=0}}
    s=fight(potion)
    local host,guest=s.sides[1],s.sides[2]
    supplies.actions(s,api,first)
    assert(s.world.actors[1].hp==30 and s.world.actors[2].hp==10)
    assert(host.bag.count[potion]==1 and guest.bag.count[potion]==2)
    s.world.actors[1].hp=9
    supplies.actions(s,api,first)
    assert(s.world.actors[1].hp==9)
    s.world.time=5
    s.world.actors[1].hp=30
    supplies.actions(s,api,first)
    assert(host.bag.used[potion]==1 and host.itemReady<5)
    s.world.actors[1].hp=10
    supplies.actions(s,api,first)
    assert(#host.kit==0 and host.bag.used[potion]==2)
    s=fight(ID.ITEM_ETHER)
    local lead=s.world.actors[1]
    lead.stamina,lead.maxStamina=5,100
    supplies.actions(s,api,first)
    assert(lead.stamina==30 and s.sides[1].bag.used[ID.ITEM_ETHER]==1)
    s=fight(ID.ITEM_BLUE_FLUTE)
    s.world.actors[1].sleep,s.world.actors[2].sleep=3,3
    supplies.actions(s,api,first)
    assert(s.world.actors[1].sleep==0 and s.world.actors[2].sleep==3)
    assert(not next(s.sides[1].bag.used) and s.sides[1].itemReady>s.world.time)
    s=fight(ID.ITEM_GUARD_SPEC)
    s.sides[1].slot=1
    supplies.actions(s,api,first)
    assert(s.sides[1].guardUntil==11 and not s.sides[2].guardUntil)
    assert(s.sides[1].bag.effects[1][2]==1 and #s.sides[2].bag.effects==0)
    s=fight(revive)
    local team={individual(16,6),individual(19,4),individual(11,5)}
    team[2].hp,team[3].hp=0,0
    s.sides[2].team=team
    local second={{item=0},{item=3}}
    supplies.actions(s,api,second)
    assert(s.pausedBy==2 and s.itemPrompt.kind=="revive")
    supplies.choose(s,api,{{dodge=true},{cycle=0}})
    assert(s.pausedBy==2 and team[2].hp==0)
    supplies.choose(s,api,{{},{item=2}})
    supplies.choose(s,api,{{},{dodge=true}})
    assert(not s.pausedBy and team[2].hp==0 and team[3].hp==math.floor(team[3].maxHp/2))
    assert(s.sides[2].bag.used[revive]==1 and not s.sides[1].bag.used[revive])
    s=fight(master)
    supplies.actions(s,api,second)
    assert(s.itemPrompt.kind=="master" and s.pausedBy==2)
    supplies.choose(s,api,{{},{dodge=true}})
    assert(not s.itemPrompt and not next(s.sides[2].bag.used))
    supplies.actions(s,api,second)
    supplies.choose(s,api,{{},{item=2}})
    supplies.choose(s,api,{{},{dodge=true}})
    assert(not s.pausedBy and s.throws[1].caught and s.sides[2].bag.used[master]==1)
    s=fight(ID.ITEM_POKE_DOLL)
    assert(supplies.actions(s,api,first) and s.sides[1].bag.used[ID.ITEM_POKE_DOLL]==1)
    print("PASS personal co-op items, cooldown, Revive selection, Master Ball confirmation and escape")

    -- Cale can lose both leads on the same step. Both locks were cleared
    -- with the old actors, but each trainer is still targeting their slot.
    local replacements={kernel={sim={new=function()return {actors={{},{}}}end,move=function()end}},
      leave=function()end,bind=function(_,a) a.hp=10;a.cooldowns={test=1};return "Reserve" end,wild={new=function()return {}end}}
    for _,target in ipairs({3,4}) do
      s=fight(4)
      s.coopTrainer,s.opponentSeed,s.deployed=110,25,2
      s.opponents[3],s.opponents[4]=individual(11,10),individual(14,10)
      local actors=s.world.actors
      actors[2].selectedTarget=target
      actors[3].hp,actors[4].hp,s.world.winner=0,0,1
      assert(not wild.resolve(s,{false,false,true,true},replacements))
      assert(s.deployed==4 and #s.cleared==2 and not s.world.winner)
      assert(#s.reinforcements==2 and s.reinforcements[1]==actors[3] and s.reinforcements[2]==actors[4])
      assert(s.sides[3].name=="Reserve" and s.sides[4].name=="Reserve")
      assert(actors[3].cooldowns.test==1 and actors[4].cooldowns.test==1)
      assert(actors[1].lockTarget==3 and actors[2].lockTarget==target)
      assert(actors[3].hp==10 and actors[4].hp==10)
    end
    print("PASS Cale double knockout announces both reserves and restores split and shared target locks")
  end
  for id=1,251 do
    local mon=individual(id,1)
    local base,rate=stamina.stats(mon)
    assert(base>=90 and base<=115 and rate>=13 and rate<=15)
    local trained=individual(id,100,31,252,10)
    trained.metLevel=0
    local cap,regen=stamina.stats(trained)
    assert(cap==base+99 and rate==regen)
    trained.metLevel=100
    assert(stamina.stats(trained)==base+74)
    local low,high=mon.speed,individual(id,100).speed
    local minimum=pace(mon)
    mon.speed=low-1
    assert(pace(mon)==minimum)
    local previous,gain=minimum,math.huge
    for q=low+1,high do
      mon.speed=q
      local nextPace=pace(mon)
      assert(nextPace>previous and nextPace-previous<gain)
      previous,gain=nextPace,nextPace-previous
    end
    mon.speed=high+1
    assert(pace(mon)==previous and math.abs(previous-2*minimum)<1e-8)
  end
  do
    local mon=individual(25,51)
    local actor={id=2,statuses={}}
    stamina.bind({},actor,mon)
    -- Pikachu starts at 91. Round the 50 wild levels once (37.5 -> 38).
    assert(actor.stamina==129 and actor.maxStamina==129 and actor.staminaRegen==14.4)
    mon.metLevel=51
    assert(stamina.stats(mon)==actor.maxStamina)
    mon.level=100
    stamina.bind({unionSeat=1},actor,mon)
    assert(actor.maxStamina==178)
    stamina.bind({trainerId=1},actor,mon)
    assert(actor.maxStamina==190)
    mon.level=50
    assert(stamina.stats(mon)==128) -- equalized below the catch level
    stamina.bind({dojo=true},actor,mon)
    assert(actor.maxStamina==140 and stamina.spend(actor,50))
    stamina.recover(actor,1)
    assert(actor.stamina==90)
    stamina.recover(actor,1)
    assert(math.abs(actor.stamina-104.4)<1e-6)
    stamina.recover(actor,1,true)
    assert(math.abs(actor.stamina-112.4)<1e-6)
    actor.statuses.numb={}
    stamina.recover(actor,1)
    assert(math.abs(actor.stamina-119.6)<1e-6)
    stamina.recover(actor,10)
    assert(actor.stamina==140)
    mon.level,mon.metLevel=1,0
    actor.id=1
    stamina.bind({},actor,mon)
    assert(actor.stamina==91)
    assert(stamina.spend(actor,10,true))
    stamina.recover(actor,2)
    assert(actor.stamina==91)
    mon.species=Pokemon.speciesFromNational(26)
    stamina.refresh(actor,mon)
    assert(actor.stamina==98 and actor.staminaRegen==14.6)
    print("PASS species stamina, hatchlings, wild rounding, training, evolution and recovery")
  end
  -- Neutral examples from the 5x preview. The live stat, including training
  -- and nature, determines progress within the same species.
  local function speed(id,level) return pace(individual(id,level))/16 end
  assert(math.abs(speed(79,1)-1.5)<1e-8 and math.abs(speed(79,100)-3)<1e-8)
  assert(math.abs(speed(4,25)-3.394014085)<1e-8)
  assert(speed(78,7)<3 and speed(78,8)>3 and math.abs(speed(78,25)-3.799580386)<1e-8)
  assert(pace(individual(4,25,0,0,2))<pace(individual(4,25)))
  assert(pace(individual(4,25,31,252,10))>pace(individual(4,25)))
  for _,level in ipairs({1,10,25,50,100}) do
    print(("Lv. %d tiles/s  Slowpoke %.2f  Wartortle %.2f  Charmander %.2f  Pikachu %.2f  Rapidash %.2f  Electrode %.2f"):format(
      level,speed(79,level),speed(8,level),speed(4,level),speed(25,level),speed(78,level),speed(101,level)))
  end

  local Schema=require("src.core.game3.save_schema_firered")
  do
    local groups=module("wild_groups")()
    for _,case in ipairs({{1,10,1},{10,10,1},{15,15,1.5},
      {20,20+5/9,2+7/9},{25,25+20/9,2.5+28/9},{30,35,10},{100,35,10}}) do
      local two,three=groups.chances(case[1],10)
      assert(math.abs(two*100-case[2])<1e-6 and math.abs(three*100-case[3])<1e-6)
    end
    print("PASS wild group base odds, nonlinear level scaling and caps")
  end
  local function frames(n) for _=1,n do coroutine.yield() end end
  local Stack=require("src.ui.game3.stack")
  local function routeSixBattle()
    local session=Schema.newGame({name="LEAF",gender=1})
    require("src.mods.Runtime").emit("save.created",{game=game,save=session})
    assert(require("src.core.game3.party").giveMon(session,8,26))
    session.map,session.x,session.y,session.facing="FR_ROUTE_6",12,33,"right"
    game:_enterField(session,"continue")
    game.driverSpeed=6;frames(45)
    local s
    for i=1,720 do
      if i%12==1 then game:gamepadpressed(nil,"a") end
      if i%12==2 then game:gamepadreleased(nil,"a") end
      frames(1)
      if Stack.top() and Stack.top().id=="kanto_field_battle" then s=Stack.top().mod;break end
    end
    assert(s and s.trainerId==146 and s.opponents[2].species==20)
    -- Jeff's two level 16 Pokémon close half the gap to level 26.
    assert(s.opponents[1].level==21 and s.opponents[2].level==21)
    assert(s.opponents[1].species==22 and s.world.actors[2].species==22)
    for _,key in ipairs(s.world.actors[2].moves) do assert(key:match("^022:")) end
    return session,s
  end
  local session,s=routeSixBattle()
  local w,stage=s.world,s.ground
  local a,b=w.actors[1],w.actors[2]
  assert(a.maxStamina==stamina.stats(s.mon) and a.maxStamina>100)
  assert(b.maxStamina==stamina.stats(s.foe,1))
  do
    local items=module("items")(module("kernel").behaviors,module("conditions"))
    local ether=require("src.core.game3.constants.firered.items").byName.ITEM_ETHER
    a.stamina=a.maxStamina-7
    assert(items.applyActor(s,ether,a).stamina==7 and a.stamina==a.maxStamina)
    assert(not items.applyActor(s,ether,a))
  end
  do
    local camera=module("cinematic")
    local player={x=100,y=120,hp=1,lockTarget=2}
    local foe={x=130,y=120,hp=1,species=b.species}
    local actors={player,foe}
    local scene={world={actors=actors,library=w.library},ground={ox=0,oy=0},
      walkSpeed=60,clock=module("battle_clock").new()}
    local function zoom() return camera.zoom(scene,360,226,4) end
    camera.follow(scene,0,true)
    local close=zoom()
    assert(close==1.375 and scene.focusX==115)
    scene.framing,scene.focusX,scene.focusY=nil,nil,nil
    scene.age=0
    camera.startWild(scene)
    local function advanceIntro(dt)
      scene.age=scene.age+dt
      camera.updateWild(scene,dt)
    end
    assert(zoom()==1)
    advanceIntro(.475)
    assert(scene.wildIntro.phase=="focus" and zoom()==(1+close)/2)
    advanceIntro(.475)
    assert(zoom()==close and scene.wildIntro.phase=="focus")
    advanceIntro(.21)
    assert(zoom()==close and scene.wildIntro.phase=="return")
    advanceIntro(.4)
    assert(zoom()==close,"The return pan should hold the opening zoom")
    advanceIntro(.4)
    assert(not scene.wildIntro and zoom()==close and scene.focusX==115)
    camera.follow(scene,1/120)
    assert(zoom()==close and scene.focusX==115,"No second zoom after the return pan")
    foe.x=300
    camera.follow(scene,1/120)
    assert(zoom()>1,"A sudden separation should ease out")
    camera.follow(scene,0,true)
    assert(zoom()>=.9 and zoom()<1 and scene.focusX==200)
    local left=camera.camera(scene,160,100,ground)
    assert(left<=player.x-24,"A distant lock must leave space for the player")
    foe.x=130
    actors[3]={x=115,y=12,hp=1}
    camera.follow(scene,0,true)
    assert(zoom()<1 and scene.focusX==115)
    actors[3].withdrawn=true
    camera.follow(scene,0,true)
    assert(zoom()==close)
    player.lockTarget=nil
    camera.follow(scene,0,true)
    assert(zoom()==1 and scene.focusX==player.x)
    player.lockTarget=2
    camera.follow(scene,0,true)
    foe.hp=0
    scene.hitLag,scene.hitFeedback=.30,{flash=.24}
    camera.start(scene,nil,{})
    local contact=zoom()
    assert(contact>close and scene.hitLag==0 and scene.clock.rate==.4)
    assert(select(3,module("impact").screen(scene))==.24)
    camera.update(scene,.14)
    local peak=zoom()
    local x,y=camera.camera(scene,360/peak,226/peak,ground)
    assert(peak==2 and peak>contact and x<player.x and x+360/peak>foe.x and camera.hudOpacity(scene.cut)==0)
    scene.focusY=foe.y+22
    local _,top=camera.camera(scene,360/peak,226/peak,ground)
    assert(top<foe.y-68,"A vertical finish needs headroom for the impact")
    scene.focusY=player.y-9
    camera.update(scene,.11)
    local nx,ny=camera.camera(scene,360/peak,226/peak,ground)
    assert(zoom()==peak and nx==x and ny==y and scene.clock.rate==1)
    camera.update(scene,.8)
    assert(zoom()==1 and scene.cut.phase=="faintText" and camera.hudOpacity(scene.cut)==1)
    scene.cut=nil
    camera.finishShot(scene)
    camera.update(scene,.25)
    camera.update(scene,.5)
    camera.finishShot(scene)
    assert(not scene.cut and zoom()==1 and scene.clock.rate==1)
    -- In a group the real lock is restored by the reward sequence. The
    -- close-up must ease directly to it, including across the first live tick.
    local function checkReturn(from)
      local duration=scene.cut.inbound or .8
      assert(scene.cut.phase=="toPlayer" and zoom()==from)
      camera.update(scene,duration/2)
      assert(math.abs(zoom()-(from+close)/2)<1e-6)
      camera.update(scene,duration/2-.00001)
      local left,top=camera.camera(scene,360/zoom(),226/zoom(),ground)
      camera.update(scene,.001)
      assert(not scene.cut and zoom()==close)
      camera.follow(scene,1/120)
      local x,y=camera.camera(scene,360/zoom(),226/zoom(),ground)
      assert(zoom()==close and math.abs(x-left)<.001 and math.abs(y-top)<.001)
    end
    actors[3]={id=3,x=70,y=120,hp=1,species=b.species}
    local resumed=0
    camera.start(scene,nil,{{text="EXP"}})
    scene.cut.actor=foe
    scene.cut.resume=function()
      resumed=resumed+1
      foe.withdrawn=true
      player.lockTarget=3
    end
    camera.update(scene,.25)
    camera.update(scene,.8)
    assert(scene.cut.phase=="faintText" and zoom()==peak)
    camera.advance(scene)
    assert(scene.cut.phase=="rewards" and zoom()==peak)
    camera.advance(scene)
    camera.update(scene,.61)
    checkReturn(peak)
    assert(resumed==1 and scene.focusX==85 and player.lockTarget==3)
    actors[3]=nil
    scene.trainerId=1
    for _,distance in ipairs({40,440}) do
      local trainer={x=player.x+distance,y=120}
      scene.ground.rival=trainer
      foe.hp=0
      camera.start(scene,"Replacement",{{text="EXP"}})
      camera.update(scene,.25)
      assert(zoom()==peak)
      local duration=scene.cut.outbound
      assert((duration>.78)==(distance>100))
      camera.update(scene,duration/2)
      assert(zoom()==(peak+1)/2)
      local transfer=module("transfer")
      camera.update(scene,duration/2,nil,transfer)
      assert(zoom()==1 and scene.transfer.mode=="recall")
      transfer.update(scene,1)
      camera.advance(scene)
      assert(scene.cut.phase=="rewards" and zoom()==1)
      camera.advance(scene)
      assert(scene.cut.phase=="announce" and zoom()==1)
      camera.advance(scene,function()
        foe.hp,player.lockTarget=1,2
        transfer.start(scene,foe,trainer,"send")
      end)
      assert(scene.cut.phase=="reveal" and zoom()==1)
      transfer.update(scene,1)
      camera.update(scene,.41)
      assert((scene.cut.inbound>.8)==(distance>100))
      checkReturn(1)
    end
    scene.ground.rival=nil
    scene.staticCamera=true
    scene.framing,scene.finishPlayed=nil,nil
    foe.hp=1
    camera.follow(scene,0,true)
    assert(not scene.framing and zoom()==1 and scene.focusY==player.y)
    foe.hp=0
    camera.finishShot(scene)
    assert(not scene.cut and scene.clock.rate==1)
    camera.start(scene,nil,{})
    assert(zoom()==1 and scene.clock.rate==1 and camera.hudOpacity(scene.cut)==1)
    camera.update(scene,.25)
    assert(scene.cut.phase=="toOpponent" and zoom()==1)
    scene.cut,scene.playerName,scene.world.winner=nil,"Lead",2
    assert(camera.message(scene)=="Lead fainted!")
    print("PASS combat camera spacing, intro, groups, lock release, knockout shots and static mode")
  end
  assert(s.walkSpeed==pace(a.battler.mon) and b.walkSpeed==pace(b.battler.mon))
  -- Exercise the installed records with the native font. A long description
  -- can scroll, but a preview or tip must fit without hiding its last line.
  do
    local ui=module("summary_ui")
    local font=require("src.ui.game3.frlg_font")
    local native=module("native_move")
    local loadout=module("loadout")(w.library,native)
    local details=module("move_details",ui,loadout,native,module("kernel").behaviors,module("balance"))
    local briefs=module("move_summaries")
    local seen={}
    local function fits(text,width)
      assert(font.measure(text,{small=true})<=width,text)
    end
    for key,recipe in pairs(w.library.moves) do
      local id=key:match(":MOVE_(.+)$")
      assert(recipe.field_description and recipe.field_description~="",key)
      if not seen[id] then
        seen[id]=true
        assert(#ui.wrap(assert(briefs[id],key),105)<=3,key)
        assert(font.measure(recipe.name)<=75,key)
        local rows=details.rows(recipe,session.party[1])
        for _,row in ipairs(rows) do
          if row.label then fits(row.label,82) end
          fits(row.text,row.label and 117 or 202)
        end
        if id=="HIDDEN_POWER" then
          local power,element=require("src.core.game3.battle.damage").hiddenPower(session.party[1])
          assert(details.element(recipe,session.party[1])==element)
          local shown={}
          for _,row in ipairs(rows) do if row.label then shown[row.label]=row.text end end
          assert(tonumber(shown["Base power"])==power)
        elseif id=="HYDRO_PUMP" or id=="SOLARBEAM" then
          assert(loadout.costLabel(key)=="20/s")
        end
      end
    end
    for id in pairs(briefs) do assert(seen[id],id) end
    for id,entry in pairs(module("type_passives").definitions) do
      assert(font.measure(entry.description)<=222 and #ui.wrap(entry.details,212)<=6,id)
    end
    for _,topic in ipairs(module("tips")) do
      for _,tip in ipairs(topic) do assert(#ui.wrap(tip[2],212)<=6,tip[1]) end
    end
    print("PASS descriptions and layout for all field moves, abilities and tips")
  end
  do
    local save=Schema.newGame({name="LEAF",gender=1})
    local loadout=module("loadout")(w.library,module("native_move"))
    local scyther=individual(123,5)
    local cut=require("src.core.game3.constants.firered.items").byName.ITEM_HM01_CUT
    local vacuum,wide="123:MOVE_VACUUM_CUT","123:MOVE_WIDE_SLASH"
    local function checkMoves()
      local slots,options=loadout.equipped(save,scyther)
      for _,list in ipairs({slots,options}) do
        for _,key in pairs(list) do assert(key~=vacuum and key~=wide) end
      end
      local h=loadout.remember(save,scyther)
      assert(not h.known.MOVE_VACUUM_CUT and not h.known.MOVE_WIDE_SLASH)
      return h
    end
    local h=checkMoves()
    assert(require("src.core.game3.bag").add(save.bag,cut,1))
    checkMoves()
    -- Old saves can have both history flags and automatically filled inputs.
    h.known.MOVE_VACUUM_CUT,h.known.MOVE_WIDE_SLASH=true,true
    local id=loadout.identity(scyther)
    save.modData.kantoLoadouts[id]={"123:MOVE_QUICK_ATTACK","123:MOVE_LEER",vacuum,wide}
    checkMoves()
    assert(loadout.learnMachine(save,scyther,"123:MOVE_CUT"))
    assert(checkMoves().known.MOVE_CUT)
    assert(loadout.learnMachine(save,scyther,wide))
    assert(loadout.remember(save,scyther).known.MOVE_WIDE_SLASH and not h.known.MOVE_VACUUM_CUT)
    print("PASS HM01 ownership, old auto-filled moves and individual machine teaching")
  end
  do
    local save=Schema.newGame({name="LEAF",gender=1})
    local party=require("src.core.game3.party")
    local loadout=module("loadout")(w.library,module("native_move"))
    assert(party.giveMon(save,4,5) and party.giveMon(save,4,5))
    local lead,bench=save.party[1],save.party[2]
    local before=stamina.stats(bench)
    local award=module("experience")
    assert(loadout.learnMachine(save,bench,"004:MOVE_CUT"))
    bench.item=require("src.core.game3.constants.firered.items").byName.ITEM_EXP_SHARE
    local battle={game={session=save},team=save.party,teamSlots={1,2},slot=1,mon=lead,
      participants={[1]=true},foe={species=113,level=100},fighters={},keepLoadouts={}}
    local level,seen=nil,{}
    for _,page in ipairs(award(battle,w.library,loadout)) do
      if page.levelStep then level=page.levelStep.grewTo end
      if page.learnedMove and w.library.moves[page.learnedMove].rescueTechnique then
        assert(page.slot==2 and page.mon==bench and not seen[page.learnedMove])
        seen[page.learnedMove]=level
      end
    end
    assert(seen["004:MOVE_WIDE_SLASH"]==10 and seen["004:MOVE_VACUUM_CUT"]==15)
    assert(not loadout.remember(save,lead).known.MOVE_WIDE_SLASH)
    local restored=Schema.fromSaveTable(Schema.toSaveTable(save))
    local trained=restored.party[2]
    assert(trained.metLevel==5 and stamina.stats(trained)==before+trained.level-5)
    local h=loadout.remember(restored,trained)
    assert(h.cutLevel==5 and h.known.MOVE_WIDE_SLASH and h.known.MOVE_VACUUM_CUT)
    battle.participants={[1]=true}
    for _,page in ipairs(award(battle,w.library,loadout)) do assert(not seen[page.learnedMove]) end
    print("PASS multi-level bench EXP announces each Cut technique once and saves progress")
  end
  do
    local save=Schema.newGame({name="LEAF",gender=1})
    local party=require("src.core.game3.party")
    assert(party.giveMon(save,25,75) and party.giveMon(save,25,75))
    save.party[1].metLevel=0
    local loadout=module("loadout")(w.library,module("native_move"))
    local check=module("union_validation")(w.library)
    local team=module("union_team")(check,loadout)
    local packed=team.pack(save)
    local normal=team.read(packed,{})
    local equal=team.read(packed,{equalize=true})
    assert(stamina.stats(normal[1])==165 and stamina.stats(normal[2])==147)
    assert(stamina.stats(equal[1])==140 and stamina.stats(equal[2])==128)
    local offer=module("union_offer")(w.library,loadout,check)
    local received=assert(offer.read(assert(offer.pack(save,2)),{party={},modData={}}))
    assert(received.mon.metLevel==75 and stamina.stats(received.mon)==147)
    print("PASS Union Room preserves stamina origins across trades and level equalization")
  end
  -- Check the actual Battle Options toggle and awards with a fresh profile.
  do
    local save=Schema.newGame({name="LEAF",gender=1})
    local options={}
    local ctx={game={options=options,session=save},options=options,session=save}
    require("src.core.game3.options").bind(save,options)
    local share,camera,hold
    local rows=require("src.ui.game3.option_rows")
    local groups=rows.group(rows.build(ctx),function(_,members)
      for _,row in ipairs(members) do
        if row.id=="kantoExpShare" then share=row end
        if row.id=="kantoBattleCamera" then camera=row end
        if row.id=="kantoHoldItem" then hold=row end
      end
    end)
    for _,group in ipairs(groups)do if group.id=="group.battle" then group.activate(ctx) end end
    assert(camera.value(ctx)=="DYNAMIC" and camera.step(ctx,1) and camera.value(ctx)=="STATIC")
    assert(Schema.fromSaveTable(Schema.toSaveTable(save)).options.kantoBattleCamera=="static")
    assert(camera.step(ctx,-1) and camera.value(ctx)=="DYNAMIC")
    print("PASS Battle Camera defaults to Dynamic, saves Static and toggles back")
    assert(hold.value(ctx)=="OFF" and hold.step(ctx,1) and hold.value(ctx)=="ON")
    assert(Schema.fromSaveTable(Schema.toSaveTable(save)).options.kantoHoldItem==true)
    assert(hold.step(ctx,-1) and hold.value(ctx)=="OFF")
    print("PASS Hold to Use Item defaults off, saves on and toggles back")
    local party=require("src.core.game3.party")
    assert(party.giveMon(save,4,25) and party.giveMon(save,7,25))
    local lead,bench=save.party[1],save.party[2]
    local award=module("experience")
    local loadout=module("loadout")(w.library,module("native_move"))
    local function checkAward(label,benchEarns)
      assert(share.value(ctx)==label)
      local before,resting=lead.exp,bench.exp
      award({game=ctx.game,team=save.party,teamSlots={1,2},slot=1,mon=lead,
        participants={[1]=true},foe={species=19,level=5},fighters={},keepLoadouts={}},w.library,loadout)
      assert(lead.exp>before and (bench.exp>resting)==benchEarns)
    end
    checkAward("OFF",false)
    assert(share.step(ctx,1))
    checkAward("ON",true)
    assert(Schema.fromSaveTable(Schema.toSaveTable(save)).options.kantoExpShare==true)
    assert(share.step(ctx,-1))
    checkAward("OFF",false)
    bench.item=require("src.core.game3.constants.firered.items").byName.ITEM_EXP_SHARE
    checkAward("OFF",true)
    print("PASS Party EXP Share defaults off, toggles both ways and respects held Exp. Share")
  end
  local function checkPath()
    local path=assert(b.spawnPath)
    assert(path[1].x==a.x and path[1].y==a.y and path[#path].x==b.x and path[#path].y==b.y)
    for i=2,#path do
      local p,q=path[i-1],path[i]
      assert(not ground.walkBlocked(w,p.x,p.y,q.x-p.x,q.y-p.y,a.r,S))
    end
    assert(not ground.walkBlocked(w,b.x,b.y,0,0,b.r,S))
  end
  checkPath()
  for i=1,360 do if not s.transfer then break end;frames(1) end
  assert(not s.transfer)
  -- A mid-battle level-up refreshes movement before the next opponent arrives.
  local before=s.walkSpeed
  local oldMax=a.maxStamina
  a.stamina=oldMax-30
  s.mon.level=28
  Pokemon.applyStats(s.mon)
  s.leveledSlots={[s.slot]=true}
  s.rewardFlow.afterRewards(function()end)
  assert(a.maxStamina==oldMax+2 and a.stamina==a.maxStamina-30)
  assert(s.walkSpeed>before and s.walkSpeed==pace(s.mon) and a.walkSpeed==s.walkSpeed)
  -- Fire through the other player's lane. The invitation changes who
  -- intercepts Water Gun, while lock-on must always select a wild opponent.
  do
    local B,wild=module("kernel").behaviors,module("union_wild")
    local api={library=w.library,kernel={sim=S},bind=function() return "Wild" end,
      enemyMoves=function() return {} end,wild={new=function() return {} end}}
    for _,enabled in ipairs({false,true}) do
      local arena=S.new(w.library)
      local fight={world=arena,sides={{},{}},game={session={}},ground={}}
      wild.stage(fight,api,7,{map="FR_ROUTE_1",friendlyFire=enabled or nil,
        wild={{species=16,level=3},{species=19,level=4}}})
      local host,guest,foe,other=unpack(arena.actors)
      host.team,guest.team=1,1
      arena.walls={}
      for i,actor in ipairs(arena.actors) do
        actor.x,actor.y,actor.hp=i*32,64,20
      end
      S.setSpecies(arena,host,8)
      assert(S.toggleLock(arena,host) and host.lockTarget==3 and not S.hostile(host,guest))
      assert(S.attack(arena,host,"008:MOVE_WATER_GUN",nil,nil,{}))
      for _=1,120 do S.step(arena,1/120,{}) end
      assert((guest.hp<20)==enabled and (foe.hp<20)~=enabled)
      assert(not B.friendlyFireBlocked(arena,host,host))
      assert(S.periodicDamage(arena,foe,other,2,"flames")==0 and other.hp==20)
      assert(B.status(host,{status="burn",status_duration=5},arena,guest)==enabled)
      -- Crossing a partner's Spikes cannot consume the trap unless opted in.
      module("roster_moves")(module("kernel")).attach(fight)
      arena.rosterSpikes[1]={owner=guest,x=host.x,y=host.y}
      arena.stepRevisions(1/120)
      assert((#arena.rosterSpikes==0)==enabled and (host.hp<20)==enabled)
      local remaining=host.hp
      assert(S.periodicDamage(arena,guest,host,20,"flames")==(enabled and remaining or 0))
      assert(not wild.resolve(fight,{host.hp==0,guest.hp==0,foe.hp==0,false}))
      assert(#fight.cleared==0 and not arena.winner)
    end
    print("PASS co-op friendly fire, projectile interception, Spikes, status, partner KO and enemy protection")
  end
  -- Measure one second of unobstructed walking, then apply the Thunder Badge.
  local track=S.new(w.library)
  track.walls={}
  local runner=track.actors[1]
  S.setSpecies(track,runner,78)
  damage.bind(runner,individual(78,25))
  runner.x,runner.y=24,24
  damage.refreshWalkSpeed({world=track},runner)
  for _=1,120 do S.stepControl(track,runner,{mx=1},1/120) end
  assert(math.abs((runner.x-24)/16-3.799580386)<1e-8)
  runner.fieldBadges={badges={[3]=true}}
  damage.refreshWalkSpeed({world=track},runner)
  assert(runner.walkSpeed==pace(runner.battler.mon)*1.1)
  print("PASS 5x walking curve for 251 species, level-up, travel and badge")
  S.setSpecies(w,b,20)
  for _,x in ipairs({9,10,11,12,13}) do
    a.x,a.y=(x+.5)*16-stage.ox,33.5*16-stage.oy
    assert(ground.placeSendOut(stage,w,b,stage.rival,a,S))
    checkPath()
  end
  -- At this bend the only clear first step is back to the same tile's centre.
  a.x,a.y=8.5*16-stage.ox,35.5*16-stage.oy
  S.move(w,a,-6,6)
  assert(ground.placeSendOut(stage,w,b,stage.rival,a,S))
  checkPath()
  -- The strip under the eastern fence has several open cells on row 35.
  -- Give its middle cell the best possible score, with the lead on the road.
  a.x,a.y=11.5*16-stage.ox,32.5*16-stage.oy
  local px,py=15.5*16-stage.ox,35.5*16-stage.oy
  assert(not ground.walkBlocked(w,px,py,0,0,b.r,S))
  local pocket={x=px-24,y=py,dx=1,dy=0,gap=24}
  assert(ground.placeReplacement(stage,w,b,a,S,pocket,a))
  checkPath()
  assert(b.x~=px or b.y~=py)
  -- A multi-exit enclosure is locally passable. Put the preferred landing
  -- inside it, then seal off the remaining floor to test failure handling.
  local arena=S.new(w.library)
  local floor={columns=12,rows=8,passable={}}
  for i=0,95 do floor.passable[i]=true end
  arena.w,arena.h,arena.solidBodies=192,128,{}
  arena.walls={{x=80,y=0,w=16,h=128}}
  local lead,rat=arena.actors[1],arena.actors[2]
  S.setSpecies(arena,lead,8);S.setSpecies(arena,rat,20)
  lead.x,lead.y=40,56
  local trainer={x=168,y=56,r=6}
  assert(ground.placeSendOut(floor,arena,rat,trainer,lead,S) and rat.x<80)
  arena.walls[2]={x=0,y=0,w=80,h=128}
  assert(not ground.placeSendOut(floor,arena,rat,trainer,lead,S))
  print("PASS Route 6 opening, Raticate replacements and sealed landing fallback")

  -- Drive the actual encounter hooks, synchronizing the release tick.
  S.setSpecies(w,b,21)
  local impact=module("impact")
  local terrain,bodies=w.walls,w.solidBodies
  local dt=1/120
  s.cut,s.intro,s.introPrompt=nil,0,nil
  do
    local function tap(button)
      game:gamepadpressed(nil,button)
      game:gamepadreleased(nil,button)
    end
    local bag=require("src.core.game3.bag")
    local potion=require("src.core.game3.constants.firered.items").byName.ITEM_POTION
    local item,ready,hp=s.item,s.itemReady,a.hp
    local count=bag.get(session.bag,potion)
    assert(bag.add(session.bag,potion,1))
    s.item,a.hp=potion,hp-5
    tap("start");tap("a")
    assert(s.clock.rates.pause==0 and not s.dodge)
    tap("x")
    assert(not s.clock.rates.pause and a.hp==hp and bag.get(session.bag,potion)==count)
    s.item,s.itemReady=item,ready

    local team,selected=s.team,s.selectedSlot
    s.team={s.mon,individual(25,22)}
    tap("start");tap("dpright")
    assert(s.clock.rates.pause==0 and s.selectedSlot==2)
    s.swapRemaining=1
    tap("y")
    assert(not s.clock.rates.pause and not s.transfer,"Resume without bypassing switch cooldown")
    s.swapRemaining=0
    tap("start");tap("y")
    assert(not s.clock.rates.pause and not s.clock.rates.selector)
    assert(s.transfer and s.transfer.mode=="recall" and s.transfer.actor==a)
    s.transfer,s.team,s.selectedSlot=nil,team,selected
    print("PASS Start pause confirms one Bag item or teammate, preserving switch cooldown")
  end
  w.walls,w.solidBodies={},{}
  local function reset(gap)
    a.x,a.y=200-stage.ox,536-stage.oy
    b.x,b.y=a.x+gap,a.y
    for _,actor in ipairs({a,b}) do
      actor.invulnerable,actor.hurt,actor.dodgeRecovery=0,0,0
      actor.attack,actor.knockback,actor.lockTarget=nil,nil,nil
      actor.cooldowns,actor.stamina,actor.staminaDelay={},actor.maxStamina,0
      actor.manualAim=true
    end
    w.walls,w.projectiles,s.hitLag,s.hitFeedback={},{},0,nil
    s.vfx.trauma=0
  end
  local function cast(actor,key,dir)
    assert(S.attack(w,actor,key,actor.x+dir*100,actor.y+actor.emitterY,{}),key)
    local c=actor.attack
    c.age=c.release
    return c
  end
  local function windup(actor,key,dir,remaining,rate)
    local c=cast(actor,key,dir)
    -- Leave this much combat time to release after the next simulation tick.
    c.startupRate=rate
    c.age=c.release-(remaining+dt)*(rate or 1)
    return c
  end
  local hp1,hp2=a.hp,b.hp
  S.setSpecies(w,a,4)
  for _,reverse in ipairs({false,true}) do
    reset(24)
    -- 40 vs 80 qualifies exactly, independent of cast order.
    if reverse then cast(b,"021:MOVE_DRILL_PECK",-1) end
    cast(a,"004:MOVE_SCRATCH",1)
    if not reverse then cast(b,"021:MOVE_DRILL_PECK",-1) end
    S.step(w,dt,{})
    assert(s.hitLag==.22 and not a.attack and not b.attack and a.hp==hp1 and b.hp==hp2)
  end
  -- Test the inclusive boundary with normal and Quick Claw startup.
  for _,rate in ipairs({1,1.5}) do
    reset(24)
    local pending=windup(a,"004:MOVE_SCRATCH",1,.05,rate)
    local incoming=cast(b,"021:MOVE_DRILL_PECK",-1)
    S.step(w,dt,{})
    assert(s.hitLag==.22 and not a.attack and not b.attack and a.hp==hp1 and b.hp==hp2)
    assert(incoming.released and not pending.released and not pending.hadHit)
    assert(a.stamina==a.maxStamina-pending.staminaPaid*.5 and b.stamina==b.maxStamina-incoming.staminaPaid*.5)
    assert(impact.clashPose(s,a).attack.age==pending.release)
    -- Outside body range, the active strike can persist into the next tick.
    reset(42)
    incoming=cast(a,"004:MOVE_SCRATCH",1)
    pending=windup(b,"021:MOVE_DRILL_PECK",-1,.0501,rate)
    S.step(w,dt,{})
    assert(s.hitLag==0 and a.attack==incoming and b.attack==pending and not pending.released)
    S.step(w,dt,{})
    assert(s.hitLag==.22 and not a.attack and not b.attack and not pending.released)
  end
  reset(22)
  windup(a,"004:MOVE_SCRATCH",1,.01)
  windup(b,"021:MOVE_DRILL_PECK",-1,.02)
  S.step(w,dt,{})
  assert(s.hitLag==0 and not a.attack.released and not b.attack.released and a.hp==hp1 and b.hp==hp2)
  S.setSpecies(w,a,8)
  -- An out-of-band windup cannot win or lose a breakthrough before release.
  reset(42)
  cast(a,"008:MOVE_TACKLE",1)
  windup(b,"021:MOVE_DRILL_PECK",-1,.03)
  S.step(w,dt,{})
  assert(s.hitLag==0 and a.attack and b.attack)
  reset(64)
  cast(a,"008:MOVE_BITE",1)
  windup(b,"021:MOVE_PECK",-1,.02)
  S.step(w,dt,{})
  assert(s.hitLag==0 and a.attack and b.attack)
  reset(42)
  windup(a,"008:MOVE_WATER_GUN",1,.03)
  cast(b,"021:MOVE_PECK",-1)
  S.step(w,dt,{})
  assert(s.hitLag==0 and not a.attack.released and b.attack and #w.projectiles==0)
  print("PASS 50 ms melee grace, accelerated windup, power and reach limits")
  reset(22)
  local left=cast(a,"008:MOVE_BITE",1)
  local right=cast(b,"021:MOVE_PECK",-1)
  local cooldown=a.cooldowns[left.key]
  S.step(w,dt,{})
  assert(not a.attack and not b.attack and a.hp==hp1 and b.hp==hp2)
  assert(s.hitLag==.22 and s.hitFeedback.clash and s.vfx.trauma>=.9)
  assert(left.staminaPaid>10 and a.stamina==a.maxStamina-left.staminaPaid*.5 and b.stamina==b.maxStamina-right.staminaPaid*.5)
  assert(a.staminaDelay>0 and math.abs(a.cooldowns[left.key]-cooldown+dt)<1e-6)
  assert(not S.dodge(w,a,1,0))
  local x1,x2,time=a.x,b.x,w.time
  local pose1,flash1=impact.clashPose(s,a)
  local pose2,flash2=impact.clashPose(s,b)
  assert(pose1.attack==left and pose2.attack==right and flash1>=.8 and flash1==flash2)
  s.update(.11)
  local _,fading=impact.clashPose(s,a)
  assert(fading>0 and fading<flash1 and s.hitLag==.11)
  s.update(.11)
  assert(s.hitLag==0 and w.time==time and a.x==x1 and b.x==x2)
  assert(impact.clashPose(s,a)==a and impact.clashPose(s,b)==b)
  S.step(w,dt,{})
  assert(a.x<x1 and a.x>x1-8 and b.x>x2 and b.x<x2+8)
  for _=2,15 do S.step(w,dt,{}) end
  assert(math.abs(x1-a.x-8)<1e-6 and math.abs(b.x-x2-8)<1e-6)
  assert(not a.knockback and not b.knockback and a.dodgeRecovery>0 and b.dodgeRecovery>0)
  reset(22)
  cast(a,"008:MOVE_BITE",1)
  cast(b,"021:MOVE_PECK",-1)
  S.step(w,dt,{})
  x1,x2=a.x,b.x
  w.walls={{x=x1-a.r-5,y=a.y-20,w=2,h=40}}
  s.update(.22)
  for _=1,15 do S.step(w,dt,{}) end
  assert(math.abs(x1-a.x-3)<.01 and math.abs(b.x-x2-8)<1e-6)
  assert(a.hp==hp1 and b.hp==hp2 and a.hurt==0 and b.hurt==0)
  print("PASS tied melee holds contact, flashes, shakes and slides both fighters up to eight pixels")
  reset(22)
  local heavy=cast(b,"021:MOVE_DRILL_PECK",-1)
  local light=cast(a,"008:MOVE_TACKLE",1)
  S.step(w,dt,{})
  assert(a.hp<hp1 and b.hp==hp2 and not a.attack and heavy.hadHit and a.stamina==a.maxStamina-light.staminaPaid)
  assert(s.hitLag<.22 and impact.clashPose(s,a)==a and impact.clashPose(s,b)==b)
  print("PASS simultaneous melee, half refund, recovery, cooldown and strong breakthrough")
  reset(42)
  local c=cast(a,"008:MOVE_BITE",1)
  local d=cast(b,"021:MOVE_DRILL_PECK",-1)
  w.walls={{x=a.x+20,y=a.y-24,w=2,h=48}}
  S.step(w,dt,{})
  assert(a.attack==c and b.attack==d and s.hitLag==0)
  reset(42)
  cast(a,"008:MOVE_BITE",1)
  cast(b,"021:MOVE_PECK",1)
  S.step(w,dt,{})
  assert(s.hitLag==0)

  local function shot(owner,key,x,dir)
    local p={key=key,x=a.x+x,y=a.y-6,dx=dir,dy=0,age=0,distance=0,
      speed=2400,range=120,radius=3,owner=owner.id,caster=owner,groundOffset=6,
      attack={id=w.nextAttack,key=key,facing=S.facing(dir,0),dx=dir,dy=0},shot=1,facing=S.facing(dir,0)}
    w.nextAttack=w.nextAttack+1
    w.projectiles[#w.projectiles+1]=p
    return p
  end
  reset(108)
  local p=shot(a,"008:MOVE_WATER_GUN",34,1)
  local q=shot(b,"008:MOVE_WATER_GUN",60,-1)
  local extra=shot(b,"008:MOVE_WATER_GUN",84,-1)
  S.step(w,dt,{})
  assert(p.ended=="clash" and q.ended=="clash" and #w.projectiles==1 and w.projectiles[1]==extra and s.hitLag==0)
  assert(not a.knockback and not b.knockback and not s.hitFeedback and s.vfx.trauma==0)
  reset(108)
  p=shot(a,"008:MOVE_WATER_GUN",34,1)
  local steam=s.surfaces.steamCount
  q=shot(b,"004:MOVE_EMBER",60,-1)
  S.step(w,dt,{})
  assert(p.ended=="clash" and q.ended=="clash" and #w.projectiles==0)
  assert(s.surfaces.steamCount==steam+1)
  reset(108)
  w.walls={{x=a.x+42,y=a.y-24,w=2,h=48}}
  p=shot(a,"008:MOVE_WATER_GUN",34,1)
  q=shot(b,"008:MOVE_WATER_GUN",60,-1)
  S.step(w,dt,{})
  assert(p.ended=="terrain" and q.ended=="terrain")
  reset(108)
  p=shot(a,"060:MOVE_BUBBLE",34,1)
  q=shot(b,"088:MOVE_SLUDGE",60,-1)
  S.step(w,dt,{})
  assert(p.ended=="clash" and not q.ended and w.projectiles[1]==q)
  print("PASS swept ranged clashes, volley survival, steam, power and cover priority")

  -- Make damage a small fraction of max HP so the authored stop wins.
  -- Exercise the real release, collision, surface and presentation hooks.
  do
    local hp,maxHP=b.hp,b.maxHP
    local function steel(key,gap)
      reset(gap)
      a.statuses,b.statuses={},{}
      b.hp,b.maxHP=1000,1000
      S.setSpecies(w,a,tonumber(key:sub(1,3)))
      s.vfx.steel={}
      return cast(a,key,1)
    end
    local claw,wing,tail,mash="004:MOVE_METAL_CLAW","227:MOVE_STEEL_WING","025:MOVE_IRON_TAIL","035:MOVE_METEOR_MASH"
    for _,row in ipairs({{claw,.075,.275},{wing,.1,.3},{tail,.125,.35},{mash,.15,.4}}) do
      steel(row[1],22)
      S.step(w,dt,{})
      assert(b.hp<1000 and s.hitLag==row[2] and b.hurt==row[3],row[1])
      assert(#s.vfx.steel==2 and s.vfx.steel[2].contact)
      steel(row[1],100)
      S.step(w,dt,{})
      assert(b.hp==1000 and s.hitLag==0 and b.hurt==0 and #s.vfx.steel==1)
    end
    steel(tail,22)
    b.statuses.protect={remaining=1}
    S.step(w,dt,{})
    assert(s.hitLag==0 and b.hurt==0 and b.hp==1000 and #s.vfx.steel==1)

    local surface=s.surfaces
    local x,y=surface:center(surface:index(a.x+18,a.y))
    for _,key in ipairs({claw,wing,tail}) do
      steel(key,100)
      surface:webPatch(x,y,1)
      surface:wet(x,y,1)
      surface:freeze(x,y,1,a)
      assert(surface:at(x,y).web and surface:iceAt(x,y))
      w.walls={{x=a.x+10,y=a.y-20,w=2,h=40}}
      S.step(w,dt,{})
      assert(surface:at(x,y).web and surface:iceAt(x,y))
      steel(key,100)
      S.step(w,dt,{})
      local cell=surface:at(x,y)
      if key==tail then
        assert(cell.web and cell.wet and not cell.ice and not cell.frostUntil)
      else
        assert(not cell.web and cell.ice)
      end
    end
    surface:clearWeb(x,y,1)
    local rock={x=x,y=y,r=8,hp=2,breakable=true,debris=352}
    w.solidBodies={rock}
    steel(claw,100)
    S.step(w,dt,{})
    assert(rock.hp==1 and #w.solidBodies==1)
    rock.hp=2
    steel(mash,100)
    S.step(w,dt,{})
    assert(rock.hp==0 and #w.solidBodies==0 and b.hp==1000)
    steel("081:MOVE_METAL_SOUND",32)
    S.step(w,dt,{})
    assert(b.statuses.special_exposed.stages==2 and b.hp==1000 and s.hitLag==0)
    steel("212:MOVE_IRON_DEFENSE",32)
    S.step(w,dt,{})
    assert(a.statuses.defense_up.stages==2 and b.hp==1000 and s.hitLag==0)
    a.statuses,b.statuses={},{}
    b.hp,b.maxHP=hp,maxHP
    S.setSpecies(w,a,8)
    print("PASS Steel impact timing, misses, Protect, web and ice cuts, cover and status moves")
  end

  do
    local hp,maxHP,seed=b.hp,b.maxHP,w.rngState
    local ground=s.surfaces
    local claw,rage,breath="006:MOVE_DRAGON_CLAW","147:MOVE_DRAGON_RAGE","095:MOVE_DRAGONBREATH"
    local twister,outrage,dance="230:MOVE_TWISTER","149:MOVE_OUTRAGE","130:MOVE_DRAGON_DANCE"
    local function dragon(key,gap)
      reset(gap)
      a.statuses,b.statuses={},{}
      w.beams,s.tFlow.vortices,s.vfx.dragon={},{},{}
      b.hp,b.maxHP=1000,1000
      S.setSpecies(w,a,tonumber(key:sub(1,3)))
      return cast(a,key,1)
    end
    -- Small damage isolates the minimum stop from the damage-based pause.
    for _,row in ipairs({{claw,.125,.35},{rage,.15,.375},{breath,.1,.3},{twister,.09,.275}}) do
      dragon(row[1],22)
      for tick=1,60 do S.step(w,dt,{});if b.hp<1000 then break end end
      assert(b.hp<1000 and s.hitLag==row[2] and b.hurt==row[3],row[1])
    end
    local c=dragon(outrage,22)
    for pulse=0,2 do
      local before=b.hp
      s.hitLag=0
      for tick=1,40 do S.step(w,dt,{});if b.hp<before then break end end
      assert(b.hp<before and c.pulse==pulse)
      assert(s.hitLag==(pulse==2 and .15 or .075) and b.hurt==(pulse==2 and .4 or .24))
    end
    assert(#s.vfx.dragon==6 and b.knockback)
    for tick=1,24 do S.step(w,dt,{}) end
    assert(a.statuses.confuse)
    dragon(outrage,95)
    for tick=1,90 do S.step(w,dt,{}) end
    assert(#s.vfx.dragon==3 and s.hitLag==0 and b.hp==1000 and a.statuses.confuse)

    dragon(claw,100)
    local i=ground:index(a.x+26,a.y)
    local x,y=ground:center(i)
    ground:plant(x,y,b,1)
    assert(ground:at(x,y).grassTeam)
    w.walls={{x=a.x+10,y=a.y-20,w=2,h=40}}
    S.step(w,dt,{})
    assert(ground:at(x,y).grassTeam)
    dragon(claw,100)
    S.step(w,dt,{})
    assert(not (ground:at(x,y) or {}).grassTeam and not ground.spreadable[i] and b.hp==1000)
    local sx,sy=ground:center(ground:index(a.x+16,a.y+9))
    ground:plant(sx,sy,b)
    assert(ground:at(sx,sy).seedTeam)
    dragon(claw,100)
    S.step(w,dt,{})
    assert(not (ground:at(sx,sy) or {}).seedTeam and not ground.growing[ground:index(sx,sy)])

    -- Use the same failed 25% roll on dry ground, water and insulated water.
    local B=module("kernel").behaviors
    local tune=S.config(w.library.moves[breath])
    -- Use an empty cell away from the earlier Water Gun clash.
    reset(48)
    b.x,b.y=ground:center(ground:index(a.x+8,a.y+40))
    assert(not w.conductiveFooting(b))
    local function numb()
      b.statuses.numb=nil;w.rngState=30000
      return B.status(b,tune,w,a,nil,w.library.moves[breath])
    end
    assert(not numb())
    ground:wet(b.x,b.y,8)
    assert(w.conductiveFooting(b) and numb() and b.statuses.numb.remaining==4)
    b.statuses.safeguard={remaining=1}
    assert(not numb())
    b.statuses.safeguard=nil
    ground:freeze(b.x,b.y,8,a)
    assert(not w.conductiveFooting(b) and not numb())

    dragon(twister,100)
    local cloud={x=x,y=y,windTravel=55,owner=b}
    local patches=w.qSporePatches
    w.qSporePatches={cloud}
    ground:webPatch(x,y,1)
    local v={x=x-16,y=y,recipe=w.library.moves[twister]}
    w.walls={{x=x-8,y=y-10,w=2,h=20}}
    ground:twister(v,.2)
    assert(cloud.x==x and ground:at(x,y).web)
    w.walls={};ground:twister(v,.2)
    assert(cloud.x==x-5 and cloud.windTravel==60 and cloud.owner==b)
    assert(not (ground:at(x,y) or {}).web)
    w.qSporePatches=patches
    dragon(dance,42)
    S.step(w,dt,{})
    assert(a.statuses.dragon_dance.multiplier==1.2 and s.hitLag==0)
    a.statuses,b.statuses={},{}
    b.hp,b.maxHP,w.rngState=hp,maxHP,seed
    S.setSpecies(w,a,8)
    print("PASS Dragon timing, Outrage pulses, planted cover, insulated water, cloud drift and webs")
  end

  do
    local hp,maxHP,seed=b.hp,b.maxHP,w.rngState
    local ground,B=s.surfaces,module("kernel").behaviors
    local cutter,horn,wind="123:MOVE_FURY_CUTTER","214:MOVE_MEGAHORN","012:MOVE_SILVER_WIND"
    local ball,fang,sting="094:MOVE_SHADOW_BALL","169:MOVE_POISON_FANG","013:MOVE_POISON_STING"
    local armor="134:MOVE_ACID_ARMOR"
    local battler=b.battler
    b.battler=State.makeBattler(individual(7,16),"enemy")
    S.setSpecies(w,b,7)
    local function prepare(key,gap)
      reset(gap)
      a.statuses,b.statuses,w.beams={},{},{}
      b.hp,b.maxHP=1000,1000
      S.setSpecies(w,a,tonumber(key:sub(1,3)))
    end
    for _,row in ipairs({{cutter,.075,.275},{horn,.15,.4},{wind,.09,.28},
      {"093:MOVE_SHADOW_PUNCH",.1,.3},{ball,.125,.35},{fang,.1,.32},{sting,.06,.24}}) do
      prepare(row[1],24)
      cast(a,row[1],1)
      for tick=1,80 do S.step(w,dt,{});if b.hp<1000 then break end end
      assert(b.hp<1000 and s.hitLag==row[2] and b.hurt==row[3],row[1])
    end
    -- Check the projectile index rather than the number of connected hits.
    for _,row in ipairs({{"015:MOVE_PIN_MISSILE",9,.03,.19},{"015:MOVE_TWINEEDLE",2,.06,.23}}) do
      for _,index in ipairs({1,row[2]}) do
        prepare(row[1],45)
        local p=shot(a,row[1],32,1)
        p.shot=index
        p.attack.facing,p.attack.dx,p.attack.dy=2,1,0
        S.step(w,dt,{})
        assert(b.hp<1000 and s.hitLag==(index==1 and row[3] or .1)
          and b.hurt==(index==1 and row[4] or .3),row[1].." shot "..index)
      end
    end
    -- Both web clears work on a miss. Only the circular gust reaches behind.
    local x,y=ground:center(ground:index(a.x+18,a.y))
    local u,v=ground:center(ground:index(a.x-16,a.y))
    for _,key in ipairs({cutter,wind}) do
      prepare(key,100)
      ground:webPatch(x,y,1);ground:webPatch(u,v,1)
      assert(ground:at(x,y).web and ground:at(u,v).web)
      w.walls={{x=a.x+9,y=a.y-18,w=2,h=36}}
      cast(a,key,1)
      S.step(w,dt,{})
      assert(ground:at(x,y).web and (not not (ground:at(u,v) or {}).web)==(key==cutter))
      prepare(key,100)
      cast(a,key,1)
      S.step(w,dt,{})
      assert(not (ground:at(x,y) or {}).web and b.hp==1000 and s.hitLag==0)
    end
    prepare(horn,100)
    local rock={x=x,y=y,r=8,hp=2,breakable=true,debris=352}
    w.solidBodies={rock}
    cast(a,horn,1)
    S.step(w,dt,{})
    assert(rock.hp==0 and #w.solidBodies==0 and b.hp==1000 and s.hitLag==0)

    -- Same 67% roll throughout. A coating, ice or Safeguard denies the bonus.
    local function apply(key)
      local r=w.library.moves[key]
      b.statuses[S.config(r).status]=nil
      w.rngState=30000
      return B.status(b,S.config(r),w,a,nil,r)
    end
    prepare(ball,48)
    assert(not apply(ball))
    b.statuses.confuse={remaining=2}
    assert(apply(ball) and b.statuses.special_exposed.stages==1)
    b.statuses.mist={remaining=1}
    assert(not apply(ball))
    b.statuses.mist=nil
    local stronger={remaining=2,stages=2}
    b.statuses.special_exposed=stronger
    assert(not B.status(b,S.config(w.library.moves[ball]),w,a))
    assert(b.statuses.special_exposed==stronger and stronger.remaining==2)
    for i,key in ipairs({sting,fang}) do
      prepare(key,48)
      b.x,b.y=ground:center(ground:index(a.x+32+i*16,a.y+40))
      assert(not apply(key))
      ground:depositSludge(b.x,b.y,1,a)
      assert(w.sludgeFooting(b) and apply(key))
      b.statuses.safeguard={remaining=1}
      assert(not apply(key))
      b.statuses.safeguard=nil
      b.statuses.acid_armor={remaining=1}
      assert(not w.sludgeFooting(b) and not apply(key))
      b.statuses.acid_armor=nil
      ground:freeze(b.x,b.y,1)
      assert(not w.sludgeFooting(b) and not apply(key))
    end
    prepare(armor,100)
    a.x,a.y=ground:center(ground:index(a.x+88,a.y+40))
    cast(a,armor,1)
    S.step(w,dt,{})
    local before=a.hp
    assert(a.statuses.acid_armor and ground:at(a.x,a.y).sludge)
    ground:step(.5)
    assert(a.hp==before and not a.sludgeExposure and not a.statuses.poison)
    a.statuses.acid_armor=nil
    ground:step(.5)
    assert(a.hp<before and w.sludgeFooting(a))
    a.hp=before
    a.statuses,b.statuses={},{}
    b.hp,b.maxHP,w.rngState=hp,maxHP,seed
    S.setSpecies(w,a,8)
    b.battler=battler
    S.setSpecies(w,b,21)
    print("PASS Bug, Ghost and Poison timing, final projectiles, webs, boulders, confusion and sludge")
  end

  local rocks=assert(love.filesystem.load("mods/kanto_field/rock_terrain.lua"))(module("native_move"))
  do
    local hp,maxHP,battler,seed=b.hp,b.maxHP,b.battler,w.rngState
    local surface,B=s.surfaces,module("kernel").behaviors
    local club,roll,snow="104:MOVE_BONE_CLUB","100:MOVE_ROLLOUT","124:MOVE_POWDER_SNOW"
    local quake,magnitude,dig="095:MOVE_EARTHQUAKE","074:MOVE_MAGNITUDE","050:MOVE_DIG"
    b.battler=State.makeBattler(individual(7,16),"enemy")
    S.setSpecies(w,b,7)
    local function prepare(key,gap)
      reset(gap)
      rocks.clear(w) -- Rock Slide leaves cover even when it misses.
      a.statuses,b.statuses,w.beams={},{},{}
      b.hp,b.maxHP=1000,1000
      S.setSpecies(w,a,tonumber(key:sub(1,3)))
      a.x,a.y=surface:center(surface:index(a.x,a.y-48))
      b.x,b.y=a.x+gap,a.y
    end
    -- Exercise the live damage and hit-stop hooks with negligible HP loss.
    for _,row in ipairs({{club,.12,.33},{"107:MOVE_ICE_PUNCH",.11,.325},
        {"095:MOVE_ROCK_THROW",.095,.29},{quake,.15,.38},{"143:MOVE_ROCK_SLIDE",.125,.34}}) do
      prepare(row[1],28)
      cast(a,row[1],1)
      for tick=1,75 do S.step(w,dt,{});if b.hp<1000 then break end end
      assert(b.hp<1000 and s.hitLag==row[2] and b.hurt==row[3],row[1])
    end
    for _,row in ipairs({{"104:MOVE_BONE_RUSH",.105,.3},{"091:MOVE_ICICLE_SPEAR",.1,.29},
        {"076:MOVE_ROCK_BLAST",.115,.325}}) do
      prepare(row[1],45)
      local p=shot(a,row[1],32,1)
      p.shot=3
      p.attack.facing,p.attack.dx,p.attack.dy=2,1,0
      S.step(w,dt,{})
      assert(s.hitLag==row[2] and b.hurt==row[3],row[1])
    end

    -- Powder Snow has a dry core. Water carries it to the outer ring, never through cover.
    prepare(snow,130)
    local x,y=a.x,a.y
    b.x,b.y=x,y+32
    surface:wet(x+32,y,1);surface:wet(x-32,y,1)
    w.walls={{x=x-20,y=y-10,w=2,h=20}}
    cast(a,snow,1)
    S.step(w,dt,{})
    assert(b.hp<1000 and b.statuses.slow)
    assert(surface:iceAt(x,y) and surface:iceAt(x+32,y))
    assert(not surface:iceAt(x-32,y) and not surface:iceAt(x,y+32))
    prepare(club,32)
    local function stun()
      b.statuses.stun=nil;w.rngState=30000
      return B.status(b,S.config(w.library.moves[club]),w,a)
    end
    assert(w.slipperyFooting(b) and stun() and b.statuses.stun.remaining==.45)
    b.statuses.safeguard={remaining=1};assert(not stun());b.statuses.safeguard=nil
    prepare(quake,130)
    w.walls={{x=x+18,y=y-15,w=2,h=30}}
    cast(a,quake,1);S.step(w,dt,{})
    assert(not surface:iceAt(x,y) and surface:iceAt(x+32,y) and s.hitLag==0)
    prepare(magnitude,130)
    local c=cast(a,magnitude,1)
    c.sMagnitudeRequested=true;c.sChargeFraction=.5
    S.step(w,dt,{});assert(surface:iceAt(x+32,y))
    prepare(magnitude,130)
    c=cast(a,magnitude,1)
    c.sMagnitudeRequested=true;c.sChargeFraction=1
    S.step(w,dt,{})
    assert(not surface:iceAt(x+32,y) and surface:wetAt(x+32,y))
    prepare(club,32);assert(not stun())
    prepare(dig,130)
    surface:freeze(x+16,y,1)
    cast(a,dig,1);S.step(w,dt,{})
    assert(not surface:iceAt(x+16,y) and s.hitLag==0)
    prepare("143:MOVE_ROCK_SLIDE",68)
    surface:freeze(b.x,b.y,6)
    cast(a,"143:MOVE_ROCK_SLIDE",1);S.step(w,dt,{})
    assert(not surface:iceAt(x+68,y))

    -- The rolling body must cross loose dry sand, and hit a target, to spread it.
    for _,wet in ipairs({true,false}) do
      prepare(roll,44)
      a.y,b.y=y-32,y-32
      local px=wet and x-8 or x+8
      if wet then a.x,b.x=x-16,x+28 end
      surface:depositSand(px,a.y,1,wet,b)
      local rush=cast(a,roll,1)
      for tick=1,50 do S.step(w,dt,{});if b.hp<1000 then break end end
      assert(b.hp<1000 and (not not rush.rollingSand)==not wet)
      assert(surface:sandAccuracy(b)==(wet and 1 or .8))
    end
    prepare("215:MOVE_ICY_WIND",100)
    local cloud={x=x+12,y=y,windTravel=56}
    local patches=w.qSporePatches
    w.qSporePatches={cloud}
    local fire=surface:index(x+8,y)
    local cell=surface:cell(fire,true)
    cell.burn=true;surface.fires[fire]=true
    local gust=shot(a,"215:MOVE_ICY_WIND",0,1)
    w.walls={{x=x+4,y=y-15,w=2,h=30}}
    surface:wind(dt);assert(cloud.x==x+12 and cell.burn)
    surface:projectileEnded(gust,w.library.moves[gust.key],"terrain")
    assert(cell.burn and not cell.ice)
    w.walls={};surface:wind(dt)
    assert(cloud.x==x+16 and cloud.windTravel==60 and not cell.burn and not surface.fires[fire])
    w.qSporePatches=patches
    a.statuses,b.statuses={},{}
    b.hp,b.maxHP,b.battler,w.rngState=hp,maxHP,battler,seed
    S.setSpecies(w,a,8);S.setSpecies(w,b,21)
    print("PASS Ice, Ground and Rock timings, slipperiness, quake charge, cover, sand pickup and cold wind")
  end

  do
    local hp,maxHP,battler,seed=b.hp,b.maxHP,b.battler,w.rngState
    local crunch,beat,thief="248:MOVE_CRUNCH","215:MOVE_BEAT_UP","052:MOVE_THIEF"
    local receipts=w.oContactFX
    b.battler=State.makeBattler(individual(7,16),"enemy")
    S.setSpecies(w,b,7)
    local function prepare(key,gap)
      reset(gap)
      rocks.clear(w)
      a.statuses,b.statuses,w.oContactFX={},{},{}
      b.hp,b.maxHP=1000,1000
      S.setSpecies(w,a,tonumber(key:sub(1,3)))
    end
    for _,row in ipairs({{"158:MOVE_BITE",.1,.285},{crunch,.145,.365},
        {"197:MOVE_FAINT_ATTACK",.095,.28},{"083:MOVE_KNOCK_OFF",.105,.305},
        {"019:MOVE_PURSUIT",.11,.315},{thief,.085,.265}}) do
      local key=row[1]
      prepare(key,22)
      if key=="197:MOVE_FAINT_ATTACK" then b.y=b.y+12 end
      cast(a,key,1)
      S.step(w,dt,{})
      assert(b.hp<1000 and s.hitLag==row[2] and b.hurt==row[3],key)
      if key==crunch then assert(b.statuses.exposed) end
    end

    -- A single cast must reach all three windows. The first two strikes
    -- have the regular heavy contact floor and the third has its own pause.
    prepare(beat,24)
    cast(a,beat,1)
    local hits=0
    for _=1,70 do
      local before=b.hp
      s.hitLag=0
      S.step(w,dt,{})
      if b.hp<before then
        hits=hits+1
        assert(s.hitLag==(hits==3 and .115 or .055) and b.hurt==(hits==3 and .31 or .25),beat)
      end
    end
    assert(hits==3)

    -- Leave both boulders at full health. Only the one in the bite
    -- lane breaks, even with the target well beyond melee reach.
    local slide="143:MOVE_ROCK_SLIDE"
    prepare(slide,160)
    cast(a,slide,1)
    S.step(w,dt,{})
    local near,far=unpack(w.solidBodies)
    assert(near.material=="stone" and near.hp==2 and far.hp==2)
    reset(160)
    S.setSpecies(w,a,248)
    a.x,a.y=near.x-24,near.y
    cast(a,crunch,1)
    S.step(w,dt,{})
    assert(near.hp==0 and #w.solidBodies==1 and w.solidBodies[1]==far and far.hp==2)
    assert(b.hp==1000 and not b.statuses.exposed)

    -- Set the meters after paying the move cost to isolate headroom
    -- from stamina cost. A full bar must never drain the other side.
    for _,row in ipairs({{false,40,80,8},{true,40,80,16},{true,a.maxStamina-4,80,4},
        {true,40,3,3},{true,a.maxStamina,80,0},{false,40,0,0}}) do
      local taunted,user,foe,amount=unpack(row)
      prepare(thief,21)
      if taunted then
        S.setSpecies(w,a,198)
        cast(a,"198:MOVE_TAUNT",1)
        S.step(w,dt,{})
        assert(b.statuses.taunt)
        reset(21)
        S.setSpecies(w,a,52)
      end
      cast(a,thief,1)
      a.stamina,b.stamina,b.staminaDelay=user,foe,1
      S.step(w,dt,{})
      assert(b.hp<1000 and a.stamina==user+amount and b.stamina==foe-amount,thief)
      assert((w.oContactFX[1] and w.oContactFX[1].amount or 0)==amount)
    end
    reset(160)
    rocks.clear(w)
    a.statuses,b.statuses,w.oContactFX={},{},receipts
    b.hp,b.maxHP,b.battler,w.rngState=hp,maxHP,battler,seed
    S.setSpecies(w,a,8);S.setSpecies(w,b,21)
    print("PASS Dark timings, Beat Up finisher, Crunch cover break and capped Thief transfers")
  end

  do
    local cold,slide,plant="087:MOVE_SHEER_COLD","143:MOVE_ROCK_SLIDE","003:MOVE_FRENZY_PLANT"
    local fire,cut,quake,magnitude="004:MOVE_FIRE_BLAST","004:MOVE_CUT","095:MOVE_EARTHQUAKE","074:MOVE_MAGNITUDE"
    local seed=w.rngState
    local function tick(n)
      for _=1,n do S.step(w,dt,{});rocks.step(w,S) end
    end
    local function release(key,charge)
      a.attack,a.stamina,a.cooldowns=nil,a.maxStamina,{}
      S.setSpecies(w,a,tonumber(key:sub(1,3)))
      local c=cast(a,key,1)
      if charge then c.sMagnitudeRequested,c.sChargeFraction=true,charge end
      tick(1)
      return c
    end
    local function place(key)
      reset(160)
      rocks.clear(w)
      a.statuses,b.statuses,w.finishers,w.combatZones={},{},{},{}
      a.x,a.y=math.floor(w.w*.28),math.floor(w.h*.4)
      b.x,b.y=a.x+160,a.y
      release(key)
      if key==plant then
        local f=assert(w.finishers[1])
        assert(#f.roots==4)
        local last=f.roots[4]
        tick(math.floor((last.at-f.age)/dt))
        assert(#w.solidBodies==0 and not last.erupted)
        tick(1)
        assert(last.erupted)
      end
      return assert(w.solidBodies[1],key)
    end

    -- Empty ground isolates the release footprint from tracking and knockback.
    for _,row in ipairs({{cold,"ice",1,9,6},{slide,"stone",2,8,4},{plant,"hedge",3,8,7}}) do
      local key,material,count,r,life=unpack(row)
      local first=place(key)
      assert(#w.solidBodies==count,key)
      for _,body in ipairs(w.solidBodies) do
        assert(body.breakable and body.material==material and body.r==r and body.life==life and body.hp==2,key)
        assert(ground.walkBlocked(w,a.x,a.y,body.x-a.x,body.y-a.y,a.r,S))
      end
      local _,blocked=S.wallTime(w,a.x,a.y,b.x-a.x,0,0)
      if key==slide then
        assert(not blocked and (first.y-a.y)*(w.solidBodies[2].y-a.y)<0)
      else
        assert(blocked and blocked.material==material)
      end
      tick(life*120-1)
      assert(#w.solidBodies==count,key.." expired early")
      tick(1)
      assert(#w.solidBodies==0 and not ground.walkBlocked(w,a.x,a.y,b.x-a.x,0,a.r,S),key.." did not expire")
    end

    -- A targeted strike cannot build on the far side of a fence. A trainer
    -- inside the clearance ring prevents solidification without being moved.
    local mark=place(cold)
    rocks.clear(w)
    w.walls={{x=a.x+12,y=a.y-36,w=2,h=72}}
    release(cold)
    assert(#w.solidBodies==0)
    w.walls={}
    local bystander={x=mark.x+14,y=mark.y,r=6,trainerCrossing=true}
    w.solidBodies={bystander}
    release(cold)
    assert(#w.solidBodies==1 and w.solidBodies[1]==bystander and bystander.x==mark.x+14)
    w.solidBodies={}

    -- A blocked projectile ends at cover. Fire cannot melt stone. Repeated
    -- samples of one physical contact window cannot count as two strikes.
    local stone=place(slide)
    a.x,a.y=stone.x-24,stone.y
    release(fire);tick(20)
    assert(stone.hp==2 and #w.projectiles==0)
    local scratch=release("004:MOVE_SCRATCH")
    assert(stone.hp==1 and not w.hitObstacle(stone,w.library.moves[scratch.key],scratch))
    release("004:MOVE_SCRATCH")
    assert(stone.hp==0 and #w.solidBodies==1)
    for _,key in ipairs({"004:MOVE_ROCK_SMASH","035:MOVE_METEOR_MASH","214:MOVE_MEGAHORN","025:MOVE_IRON_TAIL"}) do
      local ice=place(cold)
      a.x,a.y=ice.x-22,ice.y
      release(key)
      assert(#w.solidBodies==0,key)
    end
    for _,key in ipairs({fire,quake,magnitude,slide}) do
      local ice=place(cold)
      a.x,a.y=ice.x-(key==slide and S.config(w.library.moves[slide]).range/2 or 32),ice.y
      release(key,key==magnitude and 1 or nil)
      if key==fire then tick(20) end
      for _,body in ipairs(w.solidBodies) do assert(body.material~="ice",key) end
    end
    local ice=place(cold)
    release(magnitude,.5)
    assert(ice.hp==1 and #w.solidBodies==1)
    -- These detached fields have their own contact paths. Aim Fire Spin
    -- so the block sits on the rim, and wait for Heat Wave to reach it.
    for _,row in ipairs({{"004:MOVE_FIRE_SPIN",82},{"006:MOVE_BLAST_BURN",26},{"006:MOVE_HEAT_WAVE",32}}) do
      local block=place(cold)
      a.x,a.y=block.x-row[2],block.y
      release(row[1])
      if row[1]=="006:MOVE_HEAT_WAVE" then
        assert(block.hp==2)
        tick(20)
      end
      assert(#w.solidBodies==0,row[1])
    end
    for _,key in ipairs({cut,fire}) do
      local hedge=place(plant)
      a.x,a.y=hedge.x-22,hedge.y
      release(key)
      if key==fire then tick(20) end
      for _,body in ipairs(w.solidBodies) do assert(body~=hedge,key) end
    end
    -- Battle cleanup leaves the trainer's collision body in place.
    place(plant)
    w.solidBodies[#w.solidBodies+1]=trainer
    rocks.clear(w)
    assert(#w.solidBodies==1 and w.solidBodies[1]==trainer)
    w.solidBodies,w.finishers,w.rngState={},{},seed
    a.statuses,b.statuses={},{}
    S.setSpecies(w,a,8)
    print("PASS temporary cover placement, movement, expiry, material weaknesses and cleanup")
  end

  do
    local hp,maxHP,battler,seed=b.hp,b.maxHP,b.battler,w.rngState
    local patches,surface=w.qSporePatches,s.surfaces
    local fly,bounce,gust="006:MOVE_FLY","077:MOVE_BOUNCE","016:MOVE_GUST"
    local lance,vacuum="249:MOVE_AEROBLAST","123:MOVE_VACUUM_CUT"
    b.battler=State.makeBattler(individual(7,16),"enemy")
    S.setSpecies(w,b,7)
    local function prepare(key,gap)
      reset(gap)
      a.statuses,b.statuses,w.qSporePatches={},{},{}
      b.hp,b.maxHP=1000,1000
      S.setSpecies(w,a,tonumber(key:sub(1,3)))
    end
    for _,row in ipairs({{fly,.145,.37},{bounce,.125,.335},{gust,.085,.255},
        {lance,.15,.375},{vacuum,.095,.275},{"018:MOVE_AERIAL_ACE",.09,.265},
        {"169:MOVE_AIR_CUTTER",.085,.26},{"022:MOVE_DRILL_PECK",.115,.315},
        {"021:MOVE_PECK",.07,.235},{"146:MOVE_SKY_ATTACK",.17,.425},{"142:MOVE_WING_ATTACK",.10,.285}}) do
      local key=row[1]
      prepare(key,21)
      cast(a,key,1)
      if key==gust then assert(math.abs(a.cooldowns[key]-3.6)<1e-8) end
      for tick=1,48 do S.step(w,dt,{});if b.hp<1000 then break end end
      assert(b.hp<1000 and s.hitLag==row[2] and b.hurt==row[3],key)
    end

    local function cloud(dx,dy,used)
      local p={owner=a,x=a.x+dx,y=a.y+dy,radius=40,age=0,duration=4,
        windTravel=used or 0,exposure={},attempted={}}
      w.qSporePatches[#w.qSporePatches+1]=p
      return p
    end
    -- Landing inside a cloud leaves its center and wind budget untouched.
    for _,key in ipairs({fly,bounce}) do
      prepare(key,130)
      local patch=cloud(16,0,12)
      local x,y=patch.x,patch.y
      local c=windup(a,key,1,.34)
      for tick=1,45 do S.step(w,dt,{}) end
      assert(c.released and patch.x==x and patch.y==y and patch.windTravel==12,key)
    end
    prepare(lance,130)
    local open,blocked,capped=cloud(14,0),cloud(24,0),cloud(0,16,59.75)
    w.walls={{x=a.x+20,y=a.y-20,w=2,h=40}}
    cast(a,lance,1);S.step(w,dt,{})
    local push=assert(w.projectiles[1]).distance*.7
    assert(push>0 and math.abs(open.x-a.x-14-push)<1e-8 and blocked.windTravel==0)

    assert(capped.x==a.x+.25 and capped.windTravel==60)

    -- Force a successful fan roll. Both destinations are dry grass, but
    -- only the first is on the same side of the thin wall as the fire.
    prepare(lance,130)
    local cells,fires,rng=surface.cells,surface.fires,surface.rng
    surface.cells,surface.fires,surface.rng={},{},{random=function() return 0 end}
    a.x,a.y=surface:center(surface:index(a.x,a.y))
    local x,y=a.x+32,a.y
    local fire=surface:cell(surface:index(x,y),true)
    fire.burn,fire.burnGeneration,fire.owner,fire.burnCastId=true,0,a,7
    local near=surface:cell(surface:index(x+8,y),true)
    local far=surface:cell(surface:index(x+16,y),true)
    near.grassTeam,far.grassTeam=a.team,a.team
    w.walls={{x=x+10,y=y-12,w=1,h=24}}
    shot(a,lance,32,1)
    surface:wind(dt)
    assert(near.burn and near.burnGeneration==1 and near.owner==a and not far.burn)
    surface.cells,surface.fires,surface.rng=cells,fires,rng

    prepare(vacuum,130)
    local x,y=surface:center(surface:index(a.x+18,a.y))
    local u,v=surface:center(surface:index(a.x-16,a.y))
    surface:webPatch(x,y,1);surface:webPatch(u,v,1)
    assert(surface:at(x,y).web and surface:at(u,v).web)
    w.walls={{x=a.x+9,y=a.y-18,w=2,h=36}}
    cast(a,vacuum,1);S.step(w,dt,{})
    assert(surface:at(x,y).web and not (surface:at(u,v) or {}).web and b.hp==1000)
    prepare(vacuum,130)
    cast(a,vacuum,1);S.step(w,dt,{})
    assert(not (surface:at(x,y) or {}).web)
    w.qSporePatches,w.rngState=patches,seed
    a.statuses,b.statuses={},{}
    b.hp,b.maxHP,b.battler=hp,maxHP,battler
    S.setSpecies(w,a,8);S.setSpecies(w,b,21)
    print("PASS Flying timing, Gust cooldown, stationary clouds on landing, Aeroblast and Vacuum-Cut")
  end

  do
    local hp,maxHP,battler,seed=b.hp,b.maxHP,b.battler,w.rngState
    local leaf,aroma,petals="153:MOVE_RAZOR_LEAF","045:MOVE_AROMATHERAPY","192:MOVE_PETAL_DANCE"
    local g=s.surfaces
    local cells,webs=g.cells,g.webCount
    g.cells,g.webCount={},0
    b.battler=State.makeBattler(individual(7,16),"enemy")
    S.setSpecies(w,b,7)
    local function prepare(key,gap)
      reset(gap)
      rocks.clear(w)
      S.setSpecies(w,a,tonumber(key:sub(1,3)))
      a.statuses,b.statuses={},{}
      a.x,a.y=g:center(g:index(w.w*.4,w.h*.47))
      b.x,b.y=a.x+gap,a.y
      b.hp,b.maxHP=1000,1000
    end
    for _,row in ipairs({{"043:MOVE_ABSORB",20,.075,.25},{"002:MOVE_GIGA_DRAIN",35,.13,.34},
        {"182:MOVE_MAGICAL_LEAF",49,.085,.265},{leaf,48,.09,.28},
        {"003:MOVE_FRENZY_PLANT",24,.145,.365}}) do
      local key=row[1]
      prepare(key,row[2])
      cast(a,key,1)
      for _=1,90 do S.step(w,dt,{});if b.hp<1000 then break end end
      assert(b.hp<1000 and s.hitLag==row[3] and b.hurt==row[4],key)
    end
    w.finishers={}
    prepare(petals,21)
    cast(a,petals,1)
    local hits=0
    for _=1,85 do
      local before=b.hp
      S.step(w,dt,{})
      if b.hp<before then
        hits=hits+1
        assert(s.hitLag==(hits==3 and .125 or .065) and b.hurt==(hits==3 and .335 or .22))
      end
    end
    assert(hits==3)

    -- Place contact one pixel into a 20 px tick. Moving just the distance
    -- already flown across the threshold must change both web and hedge cuts.
    for _,distance in ipairs({78.5,79.5}) do
      prepare(leaf,135)
      local x,y=a.x+32,a.y
      local web=g:cell(g:index(x,y),true)
      web.web=true;g.webCount=1
      local hedge={x=x+9,y=y,r=8,hp=2,material="hedge",breakable=true}
      w.solidBodies={hedge}
      local p=shot(a,leaf,32,1)
      p.range,p.distance=160,distance
      S.step(w,dt,{})
      assert(#w.projectiles==0 and math.abs(p.distance-distance-1)<.001)
      if distance<79 then
        assert(hedge.hp==1 and web.web and #w.solidBodies==1)
      else
        assert(hedge.hp==0 and not web.web and g.webCount==0 and #w.solidBodies==0)
      end
    end

    prepare(aroma,120)
    local function sludge(offset)
      local c=g:cell(g:index(a.x+offset,a.y),true)
      c.sludge,c.sludgeSkin,c.sludgeCastId=b,{team=b.team,expires=w.time+2},87
      return c
    end
    local near,frozen,far,blocked=sludge(24),sludge(16),sludge(48),sludge(-24)
    frozen.ice=true
    w.walls={{x=a.x-16,y=a.y-16,w=2,h=32}}
    a.statuses.poison={remaining=5,ticks=0,elapsed=0}
    cast(a,aroma,1);S.step(w,dt,{})
    assert(not a.statuses.poison and not near.sludge and not near.sludgeSkin and not near.sludgeCastId)
    assert(frozen.sludge and far.sludge and blocked.sludge)
    g.cells,g.webCount=cells,webs
    b.hp,b.maxHP,b.battler,w.rngState=hp,maxHP,battler,seed
    a.statuses,b.statuses={},{}
    S.setSpecies(w,a,8);S.setSpecies(w,b,21)
    print("PASS Grass impacts, Petal Dance finisher, Razor Leaf swept threshold and Aromatherapy cleanup")
  end

  do
    local hp,maxHP,battler,seed=b.hp,b.maxHP,b.battler,w.rngState
    local g=s.surfaces
    local cells,webs=g.cells,g.webCount
    g.cells,g.webCount={},0
    b.battler=State.makeBattler(individual(7,16),"enemy")
    S.setSpecies(w,b,7)
    local function prepare(key,gap)
      reset(gap)
      w.beams={}
      rocks.clear(w)
      S.setSpecies(w,a,tonumber(key:sub(1,3)))
      a.statuses,b.statuses={},{}
      a.x,a.y=g:center(g:index(w.w*.4,w.h*.47))
      b.x,b.y=a.x+gap,a.y
      b.hp,b.maxHP=1000,1000
    end
    local tackle,quick,cut,stomp="019:MOVE_TACKLE","025:MOVE_QUICK_ATTACK","123:MOVE_CUT","077:MOVE_STOMP"
    for _,row in ipairs({{tackle,35,.085,.25},{cut,22,.105,.29},{"039:MOVE_POUND",23,.095,.26},
        {quick,43,.07,.235},{stomp,23,.145,.5},{"214:MOVE_HORN_ATTACK",32,.115,.32},
        {"121:MOVE_SWIFT",60,.085,.265}}) do
      local key=row[1]
      prepare(key,row[2])
      cast(a,key,1)
      for _=1,90 do S.step(w,dt,{});if b.hp<1000 then break end end
      assert(b.hp<1000 and s.hitLag>=row[3] and b.hurt==row[4],key)
    end
    do
      local B=module("kernel").behaviors
      local beam,spin="149:MOVE_HYPER_BEAM","237:MOVE_RAPID_SPIN"
      local oldHP,oldTraps=a.hp,w.rosterSpikes
      w.rosterSpikes={}
      for _,row in ipairs({{beam,90,.19,.46},{spin,24,.085,.255},
          {"059:MOVE_EXTREMESPEED",46,.105,.30},{"143:MOVE_BODY_SLAM",27,.135,.36},
          {"128:MOVE_DOUBLE_EDGE",35,.15,.40},{"020:MOVE_HYPER_FANG",22,.11,.30},
          {"052:MOVE_PAY_DAY",55,.075,.24}}) do
        local key=row[1]
        prepare(key,row[2]);cast(a,key,1)
        for _=1,90 do S.step(w,dt,{});if b.hp<1000 then break end end
        assert(b.hp<1000 and s.hitLag>=row[3] and b.hurt==row[4],key)
        if key==beam then assert(a.statuses.recharging and w.oContactMoves.recovering(w,a)) end
      end
      prepare("137:MOVE_TRI_ATTACK",70)
      cast(a,"137:MOVE_TRI_ATTACK",1)
      for i=1,3 do
        local before=b.hp
        s.hitLag=0
        for _=1,90 do S.step(w,dt,{});if b.hp<before then break end end
        assert(b.hp<before and s.hitLag>=(i==3 and .105 or .05) and b.hurt==(i==3 and .31 or .25))
      end

      -- The leading edge takes 200 ms to reach 224 px. Targets outside
      -- the old range can be hit, but never before it reaches them.
      prepare(beam,190)
      cast(a,beam,1)
      for _=1,12 do S.step(w,dt,{}) end
      local ray=assert(w.beams[1])
      assert(math.abs(ray.length-112)<.001 and b.hp==1000 and s.hitLag==0)
      for _=1,12 do S.step(w,dt,{}) end
      assert(math.abs(ray.length-224)<.001 and b.hp<1000 and ray.hits[b.id])
      local hpAfter=b.hp
      b.invulnerable=0
      for _=1,12 do S.step(w,dt,{}) end
      assert(b.hp==hpAfter and ray.length==224)

      -- Moving into the wake cannot trigger a late contact.
      prepare(beam,80)
      b.y=b.y+55
      cast(a,beam,1)
      for _=1,14 do S.step(w,dt,{}) end
      b.y=a.y
      for _=1,26 do S.step(w,dt,{}) end
      assert(b.hp==1000 and s.hitLag==0)

      -- An interrupted windup costs no recharge. After firing, losing the
      -- attack pose cannot bypass the lock, even when the ray missed.
      prepare(beam,100)
      local c=windup(a,beam,1,.12)
      S.step(w,dt,{})
      assert(not c.released and not a.statuses.recharging)
      B.interrupt(a)
      S.step(w,dt,{})
      assert(not a.statuses.recharging and not a.attack and a.cooldowns[beam]<=1)
      prepare(beam,100)
      b.y=b.y+60
      c=cast(a,beam,1)
      assert(c.release==.65 and math.abs(a.cooldowns[beam]-8.25)<1e-8)
      S.step(w,dt,{})
      assert(b.hp==1000 and s.hitLag==0 and a.statuses.recharging.remaining==1)
      B.interrupt(a)
      assert(not a.attack and a.cooldowns[beam]>8)
      local x=a.x
      assert(w.oContactMoves.recovering(w,a) and not S.dodge(w,a,1,0))
      assert(not S.attack(w,a,"149:MOVE_DRAGON_CLAW",x+40,a.y))
      for _=1,119 do S.step(w,dt,{[a.id]={mx=1}}) end
      assert(a.x==x and a.statuses.recharging)
      S.step(w,dt,{[a.id]={mx=1}})
      assert(a.x>x and not a.statuses.recharging and a.cooldowns[beam]>6)
      assert(S.attack(w,a,"149:MOVE_DRAGON_CLAW",x+40,a.y))

      -- A single shot cannot tunnel through cover it just destroyed.
      for _,material in ipairs({"stone","ice","hedge"}) do
        prepare(beam,105)
        local function block(dx)
          return {x=a.x+dx,y=a.y,r=9,material=material,hp=2,maxHp=2,breakable=true,
            life=8,remaining=8,expiresAt=w.time+8}
        end
        local front,back=block(45),block(76)
        w.solidBodies=material=="ice" and {front} or {back,front}
        cast(a,beam,1);S.step(w,dt,{})
        assert(front.hp==2 and w.beams[1].length<20)
        for _=1,18 do S.step(w,dt,{}) end
        assert(front.hp==0 and #w.solidBodies==(material=="ice" and 0 or 1) and back.hp==2)
        assert(b.hp==1000 and a.statuses.recharging)
        assert(w.beams[#w.beams].length<45)
      end

      -- A whiff still clears the open side. Neither friendly traps nor
      -- hazards beyond the spin or behind the wall are touched.
      prepare(spin,115)
      local function trap(owner,dx,dy) return {owner=owner,x=a.x+dx,y=a.y+dy} end
      local friendly,hidden,far=trap(a,0,-22),trap(b,22,0),trap(b,0,27)
      w.rosterSpikes={friendly,trap(b,-24,0),hidden,far}
      g:webPatch(a.x+16,a.y,1);g:webPatch(a.x-16,a.y,1)
      w.walls={{x=a.x+10,y=a.y-16,w=1,h=32}}
      cast(a,spin,1);S.step(w,dt,{})
      assert(g:at(a.x+16,a.y).web and not (g:at(a.x-16,a.y) or {}).web)
      local left=w.rosterSpikes
      assert(#left==3 and left[1]==friendly and left[2]==hidden and left[3]==far)
      assert(s.hitLag==0 and b.hp==1000)
      g.cells,g.webCount={},0
      a.hp,w.rosterSpikes=oldHP,oldTraps
      print("PASS Hyper Beam recharge and cover, Rapid Spin hazard clearing and eight Normal impacts")
    end
    do
      local oldTraps=w.rosterSpikes
      w.rosterSpikes={}
      local drill,bash,bomb,cannon="112:MOVE_HORN_DRILL","009:MOVE_SKULL_BASH","113:MOVE_EGG_BOMB","091:MOVE_SPIKE_CANNON"
      for _,row in ipairs({{drill,25,.17,.42},{bash,42,.16,.39},{bomb,62,.12,.32},
          {"082:MOVE_SONICBOOM",62,.095,.26},{"104:MOVE_HEADBUTT",24,.10,.27},{"053:MOVE_FAKE_OUT",21,.085,.24},
          {"057:MOVE_THRASH",22,.075,.305,.155,.37},{cannon,32,.05,.20,.11,.32}}) do
        local key=row[1]
        prepare(key,row[2])
        a.rollEndedAt=nil
        cast(a,key,1)
        for i=1,row[5] and 3 or 1 do
          local before=b.hp
          s.hitLag=0
          for _=1,120 do S.step(w,dt,{});if b.hp<before then break end end
          local n=i==3 and 5 or 3
          assert(b.hp<before and s.hitLag>=row[n] and math.abs(b.hurt-row[n+1])<1e-6,
            key.." hit "..i.." hp "..b.hp.." pause "..s.hitLag.." stun "..b.hurt)
        end
      end
      assert(#w.rosterSpikes==0)
      for _,material in ipairs({"stone","ice","hedge"}) do
        prepare(drill,40)
        local cover={x=a.x+22,y=a.y,r=8,material=material,hp=2,maxHp=2,breakable=true,
          life=8,remaining=8,expiresAt=w.time+8}
        w.solidBodies={cover}
        cast(a,drill,1)
        for _=1,20 do S.step(w,dt,{}) end
        assert(cover.hp==0 and #w.solidBodies==0 and b.hp==1000,material)
      end
      prepare(bash,42)
      w.walls={{x=b.x+b.r+4,y=b.y-16,w=4,h=32}}
      cast(a,bash,1)
      for _=1,30 do S.step(w,dt,{});if b.hurt>.39 then break end end
      assert(b.hurt>.5 and b.hurt<=.59+1e-6 and not b.knockback,"Skull Bash wall stagger")

      -- An egg detonating against a wall clears only the near side.
      prepare(bomb,100)
      g.cells,g.webCount={},0
      g:webPatch(a.x+40,a.y,1);g:webPatch(a.x+56,a.y,1)
      w.walls={{x=a.x+48,y=a.y-24,w=2,h=48}}
      cast(a,bomb,1)
      for _=1,80 do S.step(w,dt,{}) end
      assert(b.hp==1000 and not (g:at(a.x+40,a.y) or {}).web and g:at(a.x+56,a.y).web)
      g.cells,g.webCount={},0

      -- One temporary cluster, only from a clean third miss. It obeys
      -- ordinary team rules, is consumed once and never ages other Spikes.
      local function volley(blocked)
        prepare(cannon,60)
        b.y=a.y+50
        if blocked then w.walls={{x=a.x+45,y=a.y-32,w=2,h=64}} end
        cast(a,cannon,1)
        for _=1,230 do S.step(w,dt,{}) end
        assert(#w.projectiles==0 and b.hp==1000)
      end
      volley(true);assert(#w.rosterSpikes==0)
      volley(false);assert(#w.rosterSpikes==1)
      local p=w.rosterSpikes[1]
      assert(p.owner==a and p.expiresAt>w.time+2.6 and p.expiresAt<w.time+3)
      a.x,a.y=p.x,p.y
      S.step(w,dt,{});assert(#w.rosterSpikes==1)
      a.x=a.x-60;b.x,b.y=p.x,p.y
      S.step(w,dt,{});assert(#w.rosterSpikes==0 and b.hp<1000)
      volley(false)
      local permanent={owner=a,x=a.x,y=a.y}
      table.insert(w.rosterSpikes,permanent)
      for _=1,361 do S.step(w,dt,{}) end
      assert(#w.rosterSpikes==1 and w.rosterSpikes[1]==permanent)
      w.rosterSpikes=oldTraps
      print("PASS Eight Normal attacks, wall stagger, cover, web blast and spent cannon spikes")
    end
    local whip="007:MOVE_TAIL_WHIP"
    prepare(whip,27)
    cast(a,whip,1);S.step(w,dt,{})
    assert(b.statuses.exposed and b.hp==1000 and s.hitLag==0)

    -- Both attacks move on a miss. Only Quick Attack returns to its starting point.
    for _,key in ipairs({tackle,quick}) do
      prepare(key,120)
      local x,peak=a.x,0
      cast(a,key,1)
      for _=1,60 do S.step(w,dt,{});peak=math.max(peak,a.x-x) end
      assert(peak>=9 and math.abs(a.x-x-(key==tackle and 9 or 0))<.001 and s.hitLag==0,key)
    end

    -- Cut reaches behind the user, but cover still protects a web.
    prepare(cut,120)
    local function patch(offset)
      return g:cell(g:index(a.x+offset,a.y),true)
    end
    local front,back=patch(16),patch(-16)
    front.web,back.web,g.webCount=true,true,2
    w.walls={{x=a.x+8,y=a.y-18,w=2,h=36}}
    cast(a,cut,1);S.step(w,dt,{})
    assert(front.web and not back.web and g.webCount==1 and s.hitLag==0)

    -- Stomp breaks surface ice in the forward sector and restores the puddle.
    prepare(stomp,120)
    front,back=patch(16),patch(-16)
    front.ice,front.wetUnderIce,back.ice=true,true,true
    cast(a,stomp,1);S.step(w,dt,{})
    assert(not front.ice and front.wet and back.ice and s.hitLag==0)

    do
      local wide,gentle="123:MOVE_WIDE_SLASH","083:MOVE_FALSE_SWIPE"
      for _,row in ipairs({
          {wide,.13,.32},{gentle,.085,.25},{"115:MOVE_DIZZY_PUNCH",.15,.365},{"099:MOVE_VICEGRIP",.13,.295},
          {"107:MOVE_COMET_PUNCH",.075,.305,.15,.37},{"015:MOVE_FURY_ATTACK",.055,.265,.12,.315},
          {"052:MOVE_FURY_SWIPES",.06,.205,.115,.30},{"035:MOVE_DOUBLESLAP",.065,.305,.125,.32}}) do
        local key=row[1]
        prepare(key,22)
        cast(a,key,1)
        local hits=0
        for tick=1,160 do
          local hp=b.hp
          s.hitLag=0
          S.step(w,dt,{})
          if b.hp<hp then
            hits=hits+1
            local i=hits==3 and 4 or 2
            assert(s.hitLag>=row[i] and math.abs(b.hurt-row[i+1])<1e-6,key.." contact "..hits)
          end
        end
        assert(hits==(row[4] and 3 or 1),key)
      end

      -- A shot can be cut on the same tick as a body hit, including at the
      -- edge of the arc. The other shot keeps coming even on the next tick.
      prepare(wide,24)
      local far=shot(b,"007:MOVE_WATER_GUN",34,-1)
      local near=shot(b,"007:MOVE_WATER_GUN",19,-1)
      near.y=near.y+14
      far.speed,near.speed=120,120
      local swing=cast(a,wide,1)
      S.step(w,dt,{})
      assert(near.ended=="clash" and swing.cutShot and b.hp<1000 and not far.ended)
      S.step(w,dt,{})
      assert(not far.ended)
      prepare(wide,84)
      local behind=shot(b,"007:MOVE_WATER_GUN",-20,1)
      local leaving=shot(b,"007:MOVE_WATER_GUN",19,1)
      local own=shot(a,"007:MOVE_WATER_GUN",24,-1)
      local hidden=shot(b,"007:MOVE_WATER_GUN",30,-1)
      behind.speed,own.speed,leaving.speed=120,120,120
      own.y,leaving.y=a.y+8,a.y-16
      w.walls={{x=a.x+26,y=a.y-30,w=1,h=60}}
      swing=cast(a,wide,1)
      S.step(w,dt,{})
      assert(not swing.cutShot and not behind.ended and leaving.ended~="clash"
        and own.ended~="clash" and hidden.ended=="terrain")
      prepare(wide,84)
      swing=cast(a,wide,1)
      local first=shot(b,"007:MOVE_WATER_GUN",24,-1)
      local second=shot(b,"007:MOVE_WATER_GUN",29,-1)
      first.speed,second.speed=120,120
      for i=1,4 do S.step(w,dt,{}) end
      assert(first.ended=="clash" and not second.ended and swing.hadHit)

      for _,key in ipairs({gentle,cut}) do
        for _,frozen in ipairs({false,true}) do
          prepare(key,22)
          if key==gentle then b.hp=2 end
          if frozen then b.statuses.freeze={remaining=2,elapsed=0,ticks=0}
          else b.sleep=2 end
          cast(a,key,1)
          S.step(w,dt,{})
          local remaining=frozen and b.statuses.freeze and b.statuses.freeze.remaining or b.sleep
          if key==gentle then assert(b.hp==1 and remaining<2 and remaining>1.98)
          else assert(b.hp<1000 and remaining==0) end
          b.sleep=0
        end
      end
      print("PASS close strikes, combo finishers, Wide Slash interception and False Swipe preservation")
    end

    do
      local voice,screech="040:MOVE_HYPER_VOICE","052:MOVE_SCREECH"
      local snore,uproar="143:MOVE_SNORE","084:MOVE_UPROAR"
      for _,row in ipairs({{voice,.16,.36},{snore,.11,.275},{uproar,.125,.31}}) do
        local key=row[1]
        prepare(key,28)
        if key==snore then
          assert(not S.attack(w,a,key,a.x+100,a.y+a.emitterY,{}))
          a.sleep=3
        end
        cast(a,key,1);S.step(w,dt,{})
        assert(b.hp<1000 and s.hitLag>=row[2] and b.hurt==row[3],key)
        if key==snore then
          assert(a.sleep>0 and b.statuses.stun.remaining==.35)
          a.sleep=0
        elseif key==uproar then assert(a.statuses.sleepless) end
        prepare(key,105)
        if key==snore then a.sleep=3 end
        cast(a,key,1);S.step(w,dt,{})
        assert(b.hp==1000 and not b.statuses.stun and s.hitLag==0)
        if key==uproar then assert(a.statuses.sleepless) end
        a.sleep=0
      end

      -- All visibility checks use the same cover, including a second block
      -- in the shadow of the first, whichever one appears first in the list.
      local function block(x,y,material)
        local body={x=a.x+x,y=a.y+y,r=7,material=material or "ice",breakable=true,hp=2,maxHp=2}
        w.solidBodies[#w.solidBodies+1]=body
        return body
      end
      for _,reverse in ipairs({true,false}) do
        prepare(voice,71)
        local first,second=block(30,0),block(50,0)
        if reverse then w.solidBodies={second,first} end
        local flank,behind,stone=block(45,24),block(-32,0),block(43,-24,"stone")
        cast(a,voice,1);S.step(w,dt,{})
        assert(first.hp==0 and flank.hp==0 and second.hp==2 and behind.hp==2 and stone.hp==2)
        assert(b.hp==1000 and s.hitLag==0)
      end
      prepare(voice,64)
      local outside=block(24,39)
      local far=block(95,0)
      local covered=block(52,0)
      w.walls={{x=a.x+28,y=a.y-10,w=2,h=20}}
      cast(a,voice,1);S.step(w,dt,{})
      assert(outside.hp==2 and far.hp==2 and covered.hp==2 and b.hp==1000)

      for _,guard in ipairs({"mist","protect","safeguard","none"}) do
        prepare(screech,32)
        b.statuses.reflect={remaining=7,multiplier=.5,pulse=0}
        b.statuses.light_screen={remaining=7,multiplier=.5}
        if guard~="none" then b.statuses[guard]={remaining=1} end
        cast(a,screech,1);S.step(w,dt,{})
        assert(b.hp==1000 and s.hitLag==0 and b.statuses.light_screen)
        if guard=="none" then assert(not b.statuses.reflect and b.statuses.exposed.stages==2)
        else assert(b.statuses.reflect and not b.statuses.exposed,guard) end
      end
      print("PASS Sound attacks, sleep gate, covered cone, ice shatter and guarded Reflect")
    end

    do
      local brick,focus,low="004:MOVE_BRICK_BREAK","143:MOVE_FOCUS_PUNCH","066:MOVE_LOW_KICK"
      for _,row in ipairs({{"056:MOVE_KARATE_CHOP",.10,.275},{low,.105,.30},
          {"107:MOVE_MACH_PUNCH",.075,.235},{"068:MOVE_CROSS_CHOP",.145,.355},
          {brick,.11,.30},{focus,.17,.42}}) do
        local key=row[1]
        prepare(key,23)
        cast(a,key,1);S.step(w,dt,{})
        assert(b.hp<1000 and s.hitLag>=row[2] and b.hurt==row[3],key)
      end

      local function screens(blocked)
        prepare(brick,23)
        b.statuses.reflect={remaining=7,multiplier=.5,pulse=0}
        b.statuses.light_screen={remaining=7,multiplier=.5}
        b.statuses.barrier={remaining=7,layers=2}
        if blocked then b.statuses.protect={remaining=1} end
        cast(a,brick,1);S.step(w,dt,{})
      end
      screens(true)
      assert(b.hp==1000 and b.statuses.reflect and b.statuses.light_screen and b.statuses.barrier.layers==2)
      screens(false)
      assert(b.hp<1000 and not b.statuses.reflect and not b.statuses.light_screen and b.statuses.barrier.layers==1)

      -- Keep the armored move outside the simultaneous-strike window.
      prepare(focus,24)
      S.setSpecies(w,b,66)
      windup(b,low,-1,.12)
      assert(S.startupArmored(w,b))
      cast(a,focus,1);S.step(w,dt,{})
      assert(not b.attack and b.hurt==.42 and b.hp<1000)
      S.setSpecies(w,b,7)

      local function combo(key,pauses,stuns,late)
        prepare(key,late and 100 or 24)
        local c=cast(a,key,1)
        local amounts={}
        for tick=1,76 do
          if late and tick==42 then b.x=a.x+24 end
          local before=b.hp
          s.hitLag=0
          S.step(w,dt,{})
          if b.hp<before then
            local i=c.pulse+1
            assert(not amounts[i] and s.hitLag==pauses[i] and math.abs(b.hurt-stuns[i])<1e-7,key)
            amounts[i]=before-b.hp
          end
        end
        return amounts
      end
      local pair=combo("106:MOVE_DOUBLE_KICK",{.075,.12},{.305,.31})
      assert(pair[1] and pair[2])
      local triple="237:MOVE_TRIPLE_KICK"
      local pauses,stuns={.06,.06,.125},{.25,.25,.325}
      local all=combo(triple,pauses,stuns)
      local late=combo(triple,pauses,stuns,true)
      assert(all[1]<all[2] and all[2]<all[3])
      assert(not late[1] and not late[2] and late[3]==all[3])
      print("PASS Fighting impacts, screens, armored startup and kick power by swing")
    end
    do
      local toss,smash,power="057:MOVE_SEISMIC_TOSS","074:MOVE_ROCK_SMASH","031:MOVE_SUPERPOWER"
      for _,row in ipairs({{smash,.10,.28},{power,.16,.365},{"107:MOVE_SKY_UPPERCUT",.135,.355},
          {"237:MOVE_ROLLING_KICK",.105,.285},{"106:MOVE_JUMP_KICK",.115,.305},
          {"106:MOVE_HI_JUMP_KICK",.155,.385},{"068:MOVE_DYNAMICPUNCH",.17,.4}}) do
        local key=row[1]
        prepare(key,23)
        cast(a,key,1);S.step(w,dt,{})
        assert(b.hp<1000 and s.hitLag>=row[2] and b.hurt==row[3],key)
      end
      prepare(power,23)
      w.walls={{x=b.x+b.r+4,y=a.y-15,w=3,h=30}}
      cast(a,power,1)
      for _=1,8 do S.step(w,dt,{}) end
      assert(not b.knockback and b.hurt>.45 and b.x<=a.x+27.01)

      local saved=w.rosterSpikes
      prepare(smash,90)
      local function trap(owner,x,y) return {x=a.x+x,y=a.y+y,owner=owner} end
      local friendly,side,back,far=trap(a,21,0),trap(b,19,13),trap(b,-19,0),trap(b,38,0)
      local short=trap(b,22,2)
      short.expiresAt=w.time+3
      w.rosterSpikes={friendly,trap(b,18,0),side,short,back,far}
      cast(a,smash,1);S.step(w,dt,{})
      local left=w.rosterSpikes
      assert(#left==4 and left[1]==friendly and left[2]==side and left[3]==back and left[4]==far)
      assert(b.hp==1000 and s.hitLag==0)
      prepare(smash,90)
      w.rosterSpikes={trap(b,23,0)}
      w.walls={{x=a.x+14,y=a.y-10,w=2,h=20}}
      cast(a,smash,1);S.step(w,dt,{})
      assert(#w.rosterSpikes==1)
      w.rosterSpikes=saved

      -- A block stops the throw. The landing breaks it and exposed cover
      -- to the side but cannot reach through it to a second block.
      prepare(toss,23)
      local function block(x,y,material)
        local body={x=a.x+x,y=a.y+y,r=4,material=material,breakable=true,hp=2,maxHp=2}
        w.solidBodies[#w.solidBodies+1]=body
        return body
      end
      local front=block(62,0,"ice")
      local hidden=block(71,0,"stone")
      local flank=block(62-b.r-4,16,"hedge")
      local outside=block(62-b.r-4,27,"stone")
      cast(a,toss,1);S.step(w,dt,{})
      assert(b.toss and b.toss.duration==.31 and b.hp==1000)
      for _=1,40 do S.step(w,dt,{});if not b.toss then break end end
      assert(not b.toss and b.hp<1000 and s.hitLag>=.155 and b.hurt==.315)
      assert(front.hp==0 and hidden.hp==2 and flank.hp==0 and outside.hp==2)
      prepare(toss,23)
      local safe=block(62,0,"stone")
      b.statuses.protect={remaining=1}
      cast(a,toss,1)
      for _=1,45 do S.step(w,dt,{}) end
      assert(not b.toss and b.hp==1000 and safe.hp==2)
      print("PASS Heavy Fighting contacts, wall stun, directed Spikes clearing and Seismic Toss cover")
    end
    do
      local strength,cut,gift="068:MOVE_STRENGTH","099:MOVE_GUILLOTINE","225:MOVE_PRESENT"
      local previousHP=a.hp
      local function cover(d,material)
        local body={x=a.x+d,y=a.y,r=7,material=material,breakable=true,hp=2,maxHp=2}
        w.solidBodies[#w.solidBodies+1]=body
        return body
      end
      for _,row in ipairs({{cut,22,.18,.43},{"004:MOVE_SCRATCH",21,.07,.23},
          {strength,27,.14,.34},{"020:MOVE_SUPER_FANG",23,.125,.32},
          {"128:MOVE_TAKE_DOWN",39,.14,.4},{"129:MOVE_FLAIL",21,.095,.28},
          {gift,50,.105,.29}}) do
        local key=row[1]
        prepare(key,row[2])
        a.hp=a.maxHP
        cast(a,key,1)
        for tick=1,90 do S.step(w,dt,{});if b.hp<1000 then break end end
        assert(b.hp<1000 and s.hitLag>=row[3] and b.hurt==row[4],key)
        assert(#w.gifts==0)
      end
      a.hp=previousHP

      local seeds="103:MOVE_BARRAGE"
      prepare(seeds,33)
      cast(a,seeds,1)
      local count=0
      for tick=1,140 do
        local hp=b.hp
        s.hitLag=0
        S.step(w,dt,{})
        if b.hp<hp then
          count=count+1
          assert(b.hurt==(count==4 and .31 or .20))
          assert(s.hitLag>=(count==4 and .115 or .045))
        end
      end
      assert(count==4 and b.x>a.x+33)

      -- A direct Strength still chips. Only an actual collision shatters
      -- cover, and a second piece behind the first remains protected.
      for _,row in ipairs({{strength,"stone",1},{cut,"stone",1},{cut,"hedge",0}}) do
        prepare(row[1],84)
        local front=cover(24,row[2])
        cast(a,row[1],1)
        for tick=1,22 do S.step(w,dt,{}) end
        assert(b.hp==1000 and front.hp==row[3],row[1])
      end
      prepare(strength,27)
      local first,second=cover(65,"ice"),cover(85,"stone")
      cast(a,strength,1)
      for tick=1,25 do S.step(w,dt,{});if first.hp==0 then break end end
      assert(first.hp==0 and second.hp==2 and not b.knockback and b.hurt>.4)
      assert(math.abs(b.x-(first.x-first.r-b.r))<.1)

      prepare(gift,90)
      cover(40,"stone")
      cast(a,gift,1)
      for tick=1,55 do S.step(w,dt,{}) end
      assert(#w.projectiles==0 and #w.gifts==0 and b.hp==1000)
      local function drop()
        prepare(gift,70)
        b.y=b.y+50
        cast(a,gift,1)
        for tick=1,160 do S.step(w,dt,{});if #w.gifts>0 then break end end
        local p=assert(w.gifts[1])
        assert(#w.gifts==1 and math.abs(p.expiresAt-w.time-3)<.001 and p.stamina==18)
        return p
      end
      local p=drop()
      b.x,b.y,b.stamina=p.x,p.y,b.maxStamina
      w.stepRevisions(dt)
      assert(#w.gifts==1)
      b.stamina=50
      w.stepRevisions(dt);w.stepRevisions(dt)
      assert(#w.gifts==0 and b.stamina==68)
      p=drop()
      a.x,a.y,a.stamina=p.x,p.y,a.maxStamina-5
      w.stepRevisions(dt)
      assert(#w.gifts==0 and a.stamina==a.maxStamina)
      p=drop()
      p.expiresAt=w.time
      b.x,b.y,b.stamina=p.x,p.y,10
      w.stepRevisions(dt)
      assert(#w.gifts==0 and b.stamina==10)
      print("PASS Normal impacts, Barrage finisher, hedge cut, Strength collision and contested gifts")
    end
    do
      local slash,slam,vital="123:MOVE_SLASH","149:MOVE_SLAM","068:MOVE_VITAL_THROW"
      local punch,kick="107:MOVE_MEGA_PUNCH","106:MOVE_MEGA_KICK"
      local oldHP,slot,held=a.hp,a.moves[1],a.unionHeld
      local function obstacle(dx,material)
        local p={x=a.x+dx,y=a.y,r=6,material=material,breakable=true,hp=2,maxHp=2}
        w.solidBodies[#w.solidBodies+1]=p
        return p
      end
      for _,row in ipairs({{slash,.09,.265},{slam,.14,.35},{"062:MOVE_SUBMISSION",.125,.325},
          {"067:MOVE_REVENGE",.13,.36},{"214:MOVE_REVERSAL",.11,.29}}) do
        local key=row[1]
        prepare(key,22);a.hp=a.maxHP
        local c=cast(a,key,1)
        S.step(w,dt,{})
        assert(b.hp<1000 and s.hitLag>=row[2] and b.hurt==row[3],key)
        if c.reversalPower then assert(c.reversalPower==20 and b.knockback.distance==5) end
      end
      prepare("214:MOVE_REVERSAL",22);a.hp=1
      local low=cast(a,"214:MOVE_REVERSAL",1)
      S.step(w,dt,{})
      assert(low.reversalPower==200 and b.knockback.distance==32)
      a.hp=oldHP

      -- Releasing even one tick early leaves the block chipped.
      local function charge(key,ticks)
        a.moves[1],a.unionHeld=key,{leftshoulder=true}
        assert(S.attack(w,a,key,a.x+100,a.y+a.emitterY,{}))
        local c=a.attack
        for i=1,ticks do S.step(w,dt,{}) end
        assert(not c.released and (c.megaCharge==1)==(ticks==150))
        a.unionHeld.leftshoulder=false
        S.step(w,dt,{})
        assert(c.released)
      end
      for _,key in ipairs({punch,kick}) do
        for _,ticks in ipairs({149,150}) do
          prepare(key,100)
          local front=obstacle(key==punch and 21 or 42,"stone")
          charge(key,ticks)
          for i=1,25 do S.step(w,dt,{}) end
          assert(front.hp==(ticks==150 and 0 or 1) and b.hp==1000,key)
        end
        for _,ticks in ipairs({0,150}) do
          prepare(key,19)
          charge(key,ticks)
          local stop=(key==punch and .085 or .1)+.075*ticks/150
          assert(b.hp<1000 and s.hitLag>=stop-1e-6 and b.hurt==(key==punch and .25 or .3),key)
        end
      end
      a.moves[1],a.unionHeld=slot,held

      for _,key in ipairs({slash,slam}) do
        prepare(key,100)
        local kind=key==slash and "web" or "ice"
        for _,dx in ipairs({-16,16,32}) do
          if key==slash then g:webPatch(a.x+dx,a.y,1) else g:freeze(a.x+dx,a.y,1) end
        end
        w.walls={{x=a.x+24,y=a.y-16,w=1,h=32}}
        cast(a,key,1);S.step(w,dt,{})
        assert(g:at(a.x-16,a.y)[kind] and not (g:at(a.x+16,a.y) or {})[kind] and g:at(a.x+32,a.y)[kind])
        g.cells,g.webCount={},0
      end
      for _,boost in ipairs({false,true}) do
        prepare(slash,80)
        local hedge=obstacle(24,"hedge")
        if boost then w.onDodgeEvade(a,b,w.library.moves[tackle],{key=tackle}) end
        local c=cast(a,slash,1);S.step(w,dt,{})
        assert(hedge.hp==(boost and 0 or 1) and not a.slashReadyUntil)
      end
      -- Trigger the stance with an incoming melee hit. Only a wall or
      -- breakable obstacle on the return path adds the extra stagger.
      S.setSpecies(w,b,4)
      for _,blocked in ipairs({false,true}) do
        prepare(vital,21);a.hp=a.maxHP
        if blocked then obstacle(-42,"ice") end
        cast(a,vital,1);S.step(w,dt,{})
        assert(a.statuses.vital_throw)
        cast(b,"004:MOVE_SCRATCH",-1);S.step(w,dt,{})
        assert(not a.statuses.vital_throw and b.toss and b.toss.duration==.3)
        for tick=1,40 do S.step(w,dt,{});if not b.toss then break end end
        assert(b.x<a.x and b.hp<1000 and s.hitLag>=.155 and b.hurt==(blocked and .53 or .33))
      end
      S.setSpecies(w,b,7)
      a.hp=oldHP
      print("PASS Mega charge thresholds, ground sweeps, dodge Slash, Reversal power and Vital Throw wall stagger")
    end
    do
      local hammer,secret="099:MOVE_CRABHAMMER","133:MOVE_SECRET_POWER"
      local oldHP,practice,spikes,oldCells=a.hp,w.practice,w.rosterSpikes,g.cells
      local function start(key,gap)
        g.cells={}
        prepare(key,gap)
        a.hp=a.maxHP
      end
      local function block(dx,material)
        local p={x=a.x+dx,y=a.y,r=6,material=material,breakable=true,hp=2,maxHp=2}
        w.solidBodies[#w.solidBodies+1]=p
        return p
      end
      for _,row in ipairs({{"091:MOVE_CLAMP",.125,.315,"root"},{"024:MOVE_WRAP",.105,.275,"root"},
          {"114:MOVE_CONSTRICT",.075,.24,"slow"},{"095:MOVE_BIND",.09,.26,"bound"}}) do
        start(row[1],21)
        cast(a,row[1],1);S.step(w,dt,{})
        assert(b.hp<1000 and b.hurt==row[3] and s.hitLag>=row[2] and b.statuses[row[4]],row[1])
        if b.statuses.root and b.statuses.root.wrapSource then
          assert(b.statuses.root.wrapSource==a)
          a.x=a.x-70;S.step(w,dt,{})
          assert(not b.statuses.root)
        end
      end
      start(hammer,22)
      cast(a,hammer,1);S.step(w,dt,{})
      assert(b.hp<1000 and b.hurt==.38 and s.hitLag>=.16 and g:wetAt(b.x,b.y))
      for _,material in ipairs({"ice","stone"}) do
        start(hammer,76)
        for _,dx in ipairs({-16,8,32}) do assert(g:freeze(a.x+dx,a.y,2,a,2)) end
        local p=block(21,material)
        cast(a,hammer,1);S.step(w,dt,{})
        assert(b.hp==1000 and p.hp==(material=="ice" and 0 or 1))
        assert(g:iceAt(a.x-16,a.y) and not g:iceAt(a.x+8,a.y) and g:iceAt(a.x+32,a.y))
      end
      -- Puddles count at release. Grass on wet soil and ice over water take priority.
      for _,kind in ipairs({"water","grass","stone"}) do
        start(secret,21)
        local c=cast(a,secret,1)
        local cell=g:cell(g:index(a.x,a.y),true)
        cell.wet=true
        if kind=="grass" then cell.grassTeam=a.team or a.id end
        if kind=="stone" then cell.ice=true end
        S.step(w,dt,{})
        assert(b.hp<1000 and s.hitLag>=.105 and c.sTerrain.kind==kind)
        if kind=="water" then assert(b.knockback and b.knockback.distance==20)
        elseif kind=="grass" then assert(b.statuses.slow and b.statuses.slow.multiplier==.70)
        else assert(math.abs(b.hurt-.515)<1e-6) end
      end
      -- Keep the round alive to inspect a self-KO at the release tick.
      w.practice=true
      for _,row in ipairs({{"100:MOVE_SELFDESTRUCT",.155,.36},{"101:MOVE_EXPLOSION",.19,.43}}) do
        start(row[1],32)
        w.rosterSpikes={}
        cast(a,row[1],1);S.step(w,dt,{})
        assert(a.hp==0 and b.hp<1000 and s.hitLag>=row[2] and b.hurt==row[3],row[1])
        start(row[1],43)
        local near,far=block(21,"hedge"),block(36,"stone")
        local shielded={x=a.x+34,y=a.y,owner=b}
        local friendly={x=a.x,y=a.y+25,owner=a}
        local distant={x=a.x-81,y=a.y,owner=b}
        w.rosterSpikes={{x=a.x-30,y=a.y,owner=b},shielded,friendly,distant}
        cast(a,row[1],1);S.step(w,dt,{})
        assert(a.hp==0 and b.hp==1000 and near.hp==0 and far.hp==2)
        assert(#w.rosterSpikes==3 and w.rosterSpikes[1]==shielded and w.rosterSpikes[2]==friendly and w.rosterSpikes[3]==distant)
      end
      a.hp,w.practice,w.rosterSpikes,g.cells=oldHP,practice,spikes,oldCells
      print("PASS holds, Crabhammer ice, Secret Power surfaces and covered blast targets")
    end
    do
      local frustration,endeavor,covet="057:MOVE_FRUSTRATION","019:MOVE_ENDEAVOR","143:MOVE_COVET"
      local store,spit,heal="024:MOVE_STOCKPILE","071:MOVE_SPIT_UP","023:MOVE_SWALLOW"
      local oldHP,stock,item,oldCells=a.hp,a.stockpile,b.battler.item,g.cells
      local band=require("src.core.game3.constants.firered.items").byName.ITEM_CHOICE_BAND
      local function start(key,gap)
        g.cells={}
        prepare(key,gap)
        a.hp=math.max(1,math.floor(a.maxHP*.25))
      end
      local function fire(key)
        local c=cast(a,key,1)
        for _=1,90 do S.step(w,dt,{});if b.hp<1000 then break end end
        return c
      end
      for _,row in ipairs({{"133:MOVE_RETURN",.105,.305},{frustration,.13,.345},
          {"217:MOVE_FACADE",.115,.33},{endeavor,.14,.38},{covet,.095,.285}}) do
        local key=row[1]
        start(key,22)
        if key==covet then b.battler.item=band end
        fire(key)
        assert(b.hp<1000 and s.hitLag>=row[2] and b.hurt==row[3],key)
        if key==covet then assert(b.statuses.item_suppressed and b.battler.item==band) end
        start(key,86)
        fire(key)
        assert(b.hp==1000 and b.hurt==0 and not b.statuses.item_suppressed,key)
      end
      b.battler.item=item
      start(endeavor,22)
      b.hp=a.hp
      cast(a,endeavor,1);S.step(w,dt,{})
      assert(b.hp==a.hp and b.hurt==0)

      local function stagger(blocked)
        start(frustration,30)
        if blocked then w.walls={{x=b.x+b.r+6,y=b.y-18,w=3,h=36}} end
        fire(frustration)
        for _=1,20 do S.step(w,dt,{}) end
        return b.hurt
      end
      local open=stagger(false)
      assert(math.abs(stagger(true)-open-.2)<1e-6)

      a.stockpile=0
      for n=1,3 do
        start(store,80)
        cast(a,store,1);S.step(w,dt,{})
        assert(a.stockpile==n)
      end
      start(store,80)
      assert(not S.attack(w,a,store))
      for n,fraction in ipairs({.12,.24,.40}) do
        start(heal,80)
        local hp=a.hp
        a.stockpile=n
        cast(a,heal,1);S.step(w,dt,{})
        assert(a.stockpile==0 and a.hp==hp+math.floor(a.maxHP*fraction))
        start(spit,80)
        assert(not S.attack(w,a,spit))
        a.stockpile=n
        local c=fire(spit)
        assert(c.stockCount==n and a.stockpile==0 and b.hp<1000 and b.hurt==.315)
        assert(s.hitLag>=.1+.025*(n-1)-1e-6)

        start(spit,80)
        local rock={x=a.x+45,y=a.y,r=9,material="stone",hp=2,maxHp=2,breakable=true,
          life=7,remaining=7,expiresAt=w.time+7}
        table.insert(w.solidBodies,rock)
        a.stockpile=n
        fire(spit)
        assert(a.stockpile==0 and rock.hp==3-n and b.hp==1000 and #w.projectiles==0)
      end
      rocks.clear(w)
      a.hp,a.stockpile,g.cells=oldHP,stock,oldCells
      print("PASS friendship strikes, wall stagger, Facade, Endeavor, Covet and Stockpile spending on healing and cover")
    end
    do
      local dance,growth,bite="123:MOVE_SWORDS_DANCE","001:MOVE_GROWTH","041:MOVE_LEECH_LIFE"
      local oldCells,oldWebs,growing,spreadable=g.cells,g.webCount,g.growing,g.spreadable
      local hp,statsA,statsB,weather=a.hp,a.mistyStatContributions,b.mistyStatContributions,w.weather
      local function start(key,gap)
        prepare(key,gap or 56)
        a.hp,a.mistyStatContributions,b.mistyStatContributions=a.maxHP,{},{}
        g.cells,g.webCount,g.growing,g.spreadable,w.weather={},0,{},{},nil
      end
      local function release(key)
        local c=cast(a,key,1)
        S.step(w,dt,{})
        assert(c.released,key)
        return c
      end
      local function web(dx)
        local cell=g:at(a.x+dx,a.y)
        return cell and cell.web
      end
      start(dance)
      for _,dx in ipairs({-32,-24,16,24}) do g:webPatch(a.x+dx,a.y,1) end
      w.walls={{x=a.x+20,y=a.y-16,w=2,h=32}}
      local c=windup(a,dance,1,.2)
      S.step(w,dt,{})
      assert(not c.released and g.webCount==4)
      c.age=c.release
      S.step(w,dt,{})
      assert(web(-32) and not web(-24) and not web(16) and web(24) and g.webCount==2)
      assert(w.mistyStats.stage(a,"attack")==2)
      start(dance)
      b.statuses.snatch={remaining=2}
      g:webPatch(a.x,a.y,1);g:webPatch(b.x,b.y,1)
      assert(release(dance).supportRecipient==b and web(0) and not web(56))
      assert(w.mistyStats.stage(b,"attack")==2 and w.mistyStats.stage(a,"attack")==0)

      start(growth)
      local team=a.team or a.id
      local function plant(dx,owner)
        local i=g:index(a.x+dx,a.y)
        local cell=g:cell(i,true)
        cell.seedTeam=owner.team or owner.id
        g.growing[i],g.spreadable[i]=1,true
        return cell
      end
      local own,enemy,far,blocked=plant(-16,a),plant(0,b),plant(-40,a),plant(24,a)
      w.walls={{x=a.x+12,y=a.y-16,w=2,h=32}}
      w.weather={name="sun",duration=6,remaining=6}
      release(growth)
      assert(own.grassTeam==team and not own.seedTeam and not own.wet)
      assert(g:at(a.x-24,a.y).grassTeam==team and not g.spreadable[g:index(a.x-16,a.y)])
      assert(enemy.seedTeam and far.seedTeam and blocked.seedTeam)
      assert(w.mistyStats.stage(a,"attack")==1 and w.mistyStats.stage(a,"spAtk")==1)
      start(growth)
      local stolen=plant(56,b)
      b.statuses.snatch={remaining=2}
      assert(release(growth).supportRecipient==b and stolen.grassTeam==(b.team or b.id))
      assert(w.mistyStats.stage(b,"spAtk")==1 and w.mistyStats.stage(b,"attack")==0)

      -- The two motes signify an actual heal, including a capped heal.
      -- Neither a full-health hit nor a miss should send them back.
      local function drains()
        local count=0
        for _,e in ipairs(s.vfx.bug) do if e.drain then count=count+1 end end
        return count
      end
      for _,gap in ipairs({24,80}) do
        start(bite,gap)
        local before=drains()
        release(bite)
        assert((b.hp<1000)==(gap==24) and drains()==before)
      end
      start(bite,24)
      a.hp=a.maxHP-1
      local before=drains()
      release(bite)
      assert(b.hp<=998 and a.hp==a.maxHP and drains()==before+1)
      a.hp,a.mistyStatContributions,b.mistyStatContributions,w.weather=hp,statsA,statsB,weather
      g.cells,g.webCount,g.growing,g.spreadable=oldCells,oldWebs,growing,spreadable
      print("PASS Swords Dance clears exposed webs, Growth spreads allied seeds, Snatch and Leech Life healing cues")
    end
    do
      local B=module("kernel").behaviors
      local sun,refresh="196:MOVE_MORNING_SUN","222:MOVE_REFRESH"
      local rest,wish,recycle="143:MOVE_REST","175:MOVE_WISH","137:MOVE_RECYCLE"
      local hp,potion,cells,weather=a.hp,a.potionHeal,g.cells,w.weather
      local function start(key)
        prepare(key,60)
        a.hp,g.cells,w.weather=math.floor(a.maxHP*.25),{},nil
        return a.hp
      end
      local function release(key)
        local c=cast(a,key,1)
        S.step(w,dt,{})
        assert(c.released,key)
        return c
      end
      local function block()
        w.walls={{x=a.x+5,y=a.y-16,w=2,h=32}}
      end
      local before=start(sun)
      w.weather={name="rain",duration=6,remaining=6}
      g:depositSludge(a.x-24,a.y,1,b)
      for _,dx in ipairs({-32,-24,0,16}) do g:freeze(a.x+dx,a.y,1,b) end
      block()
      local c=windup(a,sun,1,.1)
      S.step(w,dt,{})
      assert(g:iceAt(a.x,a.y) and a.hp==before)
      c.age=c.release
      S.step(w,dt,{})
      local edge=g:at(a.x-24,a.y)
      assert(c.released and a.hp==before+math.floor(.25*a.maxHP))
      assert(g:wetAt(a.x,a.y) and edge.wet and edge.sludge and not edge.ice and not edge.frostUntil)
      assert(g:iceAt(a.x-32,a.y) and g:iceAt(a.x+16,a.y))

      start(refresh)
      for _,dx in ipairs({-16,-8,0,8}) do g:depositSludge(a.x+dx,a.y,1,b,w.time+1,87) end
      g:freeze(a.x-8,a.y,1)
      block()
      B.status(a,{status='burn',status_duration=2},w,b)
      B.status(a,{status='slow',status_duration=2,status_multiplier=.5},w,b)
      assert(a.statuses.burn and a.statuses.slow)
      release(refresh)
      assert(not a.statuses.burn and a.statuses.slow and not g:at(a.x,a.y))
      for _,dx in ipairs({-16,-8,8}) do assert(g:at(a.x+dx,a.y).sludge) end

      local notify,events=w.onDelayedHeal,{}
      w.onDelayedHeal=function(target,n,amount)
        events[#events+1]={target,n,amount}
        if notify then notify(target,n,amount) end
      end
      before=start(rest)
      release(rest)
      assert(a.restPending and #events==0)
      B.wakeOnHit(a)
      S.step(w,dt,{})
      assert(a.hp==before and not a.restPending and #events==0)
      before=start(rest)
      release(rest)
      a.sleep=dt
      S.step(w,dt,{})
      assert(not a.restPending and #events==1 and events[1][2]=="REST" and events[1][3]==math.floor(.5*a.maxHP))
      assert(a.hp==before+events[1][3])
      before=start(wish)
      release(wish)
      assert(w.wishRemaining(a)>1.9 and a.hp==before and #events==1)
      for _=1,245 do S.step(w,dt,{}) end
      assert(w.wishRemaining(a)==0 and #events==2 and events[2][1]==a and events[2][2]=="WISH")
      assert(events[2][3]==math.floor(.25*a.maxHP) and a.hp==before+events[2][3])
      w.onDelayedHeal=notify
      before=start(recycle)
      a.potionHeal=a.maxHP
      local used=release(recycle)
      assert(not a.potionHeal and used.recycledHP==math.floor(.15*a.maxHP) and a.hp==before+used.recycledHP)
      a.hp,a.potionHeal,g.cells,w.weather=hp,potion,cells,weather
      print("PASS Morning Sun thaw and Refresh cleanup respect cover, Rest and Wish timing, Recycle cap")
    end
    do
      local curl,roll="074:MOVE_DEFENSE_CURL","074:MOVE_ROLLOUT"
      local B=module("kernel").behaviors
      local previous,events=w.onGuardTrigger,{}
      w.onGuardTrigger=function(target,foe,name,c)
        events[#events+1]=name
        if previous then previous(target,foe,name,c) end
      end
      for i,key in ipairs({"007:MOVE_PROTECT","107:MOVE_DETECT","148:MOVE_SAFEGUARD"}) do
        prepare(key,28)
        cast(a,key,1)
        S.step(w,dt,{})
        assert(#events==i-1)
        if i==3 then
          assert(not B.status(a,{status="numb",status_duration=5},w,b) and not a.statuses.numb)
        else
          local strike={key=tackle,id=w.nextAttack,dx=-1,dy=0}
          assert(not S.hitConnects(w,b,a,w.library.moves[tackle],strike))
          if i==2 then assert(not a.statuses.detect and a.dodge);a.dodge=nil end
        end
        assert(#events==i and events[i]==key:match("MOVE_(.+)$"),key)
      end
      w.onGuardTrigger=previous

      -- Defense Curl and Harden use the same stat slot. Only a live curl
      -- powers the opener. Spending a boosted roll still advances one step.
      local O=w.oContactMoves
      local function defense(key,snatch)
        prepare(key,52)
        if snatch then b.statuses.snatch={remaining=2} end
        cast(a,key,1)
        S.step(w,dt,{})
      end
      defense("011:MOVE_HARDEN")
      assert(a.statuses.defense_up and O.rollPower(1,a,w)==12)
      defense(curl,true)
      assert(O.rollPower(1,a,w)==12 and O.rollPower(1,b,w)==24)
      defense(curl)
      assert(O.rollPower(1,a,w)==24 and w.rolloutNext(a)==1)
      w.mistyStats.haze(w,a)
      assert(O.rollPower(1,a,w)==12)
      defense(curl)
      a.statuses.defense_up.remaining=dt
      S.step(w,dt,{})
      assert(O.rollPower(1,a,w)==12)
      defense(curl)
      b.x=a.x+96
      for i,power in ipairs({24,24,48,96,192}) do
        reset(96)
        local c=cast(a,roll,1)
        S.step(w,dt,{})
        assert(c.rolloutUse==i and c.mistyNativePower==power and not c.hadHit)
      end
      assert(w.rolloutNext(a)==1)
      print("PASS guards react on contact, Snatch transfers Defense Curl and only Rollout's opener gains power")
    end
    do
      local key="129:MOVE_SPLASH"
      local oldCells,oldBase,oldMud=g.cells,g.base,w.mudPatches
      local ix,iy=a.splashInputX,a.splashInputY
      for _,launch in ipairs({"puddle","water","dry","ice","mud","interrupted"}) do
        g.cells,g.base,w.mudPatches={},{},{}
        prepare(key,82)
        local x,y=a.x,a.y
        local origin=g:index(x,y)
        if launch=="water" then g.base[origin]="water"
        elseif launch~="dry" then
          g:wet(x,y,1)
          if launch=="ice" then g:cell(origin,true).ice=true end
          if launch=="mud" then w.mudPatches={{x=x,y=y,radius=8,age=0,pulse=0}} end
        end
        local wet=launch=="puddle" or launch=="water"
        a.splashInputX,a.splashInputY=1,0
        cast(a,key,1)
        S.step(w,dt,{})
        assert(a.splashHop and not g:wetAt(x+16,y),launch)
        -- Check takeoff once. Losing the puddle in midair should not dry out the hop.
        g.cells[origin]=nil
        if launch=="interrupted" then module("kernel").behaviors.interrupt(a) end
        for _=1,26 do S.step(w,dt,{}) end
        assert(not a.splashHop and (g:wetAt(x+16,y) or false)==wet,launch)
        assert(not g:wetAt(x+32,y) and b.hp==1000,launch)
      end
      g.cells,g.base,w.mudPatches=oldCells,oldBase,oldMud
      a.splashInputX,a.splashInputY=ix,iy
      print("PASS Splash carries water only from a wet takeoff to a completed landing")
    end
    do
      local sand="027:MOVE_SAND_ATTACK"
      local oldHP,oldCells=a.hp,g.cells
      local function aim(x,y)
        g.cells={}
        prepare(sand,x)
        a.hp=a.maxHP
        b.y=a.y+y
      end
      local function blast()
        cast(a,sand,1)
        for _=1,36 do S.step(w,dt,{}) end
        assert(#w.projectiles==0 and b.hp==1000 and s.hitLag==0)
      end
      local t=S.config(w.library.moves[sand])
      assert(t.kind=="beam" and t.range==48 and t.cone_degrees==35)
      aim(32,16)
      g:cell(g:index(a.x+24,a.y),true).wet=true
      blast()
      local status=assert(b.statuses.inaccurate)
      assert(status.multiplier==.55 and status.remaining>3.6 and status.remaining<=4)
      assert(g:sandAccuracy(b)==.8 and g:sandAccuracy(a)==1)
      local mud=assert(g:at(a.x+24,a.y))
      assert(mud.sand and mud.wet and not g:at(a.x+24,a.y+32))
      aim(88,0);blast()
      assert(not b.statuses.inaccurate and g:at(a.x+40,a.y).sand and not g:at(b.x,b.y))
      aim(12,36);blast()
      assert(not b.statuses.inaccurate and not g:at(b.x,b.y))
      aim(40,0)
      w.walls={{x=a.x+20,y=a.y-8,w=4,h=16}}
      blast()
      assert(not b.statuses.inaccurate and not g:at(b.x,b.y) and g:at(a.x+8,a.y).sand)
      aim(32,0)
      b.statuses.evasion={remaining=.1,multiplier=1}
      blast()
      assert(not b.statuses.inaccurate,"A missed burst cannot reroll as evasion expires")
      a.hp,g.cells=oldHP,oldCells
      print("PASS Sand-Attack fan, cover, dry sand, mud and one attempt per target")
    end
    do
      local key="001:MOVE_LEECH_SEED"
      local oldHP,oldCells=a.hp,g.cells
      g.cells={}
      prepare(key,48)
      a.hp=1
      cast(a,key,1)
      local function pulse()
        for _,e in ipairs(w.earlyFX) do if e.kind=="seed" then return e end end
      end
      for _=1,90 do S.step(w,dt,{});if b.statuses.seed then break end end
      assert(b.statuses.seed and not pulse())
      for i=1,2 do
        local hp,foe=a.hp,b.hp
        for _=1,120 do S.step(w,dt,{});if pulse() then break end end
        local e=assert(pulse())
        assert(e.victim==b and e.battler==b.battler and e.target==a)
        assert(a.hp>hp and a.hp-hp==foe-b.hp)
        for _=1,50 do S.step(w,dt,{}) end
        assert(not pulse() and b.statuses.seed)
      end
      a.hp,g.cells=oldHP,oldCells
      print("PASS Leech Seed sprouts pulse with each drain and clear between heals")
    end
    do
      local psychic,wave,dream="065:MOVE_PSYCHIC","200:MOVE_PSYWAVE","094:MOVE_DREAM_EATER"
      local traps,forecasts,oldHP,oldSleep=w.rosterSpikes,w.futureStrikes,a.hp,b.sleep
      w.rosterSpikes,w.futureStrikes={},{}
      for _,row in ipairs({{"054:MOVE_CONFUSION",25,.09,.255},{"196:MOVE_PSYBEAM",58,.11,.285},
          {wave,48,.105,.275},{psychic,29,.15,.345},{dream,27,.13,.32},{"178:MOVE_FUTURE_SIGHT",100,.17,.395}}) do
        local key=row[1]
        prepare(key,row[2])
        if key==dream then b.sleep=3;a.hp=1 end
        local c=cast(a,key,1)
        for tick=1,155 do
          S.step(w,dt,{})
          if c.futureX then
            -- Place on tick 1, open on 121, then hold for 24 combat ticks.
            if tick<145 then
              assert(b.hp==1000 and s.hitLag==0 and (b.statuses.stun~=nil)==(tick>=121))
            else assert(tick==145 and b.hp<1000 and not b.statuses.stun) end
          end
          if b.hp<1000 then break end
        end
        assert(b.hp<1000 and s.hitLag>=row[3] and b.hurt==row[4],key)
        if key==dream then
          assert(b.sleep==0 and a.hp==1+math.floor((1000-b.hp)/2))
          a.hp=oldHP
        elseif key==psychic then assert(b.statuses.s_psychic) end
      end
      local function advance(ticks)
        for _=1,ticks do S.step(w,dt,{}) end
      end
      local function placeEye()
        local key="178:MOVE_FUTURE_SIGHT"
        prepare(key,-55)
        w.futureStrikes={}
        local c=cast(a,key,1)
        advance(120)
        local f=assert(w.futureStrikes[1])
        assert(not f.armed and f.x==c.futureX and f.y==c.futureY)
        return f
      end
      local team=b.team
      local eye=placeEye()
      b.team=a.team or a.id
      b.x,b.y=eye.x,eye.y-b.hurtY
      advance(1)
      assert(eye.armed and not eye.focus and not eye.resolved and b.hp==1000)
      b.team=team
      b.x=eye.x+20
      w.walls={{x=eye.x+8,y=b.y-32,w=2,h=64}}
      advance(8)
      assert(not eye.focus and not eye.resolved and b.hp==1000)
      w.walls={}
      local originalAccuracy,rolls=w.heldAccuracy,0
      w.heldAccuracy=function() rolls=rolls+1;return rolls==1 end
      advance(1)
      local fromX,tx,ty=eye.x,b.x,b.y
      assert(eye.focus and b.statuses.stun and not eye.resolved and rolls==1)
      for tick=1,23 do
        local last=eye.x
        S.step(w,dt,{[b.id]={mx=1,dodge=true}})
        assert(eye.x>last and eye.x<tx and b.x==tx and b.y==ty and not b.dodge)
        assert(b.statuses.stun and b.hp==1000 and s.hitLag==0)
        if tick==12 then assert(math.abs(eye.x-(fromX+tx)/2)<.001) end
      end
      advance(1)
      w.heldAccuracy=originalAccuracy
      assert(rolls==1 and not eye.focus and not b.statuses.stun)
      assert(eye.x==tx and eye.y-eye.emitterY==ty)
      assert(eye.resolved and b.hp<1000 and s.hitLag>=.17 and b.hurt==.395)
      assert(b.x==tx and b.y==ty and b.knockback and b.knockback.duration==.1)
      local afterBlast=b.hp
      advance(30)
      assert(#w.futureStrikes==0 and b.hp==afterBlast and b.x>tx and not b.knockback)

      -- Bystanders on opposite rims distinguish the old and new footprint.
      eye=placeEye()
      b.x,b.y=eye.x+20,eye.y-b.hurtY
      advance(24)
      local outside,inside=unpack(S.new(w.library).actors)
      for i,foe in ipairs({outside,inside}) do
        foe.id=i+2
        S.setSpecies(w,foe,7)
        damage.bind(foe,individual(7,16))
        foe.hp,foe.maxHP=1000,1000
        foe.x,foe.y=b.x+(i==1 and -40 or 20),b.y
        w.actors[foe.id]=foe
      end
      advance(1)
      assert(eye.resolved and b.hp<1000 and inside.hp<1000 and outside.hp==1000)
      w.actors[3],w.actors[4]=nil,nil

      -- Walk away from an empty field. It must drift, catch up without
      -- teleporting, and expire silently after the full five active seconds.
      eye=placeEye()
      b.team=a.team or a.id
      advance(1)
      assert(eye.armed and not eye.resolved and eye.leash==128)
      a.x=eye.x-165
      local x,y=eye.x,eye.y
      advance(1)
      local step=(eye.x-x)^2+(eye.y-y)^2
      assert(step>0 and step<1)
      advance(598)
      assert(#w.futureStrikes==1 and not eye.resolved)
      assert((eye.x-a.x)^2+(eye.y-eye.emitterY-a.y)^2<=128^2)
      advance(1)
      assert(#w.futureStrikes==0 and b.hp==1000 and s.hitLag==0)
      b.team=team
      eye=placeEye()
      b.statuses.protect={remaining=1}
      b.x,b.y=eye.x,eye.y-b.hurtY
      advance(1)
      assert(eye.resolved and not b.statuses.stun and b.hp==1000 and s.hitLag==0)
      eye=placeEye()
      b.x,b.y=eye.x,eye.y-b.hurtY
      eye.cast.mudMiss=true
      advance(1)
      assert(eye.resolved and not b.statuses.stun and b.hp==1000)
      eye=placeEye()
      b.x,b.y=eye.x,eye.y-b.hurtY
      b.dodge={age=w.rules.dodge.invulnerable_start,dx=1,dy=0,trail=0,bonus=0}
      advance(1)
      assert(eye.resolved and b.dodge and not b.statuses.stun and b.hp==1000)
      b.dodge=nil

      -- The final active tick commits a full slide. A longer stun survives.
      eye=placeEye()
      b.team=a.team or a.id
      advance(599)
      b.team=team
      b.x,b.y=eye.x+12,eye.y-b.hurtY
      local longer={remaining=1,elapsed=0}
      b.statuses.stun=longer
      advance(24)
      assert(eye.focus and not eye.resolved and b.hp==1000)
      advance(1)
      assert(eye.resolved and b.hp<1000 and b.statuses.stun==longer)

      eye=placeEye()
      b.x,b.y=eye.x+16,eye.y-b.hurtY
      advance(6)
      assert(b.statuses.stun)
      eye.battler=nil
      advance(1)
      assert(#w.futureStrikes==0 and not b.statuses.stun and b.hp==1000)
      w.futureStrikes=forecasts
      print("PASS Future Sight catches, centers and hits once, respects defenses, returns and expires")
      prepare(dream,27)
      cast(a,dream,1)
      for _=1,24 do S.step(w,dt,{}) end
      assert(a.hp==oldHP and b.hp==1000 and s.hitLag==0)

      -- The wave checks at impact, including confusion inflicted in flight.
      prepare(wave,48)
      cast(a,wave,1);S.step(w,dt,{})
      b.statuses.confuse={remaining=3,elapsed=0}
      for _=1,80 do S.step(w,dt,{});if b.hp<1000 then break end end
      assert(1000-b.hp==math.floor(math.floor(a.battler.mon.level*1.5)*.5+.5))
      assert(b.statuses.confuse and b.statuses.confuse.remaining<=2)

      -- Only exposed enemy trap centers in the pulse are disarmed, even
      -- when the opponent is out of reach. A wall protects the east side.
      prepare(psychic,120)
      w.walls={{x=a.x+12,y=a.y-10,w=2,h=20}}
      local function trap(owner,dx,dy) return {owner=owner,x=a.x+dx,y=a.y+dy} end
      local behind,friendly,far=trap(b,24,0),trap(a,0,23),trap(b,-37,0)
      w.rosterSpikes={trap(b,-36,0),behind,friendly,far,trap(b,0,-25)}
      cast(a,psychic,1);S.step(w,dt,{})
      local left=w.rosterSpikes
      assert(#left==3 and left[1]==behind and left[2]==friendly and left[3]==far)
      assert(b.hp==1000 and s.hitLag==0)
      w.rosterSpikes=traps
      for _,key in ipairs({"060:MOVE_HYPNOSIS","064:MOVE_KINESIS"}) do
        prepare(key,34)
        b.sleep=0
        cast(a,key,1)
        for _=1,45 do S.step(w,dt,{}) end
        assert(b.hp==1000 and s.hitLag==0 and b.hurt==0)
        if key=="060:MOVE_HYPNOSIS" then assert(b.sleep>0)
        else assert(math.abs(b.statuses.q_kinesis.sign)==1) end
      end
      b.sleep=oldSleep
      print("PASS Psychic impacts, forecast delay, sleep gate, confusion roll, Spikes and status casts")
    end
    g.cells,g.webCount=cells,webs
    b.hp,b.maxHP,b.battler,w.rngState=hp,maxHP,battler,seed
    a.statuses,b.statuses={},{}
    S.setSpecies(w,a,8);S.setSpecies(w,b,21)
    print("PASS Normal impacts, Tail Whip, dash recovery, Cut webs and Stomp ice")
  end

  -- Walk flush against a Route 6 fence corner. The round footprint fits
  -- inside the square sweep padding, and the survivor can walk back out.
  reset(42)
  w.walls,w.solidBodies=terrain,bodies
  a.x,a.y=10.5*16-stage.ox,33.5*16-stage.oy
  S.move(w,a,-6,6)
  local x,y=a.x,a.y
  assert(S.wallTime(w,x,y,4,-4,a.r)==0)
  assert(not ground.walkBlocked(w,x,y,4,-4,a.r,S))
  assert(ground.walkBlocked(w,x,y,-4,4,a.r,S))
  b.hp,w.winner=0,1
  s.cut={phase="announce",nextName="Raticate"}
  game:gamepadpressed(nil,"a")
  game:gamepadreleased(nil,"a")
  b=w.actors[2]
  assert(s.enemySlot==2 and b.species==20 and s.transfer and s.transfer.actor==b)
  assert(not s.outcome and s.opponents[1].hp==0 and a.x==x and a.y==y)
  checkPath()
  assert(s.brain.walkSpeed==pace(b.battler.mon))
  print("PASS Route 6 trainer sent out level 21 Raticate with the survivor against a fence corner")

  -- Reuse the first opponent as a reserve to exercise a mandatory send-out
  -- with no legal footprint. Trainer scripts must be cancelled, never won.
  s.opponents[3]=s.opponents[1]
  s.opponents[3].hp=s.opponents[3].maxHp
  s.transfer,s.cut=nil,{phase="announce",nextName="Fearow"}
  w.walls={{x=0,y=0,w=w.w,h=w.h}}
  b.hp,w.winner=0,1
  game:gamepadpressed(nil,"a")
  game:gamepadreleased(nil,"a")
  assert(s.outcome=="cancel" and not s.cut and not s.transfer)
  w.walls=terrain
  game:gamepadpressed(nil,"a")
  game:gamepadreleased(nil,"a")
  for _=1,180 do
    frames(1)
    if not Stack.top() then break end
  end
  assert(not Stack.top() and not require("src.core.game3.field").isLocked())
  print("PASS blocked mandatory replacement returns control")
  local function routeOneWild(boss)
    local save=Schema.newGame({name="LEAF"})
    local Runtime=require("src.core.game3.runtime")
    require("src.mods.Runtime").emit("save.created",{game=game,save=save})
    assert(require("src.core.game3.party").giveMon(save,8,boss and 65 or 26))
    save.map,save.x,save.y="FR_ROUTE_1",12,24
    game:_enterField(save,"continue")
    frames(45)
    local enc=boss or assert(require("src.core.game3.encounters").rollSweetScent(save.map,"land"))
    assert(require("src.core.game3.battle_bridge").startWild(Runtime._mod,game,enc,{}))
    local fight=assert(Stack.top().mod)
    assert(fight.world and not fight.trainerId)
    if not boss then assert(fight.foe.level==enc.level) end
    for _=1,600 do
      if not fight.wildIntro and not fight.transfer then break end
      frames(1)
    end
    return save,fight
  end
  for _,case in ipairs({{routeSixBattle,37},{routeSixBattle,1000},{routeOneWild,1000}}) do
    local cash=case[2]
    local save,fight=case[1]()
    save.money=cash
    fight.introPrompt,fight.intro,fight.staticCamera=nil,0,true
    fight.world.actors[1].hp,fight.world.winner=0,2
    local function confirm()
      game:gamepadpressed(nil,"a")
      game:gamepadreleased(nil,"a")
    end
    for _=1,360 do
      if fight.lossSpeech then break end
      if not fight.lossRead then confirm() end
      frames(1)
    end
    local amount=math.min(cash,26*4*2)
    assert(fight.lossSpeech and fight.pages[fight.page]=="You lost $"..amount.."!")
    assert(save.money==cash and fight.blackout==0)
    confirm()
    for _=1,360 do
      frames(1)
      if save.money~=cash then break end
    end
    assert(save.money==cash-amount)
    print("PASS loss message matches deduction",fight.trainerId and "trainer" or "wild",amount)
    -- Finish the home recovery script before starting another save.
    for _=1,30 do confirm();frames(12) end
  end
  local _,legend=routeOneWild({species=145,level=50,legendary=true})
  assert(#legend.opponents==1 and legend.foe.level==65 and legend.world.actors[2].battler.mon.level==65)
  print("PASS wild boss scales before field combat and ordinary wild levels stay unchanged")
  do
    local lead=legend.world.actors[1]
    assert(not next(lead.cooldowns))
    local quick,tail,thunder="025:MOVE_QUICK_ATTACK","025:MOVE_IRON_TAIL","025:MOVE_THUNDER"
    legend.team[2],legend.selectedSlot=individual(25,40),2
    legend.keepLoadouts[2]={quick,tail,thunder}
    legend.introPrompt,legend.intro=nil,0
    game:gamepadpressed(nil,"y")
    game:gamepadreleased(nil,"y")
    assert(legend.transfer and legend.transfer.mode=="recall")
    module("transfer").update(legend,legend.transfer.duration)
    assert(legend.slot==2 and legend.swapRemaining==3)
    local timers=legend.world.actors[1].cooldowns
    assert(timers[quick]==.475 and timers[tail]==1 and timers[thunder]==1)
    assert(S.config(legend.world.library.moves[thunder]).cooldown==4.5)
    print("PASS switch-in move cooldowns below, at and above the one-second cap")
  end
  assert(love.filesystem.write("battle_rules-verified.txt","ok"))
  love.event.quit(0)
end
