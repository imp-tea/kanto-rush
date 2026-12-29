-- Route 3 / Mt. Moon utility moves. State belongs to the actor or released
-- cast; all durations use combat time and expire through the normal status path.
return function(K,Stamina)
 local S,B=K.sim,K.behaviors
 local M={}
 local function active(w,a)return a and a.hp>0 and not a.withdrawn and w.actors[a.id]==a end
 function M.same(a,b,lib)
  local function canonical(key)
   local r=key and lib and lib.moves[key]
   return (r and r.borrowedFrom or key or ''):match(':([^:]+)$')
  end
  return a and b and canonical(a)==canonical(b)
 end
 function M.disabled(a,key,lib)
  local v=a.statuses.disabled
  return v and v.remaining>0 and M.same(v.markedMove,key,lib)
 end
 function M.cost(a,key,base,lib)
  local v=a.statuses.encore
  if key=='dodge' or not v or not v.markedMove then return base end
  if M.same(v.markedMove,key,lib)then return base>0 and math.max(1,base-6)or 0 end
  return base+10
 end
 function M.pay(a,key,base,deferred,lib,scale)
  local cost=M.cost(a,key,base,lib)
  scale=scale or 1
  if a.stamina<cost*scale then return false end
  local v=a.statuses.encore
  if v and key~='dodge' and v.markedMove and not M.same(v.markedMove,key,lib)then a.statuses.encore=nil end
  if deferred then
   -- A stream gets its repeat discount on the first pulse only. A switch
   -- surcharge is paid now; subsequent pulses retain their authored upkeep.
   a.encorePulseDiscount=math.max(0,base-cost)
   Stamina.spend(a,math.max(0,cost-base)*scale);Stamina.delay(a)
  else Stamina.spend(a,cost*scale,key=='dodge')end
  return true
 end
 function M.attach(s)
  local w=s.world
  w.sameMove=function(a,b)return M.same(a,b,w.library)end
  w.actionCost=function(a,key,base)return M.cost(a,key,base,w.library)*(w.passiveCostScale and w.passiveCostScale(a,key) or 1)end
  local can=w.canAttack
  w.canAttack=function(a,key,ownOnly)return not M.disabled(a,key,w.library)and(not can or can(a,key,ownOnly))end
  local before=w.beforeAttack
  w.beforeAttack=function(a,key)
   local t=B.config(w.library.moves[key])
   local staminaBefore=a.stamina
   local previous=a.chargingHydro
   if (t.revision=='hydro' or t.revision=='solar')and not a.hydroFiring
    and not(a.chargingHydro and a.chargingHydro.key==key)then
    -- Stored-charge moves pay upkeep while held, not a flat cast cost.
    -- Encore taxes a change once at the beginning, never on each charge tick.
    if not M.pay(a,key,0,false,w.library,w.passiveCostScale and w.passiveCostScale(a,key))then return true end
   end
   local result=before and before(a,key)
   if a.chargingHydro and a.chargingHydro~=previous then a.chargingHydro.staminaPaid=staminaBefore-a.stamina end
   return result
  end
  local start=w.onAttackStarted
  w.onAttackStarted=function(a,c,r)
   if start then start(a,c,r)end
   c.encorePulseDiscount=a.encorePulseDiscount;a.encorePulseDiscount=nil
   if B.config(r).revision=='splash'then
    local x,y=a.splashInputX or 0,a.splashInputY or 0
    if x*x+y*y<.01 then x,y=-c.dy,c.dx end
    c.hopX,c.hopY=S.normalize(x,y)
    c.bodyEnd=math.max(c.bodyEnd,c.release+.18)
   end
  end
  local released=w.onAttackReleased
  w.onAttackReleased=function(a,c,r)
   if not c.mirrored then
    a.lastReleasedMove=c.key
    if a.statuses.charged and r.move_type=='ELECTRIC' and B.config(r).damage>0 then
     c.chargeBoost=1.5;a.statuses.charged=nil
    end
   end
   if released then released(a,c,r)end
  end
  local contact=w.contactDamage
  w.contactDamage=function(a,b,r,c,...)
   local t=B.config(r)
   if (t.status=='disabled'or t.status=='encore')and not b.lastReleasedMove then return nil end
   local value=contact(a,b,r,c,...)
   return value and (c.chargeBoost and math.floor(value*c.chargeBoost+.5)or value)
  end
  local after=w.afterStatus
  w.afterStatus=function(a,b,r,c,applied)
   if after then after(a,b,r,c,applied)end
   if not applied then return end
   local t=B.config(r)
   if t.status=='disabled' or t.status=='encore'then
    if b.statuses[t.status]then b.statuses[t.status].markedMove=b.lastReleasedMove end
   elseif t.revision=='wrap' and b.statuses.root then
    b.statuses.root.wrapSource=a
    b.statuses.root.wrapDuration=b.statuses.root.remaining
    b.statuses.root.leash=t.range+t.radius+b.hurtRadius+2
   end
  end
  local valid=w.validateStatus
  w.validateStatus=function(a,key,v)
   if v.wrapSource then
    local source=v.wrapSource
    if not active(w,a)or not active(w,source)or source.dodge then return false end
    local x,y=a.x+a.hurtX-source.x-source.emitterX,a.y+a.hurtY-source.y-source.emitterY
    if x*x+y*y>v.leash*v.leash then return false end
   end
   return not valid or valid(a,key,v)
  end
  local release=w.releaseRevision
  w.releaseRevision=function(a,c,r)
   if B.config(r).revision=='splash'then
    local g=w.surfaces
    local i=g and g:index(a.x,a.y)
    a.splashHop={cast=c,age=0,duration=.18,dx=c.hopX,dy=c.hopY,
     wet=i and g:conductive(i),radius=B.config(r).radius}
    return true
   end
   return release and release(a,c,r)
  end
  local beforeStep=w.beforeActorStep
  w.beforeActorStep=function(a,input,dt)
   if beforeStep then beforeStep(a,input,dt)end
   a.splashInputX,a.splashInputY=input.mx or 0,input.my or 0
  end
  local step=w.stepRevisions
  w.stepRevisions=function(dt)
   if step then step(dt)end
   for _,a in ipairs(w.actors)do
    local h=a.splashHop
    if h then
     if w.winner or not active(w,a)or a.attack~=h.cast or a.hurt>0 or B.blocked(a,'move')then a.splashHop=nil
     else
      local travel=math.min(dt,h.duration-h.age)*14/h.duration
      local wall=S.sweepBody(w,a,h.dx*travel,h.dy*travel,true);h.age=h.age+dt
      if wall or h.age>=h.duration then
       a.splashHop=nil
       if h.wet then w.surfaces:wet(a.x,a.y,h.radius,true) end
       local effect=S.effect(w,22,a.x,a.y,a.facing)
       if effect then effect.impactKey=h.cast.key end
       if w.onSplashLanding then w.onSplashLanding(a,h) end
      end
     end
    end
   end
  end
 end
 return M
end
