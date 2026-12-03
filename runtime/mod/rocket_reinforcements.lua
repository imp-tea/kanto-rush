-- Rocket parties retain native individuals and roster order; deployed actors
-- keep stable IDs even after recall. No reserve is manufactured or duplicated.
return function(S,ground,AI,library,G)
 local Dex=require('src.core.game3.dex')
 local Class=require('src.core.game3.constants.firered.trainer_classes').byName
 local R={openingDelay=3,interval=8,limit=3,health=.5}
 function R.eligible(s)
  return s.trainerClass==Class.TRAINER_CLASS_TEAM_ROCKET and not s.dojo and not s.trainerTower and #s.opponents>1
 end
 function R.attach(s,bind)
  if not R.eligible(s)then return end
  local w=s.world
  s.group=true;s.brains={[2]=AI.new(w.actors[2],w.time,nil,s.leaderTuning)}
  s.groupParticipants={[2]={[s.slot]=true}};s.groupResolved={}
  w.actors[2].groupSlot=1
  local r={deployed={[1]=2},nextCall=R.openingDelay,defeated=0,deployments={}}
  s.rocket=r
  function r:reserve()
   for slot,mon in ipairs(s.opponents)do if not self.deployed[slot]and mon.hp>0 then return mon,slot end end
  end
  function r:pendingKO()
   for i=2,#w.actors do if w.actors[i].hp<=0 and not s.groupResolved[i]then return true end end
   return false
  end
  function r:prepare()
   local mon,slot=self:reserve();if not mon then return end
   local b=S.new(library).actors[2];b.id=#w.actors+1;b.team=2;b.groupSlot=slot
   bind(s,b,mon)
   if not ground.placeSendOut(s.ground,w,b,s.ground.rival,w.actors[1],S)then return end
   b.facing=S.facing(w.actors[1].x-b.x,w.actors[1].y-b.y)
   return {actor=b,slot=slot,name=library.bodies[tostring(b.species)].name}
  end
  function r:deploy(plan,transfer)
   local b=plan.actor;assert(not self.deployed[plan.slot]and b.id==#w.actors+1,'Duplicate Rocket deployment')
   self.deployed[plan.slot]=b.id;w.actors[b.id]=b
   s.brains[b.id]=AI.new(b,w.time,nil,s.leaderTuning);s.groupParticipants[b.id]={[s.slot]=true}
   self.nextCall=w.time+R.interval
   self.deployments[#self.deployments+1]={slot=plan.slot,actor=b.id,time=w.time}
   Dex.registerEncounter(s.game.session.dex,s.opponents[plan.slot].species,s.game.session)
   local chosen=G.selected(s)
   if not chosen or chosen.hp<=0 or chosen.withdrawn then G.select(s,b.id,true)end
   transfer.start(s,b,s.ground.rival,'send')
  end
  function r:losing()
   local health,maximum=0,0
   for i=2,#w.actors do local a=w.actors[i];if a.hp>0 and not a.withdrawn then health=health+a.hp;maximum=maximum+a.maxHP end end
   local ratio=maximum>0 and health/maximum or 0
   local player=w.actors[1]
   return self.defeated>0 or ratio<=R.health and player.hp/player.maxHP>=ratio+.10
  end
  function r:poll(cinematic,award,finish,transfer)
   if w.actors[1].hp<=0 then return false end
   G.sync(s)
   for i=2,#w.actors do local a=w.actors[i]
    if a.hp<=0 and not s.groupResolved[i]then
     s.groupResolved[i]='fainted';self.defeated=self.defeated+1
     local saved=s.targetId
     G.select(s,i,false);s.participants=s.groupParticipants[i]
     local rewards=award();w.winner=nil
     cinematic.start(s,nil,rewards);local cut=s.cut;cut.actor=a
     local living=G.living(s);local moreKO=self:pendingKO();local reserve=self:reserve()
     local final=living==0 and not moreKO and not reserve
     if not final then
      cut.groupContinue=true
      cut.resume=function()
       if w.actors[saved].hp>0 then G.select(s,saved,false)end
       G.resume(s)
      end
      if living==0 and not moreKO then
       local plan=self:prepare()
       if plan then cut.nextName=plan.name;cut.deploy=function()self:deploy(plan,transfer)end end
      end
     end
     return true
    end
   end
   local living=G.living(s)
   if living==0 and not self:reserve()then finish(s,'win');return true end
   -- No legal landing spot: leave the reserve unspent and retry in combat.
   -- Mandatory replacement bypasses the optional reinforcement delay.
   if self:reserve()and living<R.limit and (living==0 or w.time>=self.nextCall and self:losing())then
    local plan=self:prepare()
    if plan then
     w.winner=nil
     cinematic.reinforce(s,plan.name,function()self:deploy(plan,transfer)end,function()G.resume(s)end)
     return true
    end
    self.nextCall=w.time+1
   end
   if living==0 then w.winner=nil end
   local chosen=G.selected(s);if chosen.hp<=0 or chosen.withdrawn then G.cycle(s)end
   return false
  end
 end
 return R
end
