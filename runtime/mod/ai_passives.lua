-- Own passive incentives and public aftermath. These are coarse expectations:
-- no native hit probes, random rolls, hidden opponent traits or future inputs.
return function(K,M)
 local P={};local S,B=K.sim,K.behaviors
 local Types=require('src.core.game3.battle.types').ID
 -- Explicit review decisions, including passives whose native result is already
 -- represented by ordinary HP, costs, conditions or terrain. Unknown traits
 -- must be reviewed before they enter a tactical loadout.
 P.policies={
  plating='Physical contact mitigation',tempered='One matching typed ward',mirrored_surface='Uncertain hostile projectile reflection',
  scale_ward='Finite matching typed resistance',gathering_power='Distinct landed moves',majestic='Native own control-loss scale',
  opportunist='Witnessed recovery pressure',hunter='Approach speed from copied position',siphon='Available stamina on a witnessed target',
  shed_skin='Native remaining own condition clocks',swarm='Native low-HP action and upkeep cost',sticky_contact='Ready melee slow',
  haunting_step='Safe crossing and owned mark follow-up',lingering_fear='Safe close sidestep; no invitation to be hit',last_wisp='React to actual healing; no predicted KO credit',
  frostbite='Ready contact slow',ice_armor='Quiet-time first-contact plate',cold_trail='Ice attack and safe retreat trail',
  interrogator='Witnessed confusion damage',mind_shield='Own paid progress and finite current shield',insight='Established own focus; uncertain evasion',
  compacted='Stationary startup interruption resistance',firm_footing='Own terrain penalty and displacement resistance',sand_wake='Safe close dodge and copied dust fields',
  stone_guard='One ready direct-hit guard',heavy_impact='Physical close-range separation',wall_shelter='Native own wall benefit at a candidate site',
  take_root='Stationary healing window',perennial='Actual revival protection; no assumed extra HP',clinging_growth='Native reactive root; no reward for taking a hit',
  venomous='Uncertain poison on susceptible observed types',toxic_hunger='Ready healing against witnessed poison',sludge_skin='Copied hostile sludge; no reward for taking a hit',
  smolder='Uncertain burn on susceptible observed types',hot_blood='Own low-HP walking and startup rate',cinder_step='Safe dry dodge trail and copied hostile cinders',
  fleet='Own walking speed',tailwind='Current speed expiry and useful evasive window',glancing_flight='Moving projectile mitigation',
  composure='Native stationary defense readiness',versatility='Native own type-change action cost',well_nourished='Native medicine potency',
  capacitor='Native reactive stun; no reward for taking a hit',electrostatic='Accuracy/evasion bypass without geometric homing',quick_charge='Native own quiet-time startup readiness',
  water_skin='Reachable unfrozen wet ground and remaining healing budget',flowing_footwork='Native dodge distance',drench='Native Water status duration',
  second_wind='Melee stamina refund',combination='Existing landed chain',braced='Physical startup damage window',
 }
 function P.ready(w,a,id)
  return not w.passiveChecks or not w.passiveChecks[id] or w.passiveChecks[id](a)=='ready'
 end
 function P.tune(a,r,t)
  if M.passive(a)~='drench' or r.move_type~='WATER' or not (t.status_duration or t.additional_status) then return t end
  local function extend(tune)
   local out={};for k,v in pairs(tune)do out[k]=v end
   if out.status_duration then out.status_duration=out.status_duration*1.3 end
   if out.additional_status then out.additional_status=extend(out.additional_status)end
   return out
  end
  return extend(t)
 end
 function P.baseSpeed(a,walk)
  local slow=B.multiplier(a,'slow')*B.multiplier(a,'numb')*B.multiplier(a,'mist_slow')*B.multiplier(a,'curse_boost')
  return math.max(1,(walk or a.speed)*B.multiplier(a,'haste')*B.effectiveSlow(a,slow))
 end
 function P.walkScale(a,o,dx,dy,x,y)
  local id=M.passive(a)
  if id=='fleet' then return 1.12 end
  if id=='hot_blood' and a.hp<a.maxHP*.5 then return 1.2 end
  if id=='hunter' and o and o.visible and dx*(o.x-(x or a.x))+dy*(o.y-(y or a.y))>1e-6 then return 1.2 end
  return 1
 end
 local function hasType(a,id)return a.battler and (a.battler.type1==id or a.battler.type2==id)end
 function P.terrain(a,cell,elapsed)
  if not cell then return 1 end
  local scale=cell.sand and cell.wet and not cell.ice and not hasType(a,Types.GROUND) and .75 or 1
  if cell.sludge and not cell.ice and cell.sludgeSlow and cell.sludgeSlow>elapsed then scale=scale*.7 end
  if cell.ice and cell.frostSlow and cell.frostSlow>elapsed then scale=scale*.75 end
  if cell.web and not hasType(a,Types.BUG)then scale=scale*.65 end
  if M.passive(a)=='firm_footing' and scale<1 then scale=(1+scale)*.5 end
  return B.effectiveSlow(a,scale)
 end
 function P.travel(s,a,o,x,y,base,phase,fromX,fromY)
  local ox,oy=fromX or a.x,fromY or a.y;local dx,dy=x-ox,y-oy
  local distance=M.distance(ox,oy,x,y);if distance<1e-6 then return 0 end
  local scale=P.walkScale(a,o,dx,dy,ox,oy)
  -- Three bounded samples use copied terrain. Native ice sliding remains an
  -- uncertainty cost; this is not a physics simulation or a mutable query.
  if not phase then
   local slow=0
   for i=0,2 do local f=i*.5;local cell=M.tile(s,o,ox+dx*f,oy+dy*f)
    slow=slow+1/P.terrain(a,cell,s.world.time-o.at)
   end
   scale=scale*3/slow
  end
  local required=distance/math.max(1,base or P.baseSpeed(a))/scale
  if M.passive(a)=='tailwind' then
   local left=M.remaining(a,'tailwind');local moving=M.mobility.routeTime(a,left)
   required=required<=moving*1.5 and required/1.5 or required-moving*.5
  end
  return M.mobility.travel(a,required)
 end
 function P.attack(w,a,o,d,hit,elapsed)
  local p=M.passive(a);local bonus=0;local ready=P.ready(w,a,p)
  if p=='second_wind' and d.tune.kind=='melee' then bonus=d.cost/3/30
  elseif p=='interrogator' and M.remaining(o,'confuse',elapsed)>0 then bonus=d.damage/100
  elseif p=='toxic_hunger' and ready and (M.remaining(o,'poison',elapsed)>0 or M.remaining(o,'toxic',elapsed)>0)then
   bonus=math.min(1-a.hp/a.maxHP,.05)*8
  elseif p=='gathering_power' then
   local power=w.gatheringPower and w.gatheringPower(a);local key=d.key:match('[^:]+$')
   if not power or not power.moves[key] then bonus=.22 end
  elseif p=='combination' and w.combinationCount then bonus=w.combinationCount(a)*.1
  elseif p=='siphon' and ready then bonus=math.min(a.maxStamina-a.stamina+d.cost,5,o.stamina or 0)/30
  elseif p=='haunting_step' and (o.hauntFor or 0)>elapsed then bonus=math.min(a.maxStamina-a.stamina+d.cost,12)/40
  elseif (p=='sticky_contact' and d.tune.kind=='melee' or p=='frostbite') and ready then
   local duration=p=='frostbite' and 4 or 3
   if M.effects.statusUseful(o,{status=p,status_duration=duration},elapsed)then bonus=.24 end
  elseif (p=='venomous' or p=='smolder') and ready then
   local status=p=='venomous' and 'poison' or 'burn'
   local immune=p=='venomous' and (o.type1==Types.POISON or o.type2==Types.POISON or o.type1==Types.STEEL or o.type2==Types.STEEL or M.remaining(o,'toxic',elapsed)>0)
    or p=='smolder' and (o.type1==Types.FIRE or o.type2==Types.FIRE)
   if not immune and M.effects.statusUseful(o,{status=status,status_duration=5},elapsed)then bonus=.2*.4 end
  elseif p=='cold_trail' and d.type=='ICE' and not B.blocked(a,'move')then bonus=.12
  elseif p=='heavy_impact' and d.category=='physical' and M.distance(a.x,a.y,o.x,o.y)<45 then bonus=.1 end
  return bonus*hit
 end
 -- One shared budget for every source in a forecast, never a fresh shield per
 -- projectile or attacker. No forecast writes the native ward/plate/shield.
 function P.defense(w,a,hit,budget,remainingScale)
  if not hit.damaging or remainingScale<=0 then return 1 end
  local p=M.passive(a);local snapshot=hit.snapshot or {};local at=hit.at
  if p=='plating' and hit.category=='physical' then return .88 end
  if p=='stone_guard' and not budget.stone and w.stoneGuardReady and w.stoneGuardReady(a)then budget.stone=true;return .5 end
  if p=='ice_armor' then
   local quiet=budget.iceHit and at-budget.iceHit or (a.iceQuiet or 0)+at
   local ready=not budget.iceHit and a.icePlate or quiet>=5
   budget.iceHit=at
   return ready and .5 or 1
  end
  local element=not snapshot.unknownType and Types[snapshot.type]
  if p=='tempered' and not budget.tempered then
   local ward=w.temperedWard and w.temperedWard(a)
   if ward and element and ward.element==element then budget.tempered=true;return .6 end
  elseif p=='scale_ward' then
   local ward=w.scaleWard and w.scaleWard(a)
   if ward and ward.expires>w.time+at and element and ward.element==element then return .7 end
  elseif p=='mind_shield' then
   local shield=w.mindShield and w.mindShield(a)
   if shield and shield.expires>w.time+at then
    local left=math.max(0,shield.hp-(budget.mind or 0));local loss=a.maxHP*math.min(.3,hit.weight*.05)*remainingScale
    local used=math.min(left,loss);budget.mind=(budget.mind or 0)+used
    return loss>0 and 1-used/loss or 1
   end
  elseif p=='mirrored_surface' and hit.delivery=='projectile' and not hit.friendly and not snapshot.reflected and P.ready(w,a,p)then return .85
  elseif p=='insight' and not snapshot.sureHit and a.insightTarget and a.insightTarget.id==hit.sourceId and (a.insightTime or 0)>=1 then return .9 end
  return 1
 end
 function P.moveValue(s,a,o,x,y,risk,dodge)
  if risk>.2 then return 0 end
  local w=s.world;local p=M.passive(a);local current=M.distance(a.x,a.y,o.x,o.y);local after=M.distance(x,y,o.x,o.y)
  if dodge and P.ready(w,a,p) then
   if p=='haunting_step' and not M.conditions.sleeping(o,w.time-o.at) then
    local dx,dy=x-a.x,y-a.y;local length=dx*dx+dy*dy
    local along=length>0 and ((o.x-a.x)*dx+(o.y-a.y)*dy)/length or -1
    if along>0 and along<1 and M.distance(a.x+dx*along,a.y+dy*along,o.x,o.y)<(o.r or 8)then return .25 end
   elseif p=='sand_wake' and current<(o.r or 8)+12 then return .18
   elseif p=='cinder_step' then
    local cell,water=M.tile(s,o,a.x,a.y)
    if current<45 and not water and not (cell and (cell.wet or cell.ice)) and o.type1~=Types.FIRE and o.type2~=Types.FIRE then return .18 end
   elseif p=='tailwind' and M.remaining(a,'tailwind')==0 then return .12 end
  elseif not dodge then
   if p=='cold_trail' and M.remaining(a,'cold_trail')>0 and after>current+4 and current<65 then return .15 end
   if p=='lingering_fear' and P.ready(w,a,p) and o.strike and o.strike.melee and after<16 and M.distance(a.x,a.y,x,y)>3 then return .12 end
  end
  return 0
 end
 function P.commitValue(w,a,o,d)
  local id=M.passive(a)
  if id=='compacted' and d.startup>.25 and not d.phase and not d.tune.move_while_cast and d.damage>0 then return .12 end
  if id=='mind_shield' and d.cost>0 and o.attackCategory and o.attackDamaging~=false and w.mindShieldProgress
   and not w.mindShield(a) and w.mindShieldProgress(a)+d.cost>=35 then return .12 end
  return 0
 end
 function P.observe(s,a,target,o,actorOnly)
  if o.visible then
   local mark=target.statuses.haunting_mark
   o.hauntFor=mark and mark.sources and mark.sources[a.battler.mon] or 0
  end
  if actorOnly then return end
  local fields={};o.passiveFields=fields
  local function add(kind,x,y,r,left,owner)
   if left>0 and S.hostile(a,owner)then
    local distance=(x-a.x)^2+(y-a.y)^2
    if distance<160^2 then fields[#fields+1]={kind=kind,x=x,y=y,r=r,remaining=left,near=distance}end
   end
  end
  for _,trail in ipairs(s.world.cinderTrails or {})do
   for _,point in ipairs(trail.points)do
    local cell,index=s.surfaces:at(point.x,point.y)
    if index and not (cell and (cell.wet or cell.ice)) and s.surfaces:baseAt(index)~='water' then
     add('cinder',point.x,point.y,3,point.expires-s.world.time,trail.owner)
    end
   end
  end
  for _,cloud in ipairs(s.world.sandWakes or {})do add('dust',cloud.x,cloud.y,cloud.radius,3-s.world.time+cloud.born,cloud.owner)end
  table.sort(fields,function(a,b)if a.near==b.near then if a.x==b.x then return a.y<b.y end;return a.x<b.x end;return a.near<b.near end)
  while #fields>64 do table.remove(fields)end
 end
 function P.fieldRisk(s,a,o,state,x,y,at,immune)
  if not o.passiveFields or #o.passiveFields==0 then return 0 end
  if immune(at)then return 0 end
  local total=0;local elapsed=s.world.time-o.at+at
  for _,field in ipairs(o.passiveFields or {})do
   local key=field.kind;local burn=key=='cinder'
   if not state[key] and field.remaining>elapsed and not (burn and hasType(a,Types.FIRE))
    and M.distance(x,y,field.x,field.y)<a.r+field.r
    and (burn or not S.wallTime(s.world,field.x,field.y,x-field.x,y-field.y,0))
    and M.effects.statusUseful(a,{status=burn and 'burn' or 'sand_wake',status_duration=4},at)then
    state[key]=true;total=total+(burn and .8 or .5)
   end
  end
  return total
 end
 return P
end
