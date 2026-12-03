-- Own-party adapter and native input boundary, including isolated field trials.
return function(K,Flow,Trial)
 local S,B=K.sim,K.behaviors
 local R={}
 local function config(s)return s.dojo or Trial and Trial.config(s)end
 function R.attach(s,api)
  if not config(s) or config(s).aiMode~='tactical' then return end
  local w=s.world;local profiles={}
  local ace=config(s).aiTeamOrder=='ace_last' and s.opponents[#s.opponents]
  local function enabled(a)
   return config(s) and config(s).aiMode=='tactical' and (s.dojoTeam or s.trainerId) and a.id==2
    and w.actors[2]==a and not s.group and not s.pairTrainers
  end
  local function eligible(mon)
   if mon~=ace then return true end
   -- Boss construction deliberately puts its signature ace last. Other
   -- members may rotate adaptively; the ace waits until they have fainted.
   -- The active actor is authoritative before its KO writes back to the mon.
   for _,member in ipairs(s.opponents)do if member~=ace then
    local hp=member==s.foe and w.actors[2].hp or member.hp
    if hp>0 then return false end
   end end
   return true
  end
  local function slot(mon)
   for i=s.enemySlot+1,#s.opponents do if s.opponents[i]==mon and mon.hp>0 and eligible(mon)then return i end end
  end
  local function reserve(a,mon)return enabled(a) and slot(mon) and mon or nil end
  local function allowed(a,casting)
   if not enabled(a) or w.winner or s.transfer or a.hp<=0 or a.withdrawn then return false end
   if config(s).aiSkill~='gym' then return false end
   if (s.enemyPassReady or 0)>w.time then return false end
   if not casting and (a.attack or a.dodge or a.dodgeRecovery>0 or a.hurt>0 or a.sleep>0 or B.blocked(a,'attack'))then return false end
   return Flow.canVoluntary(s,a,'switch')
  end
  s.aiTeam={
   enabled=enabled,valid=reserve,canSwitch=allowed,
   hasReplacement=function(a)
    if not enabled(a)then return false end
    -- A withheld ace still keeps a sacrifice from losing the final member.
    -- Entering voluntarily and replacing a fainted fighter are separate rules.
    for i=s.enemySlot+1,#s.opponents do if s.opponents[i].hp>0 then return true end end
    return false
   end,
   list=function(a)
    local out={};if not enabled(a)then return out end
    for i=s.enemySlot+1,#s.opponents do local mon=s.opponents[i]
     if mon.hp>0 and eligible(mon)then
      local signature=tostring(mon.species)..':'..tostring(mon.level)
      local cached=profiles[mon]
      if not cached or cached.signature~=signature then
       cached=api.inspect(mon);cached.signature=signature;profiles[mon]=cached
      end
      local info={token=mon,slot=i,hp=mon.hp,maxHP=mon.maxHp,type1=cached.type1,type2=cached.type2,moves=cached.moves}
      local mark=s.tFlow.marks[mon];info.help=mark and mark.remaining or 0
      out[#out+1]=info
     end
    end
    return out
   end,
   select=function(a,mon)
    if not allowed(a,true) or not reserve(a,mon)then return false end
    a.aiReserveToken=mon;return true
   end,
   orderReplacement=function(a)
    if not enabled(a) or a.hp>0 or w.winner~=1 or s.transfer then return false end
    local mon=api.replacement(a);local chosen=mon and slot(mon)
    if not chosen then return false end
    local first=s.enemySlot+1
    while s.opponents[first] and s.opponents[first].hp<=0 do first=first+1 end
    s.opponents[first],s.opponents[chosen]=s.opponents[chosen],s.opponents[first]
    return true
   end,
   advance=function()
    if not s.dojo or not s.aiTeam.orderReplacement(w.actors[2])then return false end
    api.sendOut();s.introPrompt=nil;return true
   end,
   apply=function(inputs)
    local a=w.actors[2];local input=inputs[2]
    if not input or not input.teamSwitch then return false end
    local mon=input.teamSwitch;input.teamSwitch=nil
    if not allowed(a) or not reserve(a,mon)then return false end
    local brain=s.brain
    if api.switch(mon)then
     brain.tactics.switches=(brain.tactics.switches or 0)+1
     return true
    end
    return false
   end,
  }
 end
 return R
end
