-- Native FireRed art in compact mirrored corner panels. All crop work is
-- cached from the imported RGBA metadata; no GPU readback or new artwork.
return function(Status,Style)
 local Pokemon=require('src.core.game3.pokemon')
 local TrainerPic=require('src.core.game3.trainer_pic')
 local Trainers=require('src.core.game3.scripting.trainers')
 local Constants=require('src.core.game3.constants.firered.trainer_classes').byName
 local Dataset=require('src.core.game3.dataset')
 local Extract=require('src.import.gba.extract_island1')
 local Chrome=require('src.ui.game3.battle_chrome')
 local Dex=require('src.core.game3.dex')
 local PokedexChrome=require('src.ui.game3.pokedex_chrome')
 local Font=require('src.ui.game3.frlg_font')
 local g=love.graphics
 local H={holdSeconds=.5,slideSeconds=.32};H.__index=H
 local bounds,quads={},setmetatable({},{__mode='k'})
 local function cropBounds(rel)
  if bounds[rel]then return bounds[rel]end
  local raw=Dataset.cache():read((Extract.CACHE_ROOT or 'data/generated/gba')..'/'..rel)
  local x1,y1,x2,y2=64,64,0,0
  if raw and #raw>=64*64*4 then
   for y=0,63 do for x=0,63 do
    if raw:byte((y*64+x)*4+4)>0 then x1=math.min(x1,x);y1=math.min(y1,y);x2=math.max(x2,x+1);y2=math.max(y2,y+1)end
   end end
  end
  local b=x2>x1 and {x=x1,y=y1,w=x2-x1,h=y2-y1}or{x=0,y=0,w=64,h=64}
  bounds[rel]=b;return b
 end
 local function text(value,x,y,maxWidth,white)
  if maxWidth and Font.measure(value,{small=true})>maxWidth then
   while #value>0 and Font.measure(value..'...',{small=true})>maxWidth do value=value:sub(1,-2)end
   value=value..'...'
  end
  Font.draw(value,x,y,{small=true,colors=white and Font.COLOR.WHITE or Font.COLOR.NORMAL})
 end
 local function box(x,y,w,h)Style.panel(x,y,w,h,true)end
 local function cutArt(entry,b,cx,top,rect,flip)
  if not entry or not entry.image then return end
  local sx=flip and -1 or 1
  local dx=math.floor(cx-(flip and 64-b.x-b.w/2 or b.x+b.w/2))
  local dy=math.floor(top-b.y)
  -- Clip by source quad, so HUD transforms/window scaling never affect crop.
  local left,right=math.max(0,rect.x-dx),math.min(64,rect.x+rect.w-dx)
  local up,down=math.max(0,rect.y-dy),math.min(64,rect.y+rect.h-dy)
  if right<=left or down<=up then return end
  local qx=flip and 64-right or left
  local key=table.concat({qx,up,right-left,down-up},':')
  local cache=quads[entry.image]or{};quads[entry.image]=cache
  local quad=cache[key]
  if not quad then quad=g.newQuad(qx,up,right-left,down-up,entry.image:getDimensions());cache[key]=quad end
  g.setColor(1,1,1,1)
  g.draw(entry.image,quad,dx+(flip and right or left),dy+up,0,sx,1)
 end
 function H.new(s,memory)
  local self=setmetatable({s=s,status=Status.new(s,memory),art={},motion={
   {amount=1,target=1,from=1,age=0,hold=H.holdSeconds},
   {amount=1,target=1,from=1,age=0,hold=H.holdSeconds}}},H)
  self:update(0);return self
 end
 function H:reveal(side)
  self.motion[side].hold=H.holdSeconds
 end
 function H:update(dt)
  self.status:update();dt=math.max(0,dt or 0)
  local s=self.s;local lock=s.world.actors[1].lockTarget
  if s.mon~=self.lastMon then self:reveal(1)end
  if s.foe~=self.lastFoe or s.targetId~=self.lastTarget or(lock and lock~=self.lastLock)then self:reveal(2)end
  self.lastMon,self.lastFoe,self.lastTarget,self.lastLock=s.mon,s.foe,s.targetId,lock
  if s.transfer then
   if s.coop then
    -- These are the local lead and chosen target on this screen.
    for i=1,2 do if s.transfer.members[s.world.actors[i]] then self:reveal(i) end end
   else self:reveal(s.transfer.actor.id==1 and 1 or 2) end
  end
  -- Start the half-second hold only when the player actually has control,
  -- and only after a newly revealed portrait has finished opening.
  local busy=(s.intro or 0)>0 or s.wildIntro or s.introPrompt or s.tutorial
   or s.cut or s.transfer or s.ball or s.choosingReplacement or s.catchingUI
   or s.evolving or s.returnPan or s.world.winner
   or(s.clock and s.clock.rate==0)
  for _,m in ipairs(self.motion)do
   local wasOpen=m.amount==1
   local target=m.hold>0 and 1 or 0
   if target~=m.target then m.target,m.from,m.age=target,m.amount,0 end
   m.age=math.min(H.slideSeconds,m.age+dt)
   local p=m.age/H.slideSeconds;local ease=p*p*(3-2*p)
   m.amount=m.from+(m.target-m.from)*ease
   if not busy and wasOpen and m.amount==1 then m.hold=math.max(0,m.hold-dt)end
  end
 end
 function H:artFor(side)
  local s=self.s;local mon=side==1 and (s.watchedAlly and s.watchedAlly.labMon or s.mon) or s.foe
  local species=Pokemon.monPicSpecies(mon);local shiny=Pokemon.isShiny(mon)
  local trainerId
  if side==1 then trainerId=s.game.session.gender==1 and Constants.TRAINER_PIC_LEAF or Constants.TRAINER_PIC_RED
  elseif s.trainerPic then trainerId=s.trainerPic
  elseif s.trainerId then local t=Trainers.get(s.trainerId);trainerId=t and t.pic end
  local key=tostring(species)..':'..tostring(shiny)..':'..tostring(trainerId)
  local art=self.art[side]
  if not art or art.key~=key then
   art={key=key,species=species,pokemon=Pokemon.monFrontPic(mon),bounds=cropBounds('pokemon/front/'..species..'.rgba'),trainerId=trainerId}
   if trainerId then art.trainer=TrainerPic.front(trainerId);art.trainerBounds=cropBounds('trainers/front/'..trainerId..'.rgba')end
   self.art[side]=art
  end
  return art
 end
 function H:party(side)
  local s=self.s;local kinds={}
  if s.lab and s.group or side==2 and not s.trainerId then return kinds end
  local roster=side==1 and(s.partyRoster or s.team)or s.opponents
  for i=1,6 do
   local mon=roster[i];local actor
   if side==1 then
    local slot=i
    if s.teamSlots then slot=s.teamSlots[i]end
    actor=slot and s.fighters and s.fighters[slot]
   elseif s.group then
    for id=2,#s.world.actors do local a=s.world.actors[id];if a.groupSlot==i then actor=a;break end end
   elseif i==s.enemySlot then actor=s.world.actors[2]end
   if not mon then kinds[i]='empty'
   elseif (actor and actor.hp or mon.hp or 0)<=0 then kinds[i]='faint'
   elseif actor and((actor.sleep or 0)>0 or actor.statuses.burn or actor.statuses.poison or actor.statuses.toxic or actor.statuses.freeze or actor.statuses.numb)
     or mon.status and mon.status~=0 and mon.status~=''then kinds[i]='status'
   else kinds[i]='ok'end
  end
  return kinds
 end
 function H.layout(width,height,side,headerWidth,hasParty,hasTrainer,openness)
  local footer=34
  local w=math.max(91,math.min(112,(headerWidth or 80)+12))
  local plateH=28+(hasParty==false and 0 or 8)
  local fullH=math.min(hasTrainer and 54 or 44,math.max(12,math.floor((height-footer-10)/2)-plateH-6))
  local pictureH=math.floor(fullH*math.max(0,math.min(1,openness or 1))+.5)
  local h=pictureH+plateH+6
  local x=side==2 and 4 or width-w-4;local y=side==2 and 4 or height-footer-h-4
  local imageY=side==2 and y+3 or y+3+plateH
  local plateY=side==2 and y+3+pictureH or y+3
  return {x=x,y=y,w=w,h=h,barsY=plateY+11,nameY=plateY-2,plateY=plateY,plateH=plateH,
   image={x=x+3,y=imageY,w=w-6,h=pictureH},partyY=plateY+26,
   fullImageH=fullH,rows=math.max(1,math.floor((plateH+6)/13)),statusWidth=math.min(150,width-w-9),direction=side==2 and 1 or -1,footer=footer}
 end
 function H.statusLayout(p,rows)
  -- Stay within the portrait's vertical strip. The player's first condition
  -- starts at its bottom edge; overflow also starts low, in the next column.
  local result,used,index={},0,1
  while index<=#rows do
   local room=p.statusWidth-used
   if room<40 then break end
   local last=math.min(#rows,index+p.rows-1);local w=40
   local limit=76
   for i=index,last do
    local badge=rows[i].badge
    w=math.max(w,Font.measure(rows[i].label,{small=true})+(badge and 15 or 6))
    if badge then limit=90 end
   end
   w=math.min(limit,room,w)
   local x=p.direction==1 and p.x+p.w+1+used or p.x-1-used-w
   for i=index,last do
    local y=p.direction==1 and p.y+(i-index)*13 or p.y+p.h-(i-index+1)*13
    result[#result+1]={x=x,y=y,w=w,h=13,row=rows[i]}
   end
   used=used+w+1;index=last+1
  end
  if index<=#rows and #result>0 then result[#result].overflow=#rows-#result+1 end
  return result
 end
 function H:drawSide(side,width,height,moveWidth)
  local s=self.s;local a=s.world.actors[side==1 and 1 or(s.targetId or 2)];local mon=side==1 and s.mon or s.foe
  local name=side==1 and s.playerName or s.enemyName
  if side==1 and s.watchedAlly then
   a=s.watchedAlly
   mon,name=a.labMon,s.world.library.bodies[tostring(a.species)].name
  end
  local level=tostring(mon.level)
  local levelWidth=Font.advance(Font.CHAR_LV_2,{small=true})+Font.measure(level,{small=true})
  local balls=self:party(side)
  local counts=s.lab and s.group
  local art=self:artFor(side)
  local gender=side==2 and s.towerGhost=="mother" and mon.gender or Pokemon.gender(mon.species or mon.speciesId,mon.personality or 0)
  local symbol=gender=='M' and '♂'or gender=='F' and '♀'or nil
  local genderWidth=symbol and Font.measure(symbol,{small=true})+3 or 0
  local caught=side==2 and not (s.trainerId or s.dojo or s.towerGhost=='hidden') and Dex.isCaught(s.game.session.dex,mon.species)
  local markerWidth=caught and 10 or 0
  local p=H.layout(width,height,side,Font.measure(name,{small=true})+3+levelWidth+genderWidth+markerWidth,counts or #balls>0,art.trainer~=nil,self.motion[side].amount)
  self.panels=self.panels or {};self.panels[side]=p
  p.gender=symbol
  self.s.hud:mark(p.x,p.y,p.w,p.h+2)
  Style.panel(p.x,p.y,p.w,p.h)
  local nameWidth=math.min(Font.measure(name,{small=true}),p.w-12-levelWidth-genderWidth-3-markerWidth)
  text(name,p.x+5,p.nameY,nameWidth)
  local levelX=p.x+8+nameWidth
  if symbol then
   Font.draw(symbol,levelX,p.nameY,{small=true,colors=gender=='M' and Font.COLOR.MALE or Font.COLOR.FEMALE})
   levelX=levelX+genderWidth
  end
  levelX=levelX+Font.drawGlyph(Font.CHAR_LV_2,levelX,p.nameY,{small=true,colors=Font.COLOR.NORMAL})
  text(level,levelX,p.nameY)
  if caught then PokedexChrome.drawCaughtMarker(p.x+p.w-12,p.plateY+2) end
  local image=p.image
  if image.h>0 then
  -- Slide full-size artwork behind a shrinking window; do not rescale it
  -- or recalculate its composition during the animation.
  local artY=side==2 and image.y-(p.fullImageH-image.h)or image.y
  Style.clip(image)
  g.setColor(Style.portrait);g.rectangle('fill',image.x,image.y,image.w,image.h)
  g.setColor(.83,.88,.78,1);g.rectangle('fill',image.x,image.y+image.h-5,image.w,5)
  if art.trainer then
   cutArt(art.trainer,art.trainerBounds,image.x+17,artY-2,image,side==2)
  end
  -- Large sprites fill the width; shifting them for the trainer would crop
  -- off faces near an edge (notably Snorlax's reclining front portrait).
  local center=image.x+(art.trainer and art.bounds.w<image.w*.8 and math.floor(image.w*.68)or image.w/2)
  local drop=art.trainer and math.min(22,math.max(0,p.fullImageH-22))or 0
  local top=artY+drop+math.max(0,math.floor((p.fullImageH-drop-math.min(p.fullImageH-drop,art.bounds.h))/2))
  cutArt(art.pokemon,art.bounds,center,top,image,side==2)
  if a.passiveName then
   text(a.passiveName,image.x+2,artY+p.fullImageH-12,image.w-4,true)
  end
  g.setStencilTest()
  g.setColor(Style.edge);g.rectangle('fill',image.x,side==2 and image.y+image.h or image.y-1,image.w,1)
  end
  s.meters:draw(a,p.x+4,p.barsY,p.w-8)
  if counts then
   local alive,total=0,0
   for _,actor in ipairs(s.world.actors)do
    if actor.team==side and actor.labMon~=s.lab.empty then
     total=total+1
     if actor.hp>0 and not actor.withdrawn then alive=alive+1 end
    end
   end
   local label=(side==1 and "Team " or "Foes ")..alive.."/"..total
   local x=p.x+math.floor((p.w-Font.measure(label,{small=true}))/2)
   text(label,x,p.partyY-4)
  end
  s.tPartyCenters=s.tPartyCenters or {}
  for i,kind in ipairs(balls)do
   local x=p.x+math.floor((p.w-58)/2)+(i-1)*10
   Chrome.drawPartyBall(x,p.partyY,kind)
   local mon=side==1 and(s.partyRoster or s.team)[i]or s.opponents[i]
   if mon then
    s.tPartyCenters[mon]={x=x+4,y=p.partyY+4,panel={x=p.x,y=p.y,w=p.w,h=p.h}}
    if s.tFlow and s.tFlow.marks[mon]then g.setColor(1,.83,.36,.9);g.circle('line',x+4,p.partyY+4,5)end
   end
  end
  local available=side==2 and width-(moveWidth or 0)-6 or width
  if side==2 then p.statusWidth=math.max(40,math.min(p.statusWidth,available-p.x-p.w-4))end
  local statusPanel=p
  if side==2 and available-p.x-p.w-4<40 then
   statusPanel={x=p.x-p.w-1,y=p.y+p.h+1,w=p.w,h=p.h,rows=p.rows,statusWidth=76,direction=1}
  end
  local cards=H.statusLayout(statusPanel,self.status:get(a))
  for _,r in ipairs(cards)do
   local row=r.row;local x,y,w=r.x,r.y,r.w
   self.s.hud:mark(x,y,w,r.h)
   box(x,y,w,r.h)
   if r.overflow then text('+'..r.overflow..' effects',x+3,y-2,w-6)
   else
    -- FONT_SMALL includes a top bearing. Lift it two pixels to keep its
    -- complete 13px glyph cell above the dedicated timer line at y+11.
    local inset=row.badge and 12 or 3
    if row.badge then Style.passiveBadge(row.badge,x+3,y+3) end
    text(row.label,x+inset,y-2,w-inset-3)
    if row.fraction or row.progress then
     g.setColor(.76,.80,.75,1);g.rectangle('fill',x+3,y+11,w-6,1)
     g.setColor(row.color[1],row.color[2],row.color[3],1)
     g.rectangle('fill',x+3,y+11,math.max(1,math.floor((w-6)*(row.fraction or row.progress)+.5)),1)
    elseif not row.badge then
     g.setColor(row.color[1],row.color[2],row.color[3],1);g.rectangle('fill',x+2,y+3,1,6)
    end
   end
  end

 end
 function H:draw(width,height,moveWidth)
  if not self.s.ghostOpacity and not (self.s.lab and self.s.world.practice) then self:drawSide(2,width,height,moveWidth) end
  self:drawSide(1,width,height,moveWidth)
 end
 return H
end
