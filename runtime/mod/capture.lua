-- Field presentation owns the ball; native screens and Catching own the mon.
local Audio=require('src.core.game3.audio')
local SE=require('src.core.game3.se_ids')
local Song=require('src.core.game3.song_ids')
local Catching=require('src.core.game3.battle.catching')
local Text=require('src.core.game3.battle.battle_text')
local Pokemon=require('src.core.game3.pokemon')
local Storage=require('src.core.game3.storage')
local Stack=require('src.ui.game3.stack')
local Message=require('src.ui.game3.message')
local Choice=require('src.ui.game3.choice')
local Pokedex=require('src.ui.game3.pokedex')
local Naming=require('src.ui.game3.naming')
return function(Bank)
 local C={throwTime=.36,firstShake=1,shakeTime=.28,shakePause=.52}
 local cues={capture_throw=SE.SE_BALL_THROW,capture_open=SE.SE_BALL_OPEN,
  capture_absorb=SE.SE_BALL_TRADE,capture_land=SE.SE_BALL_BOUNCE_1,
  capture_shake=SE.SE_BALL,capture_click=SE.SE_BALL_CLICK,
  capture_success=Song.MUS_CAUGHT_INTRO,safari_rock_hit=SE.SE_M_ROCK_THROW,safari_ball_hit=SE.SE_BALL_BOUNCE_2}
 local names,defs={},{}
 for name,id in pairs(cues)do names[#names+1]=name;defs[name]={id=assert(id,name)}end
 Bank.configure(defs)
 function C.prewarm()Bank.prewarm(names)end
 function C.begin(s,caught,shakes,target,ballId,atContact)
  local count=caught and 3 or math.max(0,math.min(3,shakes))
  local resultAt=C.firstShake+count*(C.shakeTime+C.shakePause)
  local start=s.age-(atContact and C.throwTime or 0)
  local ball={itemId=ballId or 4,start=start,caught=caught,target=caught and target,shakes=count,
   resultAt=resultAt,revealAt=start+resultAt+(caught and .35 or .22),events={},played={},event=1,angle=0,frame=0}
  local function cue(at,name)ball.events[#ball.events+1]={at=at,name=name}end
  if not atContact then cue(0,'capture_throw') end
  cue(.36,'capture_open');cue(.49,'capture_absorb');cue(.68,'capture_land')
  for i=1,count do cue(C.firstShake+(i-1)*(C.shakeTime+C.shakePause),'capture_shake')end
  cue(resultAt,caught and 'capture_click' or 'capture_open')
  if caught then cue(resultAt+.35,'capture_success')end
  s.ball=ball
  C.step(s)
 end
 function C.step(s)
  local ball=s.ball;if not ball then return end
  local age=s.age-ball.start
  while ball.events[ball.event]and age>=ball.events[ball.event].at do
   local event=ball.events[ball.event];ball.event=ball.event+1
   local voice=s.audio:cue(event.name,ball.actor or s.world.actors[s.targetId or 2],{gain=event.name=='capture_success'and .20 or .30,priority=5,role='capture'})
   ball.played[#ball.played+1]={name=event.name,age=age,voice=voice and voice.id}
   if event.name=='capture_success'then
    ball.fanfareUntil=s.age+(Bank.get(event.name).duration or 3.7)
    if s.group then ball.battleMusic=Audio.bookmarkBgm() end
    ball.musicSilenced=true
   end
  end
  if ball.fanfareUntil and s.age>=ball.fanfareUntil and not ball.musicStarted then
   ball.musicStarted=true;ball.musicSilenced=false
   Audio.playSong(Song.MUS_CAUGHT)
  end
  ball.angle=0
  if age<C.throwTime then ball.angle=2*math.pi*age/C.throwTime
  elseif age>=C.firstShake and age<ball.resultAt then
   local phase=(age-C.firstShake)%(C.shakeTime+C.shakePause)
   if phase<C.shakeTime then ball.angle=.32*math.sin(2*math.pi*phase/C.shakeTime)end
  end
  ball.broken=not ball.caught and age>=ball.resultAt
  ball.frame=ball.broken and 1 or 0
  if not s.page and s.age>=ball.revealAt then s.page=1 end
 end
 function C.canConfirm(s)
  return not s.ball.caught or s.ball.musicStarted
 end
 function C.cancel(s)
  local flow=s.captureFlow
  if not flow then return end
  flow.alive=false;s.captureFlow=nil;s.catchingUI=nil
  Message.reset();Choice.reset()
  if flow.phase=='dex'and Pokedex.isOpen()then Pokedex._onClose=nil;Pokedex.close()end
  if flow.phase=='naming'and Naming.isOpen()then Naming.dismiss()end
  Stack.pop('kanto_capture')
 end
 local function openMenu(s,flow)
  flow.alive=true;flow.session=s.game.session
  s.captureFlow=flow;s.catchingUI=true;s.page,s.pages=nil,nil
  s.attack,s.dodge,s.pendingChannel=nil,nil,nil;s.keys,s.held={},{}
  s.game.input:reset()
  local function valid()return flow.alive and s.game.session==flow.session end
  local layer={fieldViewOptions=s.fieldViewOptions}
  function layer.handleInput(input)
   if not valid()then return end
   if Choice.isOpen()then
    if input:wasPressed('up')then Choice.move(-1)
    elseif input:wasPressed('down')then Choice.move(1)
    elseif input:wasPressed('a')then Choice.confirm()
    elseif input:wasPressed('b')then Choice.cancel()end
   elseif input:wasPressed('a')or input:wasPressed('b')then Message.advance()end
  end
  function layer.update()Message.tick()end
  Stack.push('kanto_capture',layer,{isMenu=true,hideBelow=false})
  return valid
 end
 function C.confirmMasterBall(s,onYes)
  if s.captureFlow then return end
  local valid=openMenu(s,{phase='confirmBall'})
  Message.showStay('Are you sure you want to use the Master Ball?',{session=s.game.session,speed=0})
  Choice.yesNo(function(yes)
   if not valid()then return end
   C.cancel(s)
   s.game.input:reset()
   if yes then onYes() end
  end)
  Choice.cursor=2
 end
 function C.post(s,finish)
  if s.captureFlow then return end
  local target=s.ball.target;target.mon.status=target.status
  local result=Catching.storeCaught(s.game.session,target,s.ball.itemId,{deferPc=true})
  if not result.success then
   local music=s.ball.battleMusic
   if music then Audio.playSong(music.id,{bookmark=music}) end
   s.ball,s.page,s.pages=nil,nil,nil
   s.notice,s.noticeUntil='No space for this Pokemon.',s.age+1.4
   if s.resumeCapture then s.resumeCapture(function()end)end
   return
  end
  local flow={result=result,phase='message'}
  local valid=openMenu(s,flow)
  local function done()
   if not valid()then return end
   C.cancel(s);finish(s,'catch')
  end
  local function say(text,next)
   flow.phase='message';Message.show(text,{session=flow.session,speed=0,done=function()if valid()then next()end end})
  end
  local function deliver(nicknamed)
   if not valid()then return end
   if not Catching.givePending(flow.session,result)then
    -- The preflight capacity check and modal menus keep storage stable.
    error('Capture destination became unavailable during the modal catch flow')
   end
   if result.location=='pc'and not nicknamed then
    say(Storage.pcTransferMessage(flow.session,Pokemon.displayMonName(result.mon)),done)
   else done()end
  end
  local function nickname()
   if not valid()then return end
   flow.phase='nickname'
   Message.showStay(Text.get('STRINGID_GIVENICKNAMECAPTURED',{opponentMon1=s.enemyName}),{session=flow.session,speed=0})
   Choice.yesNo(function(yes)
    if not valid()then return end
    Message.reset()
    if not yes then deliver(false);return end
    flow.phase='naming'
    local mon=result.mon
    Naming.open({template='CAUGHT_MON',maxLen=10,session=flow.session,
     species=mon.species,gender=mon.gender,personality=mon.personality,seed=Pokemon.displayMonName(mon),
     sentToPc=result.location=='pc',title=Naming.monTitle(Pokemon.name(mon.species)),
     onDone=function(nick)
      if not valid()then return end
      if nick and nick~=''and nick~=Pokemon.displayMonName(mon)then mon.nickname=nick end
      deliver(true)
     end})
   end)
  end
  if result.firstTimeCaught then
   say(Text.get('STRINGID_PKMNDATAADDEDTODEX',{opponentMon1=s.enemyName}),function()
    flow.phase='dex'
    Pokedex.showRegistration(result.species,{session=flow.session,confirmDelay=1,onDone=nickname})
   end)
  else nickname()end
 end
 return C
end
