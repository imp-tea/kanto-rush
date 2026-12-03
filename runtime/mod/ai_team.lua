-- Team decisions use the actor's own roster and delayed public opponent data.
-- Reserve tokens are opaque identities; only the runtime adapter dereferences them.
return function(K,M)
 local S,B=K.sim,K.behaviors
 local Types=require('src.core.game3.battle.types')
 local A={}
 local policies={flow_explosion='sacrifice',flow_selfdestruct='sacrifice',flow_follow='follow',
  flow_help='help',flow_mean='mean',flow_trick='trick',baton_pass='baton',memento='memento',perish_song='perish'}
 local function copy(t)local out={};for k,v in pairs(t)do out[k]=v end;return out end
 function A.describe(d)
  d.teamPolicy=policies[d.tune.revision];local kind=d.teamPolicy
  if not kind then return end
  d.teamReason=({sacrifice='Commit to a close blast',follow='Divert an observed projectile',help='Prepare a teammate for entry',
   mean='Keep the marked foe in battle',trick='Exchange positions for useful ground',baton='Pass useful boosts to a teammate',
   memento='Weaken the observed offense',perish='Apply pressure, then withdraw'})[kind]
  if kind=='sacrifice' then
   d.self=true;d.reach=d.tune.radius;d.startup=(d.tune.revision=='flow_explosion' and .75 or .45)/d.startupRate
   d.commitment=true
  elseif kind=='follow' then d.self=true;d.footRange=nil;d.duration=4;d.reaction=true
  elseif kind=='help' then d.self=true;d.duration=8
  elseif kind=='baton' then d.self=true;d.duration=6
  elseif kind=='mean' then d.status='t_mean';d.duration=5
  elseif kind=='trick' then d.footRange=70;d.duration=.55
  elseif kind=='perish' then d.duration=3
  elseif kind=='memento' then d.duration=7 end
 end
 local function seenAttack(o)
  if o.action and o.action.damaging then return o.action end
  local best
  for _,v in ipairs(o.knowledge and o.knowledge.moves or {})do
   if v.damaging and (not best or v.releaseAt>best.releaseAt)then best=v end
  end
  return best
 end
 local function offense(w,row,o,category)
  local best=0
  for _,key in pairs(row.moves)do
   local r=w.library.moves[key];local t=r and S.config(r)
   if t and not t.no_damage and (not category or r.category==category)then
    local value=math.min(3,(t.damage or 0)/10)*Types.effectiveness(Types.ID[r.move_type],o.type1,o.type2)
    best=math.max(best,value)
   end
  end
  return math.min(4,best)
 end
 local function quality(w,row,o)
  local known=seenAttack(o);local defense=known and Types.ID[known.type]
   and Types.effectiveness(Types.ID[known.type],row.type1,row.type2) or 1
  return offense(w,row,o)*.6+row.hp/row.maxHP*1.4-(defense-1)*.8
 end
 local function matchup(w,row,o)
  local attack=0
  for _,key in pairs(row.moves)do
   local r=w.library.moves[key];local t=r and S.config(r)
   if t and not t.no_damage and (t.damage or 0)>0 then
    attack=math.max(attack,Types.effectiveness(Types.ID[r.move_type],o.type1,o.type2))
   end
  end
  -- A seen damaging move is evidence; visible typing is only a fallback
  -- estimate of likely STAB pressure, never a peek at equipped enemy moves.
  local known=seenAttack(o)
  local defense=known and Types.ID[known.type] and Types.effectiveness(Types.ID[known.type],row.type1,row.type2)
   or math.max(Types.effectiveness(o.type1,row.type1,row.type2),Types.effectiveness(o.type2 or o.type1,row.type1,row.type2))
  return attack,defense
 end
 function A.context(s,a,o)
  if not o then return o end
  local out=copy(o);local rows=s.aiTeam and s.aiTeam.list(a) or {}
  local replacement=s.aiTeam and s.aiTeam.hasReplacement and s.aiTeam.hasReplacement(a) or #rows>0
  if #rows==0 then out.team={rows=rows,hasReplacement=replacement};return out end
  local own={hp=a.hp,maxHP=a.maxHP,type1=a.battler.type1,type2=a.battler.type2,moves=a.moves}
  local current=quality(s.world,own,o);local best,score
  for _,row in ipairs(rows)do
   local q=quality(s.world,row,o)
   if not score or q>score then best,score=row,q end
  end
  out.team={rows=rows,best=best,current=current,quality=score,
   own=own,
   hasReplacement=replacement,
   canSwitch=s.aiTeam and s.aiTeam.canSwitch(a),canPass=s.aiTeam and s.aiTeam.canSwitch(a,true)}
  return out
 end
 function A.switchValue(w,a,o,row)
  local team=o.team
  if not team or not row or not team.canPass then return nil end
  local health=a.hp/a.maxHP;local incoming=row.hp/row.maxHP
  if incoming<.25 then return nil end
  local perish=M.remaining(a,'perish_song')
  if perish>0 and perish<1.5 then return 3,'Escape the visible Perish Song countdown' end
  if not o.type1 then return nil end
  local own=team.own or {moves=a.moves,type1=a.battler.type1,type2=a.battler.type2}
  local attack,defense=matchup(w,own,o);local nextAttack,nextDefense=matchup(w,row,o)
  if attack>=1 and defense<=1 then return nil end
  local gain=math.min(2,nextAttack)-math.min(2,attack)+(defense-nextDefense)*.8
  if gain<.75 or nextAttack<.5 then return nil end
  -- HP can break a close tie, but low HP, debuffs or a support mark alone
  -- never justify a rotation. Native cooldown and ace ordering still apply.
  local score=gain*1.4+math.max(0,incoming-health)*.3-.8
  return score>.35 and score or nil,'Leave a bad type matchup for a better one'
 end
 function A.candidates(s,a,b,o,add)
  local redirect=b.tactics.redirectUntil
  if redirect and redirect>s.world.time and b.tactics.redirectCast and b.tactics.redirectCast.released and o.action and o.action.kind=='projectile' and not o.action.released then
   local dx,dy=S.normalize(o.x-a.x,o.y-a.y)
   for _,side in ipairs({-1,1})do
    local x,y=a.x-dy*28*side,a.y+dx*28*side
    if M.clear(s.world,a,x,y)then
     local travel=28/math.max(1,M.actions.speed(a))
     local risk=M.risk(s,a,o,x,y,travel,.4)
     add{kind='position',x=x,y=y,score=2.1-risk,travel=travel,risk=risk,reason='Leave the redirected projectile aim point'}
    end
   end
  end
  local team=o.team;if b.tactics.skill~='gym' or not team or not team.canSwitch then return end
  for _,row in ipairs(team.rows)do
   local value,reason=A.switchValue(s.world,a,o,row)
   if value then add{kind='switch',reserveToken=row.token,reserveSlot=row.slot,x=a.x,y=a.y,
    travel=0,risk=0,score=value,reason=reason}end
  end
 end
 local function allyInBlast(w,o,x,y,radius)
  for _,ally in ipairs(o.allies or {})do
   local ax,ay=ally.footX or ally.x,ally.footY or ally.y
   if M.distance(x,y,ax,ay)<=radius+(ally.r or 8)
    and not S.wallTime(w,x,y,ax-x,ay-y,0)then return true end
  end
  return false
 end
 function A.collateral(w,a,o,d,x,y)
  if not o.allies or #o.allies==0 then return end
  if d.areaPolicy=='fissure' or d.zone=='spikes' then return end -- native hostile-only filters
  if d.zone then return M.zones.collateral(w,a,o,d,x,y)end
  for _,ally in ipairs(o.allies)do
   if Types.effectiveness(Types.ID[d.type],ally.type1,ally.type2)>0 then
    local ax,ay=ally.footX or ally.x,ally.footY or ally.y
    local body={r=ally.r or 8,hurtRadius=ally.r or 8,hurtX=ally.hurtX or 0,hurtY=ally.hurtY or 0}
    if d.areaPolicy and (d.self or d.areaPolicy=='future' or d.areaPolicy=='twister')then
     local f=M.areas.placement(w,a,o,d,x,y)
     if M.areas.touch(w,f,body,ax,ay,ax,ay,f.starts,math.min(f.duration,f.starts+.7))
      and not S.wallTime(w,f.x,f.y,ax-f.x,ay-f.y,0)then return 'Area would hit a teammate' end
    elseif d.kind=='area' and d.teamPolicy~='sacrifice' then
     local ox,oy=x+(d.tune.center_on_feet and 0 or a.emitterX or 0),y+(d.tune.center_on_feet and 0 or a.emitterY or 0)
     local tx,ty=ax+(d.tune.center_on_feet and 0 or body.hurtX),ay+(d.tune.center_on_feet and 0 or body.hurtY)
     if M.distance(ox,oy,tx,ty)<=d.reach+body.hurtRadius and not S.wallTime(w,ox,oy,tx-ox,ty-oy,0)then return 'Area would hit a teammate' end
    end
   end
  end
 end
 function A.value(w,a,o,d,descs,travel,reserve,settings,distance,site)
  local kind=d.teamPolicy;local future=travel+d.startup;local elapsed=w.time-o.at+future
  local x,y=site and site.x or a.x,site and site.y or a.y
  distance=distance or M.distance(x,y,o.x,o.y)
  local team=o.team;local row=team and team.best
  if kind=='help' or kind=='baton' then
   if not row or not team.canPass then return nil,'No available native reserve transfer' end
   local switch=A.switchValue(w,a,o,row)
   if kind=='help' then
    if row.help>1 or not switch then return nil,'No timely useful reserve entry' end
    if offense(w,row,o)<=0 then return nil,'Reserve has no effective follow-up' end
    return switch+.65,'Prepare the selected reserve'
   end
   local part=w.batonPassBoost and w.batonPassBoost(a)
   local gain=0
   if part and part.remaining>future+.5 then
    for stat,n in pairs(part.stages)do
     local category=stat=='attack' and 'physical' or stat=='spAtk' and 'special'
     if category and offense(w,row,o,category)>0 then gain=gain+n*.65
     elseif stat=='defense' or stat=='spDef' then
      local seen=seenAttack(o)
      if seen and seen.category==(stat=='defense' and 'physical' or 'special')then gain=gain+n*.45 end
     end
    end
   end
   if gain<=0 then return nil,'No useful boost to pass; a normal switch is available' end
   return (switch or 0)+gain+.5,'Pass a useful boost to the selected reserve'
  elseif kind=='sacrifice' then
   if distance>d.reach+(o.hurtRadius or 8) or S.wallTime(w,x,y,o.x-x,o.y-y,0)then return nil,'Observed target outside the blast' end
   if allyInBlast(w,o,x,y,d.reach)then return nil,'Blast would hit a teammate' end
   if M.matchup(d,o,a,future,w.time)==0 or M.remaining(o,'protect',elapsed)>0 then return nil,'Observed blast immunity or protection' end
   -- Losing the final member is never valued as an inferred exact KO/draw.
   if not (row or team and team.hasReplacement) or a.hp/a.maxHP>.3 then return nil,'Preserve the fighter without a healthy reserve' end
   local staying=0
   for _,f in ipairs(descs)do if f.damage>0 and not f.teamPolicy and M.legal(w,a,f,reserve)then
    staying=math.max(staying,math.min(4,f.damage/10)*M.matchup(f,o,a,future,w.time))
   end end
   local hit=math.min(5,d.damage/10)*M.matchup(d,o,a,future,w.time)
   local value=hit*.8-a.hp/a.maxHP*5-staying*.35
   return value>.8 and value or nil,'The sacrifice does not justify losing this fighter'
  elseif kind=='follow' then
   if distance>96 or M.remaining(a,'t_follow',future)>0 then return nil,'Follow Me unavailable or already active' end
   local action=o.action
   -- Native Follow Me commits a point, so reserve room to leave that point.
   local prepared=action and not action.released and action.kind=='projectile' and action.damaging
    and action.releaseAt-w.time>future+.35 and action.releaseAt-w.time<future+3.5
   local recent=seenAttack(o)
   local anticipating=recent and (recent.kind or recent.delivery)=='projectile' and recent.released~=false
    and w.time-recent.releaseAt<3 and (recent.cooldown or 0)<3.5
   if not prepared and not anticipating then return nil,'No observed projectile pattern to redirect' end
   if B.blocked(a,'move') or a.stamina<d.cost+reserve+10 then return nil,'Cannot leave the redirection point' end
   local exits=0
   for i=0,7 do local angle=i*math.pi/4
    if M.clear(w,a,x+math.cos(angle)*25,y+math.sin(angle)*25)then exits=exits+1 end
   end
   return exits>=2 and (prepared and 1.9 or 1.55) or nil,'No escape from the committed aim point'
  elseif kind=='trick' then
   if distance>70 or M.remaining(o,'protect',elapsed)>0 or M.remaining(o,'safeguard',elapsed)>0
    or M.remaining(o,'t_trick',elapsed)>0 or M.matchup(d,o,a,future,w.time)==0 then return nil,'Position swap cannot use the observed target' end
   if not site or not M.clear(w,a,o.x,o.y)then return nil,'No usable observed swap endpoint' end
   local gain,hazard=M.position(site.s,a,o,o.x,o.y,future+.55)
   local oldGain,oldHazard=M.position(site.s,a,o,x,y,future+.55)
   local oldRisk=M.risk(site.s,a,o,x,y,travel,d.startup+.55)
   local swapRisk=M.risk(site.s,a,o,x,y,travel,d.startup+.55+.6,false,nil,nil,nil,
    {x=o.x,y=o.y,start=travel+d.startup+.55,seconds=0,instant=true})
   local value=gain-oldGain+(oldHazard-hazard)*.5+oldRisk*.65-swapRisk*.8
   return value>.5 and value+.4 or nil,'The position exchange offers no useful ground'
  elseif kind=='mean' then
   if distance>70 or not M.effects.statusUseful(o,{status='t_mean',status_duration=5},elapsed)
    or M.matchup(d,o,a,future,w.time)==0 then return nil,'Mean Look cannot hold the observed target' end
   local retreat=o.hp/o.maxHP<=.5 and (o.vx or 0)*(o.x-x)+(o.vy or 0)*(o.y-y)>distance*12
   local perish=M.remaining(o,'perish_song',elapsed)>0
   return (retreat or perish) and 1.7 or nil,'No observed retreat or Perish Song to contain'
  elseif kind=='memento' then
   if a.hp-math.ceil(a.maxHP*.25)<a.maxHP*.3 then return nil,'Too little HP for Memento' end
   if M.remaining(o,'protect',elapsed)>0 or M.remaining(o,'mist',elapsed)>0 or M.remaining(o,'safeguard',elapsed)>0
    or M.matchup(d,o,a,future,w.time)==0 then return nil,'Observed protection from Memento' end
   local seen=seenAttack(o);local stat=seen and seen.category=='physical' and 'attack' or 'spAtk'
   if not seen or (o.mistyStages or {})[stat] and o.mistyStages[stat]<=-2 then return nil,'No useful observed offense to weaken' end
   return 1.2+(row and .5 or 0),'Weaken the observed offense at an HP cost'
  elseif kind=='perish' then
   if M.remaining(a,'perish_song',future)>0 or M.remaining(o,'perish_song',elapsed)>0 then return nil,'Perish Song already ticking' end
   if M.remaining(o,'protect',elapsed)>0 or M.matchup(d,o,a,future,w.time)==0 then return nil,'Observed immunity to Perish Song' end
   if not row or not team.canPass or a.hp/a.maxHP<.4 then return nil,'No safe exit from the delayed self-damage' end
   return 2.1,'Apply delayed pressure with a native reserve exit'
  end
 end
 return A
end
