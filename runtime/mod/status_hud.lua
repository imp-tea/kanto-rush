-- Read-only, simultaneous condition summaries. Timers come from simulation
-- state, so pause/slowdown and cures never need a separate UI countdown.
local S={};S.__index=S
local names={torment='Tormented',ancient_ward='Stone ward',perish_song='Perish Song',dire_hit='Dire Hit',snatch="Snatch ready",destiny_bond="Destiny Bond",taunt="Taunted",grudge="Grudge",counter_ready="Counter ready",sharpen="Sharpen",imprison="Moves sealed",missile_lock="Missile lock",conversion="Conversion",haunting_mark="Haunting mark",lingering_fear="STA regen -40%",sticky_contact="Speed -30%",frostbite="Frostbite",sand_wake="Dusty aim",take_root="Take Root",cold_trail="Cold Trail",perennial="Perennial",tailwind="Tailwind",composure="Composure",odor_sleuth="Odor Sleuth",acid_armor="Acid Armor",vital_throw="Vital Throw",mirror_coat="Mirror Coat",identified="Identified",item_suppressed="Item disabled",barrier="Barrier",nightmare="Nightmare",mud_blind="Muddy aim",p_acid="Acid softened",t_follow="Follow Me",t_mean="Cannot retreat",t_trick="Position swap",t_help="Helping Hand",q_attract="Hesitation",q_kinesis="Bent aim",minimize='Minimize',reflect='Reflect',dragon_dance='Dragon Dance: speed',curse_boost="ATK/DEF up; slow",haunted="Cursed",disabled="Disabled",encore="Encore",special_exposed="SP.DEF -2",charged="Charged",sleep='Asleep',weaken='ATK down',burn='Burned',poison='Poisoned',toxic='Bad poison',freeze='Frozen',
 stun='Stunned',numb='Numb',paralyze='Paralyzed',confuse='Confused',root='Rooted',seed='Leech Seed',yawn='Drowsy',
 recharging='Recharging',recovery_lock='STA locked',slow='Slowed',inaccurate='Accuracy down',exposed='DEF down',scented='Marked',
 bound='Bound',binding='Binding',defense_up='DEF up',haste='Speed up',regenerate='Regenerating',withdraw='Withdraw',
 light_screen='Light Screen',skull_guard='Braced',decoy='Decoys',swagger='Swagger',moon_guard='Defenses up',
 moon_stamina='STA regen x2',mist_power='Mist boost',mist_slow='Mist slow',rage='Rage',growth='SP.ATK up',focus='Focused',
 mud_guard='Mud guard',safeguard='Safeguard',protect='Protect',detect='Detect',endure='Endure',sleepless='Awake',
 camouflage='Camouflage',critical='Critical up',countering='Counter',evasion='Evasion up',sure_shot='Sure hit',mist='Mist guard',power='Attack up',guard='Guard'}
local harmful={taunt=true,imprison=true,haunting_mark=true,lingering_fear=true,sticky_contact=true,frostbite=true,sand_wake=true,clinging_growth=true,identified=true,item_suppressed=true,nightmare=true,mud_blind=true,p_acid=true,t_mean=true,t_trick=true,q_attract=true,q_kinesis=true,haunted=true,disabled=true,encore=true,special_exposed=true,sleep=true,weaken=true,burn=true,poison=true,toxic=true,freeze=true,stun=true,numb=true,paralyze=true,
 confuse=true,root=true,seed=true,yawn=true,recovery_lock=true,slow=true,inaccurate=true,exposed=true,scented=true,bound=true,swagger=true,mist_slow=true}
local priority={sleep=1,freeze=2,stun=3,bound=4,recovery_lock=5,poison=6,toxic=6,burn=7}
local conditional={mist_power=true,mist_slow=true,mud_guard=true,skull_guard=true}
local ownPassiveRow={ice_armor=true,scale_ward=true,tempered=true,gathering_power=true,mind_shield=true,
 insight=true,stone_guard=true,wall_shelter=true,composure=true,take_root=true,cold_trail=true,perennial=true,tailwind=true}
