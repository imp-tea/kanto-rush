-- Isolated own-inventory boundary. The trainer may use an item during a cast or
-- sleep just as the player can; transfers, pause and outcomes stop this clock.
return function(K,Items,Policy,Trial)
 local R={};local ID=require('src.core.game3.constants.firered.items').byName
 local function config(s)return s.dojo or Trial and Trial.config(s)end
 function R.attach(s,rows,api)
  if not config(s) or config(s).aiMode~='tactical' or not rows then return end
  local w=s.world;local stock={};local order={};local history={}
  for _,row in ipairs(rows)do
   local id=type(row[1])=='string' and ID['ITEM_'..row[1]] or row[1]
   assert(id and row[2] and row[2]>0 and row[2]==math.floor(row[2]),'Invalid enemy item stock')
   if not stock[id]then order[#order+1]=id end
   stock[id]=(stock[id] or 0)+row[2]
  end
  assert(#order<=16,'Item inventory exceeds bounded decision budget');table.sort(order)
  local state={stock=stock,history=history,ready=0,nextThink=w.time+.25,used=0,unsupported={}}
  local function enabled()
   return config(s) and config(s).ai and config(s).aiMode=='tactical' and not s.transfer and not w.winner
    and not s.cut and not s.outcome and not s.ball and (not s.clock or s.clock.rate>0)
  end
  local function brain(a)return s.brains and s.brains[a.id] or s.brain end
  local function active(a)
   return a and w.actors[a.id]==a and a.id>1 and a.hp>0 and not a.withdrawn
    and a.tacticalControlled and brain(a) and brain(a).tactics
  end
  local function bench()
   local out={healthy=0}
   if s.group or not (s.dojoTeam or s.trainerId) then return out end
   for _,mon in ipairs(s.opponents)do if mon~=s.foe then
    if mon.hp>0 then out.healthy=out.healthy+1 elseif not out.dead then out.dead=mon end
   end end
   return out
  end
  local function descriptor(id,a)
   local d=Items.describe(s,id,a)
   if not d then state.unsupported[id]='No native enemy item payload' end
   return d
  end
  function state.choose()
   if not enabled() or w.time<state.ready then return end
   local best;local reserves=bench()
   for index=2,#w.actors do local a=w.actors[index]
    if active(a) and api.supported(a)then
     local b=brain(a);local c=Policy.context(s,a,b)
     for _,id in ipairs(order)do if stock[id]>0 then
      local d=descriptor(id,a)
      local score,reason,recipient
      if d then score,reason,recipient=Policy.value(c,d,reserves)end
      if score and (not best or score>best.score)then
       best={id=id,actor=a,mon=a.battler.mon,recipient=recipient,score=score,reason=reason,
        readyAt=w.time+c.skill.delay+b.reaction*b.tactics.settings.reaction}
      end
     end end
    end
   end
   return best
  end
  function state.apply(plan)
   if not plan or plan.resolved or not enabled() or w.time<state.ready or w.time<(plan.readyAt or 0)
    or (stock[plan.id] or 0)<=0 or not active(plan.actor) or plan.actor.battler.mon~=plan.mon or not api.supported(plan.actor)then return false end
   local a=plan.actor;local d=descriptor(plan.id,a);if not d then return false end
   local score,_,recipient=Policy.value(Policy.context(s,a,brain(a)),d,bench())
   if not score or recipient~=plan.recipient then return false end
   plan.resolved=true
   local result
   if recipient then
    result=Items.reviveMon(s,plan.id,recipient)
    if result then
     -- Earlier knocked-out slots are no longer traversed by native sendOut.
     -- Put the revived identity back on the bench, preserving the active mon.
     for index,mon in ipairs(s.opponents)do if mon==recipient then
      if index<s.enemySlot then table.remove(s.opponents,index);s.enemySlot=s.enemySlot-1;s.opponents[#s.opponents+1]=mon end
      break
     end end
    end
   else result=Items.applyActor(s,plan.id,a)end
   if not result then return false end
   if result.consume then stock[plan.id]=stock[plan.id]-1 end
   Items.afterUse(s,plan.id,recipient or plan.mon)
   state.ready=w.time+Items.cooldown;state.used=state.used+1
   if result.guard then
    state.guardUntil=w.time+10;state.guardSeen={}
    for index=2,#w.actors do state.guardSeen[w.actors[index]]=true end
   end
   local record={at=w.time,id=plan.id,name=d.name,actor=a.id,mon=plan.mon,recipient=recipient,reason=plan.reason,remaining=stock[plan.id],healed=result.healed}
   history[#history+1]=record;if #history>32 then table.remove(history,1)end;state.last=record
   local t=brain(a).tactics;t.plan=nil;t.follow=nil;t.refilling=false;t.nextThink=w.time
   api.notice((result.kind=='stat' or result.kind=='status') and (w.library.bodies[tostring(a.species)].name..' used '..d.name..'!') or result.message)
   return true
  end
  function state.bind(a)
   if config(s) and config(s).aiMode=='tactical' and a.id>1 and state.guardUntil and state.guardUntil>w.time and not state.guardSeen[a]then
    state.guardSeen[a]=true;a.statuses.mist={fromBag=true,remaining=state.guardUntil-w.time,duration=10}
   end
  end
  function state.step()
   if not enabled()then state.pending=nil;return end
   if state.guardUntil and state.guardUntil>w.time then
    for index=2,#w.actors do local a=w.actors[index]
     if active(a) and not state.guardSeen[a]then
      state.bind(a)
     end
    end
   end
   if state.pending then
    if w.time>=state.pending.readyAt then state.apply(state.pending);state.pending=nil;state.nextThink=w.time+.2 end
    return
   end
   if w.time<state.nextThink or w.time<state.ready then return end
   state.nextThink=w.time+.2;state.pending=state.choose()
  end
  s.aiItems=state
 end
 return R
end
