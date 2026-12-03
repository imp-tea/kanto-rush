-- Personality describes preferences, never reflexes, information or native
-- battle rules. Capability-based defaults cover every species and loadout.
return function(M)
 local H={}
 H.profiles={
  pursuer={name='Pursuer',risk=.72,reserve=4,range=.65,melee=.45,ranged=0,setup=0},
  skirmisher={name='Skirmisher',risk=1.05,reserve=6,range=.70,melee=0,ranged=.35,setup=0},
  terrain={name='Terrain fighter',risk=.95,reserve=6,range=.60,melee=.05,ranged=.1,setup=0},
 }
 -- Each family is ordinary authoring data. A species entry can instead point
 -- to its own {name, style, bias} table. Style is a preference: a melee-only
 -- bird still closes to attack; a ranged-only hunter still uses its range.
 -- Biases are additions to the selected archetype. Explicit dojo styles
 -- bypass these additions so the original comparison presets remain stable.
 H.families={
  sprout={name='Patient grower',style='terrain',bias={risk=.10,reserve=2,setup=.18}},
  flame={name='Forward pressure',style='pursuer',bias={risk=-.06,range=-.04,melee=.08}},
  shell={name='Measured defender',style='terrain',bias={risk=.16,reserve=4,setup=.10}},
  bird={name='Circling hunter',style='skirmisher',bias={range=.08,reserve=2,ranged=.08}},
  rat={name='Bold hunter',style='pursuer',bias={risk=-.12,reserve=-2,melee=.16,setup=-.10}},
  spark={name='Mobile striker',style='skirmisher',bias={range=-.04,reserve=2,ranged=.06}},
  burrow={name='Close ambusher',style='pursuer',bias={risk=.08,reserve=2,melee=.12}},
  mystic={name='Distant planner',style='skirmisher',bias={range=.12,risk=.18,reserve=4,setup=.20}},
  muscle={name='Steady brawler',style='pursuer',bias={risk=-.04,melee=.14,setup=.08}},
  stone={name='Territorial guard',style='terrain',bias={range=-.06,risk=.10,setup=.12}},
  ghost={name='Cautious trickster',style='skirmisher',bias={risk=.18,range=.04,setup=.22}},
  blade={name='Committed duelist',style='pursuer',bias={risk=-.08,reserve=2,melee=.18}},
  sleeper={name='Patient heavyweight',style='terrain',bias={risk=.10,reserve=4,setup=.14}},
  dragon={name='Versatile attacker',bias={risk=-.04,melee=.06,ranged=.06}},
  fox={name='Cautious opportunist',bias={risk=.12,reserve=2,setup=.10}},
 }
 H.species={}
 local families={
  sprout={1,2,3,43,44,45,182},flame={4,5,6},shell={7,8,9,131},bird={16,17,18,21,22},
  rat={19,20},spark={25,26,172},burrow={27,28,50,51},mystic={63,64,65,96,97},
  muscle={66,67,68,106,107,237},stone={74,75,76,95,208},ghost={92,93,94,200},
  blade={123,212},sleeper={143},dragon={147,148,149},fox={133,134,135,136,196,197},
 }
 for family,dexes in pairs(families)do
  for _,dex in ipairs(dexes)do assert(not H.species[dex]);H.species[dex]=H.families[family]end
 end
 local bounds={risk={.45,1.5},reserve={0,18},range={.4,.9},melee={-.2,.8},ranged={-.2,.8},setup={-.2,.5}}
 H.bounds=bounds
 local terrainPassives={wall_shelter=true,water_skin=true,take_root=true,composure=true}
 local function copy(source)local out={};for k,v in pairs(source)do out[k]=v end;return out end
 function H.capabilities(w,a)
  local c={melee=0,ranged=0,utility=0,fields=0,terrain=not not terrainPassives[M.passive(a)]}
  -- Do not query availability: temporary cooldowns, HP, enemy immunities or
  -- disable effects must not rewrite a fighter's underlying personality.
  local seen={}
  for _,key in pairs(a.moves)do if not seen[key]then
   seen[key]=true;local d=M.describe(w,a,key)
   if d and d.supported then
    if d.damage>0 then local kind=d.ranged and 'ranged' or 'melee';c[kind]=c[kind]+1
    else c.utility=c.utility+1 end
    if d.field or d.zone or d.createsCover then c.fields=c.fields+1 end
   end
  end end
  c.terrain=c.terrain or c.fields>0 or c.utility>=2
  return c
 end
 function H.resolve(w,a,override)
  if H.profiles[override]then
   local p=copy(H.profiles[override]);p.style=override
   return override,p,{name='Dojo style',source='override'}
  end
  local c=H.capabilities(w,a)
  local style=c.terrain and 'terrain' or c.ranged>0 and c.ranged>=c.melee and 'skirmisher' or 'pursuer'
  local identity=H.species[a.species]
  if identity then
   local wish=identity.style
   if wish=='pursuer' and c.melee>0 or wish=='skirmisher' and c.ranged>0 or wish=='terrain' and c.terrain then style=wish end
  end
  local p=copy(H.profiles[style]);p.style=style
  for key,delta in pairs(identity and identity.bias or {})do
   local limit=assert(bounds[key],'Unknown AI behavior preference '..tostring(key))
   assert(type(delta)=='number' and delta==delta and math.abs(delta)<math.huge,'Invalid AI behavior preference '..key)
   p[key]=math.max(limit[1],math.min(limit[2],p[key]+delta))
  end
  return style,p,{name=identity and identity.name or 'Loadout default',source=identity and 'species' or 'loadout',capabilities=c}
 end
 return H
end