local colors={bad={.82,.29,.29},good={.21,.55,.39},cold={.25,.60,.77},poison={.64,.35,.72},charge={.75,.58,.20}}
function S.new(s,memory)return setmetatable({s=s,memory=memory,actors=setmetatable({},{__mode='k'}),rows=setmetatable({},{__mode='k'})},S)end
function S:updateActor(a)
 local old=self.actors[a]or{};local nextStates,rows={},{}
 local function add(key,remaining,token,label,total,forceConditional,negativeStat)
  if type(remaining)~='number' or remaining<=0 then return end
  local c=old[key]
  if not c or c.token~=token or remaining>c.last+.001 then c={token=token,total=total or remaining}end
  c.total=math.max(c.total,total or remaining);c.last=remaining;nextStates[key]=c
  local timed=remaining<math.huge and not conditional[key]and not forceConditional
  local bad=negativeStat or harmful[key]
  local color=(key=='freeze'or key=='sleep'or key=='numb')and colors.cold
   or (key=='poison'or key=='toxic')and colors.poison or key=='recharging' and colors.charge or bad and colors.bad or colors.good
  rows[#rows+1]={key=key,label=label or names[key]or key:gsub('_',' '),remaining=timed and remaining or nil,
   fraction=timed and math.min(1,remaining/c.total)or nil,color=color,order=priority[key]or(bad and 20 or 40)}
 end
 local w=self.s.world
 if (a.focusBandUntil or 0)>w.time then add("focus_band",a.focusBandUntil-w.time,a,"Focus Band",2) end
 if a.icePlate then add('ice_armor',math.huge,a,'Ice Armor') end
 local ward=w.scaleWard and w.scaleWard(a)
 if ward then add('scale_ward',ward.expires-w.time,ward,ward.label..' ward',5) end
 local tempered=w.temperedWard and w.temperedWard(a)
 if tempered then add('tempered',math.huge,tempered,tempered.label..' ward') end
 local power=w.gatheringPower and w.gatheringPower(a)
 if power then add('gathering_power',power.expires-w.time,power,'Damage +'..(5*power.stacks)..'%',5) end
 local shield=w.mindShield and w.mindShield(a)
 if shield then add('mind_shield',shield.expires-w.time,shield,'Mind Shield',5) end
 if a.insightTarget and w.insightEvasion and w.insightEvasion(a,a.insightTarget)>0 then add('insight',math.huge,a,'Insight') end
 if w.stoneGuardReady and w.stoneGuardReady(a) then add('stone_guard',math.huge,a,'Stone Guard') end
 if a.hasWallShelter and a:hasWallShelter() then add('wall_shelter',math.huge,a,'Wall Shelter') end
 if (a.stockpile or 0)>0 then add('stockpile',math.huge,a,'Stockpile x'..a.stockpile)end
 if a.mimic then
  local r=self.s.world.library.moves[a.mimic.alias]
  add('mimic',a.mimic.remaining,a.mimic,'Copy: '..(r and r.name or '?'),8)
 end
 if a.attack and a.attack.echoKey and not a.attack.released then
  local r=self.s.world.library.moves[a.attack.echoKey]
  add('metronome',a.attack.release-a.attack.age,a.attack,'Next: '..r.move_type,a.attack.release)
 end
 if(a.sWaterSportRemaining or 0)>0 then add('s_water',a.sWaterSportRemaining,a,'Fire guard',7,true)end
 add('sleep',a.sleep or 0,'sleep')
 add('weaken',a.weaken or 0,'weaken','ATK -'..(a.weakenStages or 1))
 for key,status in pairs(a.statuses or{})do
  local label=names[key]
  if key=='white_ward' then label='Stat ward'
  elseif key=='mental_ward' then label='Mental ward'
  elseif key=='berry_speed' then label=('Speed +%d%%'):format(math.floor((status.multiplier-1)*100+.5))
  elseif key=='berry_focus' then label='Critical up'
  elseif (key=='disabled'or key=='encore')and status.markedMove then
   local r=self.s.world.library.moves[status.markedMove];label=(key=='disabled'and 'Seal: 'or 'Encore: ')..(r and r.name or '?')
  elseif key=='conversion' then label=status.label or 'Conversion'
  elseif key=='swagger'and a.statuses.confuse then label='ATK up / dazed'
  elseif key=='decoy'then label='Decoys x'..(status.copies or 2)
  elseif key=='rage'then label='Rage +'..(status.stacks or 0)
  elseif key=='growth'then label=status.sun and 'ATK/SP.ATK +1' or 'SP.ATK +1'
  elseif key=='defense_up'then label='DEF +'..(status.stages or 1)
  elseif key=='special_exposed'then label='SP.DEF -'..(status.stages or 2)
  elseif key=='curse_boost'and status.statsSuppressed then label='Curse: speed -25%'
  elseif key=='skull_guard'and status.statsSuppressed then label='Skull Bash startup'
  elseif key=='slow' or key=='haste'then label=('Speed %s%d%%'):format(key=='slow'and '-'or '+',math.floor(math.abs((status.multiplier or 1)-1)*100+.5)) end
  local remaining,total,token=status.remaining,nil,status
  if (key=='bound'or key=='binding')and a.bindLink then
   local link=a.bindLink
   if link.owner==a or link.target==a then remaining,total,token=link.remaining,link.remaining+link.elapsed,link end
  end
  -- Confusion itself supplies its own countdown alongside Swagger's buff.
  if key=="clinging_growth" then
   local slow=status.slowSeconds or 3
   if remaining<=slow+1e-8 then add(key,remaining,token,"Speed -20%",slow) end
  elseif key~="s_psychic" then add(key,remaining,token,label,total) end
 end
 for source,e in pairs(a.mistyStatContributions or{})do
  local negative=false
  for _,part in ipairs({'stages','raw'})do for _,value in pairs(e[part]or{})do if value<0 then negative=true end end end
  local remaining=self.s.world.mistyStats.remaining(a,source)
  add('stat:'..source,remaining,e,e.label,e.duration,nil,negative)
 end
 for _,row in ipairs({{'solarCharge','Solar charge'},{'hydroCharge','Water charge'}})do
  local power=a[row[1]]or 0
  if power>0 then rows[#rows+1]={key=row[1],label=power>=1 and row[2]..' ready'or row[2],
   progress=power,color=colors.charge,order=30}end
 end
 local memory=self.memory and self.memory(self.s.world,a)
 if memory then
  for _,key in pairs(a.moves)do if key:match(':MOVE_MIRROR_MOVE$')then
   add('mirrorMemory',5-(self.s.world.time-memory.time),memory,'Copy: '..self.s.world.library.moves[memory.key].name,5)
   break
  end end
 end
 local id=a.battler and a.battler.customPassive
 if id and a.passiveName and a.hp>0 and not a.withdrawn then
  local cue=w.passiveCue and w.passiveCue(a)
  local existing
  for _,row in ipairs(rows) do
   if ownPassiveRow[id] and row.key==id then existing=row;break end
  end
  if existing then
   existing.badge=cue=="triggered" and cue or (id=="stone_guard" and "ready" or "active")
  elseif cue then
   rows[#rows+1]={key="passive:"..id,label=a.passiveName,badge=cue,order=cue=="triggered" and 9 or 35}
  end
 end
 table.sort(rows,function(a,b)return a.order==b.order and a.key<b.key or a.order<b.order end)
 self.actors[a]=nextStates;self.rows[a]=rows
 return rows
end
function S:update()for _,a in ipairs(self.s.world.actors)do self:updateActor(a)end end
function S:get(a)return self.rows[a]or self:updateActor(a)end
return S
