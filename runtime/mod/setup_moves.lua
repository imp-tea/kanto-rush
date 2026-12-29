-- Early-game control/setup moves. Their actors and timers use the combat clock.
return function(K)
 local S,B=K.sim,K.behaviors
 local M={}
 local function distance(a,b)local x,y=b.x-a.x,b.y-a.y;return math.sqrt(x*x+y*y),x,y end
 local function active(w,a)return a.hp>0 and not a.withdrawn and w.actors[a.id]==a end
 function M.clearBind(w,actor)
  w.bindLinks=w.bindLinks or(w.bindLink and {w.bindLink}or{})
  for i=#w.bindLinks,1,-1 do local link=w.bindLinks[i]
   if not actor or link.owner==actor or link.target==actor then
    if link.owner.statuses.binding==link.holder then link.owner.statuses.binding=nil end
    if link.target.statuses.bound==link.victim then link.target.statuses.bound=nil end
    if link.owner.bindLink==link then link.owner.bindLink=nil end
    if link.target.bindLink==link then link.target.bindLink=nil end
    table.remove(w.bindLinks,i)
   end
  end
  w.bindLink=w.bindLinks[1] -- Legacy single-link diagnostics.
 end
 function M.clearBattle(w)
  M.clearBind(w);w.mudPatches={};w.setupFX={}
 end
 local function validBind(w,l)
  return l and not w.winner and active(w,l.owner)and active(w,l.target)
   and l.owner.statuses.binding==l.holder and l.target.statuses.bound==l.victim and l.remaining>0
 end
 function M.patchAt(w,a)
  for _,patch in pairs(w.mudPatches or {})do
   if not w.winner and (a.x-patch.x)^2+(a.y-patch.y)^2<=patch.radius^2 then return patch end
  end
 end
 local function status(duration,mult)return {remaining=duration,multiplier=mult or 1,elapsed=0,ticks=0}end
 local function fx(w,row)row.age=0;w.setupFX[#w.setupFX+1]=row end
 function M.attach(s)
  local w=s.world;w.mudPatches={};w.setupFX={};w.bindLinks={}
  local release=w.releaseRevision
  w.releaseRevision=function(a,c,r)
   local t=B.config(r)
   if t.revision=='mud_patch' then
    if w.surfaces then w.surfaces:depositSand(a.x,a.y,t.radius,true,a) end
    w.mudPatches[a.id]={owner=a,x=a.x,y=a.y,radius=t.radius,age=0,pulse=0}
    S.event(w,'self',a,'Mud Sport: grounded patch');return true
   elseif t.revision=='spore' or t.revision=='sleep_powder' then
    fx(w,{kind='powder',x=a.x,y=a.y,radius=t.range,duration=.4,sleep=t.revision=='sleep_powder'})
   elseif t.revision=='screech' then
    fx(w,{kind='sound',x=a.x+a.emitterX,y=a.y+a.emitterY,dx=c.dx,dy=c.dy,radius=t.range,duration=.3})
   elseif t.revision=='growth' then
    local result=release and release(a,c,r)
    if not result then
     B.status(a,t,w,a)
     local effect=S.effect(w,t.impact,a.x,a.y+a.hurtY,c.facing,a)
     if effect then effect.impactKey=c.key end
     S.event(w,'self',a,r.name)
    end
    if a.statuses.growth then a.statuses.growth.sun=w.weather and w.weather.name=='sun' and w.weather.remaining>0 or false end
    return true
   end
   return release and release(a,c,r)
  end
  local applied=w.afterStatus
  w.afterStatus=function(a,b,r,c,ok)
   if applied then applied(a,b,r,c,ok)end
   if ok and B.config(r).revision=='screech' then b.statuses.reflect=nil end
   if ok and B.config(r).revision=='bind' and b.statuses.bound then
    local victim=b.statuses.bound;M.clearBind(w,a);M.clearBind(w,b);b.statuses.bound=victim
    local duration=victim.remaining
    -- The link owns its clock so its fifth tick lands before both status
    -- markers disappear, independent of which actor is stepped first.
    victim.remaining=math.huge;a.statuses.binding=status(math.huge,.5)
    local link={owner=a,target=b,holder=a.statuses.binding,victim=victim,
     length=math.max(20,distance(a,b)),remaining=duration,elapsed=0,ticks=0}
    w.bindLinks[#w.bindLinks+1]=link;a.bindLink=link;b.bindLink=link;w.bindLink=w.bindLinks[1]
   end
  end
  local walk=w.walkVector
  w.walkVector=function(a,dx,dy)
   if walk then dx,dy=walk(a,dx,dy)end
   local l=a.bindLink
   if not validBind(w,l)then if l then M.clearBind(w,a)end;return dx,dy end
   local other=a==l.owner and l.target or l.owner
   if a~=l.owner and a~=l.target then return dx,dy end
   local boundSpeed=B.effectiveSlow(a,.5)
   dx,dy=dx*boundSpeed,dy*boundSpeed
   local x,y=a.x+dx-other.x,a.y+dy-other.y;local length=math.sqrt(x*x+y*y)
   local limit=math.max(l.length,distance(a,other))
   if length>limit then
    -- Limit the requested walk, then let normal collision resolution handle
    -- walls/actors. Never teleport either end or pull it through an obstacle.
    dx,dy=other.x+x/length*limit-a.x,other.y+y/length*limit-a.y
   end
   return dx,dy
  end
  local damage=w.contactDamage
  w.contactDamage=function(a,b,r,c,shot,count,contact)
   local amount=damage(a,b,r,c,shot,count,contact)
   if not amount or amount<=0 then return amount end
   if not r.adaptation then r=w.library.moves[r.id] or r end
   local t=r.adaptation and B.config(r) or r.tuning or {}
   c.focusPending=nil
   if c.focusBoost then amount=math.max(1,math.floor(amount*c.focusBoost))
   elseif a.statuses.focus and not t.channel and not t.damage_mode and (t.kind=='melee' or t.kind=='projectile' or t.kind=='beam' or t.electric_kind=='bolt') and contact and contact.lineDX then
    local x,y=b.x+b.hurtX-contact.lineX,b.y+b.hurtY-contact.lineY
    local dx,dy=contact.lineDX,contact.lineDY
    if x*dx+y*dy>=-1e-7 and math.abs(x*dy-y*dx)<=4 then
     c.focusPending={actor=a,target=b,status=a.statuses.focus,multiplier=a.statuses.focus.multiplier}
     amount=math.max(1,math.floor(amount*c.focusPending.multiplier))
    end
   end
   local patch=r.move_type=='ELECTRIC' and M.patchAt(w,b)
   if patch then
    if not w.mistyStats or not w.mistyStats.managesShields(w,a,b,r,c)then amount=math.max(1,math.floor(amount*.5))end
    c.mudContact=patch
   else c.mudContact=nil end
   return amount
  end
  local hit=w.afterHit
  w.afterHit=function(a,b,r,c,amount,shot)
   if hit then hit(a,b,r,c,amount,shot)end
   if amount>0 then
    local pending=c.focusPending
    if pending and pending.target==b then
     c.focusBoost=pending.multiplier;c.focusPending=nil
     if a.statuses.focus==pending.status then a.statuses.focus=nil end
     fx(w,{kind='focus',target=b,duration=.25})
    end
    if c.mudContact then c.mudContact.pulse=.22 end
   end
  end
  local before=w.beforeActorStep
  w.beforeActorStep=function(a,input,dt)
   if before then before(a,input,dt)end
   if a.bindLink and not validBind(w,a.bindLink)then M.clearBind(w,a)end
  end
  local step=w.stepRevisions
  w.stepRevisions=function(dt)
   if step then step(dt)end
   for i=#w.bindLinks,1,-1 do
    local l=w.bindLinks[i]
    if not validBind(w,l)then M.clearBind(w,l.owner)
    else
     local used=math.min(dt,l.remaining);l.remaining=l.remaining-used;l.elapsed=l.elapsed+used
     while l.elapsed>=.5-1e-8 and l.ticks<5 and not w.winner and l.target.hp>0 do
      l.elapsed=l.elapsed-.5;l.ticks=l.ticks+1
      S.periodicDamage(w,l.owner,l.target,2,'bound')
     end
     if l.remaining<=1e-8 or w.winner then M.clearBind(w,l.owner)end
    end
   end
   for id,p in pairs(w.mudPatches)do
    p.age=p.age+dt;p.pulse=math.max(0,p.pulse-dt)
   end
   for _,a in ipairs(w.actors)do a.statuses.mud_guard=M.patchAt(w,a) and status(.05) or nil end
   for i=#w.setupFX,1,-1 do
    local e=w.setupFX[i];e.age=e.age+dt
    if e.age>=e.duration then table.remove(w.setupFX,i)end
   end
  end
 end
 -- Native-pixel procedural additions; no new painted assets.
 function M.drawMud(p,x,y)
  local g=love.graphics;local fade=math.min(1,p.age/.16)
  if not p.pixels then
   p.pixels={}
   for iy=-p.radius,p.radius,2 do for ix=-p.radius,p.radius,2 do
    if ix*ix+iy*iy<=(p.radius-1)^2 then
     p.pixels[#p.pixels+1]={ix,iy,(ix*7+iy*11)%17}
    end
   end end
  end
  for _,v in ipairs(p.pixels)do
   local shine=v[3]<3
   g.setColor(shine and .50 or .32,shine and .34 or .21,shine and .18 or .10,fade*(shine and .65 or .48))
   g.rectangle('fill',math.floor(x+v[1]),math.floor(y+v[2]),2,2)
  end
  g.setColor(.8,.62,.3,fade*(p.pulse>0 and .95 or .45));g.setLineWidth(1)
  g.circle('line',x,y,p.radius)
  if p.age<.35 then
   for i=1,12 do local angle=i*2.39996;local t=p.age/.35
    g.setColor(.58,.39,.17,1-t);g.rectangle('fill',math.floor(x+math.cos(angle)*p.radius*t),math.floor(y+math.sin(angle)*p.radius*t-math.sin(t*math.pi)*12),2,2)
   end
  end
 end
 function M.drawLink(w,l,x,y)
  if not validBind(w)then return end
  local g=love.graphics;local dx,dy=l.target.x-l.owner.x,l.target.y-l.owner.y
  local length=math.sqrt(dx*dx+dy*dy);local nx,ny=-dy/math.max(1,length),dx/math.max(1,length)
  for i=0,math.ceil(length)do
   local t=i/math.max(1,math.ceil(length));local wave=math.sin(t*math.pi*8+w.time*7)*2
   g.setColor(.85,.74,.47,.9);g.rectangle('fill',math.floor(x+dx*t+nx*wave),math.floor(y+dy*t+ny*wave),1,1)
  end
  g.setColor(.9,.78,.5,.85);g.setLineWidth(1)
  local radius=math.max(5,l.target.hurtRadius)
  for i=0,1 do g.ellipse('line',x+dx,y+dy+i*4-2,radius,3)end
 end
 function M.drawFX(e,x,y)
  local g=love.graphics;local t=e.age/e.duration
  if e.kind=='powder' then
   for i=1,22 do local angle=i*2.39996;local r=e.radius*t
    g.setColor(e.sleep and .65 or 1,e.sleep and .72 or .84,e.sleep and 1 or .25,(1-t)*.8)
    g.rectangle('fill',math.floor(x+math.cos(angle)*r),math.floor(y+math.sin(angle)*r-5-math.sin(t*math.pi)*6),2,2)
   end
  elseif e.kind=='sound' then
   local angle=math.atan2(e.dy,e.dx);g.setColor(1,.85,.65,1-t);g.setLineWidth(1)
   for i=0,2 do g.arc('line','open',x,y,math.max(1,e.radius*t-i*6),angle-.45,angle+.45)end
  elseif e.kind=='spin' then
   g.setColor(.86,.94,1,1-t);g.setLineWidth(1)
   for i=0,2 do local a=t*math.pi*4+i*math.pi*2/3
    g.arc('line','open',x,y,e.radius*(.6+.4*t),a,a+1)
   end
  elseif e.kind=='pursuit' then
   local dx,dy=e.actor.x+e.actor.hurtX-e.x,e.actor.y+e.actor.hurtY-e.y
   g.setColor(.5,.35,.65,(1-t)*.65);g.setLineWidth(3);g.line(x,y,x+dx,y+dy)
  elseif e.kind=='slash_echo' or e.kind=='drill' then
   local side=math.floor(t*3)%2==0 and -2 or 2
   local dx,dy=e.dx,e.dy
   g.setColor(1,.9,1,(1-t)*.8);g.setLineWidth(1)
   if e.kind=='drill' then g.line(x-dx*5-dy*side,y-dy*5+dx*side,x+dx*5-dy*side,y+dy*5+dx*side)
   else for i=-1,1,2 do g.line(x-dy*7+dx*i*3,y+dx*7+dy*i*3,x+dy*7+dx*i*3,y-dx*7+dy*i*3)end end
  elseif e.kind=='focus' then
   g.setColor(1,.9,.4,1-t);g.setLineWidth(2)
   g.line(x-8,y,x+8,y);g.line(x,y-8,x,y+8)
  end
 end
 return M
end
