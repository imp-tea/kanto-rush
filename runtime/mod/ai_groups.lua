-- Local coordination from delayed bodies and committed tells. No other brain's
-- pending plan, future input, hidden move slots or native hit rolls are read.
return function(K,M)
 local G={};local S,B=K.sim,K.behaviors
 local Types=require('src.core.game3.battle.types')
 local function neutral(a,source)
  local mark=a.statuses.identified;local identity=source.battler and source.battler.mon or source
  return math.max(M.remaining(source,'odor_sleuth'),mark and mark.sources and mark.sources[identity] or 0)
 end
 G.neutral=neutral
 function G.label(a,source,o,w)
  local c=source.attack
  local function label(p)
   p.friendly=not S.hostile(a,source);p.sourceId=source.id
   p.neutralFor=math.max(p.neutralFor or 0,neutral(a,source))
   p.unknownType=c and (c.key:match('MOVE_HIDDEN_POWER$') or c.key:match('MOVE_WEATHER_BALL$') or c.key:match('MOVE_STRUGGLE$'))
   p.sureHit=source.statuses.sure_shot~=nil or c and S.config(w.library.moves[c.key]).sure_hit
  end
  if o.strike then o.strike.type=o.strike.type or o.attackType;label(o.strike)end
  -- In-flight fronts already carry the real shooter, which can be a third fighter.
  for _,p in ipairs(o.lines or {})do if not p.sourceId then label(p)end end
  for _,name in ipairs({'shots','beams'})do for _,p in ipairs(o[name] or {})do if p.predicted then label(p)end end end
 end
 function G.susceptible(a,p,elapsed)
  if not p.damaging or not p.type or p.unknownType or (p.neutralFor or 0)>(elapsed or 0)then return true end
  return Types.effectiveness(Types.ID[p.type],a.battler and a.battler.type1,a.battler and a.battler.type2)>0
 end
 function G.observe(s,a,target,o)
  local w=s.world;o.others={}
  for _,source in ipairs(w.actors)do
   if source~=a and source~=target and source.hp>0 and not source.withdrawn and B.trackable(source) and source.attack then
    local c=source.attack;local r=w.library.moves[c.key];local t=S.config(r)
    local other={at=o.at,visible=true,x=source.x,y=source.y,r=source.r,hurtX=source.hurtX,hurtY=source.hurtY,
     hurtRadius=source.hurtRadius,statuses={},shots={},sleep=source.sleep,weaken=source.weaken}
    for key,v in pairs(source.statuses)do other.statuses[key]={remaining=v.remaining}end
    if t.kind~='self' and t.kind~='projectile' and t.kind~='beam' and not t.channel then
     other.attackDelivery=t.kind;other.attackType=r.move_type;other.attackCategory=r.category
     other.attackDamaging=not t.no_damage and (t.damage or 0)>0
     other.strike={threat=c,dx=c.dx,dy=c.dy,range=t.range or 0,radius=t.radius or 0,
      melee=t.kind=='melee' or t.kind=='vines',contact=(c.release-c.age)/(c.released and 1 or c.startupRate or 1)+(t.vine_extend or 0)}
    end
    M.observe(s,a,source,other,true)
    local friendly=not S.hostile(a,source)
    G.label(a,source,other,w)
    -- Flash affects hostiles; Scary Face only affects the caster's target.
    if friendly then other.flash=nil;other.gaze=nil end
    for _,name in ipairs({'shots','lines','areas','beams'})do for _,p in ipairs(other[name] or {})do
     o[name][#o[name]+1]=p
    end end
    other.friendly=friendly;other.sourceId=source.id
    o.others[#o.others+1]=other
   end
  end
 end
 local function position(ally,elapsed)
  local lead=math.min(.35,math.max(0,elapsed))
  return (ally.footX or ally.x)+(ally.vx or 0)*lead,(ally.footY or ally.y)+(ally.vy or 0)*lead
 end
 function G.spacing(a,o,x,y,elapsed)
  local cost=0
  for _,ally in ipairs(o.allies or {})do
   local ax,ay=position(ally,elapsed);local distance=M.distance(x,y,ax,ay)
   local gap=a.r+(ally.bodyRadius or ally.r or 8)+10
   cost=cost+math.max(0,gap-distance)/math.max(1,gap)*1.7
   -- Avoid lining up behind a closer teammate, even before a projectile exists.
   local tx,ty=o.x-x,o.y-y;local length=math.sqrt(tx*tx+ty*ty)
   if length>1 then
    local along=((ax-x)*tx+(ay-y)*ty)/length
    local side=math.abs((ax-x)*ty-(ay-y)*tx)/length
    if along>0 and along<length and side<gap then cost=cost+(1-side/gap)*.75 end
   end
  end
  return cost
 end
 function G.points(s,a,o,add,preferred)
  if not o.allies or #o.allies==0 then return end
  local nx,ny=S.normalize(a.x-o.x,a.y-o.y)
  -- Bounded alternative approach arcs, not assigned omniscient formations.
  for _,angle in ipairs({1,-1,1.6,-1.6,2.2,-2.2})do
   local dx,dy=K.combat_shapes.rotate(nx,ny,angle)
   add(o.x+dx*preferred,o.y+dy*preferred)
  end
  for _,ally in ipairs(o.allies)do
   local ax,ay=position(ally,0);local dx,dy=S.normalize(ax-o.x,ay-o.y)
   for _,side in ipairs({-1,1})do add(ax-dy*30*side,ay+dx*30*side)end
  end
 end
 function G.lane(w,a,o,x,y,d,elapsed)
  if not d or d.self then return true end
  local ox,oy=x+(a.emitterX or 0),y+(a.emitterY or 0)
  local tx,ty=o.x+(o.hurtX or 0),o.y+(o.hurtY or 0)
  local dx,dy=S.normalize(tx-ox,ty-oy)
  for _,ally in ipairs(o.allies or {})do
   local ax,ay=position(ally,elapsed);ax=ax+(ally.hurtX or 0);ay=ay+(ally.hurtY or 0)
   local hit
   if d.kind=='melee' or d.kind=='vines' then
    hit=K.combat_shapes.touchesSector(ax-ox,ay-oy,dx,dy,d.reach,math.rad(d.tune.contact_half_angle or 0),(ally.r or 8)+(d.tune.radius or 0))
   elseif d.kind=='beam' and (d.tune.cone_degrees or 0)>0 then
    hit=K.combat_shapes.touchesSector(ax-ox,ay-oy,dx,dy,d.reach,math.rad(d.tune.cone_degrees),(ally.r or 8)+(d.tune.radius or 0))
   elseif d.kind=='beam' then
    hit=S.circleSweep(ox,oy,dx*d.reach,dy*d.reach,ax,ay,(ally.r or 8)+(d.tune.radius or 0))
   else hit=S.circleSweep(ox,oy,tx-ox,ty-oy,ax,ay,(ally.r or 8)+(d.tune.radius or 0))end
   if hit and not S.wallTime(w,ox,oy,ax-ox,ay-oy,0,-(a.emitterY or 0))then return false end
  end
  return true
 end
 return G
end
