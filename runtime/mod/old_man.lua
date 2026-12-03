-- A presentation-only demonstration. Never enters the battle bridge, mutates
-- the player's team/bag/Dex, or invokes the normal post-capture ownership flow.
return function(mod,library,kernel,Bank,CombatAudio,Capture,Highlight)
 local Space=require('src.core.game3.scripting.space')
 local Natives=require('src.core.game3.scripting.natives')
 local Flags=require('src.core.game3.scripting.flags')
 local Field=require('src.core.game3.field')
 local Player=require('src.core.game3.player')
 local Objects=require('src.core.game3.objects')
 local Collision=require('src.core.game3.collision')
 local Stack=require('src.ui.game3.stack')
 local Audio=require('src.core.game3.audio')
 local Song=require('src.core.game3.song_ids')
 local Bag=require('src.core.game3.bag')
 local Items=require('src.core.game3.items_data')
 local Font=require('src.ui.game3.frlg_font')
 local Chrome=require('src.ui.game3.chrome')
 local BagChrome=require('src.ui.game3.bag_chrome')
 local BattleUI=require('src.core.game3.battle.ui')
 local Viewport=require('src.render.GameViewport')
 local g=love.graphics
 local active,gameRef,lastSession
 local layerId='kanto_old_man';local tv=366
 local function stripTV(session)
  if not session or not session.bag then return end
  local amount=Bag.get(session.bag,tv)
  if amount>0 then Bag.remove(session.bag,tv,amount)end
  if Items.toNumericId(session.registeredItem)==tv then session.registeredItem=nil end
 end
 local function patch()
  local b=Space.ensureBundle(nil)
  -- Preserve all native approach triggers, pre-Parcel blocking, and the scene
  -- variable's 0 -> 1 -> 2 progression. Only replace the shared demonstration.
  b.text['kanto:catch-intro']={{t='text',s="Let me show you how to catch"},{t='nl'},{t='text',s='a wild Pokemon!'},{t='eos'}}
  b.text['kanto:catch-advice']={{t='text',s='Weaken wild Pokemon first.'},{t='nl'},{t='text',s='Then try a Poke Ball!'},{t='eos'}}
  b.scripts['g3:08165b4c']={
   {op='loadword',dest=0,value='kanto:catch-intro'},{op='callstd',std=4},{op='closemessage'},
   {op='special',id=157},{op='waitstate'},{op='lock'},{op='faceplayer'},
   {op='loadword',dest=0,value='kanto:catch-advice'},{op='callstd',std=4},
   {op='setvar',var=0x4051,value=2},{op='return'},
  }
  -- The post-Boulder-Badge branch used to ask about Teachy TV, then discuss
  -- the presenter's grandson. Use the existing catching reminder instead.
  b.scripts['g3:08165a23']={{op='goto',target='g3:08165a4a'}}
  b.scripts['g3:08165a40']={{op='goto',target='g3:08165a4a'}}
 end
 local function close(completed)
  local s=active;if not s then return end
  active=nil;s.closed=true;s.audio:close();Stack.pop(layerId);s.game.input:reset()
  local valid=s.game.session==s.session and Space.vm==s.vm and s.vm.ctx==s.ctx
  if valid then
   Audio.restoreMapSong()
   if completed then
    s.ctx.lastBattleOutcome=Natives.B_OUTCOME.CAUGHT
    Flags.setVar(s.vm.store,s.ctx,0x800d,Natives.B_OUTCOME.CAUGHT)
    s.done()
   else s.vm:halt(true);Field.unlock()end
  end
 end
 local function spot(npc)
  local queue={{x=npc.cellX,y=npc.cellY,steps=0}};local seen={};local best,score
  for i=1,200 do
   local q=queue[i];if not q then break end
   if q.steps>=2 then
    local dx,dy=q.x-npc.cellX,q.y-npc.cellY
    local value=math.abs(math.sqrt(dx*dx+dy*dy)-3)*8+math.abs(dx-2)+math.abs(dy-1)
    if not score or value<score then best,score=q,value end
   end
   if q.steps<5 then for _,d in ipairs({{1,0},{0,1},{-1,0},{0,-1}})do
    local x,y=q.x+d[1],q.y+d[2];local key=x..','..y
    if not seen[key]and Collision.inBounds(x,y)and Collision.isWalkable(x,y)and not Collision.isWater(x,y)
     and not Collision.elevationMismatchOn(Collision._mapDef,Player.elevation,x,y)
     and not Objects.blocks(x,y,nil,Player.elevation)and not(x==Player.cellX and y==Player.cellY)then
     seen[key]=true;queue[#queue+1]={x=x,y=y,steps=q.steps+1}
    end
   end end
  end
  return assert(best,'Old-man demonstration has no clear nearby floor')
 end
 local function begin(game,vm,done)
  assert(not active,'Old-man demonstration already active')
  local npc=assert(Objects.find(4),'Missing Viridian old man');local p=spot(npc)
  local dx,dy=p.x-npc.cellX,p.y-npc.cellY
  Objects.scriptFace(npc,math.abs(dx)>math.abs(dy)and(dx>0 and 'right'or'left')or(dy>0 and 'down'or'up'))
  local w=kernel.sim.new(library);local weedle=w.actors[2]
  weedle.species=13;weedle.x,weedle.y=p.x*16+8,p.y*16+8
  weedle.facing=kernel.sim.facing(npc.px+8-weedle.x,npc.py+8-weedle.y)
  local s={game=game,session=game.session,vm=vm,ctx=vm.ctx,done=done,world=w,age=0,phase='appear',
   ground={ox=0,oy=0},clock={rate=1},oldMan=npc,origin={x=npc.px+8,y=npc.py+8},enemyName='Weedle'}
  active=s;s.audio=CombatAudio.new(s);s.audio:cry(weedle,'encounter')
  Bank.prewarm({Bank.cryName(13,0)});Audio.playSong(Audio.role('battleWild')or Song.MUS_VS_WILD)
  local clip
  for _,c in pairs(library.bodies['13'].clips)do if c.id=='body.013.07'then clip=c end end
  assert(clip,'Weedle idle clip missing')
  local image=mod.assets:image(clip.image);image:setFilter('nearest','nearest');local quads={}
  local function add(list,x,y,paint)
   list[#list+1]={kind='fighter',i=#list+1,x=x-8,y=y-8,elevation=Player.elevation,
    draw=function(_,cx,cy)g.push('all');paint(x-cx,y-cy);g.pop()end}
  end
  function s.fieldViewOptions(width,height)
   local cx=(s.origin.x+weedle.x)/2-width/2;local cy=(s.origin.y+weedle.y)/2-height/2
   local t=math.min(1,s.age/.8);s.audioCamera={x=cx,width=width}
   return {cameraX=math.floor(cx),cameraY=math.floor(cy),cameraBlend=t*t*(3-2*t),collectActors=function(list)
    if not s.ball or s.age-s.ball.start<Capture.throwTime then
     add(list,weedle.x,weedle.y,function(x,y)
      local f=kernel.poses.frameAt(clip,weedle.facing,s.age,library.timebase.seconds_per_tick,true);local r=f.rect
      local key=table.concat(r,':');quads[key]=quads[key]or g.newQuad(r[1],r[2],r[3],r[4],image:getDimensions())
      local appear=math.min(1,s.age/.35);g.setColor(1,1,1,appear)
      g.draw(image,quads[key],math.floor(x+f.offset[1]-f.origin[1]),math.floor(y+f.offset[2]-f.origin[2]-math.sin(appear*math.pi)*8))
     end)
    end
    if s.ball then
     local t=math.min(1,(s.age-s.ball.start)/Capture.throwTime)
     local x=s.origin.x+(weedle.x-s.origin.x)*t
     local y=s.origin.y-12+(weedle.y-s.origin.y+9)*t-16*math.sin(t*math.pi)
     add(list,x,y,function(px,py)
      local img,q=BattleUI.ballQuad(0,s.ball.frame or 0)
      if img then g.setColor(1,1,1,1);g.draw(img,q,px,py,s.ball.angle or 0,.7,.7,8,8)end
     end)
    end
   end}
  end
  function s.handleInput()end -- Physical Xbox buttons are handled below.
  function s.update(dt)
   s.age=s.age+dt
   if s.phase=='appear'and s.age>=.8 and not s.audio:cryPlaying()then s.phase='encounter' end
   if s.phase=='catch'then Capture.step(s)end
  end
  game.input:reset();Stack.push(layerId,s,{isMenu=true})
 end
 local function press(button)
  local s=active;if not s then return end
  if button~='a'and not(button=='x'and s.phase=='throw')then return end
  if s.phase=='encounter'then s.phase='select';s.highlightStarted=s.age
  elseif s.phase=='select'then s.phase='throw';s.highlightStarted=s.age
  elseif s.phase=='throw'then
   s.phase='catch';s.pages={'Gotcha!\nWeedle was caught!'};Capture.begin(s,true,4,{demo=true})
  elseif s.phase=='catch'and s.page and Capture.canConfirm(s)then close(true)end
 end
 mod.events:on('game.ready',function(ev)gameRef=ev.game;patch();stripTV(gameRef.session)end)
 mod.hooks:wrap('script.command',function(next,ctx,op,row)
  if op=='special'and row.id==157 and gameRef and gameRef.session and gameRef.session.map=='FR_VIRIDIAN_CITY'then
   local vm=ctx.runner
   return Natives.yieldHost(vm.ctx,vm.adapters,function(done)begin(gameRef,vm,done)end)
  end
  return next(ctx,op,row)
 end,1000)
 mod.hooks:wrap('item.use',function(next,game,mon,id,...)
  if Items.toNumericId(id)==tv then stripTV(game and game.session);return false,'disabled','That item is no longer used.'end
  return next(game,mon,id,...)
 end,1000)
 mod.hooks:wrap('core.update',function(next,game,dt)
  if game.session~=lastSession then lastSession=game.session;stripTV(lastSession)end
  local result=next(game,dt)
  if active then
   if game.session~=active.session or not Stack.has(layerId)then close(false)
   else active.audio:update(dt)end
  end
  return result
 end,1000)
 Stack.onClear(function()close(false)end)
 mod.hooks:wrap('input.gamepad',function(next,game,event)
  if not active then return next(game,event)end
  active.keyboard=false
  if event.phase=='pressed'then press(event.button)end
  return true
 end,1000)
 mod.hooks:wrap('input.key',function(next,game,event)
  if not active then return next(game,event)end
  active.keyboard=true
  if event.phase=='pressed'then press(({['return']='a',space='a',z='a',x='x'})[event.key])end
  return true
 end,1000)
 mod.hooks:wrap('render.hud',function(next,game,viewport)
  next(game,viewport)
  local s=active;if not s or not Stack.top()or Stack.top().mod~=s then return end
  local pw,ph=Viewport.pixelDimensions();local fit=math.min(pw/320,ph/200)
  local scale=fit>=1 and math.floor(fit)or math.min(1,pw/240,ph/160)
  local width,height=math.ceil(pw/scale),math.ceil(ph/scale)
  g.push('all');g.origin();g.scale(scale*viewport.width/pw,scale*viewport.height/ph)
  local x,y,w=math.floor(width/2),height-28,math.ceil(width/2)
  g.setColor(.23,.30,.34,1);g.rectangle('fill',x,y,w,28)
  g.setColor(.94,.96,.86,1);g.rectangle('fill',x+1,y+1,w-2,26)
  BagChrome.drawItemIcon(4,x+3,y+2)
  Font.draw(s.keyboard and 'Z / C  X'or'{DPAD_UPDOWN}  X',x+30,y-1,{small=true,colors=Font.COLOR.NORMAL})
  Font.draw('Poke Ball x1',x+30,y+11,{small=true,colors=Font.COLOR.NORMAL})
  if s.phase=='select'or s.phase=='throw'then
   s.highlight={x=x+2,y=y,w=w-4,h=26}
   Highlight.draw(s.highlight,s.age-s.highlightStarted)
  else s.highlight=nil end
  local text=({encounter='A wild Weedle appeared!',select=s.keyboard and 'Use Z / C to select\na Poke Ball.'or'Use D-pad up/down to select\na Poke Ball.',
   throw='Press X to throw the selected\nPoke Ball!'})[s.phase]
  if s.phase=='catch'and s.page then text=s.pages[s.page]end
  if text then
   local fit=math.min(pw/240,ph/160);local ratio=(fit>=1 and math.floor(fit)or fit)/scale
   local top=8 -- Keep the demonstration actors visible below the dialogue.
   g.push();g.translate(math.floor((width-240*ratio)/2),top-112*ratio);g.scale(ratio)
   Chrome.dialogueFrame();local _,ex,ey=Font.draw(text,16,121,{maxWidth=208,colors=Font.COLOR.NORMAL})
   Chrome.promptArrow(math.min(222,ex+2),ey,math.floor(love.timer.getTime()*8)%4);g.pop()
  end
  g.pop()
 end,1000)
end
