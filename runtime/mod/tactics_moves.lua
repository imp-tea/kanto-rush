-- Early-family strikes and reactive setups; all timing follows combat time.
return function(K,Early,Setup)
 local S,B,Shapes=K.sim,K.behaviors,K.combat_shapes
 local T={}
 local function fx(w,row)row.age=0;w.setupFX[#w.setupFX+1]=row end
 function T.attach(s)
  local w=s.world
  local evade=w.onDodgeEvade
  w.onDodgeEvade=function(a,b,r,c)
   if evade then evade(a,b,r,c)end
   if (B.config(r).damage or 0)>0 then a.slashReadyUntil=w.time+.7 end
  end
  local start=w.onAttackStarted
  w.onAttackStarted=function(a,c,r)
   if start then start(a,c,r)end
   if B.config(r).revision=='slash' and (a.slashReadyUntil or 0)>=w.time and a.slashReadyUntil then
    c.dodgeSlash=true;a.slashReadyUntil=nil
   end
  end
  local release=w.releaseRevision
  w.releaseRevision=function(a,c,r)
   local t=B.config(r)
   if t.revision=='rage' then
    B.status(a,t,w,a);a.statuses.rage.stacks=0;a.statuses.rage.casts={}
    a.statuses.rage.moveKey=c.key
    local effect=S.effect(w,t.impact,a.x+a.hurtX,a.y+a.hurtY,c.facing,a)
    if effect then effect.impactKey=c.key end
    S.event(w,'self',a,'Rage: ready');return true
   elseif t.revision=='spin' then
    B.cleanse(a,{'seed','root','bound'})
    if a.bindLink then Setup.clearBind(w,a)end
    if s.surfaces then s.surfaces:clearWeb(a.x,a.y,t.range,s.surfaces.onTornWeb) end
    fx(w,{kind='spin',target=a,radius=t.range,duration=.3})
   elseif t.revision=='scary' then
    c.holdUntil=c.release+.5;c.bodyEnd=c.holdUntil+t.recovery
    -- Keep the face effect at its caster rather than on a frightened foe.
    local effect=S.effect(w,t.release,a.x+a.hurtX,a.y+a.hurtY,c.facing,a)
    if effect then effect.releaseKey=c.key end
    return true
   elseif t.revision=='pursuit' then
    fx(w,{kind='pursuit',x=a.x+a.hurtX,y=a.y+a.hurtY,actor=a,duration=.25})
   end
   return release and release(a,c,r)
  end
  local damage=w.contactDamage
  w.contactDamage=function(a,b,r,c,shot,count,contact)
   if not r.adaptation then r=w.library.moves[r.id] or r end
   local t=r.adaptation and B.config(r) or r.tuning or {}
   if t.revision=='pursuit' then
    contact=contact or {};contact.retreat=Early.motion(a,b).retreat
   elseif t.revision=='slam' then
    local dx,dy=b.x+b.hurtX-a.x-a.emitterX,b.y+b.hurtY-a.y-a.emitterY
    local ax,ay=c.dx,c.dy;if not ax then ax,ay=S.normalize(dx,dy)end
    c.slamOuter=dx*ax+dy*ay>=t.range*2/3
   end
   return damage(a,b,r,c,shot,count,contact)
  end
  local after=w.afterHit
  w.afterHit=function(a,b,r,c,amount,shot)
   if after then after(a,b,r,c,amount,shot)end
   if amount<=0 then return end
   local rage=b.statuses.rage
   if rage and b.hp>0 and not rage.casts[c] then
    rage.casts[c]=true;rage.stacks=math.min(2,rage.stacks+1)
    local effect=S.effect(w,6,b.x+b.hurtX,b.y+b.hurtY,b.facing,b)
    if effect then effect.impactKey=rage.moveKey end
    S.event(w,'self',b,'Rage: Attack +'..rage.stacks)
   end
   if B.config(r).revision=='slash' and c.dodgeSlash then
    fx(w,{kind='slash_echo',target=b,duration=.22,dx=c.dx,dy=c.dy})
   elseif B.config(r).revision=='drill' then
    fx(w,{kind='drill',target=b,duration=.2,dx=c.dx,dy=c.dy})
   end
  end
  local push=w.hitPush
  w.hitPush=function(a,b,r,c,shot)
   if B.config(r).revision=='slam' then return c.slamOuter and 10 or 0 end
   return push and push(a,b,r,c,shot)
  end
  local melee=w.customMelee
  w.customMelee=function(a,c,r)
   local t=B.config(r)
   if t.revision~='scary' then return melee and melee(a,c,r)end
   if c.gazeDone then return true end
   local elapsed=c.age-c.release
   local dt=math.max(0,elapsed-(c.gazeLast or 0));c.gazeLast=elapsed
   local b=S.target(w,a);local x,y=a.x+a.emitterX,a.y+a.emitterY
   local dx,dy=b.x+b.hurtX-x,b.y+b.hurtY-y
   local inside=b.hp>0 and B.trackable(b) and not S.dodgeInvulnerable(w,b)
    and Shapes.touchesSector(dx,dy,c.dx,c.dy,t.range,math.rad(t.contact_half_angle),t.radius+b.hurtRadius)
    and not S.wallTime(w,x,y,dx,dy,0,-a.emitterY)
   c.gazeExposure=inside and (c.gazeExposure or 0)+dt or 0
   if c.gazeExposure>=.3-1e-8 then
    c.gazeDone=true;c.hadHit=S.hit(w,a,b,r,b.x+b.hurtX,b.y+b.hurtY,c)
   end
   return true
  end
 end
 return T
end
