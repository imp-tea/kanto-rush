-- Survival policies share the same observed contact forecast as movement.
-- HP/stamina costs and finite shields are estimates, never native hit probes.
return function(K,M)
 local V={};local S,B=K.sim,K.behaviors
 local guards={barrier={duration=7},decoy={duration=5},r_minimize={kind='minimize',duration=5},
  withdraw={duration=.8},detect={duration=1},endure={duration=1.3},substitute={duration=7}}
 function V.describe(d,w,a)
  local rev=d.tune.revision;local g=guards[rev] or guards[d.status]
  if g then
   d.survival='guard';d.guard=g.kind or rev or d.status;d.duration=g.duration
   if d.guard=='withdraw' then d.recovery=.8+(d.tune.recovery or .3)end
   if d.guard=='minimize' then d.status='minimize' end
   if d.guard=='detect' then d.extraReserve=10 end
  elseif rev=='wish' or rev=='recycle' or rev=='moon' or rev=='belly_drum' then d.survival=rev end
  if rev=='wish' then d.heal=.25 end
  if rev=='recycle' then d.heal=math.min(.15,(a.potionHeal or 0)/a.maxHP*.5)end
  if rev=='ancient_ward' then d.wardBonus=true end
 end
 function V.observe(s,a,target,o)
  if not o.visible then return end
  for _,key in ipairs({'barrier','decoy'})do
   local st=target.statuses[key];local out=o.statuses[key]
   if st and out then out.layers=st.layers;out.copies=st.copies end
  end
 end
 -- Native Minimize returns to normal size over .15 seconds after expiry.
 -- Forecast a read-only body; never resize the real actor while considering a route.
 function V.body(a,at)
  local v=a.mistyMinimize
  if not v or at<v.remaining then return a end
  local scale=.75+.25*math.min(1,((v.returnAge or 0)+at-v.remaining)/.15)
  return setmetatable({hurtRadius=v.radius*scale,hurtX=v.hurtX*scale,hurtY=v.hurtY*scale},{__index=a})
 end
 function V.guard(d,travel)
  if d.guard and d.guard~='substitute' then
   return {kind=d.guard,start=travel+d.startup,finish=travel+d.startup+d.duration,cost=d.cost}
  end
 end
 local function withdrawLeft(a)
  local g=a.statuses.withdraw;local c=a.attack
  return g and c==g.cast and math.max(0,c.release+.8-c.age) or 0
 end
 function V.active(a,d)
  if d.guard=='substitute' then return a.substitute and a.substitute.remaining or 0 end
  if d.guard=='withdraw' then return withdrawLeft(a)end
  return M.remaining(a,d.guard)
 end
 -- Only a decoy actually in front of the predicted actor intercepts a shot.
 function V.covered(a,p,elapsed,at,x,y)
  local sub=a.substitute
  if not p or not sub or sub.remaining<=at or sub.hp<=0 or not p.speed or p.speed<=0 then return false end
  local flight=elapsed+at-(p.delay or 0)
  if flight<=0 then return false end
  local hit=S.circleSweep(p.x,p.y,p.dx*p.speed*flight,p.dy*p.speed*flight,
   sub.x+sub.hurtX,sub.y+sub.hurtY,sub.hurtRadius+(p.radius or 0))
  return hit and hit<1-1e-6
 end
 function V.scale(a,hit,budget,guard,elapsed,x,y)
  if hit.snapshot and hit.snapshot.unblockable then return 1 end
  local at=hit.at
  local function active(kind)
   if kind=='withdraw' and M.conditions.sleeping(a,at)then return false end
   if guard and guard.kind==kind and at>=guard.start and at<=guard.finish then return true end
   return (kind=='withdraw' and withdrawLeft(a) or M.remaining(a,kind))>at
  end
  if active('detect') and not budget.detect then budget.detect=true;return 0 end
  local scale=1
  if (hit.damaging or hit.snapshot and hit.snapshot.utilityDecoy) and active('decoy')then
   local copies=a.statuses.decoy and a.statuses.decoy.copies or 2
   copies=math.max(0,copies-(budget.decoy or 0));budget.decoy=(budget.decoy or 0)+1
   scale=scale/(copies+1)
  end
  if hit.damaging then
   if active('barrier') and hit.category=='physical' and (budget.barrier or 0)<(a.statuses.barrier and a.statuses.barrier.layers or 2)then
    budget.barrier=(budget.barrier or 0)+1;scale=scale*.55
   end
   if active('ancient_ward') and not budget.ward then budget.ward=true;scale=scale*.5 end
   if active('endure') and a.hp/a.maxHP<.3 then scale=scale*.35 end
   if active('withdraw')then
    local room=a.stamina-(guard and guard.cost or 0)-(budget.withdraw or 0)
    local loss=a.maxHP*math.min(.3,hit.weight*.05)
    if room>loss+10 then scale=scale*.15;budget.withdraw=(budget.withdraw or 0)+loss end
   end
  end
  if guard and guard.kind=='minimize' and at>=guard.start and at<=guard.finish then scale=scale*.85 end
  if hit.delivery=='projectile' and not budget.substitute and V.covered(a,hit.snapshot,elapsed,at,x,y)then
   budget.substitute=true;scale=scale*.4
  end
  return scale
 end
 function V.attackScale(o,d,elapsed)
  if M.remaining(o,'detect',elapsed)>0 then return .15 end -- A cheap attempt can still consume readiness.
  local scale=1
  if M.remaining(o,'decoy',elapsed)>0 then scale=scale/((o.statuses.decoy.copies or 2)+1)end
  if d.category=='physical' and M.remaining(o,'barrier',elapsed)>0 and not d.hpDamage and not d.bypassPhysical then scale=scale*.55 end
  if M.remaining(o,'ancient_ward',elapsed)>0 then scale=scale*.5 end
  if M.remaining(o,'endure',elapsed)>0 and o.hp and o.maxHP and o.hp/o.maxHP<=.25 then scale=scale*.4 end
  return scale
 end
 function V.coverValue(s,a,o,x,y,future)
  local sub=a.substitute
  if not sub or sub.remaining<=future or sub.hp<=0 or not o.attackCategory then return 0 end
  local ox,oy=o.x+(o.hurtX or 0),o.y+(o.hurtY or 0)
  local dx,dy=x+(a.hurtX or 0)-ox,y+(a.hurtY or 0)-oy
  local hit=S.circleSweep(ox,oy,dx,dy,sub.x+sub.hurtX,sub.y+sub.hurtY,sub.hurtRadius)
  return hit and hit<.85 and M.distance(x,y,sub.x,sub.y)>a.hurtRadius+3 and .8 or 0
 end
 local function escape(w,a,x,y)
  if B.blocked(a,'move')then return false end
  for _,v in ipairs({{24,0},{-24,0},{0,24},{0,-24}})do
   if x+v[1]>a.r and y+v[2]>a.r and x+v[1]<w.w-a.r and y+v[2]<w.h-a.r
    and M.clear(w,{x=x,y=y,r=a.r},x+v[1],y+v[2])then return true end
  end
  return false
 end
 function V.value(w,a,o,d,descs,travel,reserve,settings,distance,site)
  local missing=1-a.hp/a.maxHP;local future=travel+d.startup
  if d.survival=='wish' then
   if missing<.18 or w.wishRemaining and w.wishRemaining(a)>0 then return nil,'Healing unnecessary or Wish pending' end
   if site and M.risk(site.s,a,o,site.x,site.y,travel,d.startup+2)>1.5 and a.hp/a.maxHP<.3 then return nil,'Too exposed to wait for Wish' end
   return math.min(.25,missing)*5*.8
  elseif d.survival=='recycle' then
   return a.potionHeal and missing>.08 and math.min(missing,d.heal)*5 or nil,'No useful spent medicine to recycle'
  elseif d.survival=='moon' then
   -- Four equally likely native outcomes. No roll or selected outcome is read.
   local healing=math.min(.25,missing)*5
   local haste=M.remaining(a,'haste')<1 and .65 or 0
   local guard=M.remaining(a,'moon_guard')<1 and o.attackCategory and .9 or 0
   local stamina=M.remaining(a,'moon_stamina')<1 and math.min(1,(a.maxStamina-a.stamina+d.cost)/50) or 0
   local benefit=(healing+haste+guard+stamina)/4
   return benefit>.35 and benefit or nil,'Moonlight has little expected benefit'
  elseif d.survival=='belly_drum' then
   if a.hp/a.maxHP<.65 or M.effects.active(a,d)>1 then return nil,'HP too low or Attack already raised' end
   if site and M.risk(site.s,a,o,site.x,site.y,travel,d.startup+.4)>.6 then return nil,'Unsafe HP sacrifice' end
   local gain,key=M.effects.followup(w,a,o,descs,d,travel,reserve,distance)
   if not key or gain<1 then return nil,'No affordable physical follow-up' end
   return .3+gain*settings.follow-.6/(a.hp/a.maxHP),nil,key
  end
  if V.active(a,d)>1e-6 then return nil,'Defense already active' end
  if d.guard=='barrier' and o.attackCategory~='physical' then return nil,'No observed physical threat' end
  if d.guard=='substitute' then
   if not site or a.hp/a.maxHP<.6 or not o.attackCategory or not escape(w,a,site.x,site.y)then return nil,'Decoy needs spare HP and an exit' end
   return .7+(o.attackDelivery=='projectile' and .25 or 0)-.2/(a.hp/a.maxHP)
  end
  if not site then return nil,'Defense needs a contact forecast' end
  local horizon=math.min(2.6,d.startup+d.duration)
  local before=M.risk(site.s,a,o,site.x,site.y,travel,horizon)
  local after=M.risk(site.s,a,o,site.x,site.y,travel,horizon,false,nil,nil,V.guard(d,travel))
  local prevented=before-after
  if d.guard=='endure' and (a.hp/a.maxHP>=.3 or not escape(w,a,site.x,site.y))then return nil,'Endure needs danger and an escape' end
  if d.guard=='withdraw' and a.stamina-d.cost<reserve+12 then return nil,'Too little stamina to absorb a hit' end
  if prevented>.15 then return .35+prevented*.7 end
  if (d.guard=='barrier' or d.guard=='decoy' or d.guard=='minimize') and o.attackCategory and o.attackDamaging~=false then
   return d.guard=='barrier' and 1.1 or .75
  end
  return nil,'No contact inside the defensive window'
 end
 return V
end
