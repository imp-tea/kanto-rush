-- Encounter policy: normal packs attach tactical AI automatically. Comparison
-- packs retain their explicit, encounter-bound permits and Classic mode.
-- Configuration lives only on the battle state, never in the player's save.
return function(dojoBuild,fieldBuild,productionBuild)
local R={};local authorized=setmetatable({},{__mode='k'})
local production=productionBuild==true and not (dojoBuild or fieldBuild)
local earlyWild={FR_ROUTE_1=true,FR_ROUTE_2=true,FR_ROUTE_22=true,FR_VIRIDIAN_FOREST=true}
function R.scope(map,enc)
 if enc.trainerId then
  if map=='FR_PEWTER_CITY_GYM' then
   if enc.trainerId==142 then return 'trainer' end
   if enc.trainerId==414 then return 'gym' end
  end
 elseif earlyWild[map] then return 'wild' end
end
function R.config(s)
 if s.dojo then return s.dojo end
 local permit=authorized[s]
 if permit and permit.config==s[permit.key] and (not permit.check or permit.check(s,permit.encounter))then return permit.config end
end
function R.attach(s,enc)
 if s.dojo or s.safari or s.towerGhost=='hidden' then return end
 local skill=s.aiSkill or (s.trainerId and 'trainer' or 'wild')
 local boss=skill=='gym'
 if production then
  local config={ai=true,aiMode='tactical',aiStyle='auto',aiSkill=skill,aiTeamOrder=boss and 'ace_last' or 'adaptive'}
  authorized[s]={config=config,key='aiConfig'};s.aiConfig=config
  return
 end
 local request=enc.tacticalTrial
 if not (dojoBuild or fieldBuild) or type(request)~='table' or type(request.authorize)~='function'
  or not request.authorize(s,enc)then return end
 local fieldSkill
 if not dojoBuild then
  fieldSkill=request.kind=='early_field_v1' and s.game and s.game.session and R.scope(s.game.session.map,enc)
  if not fieldSkill then return end
 end
 local order=request.teamOrder or (boss and 'ace_last' or 'adaptive')
 assert(order=='ace_last' or order=='adaptive','Unknown tactical team order')
 local config={ai=true,aiMode='tactical',aiStyle=request.style or 'auto',
  aiSkill=fieldSkill or request.skill or skill,aiTuning=request.tuning,aiTeamOrder=order}
 authorized[s]={config=config,key='aiTrial',check=request.authorize,encounter=enc};s.aiTrial=config
end
function R.items(s,enc)
 if not R.config(s) or s.dojo or not s.trainerId then return end
 -- A field pair uses one native trainer record. Its two on-field owners
 -- share that record's stock; never duplicate it per Pokémon or send-out.
 local rows={}
 for _,id in ipairs(enc.foe.items or {})do if type(id)=='number' and id>0 then rows[#rows+1]={id,1}end end
 return #rows>0 and rows or nil
end
return R
end
