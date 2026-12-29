-- Only list exceptions here when combat replaces the native power formula.
local Pokemon=require("src.core.game3.pokemon")
local Damage=require("src.core.game3.battle.damage")
local UI,loadout,nativeMove,B,balance=...
local M={}
local power={
  TRIPLE_KICK="10 / 20 / 30", BEAT_UP="15 per hit", SELFDESTRUCT=160, VITAL_THROW=70,
  SPIT_UP="45 / 80 / 115", MAGNITUDE="45 to 95", FISSURE=110, HORN_DRILL=105,
  ICICLE_SPEAR=10, ROCK_BLAST=25, SAND_TOMB=15, FUTURE_SIGHT=80, THRASH=35,
  OUTRAGE=40, PETAL_DANCE=30, FURY_CUTTER="10 to 80", ROLLOUT="12 / 24 / 48 / 96 / 192",
  FLAIL="20 to 200", REVERSAL="20 to 200", LOW_KICK="20 to 120",
  PURSUIT="40 or 80", REVENGE="60 or 120", SLASH="70 or 95",
}
local damage={
  GUILLOTINE="45% of max HP", SHEER_COLD="45% of max HP",
  PSYWAVE="50% to 150% of your level",
  DRAGON_RAGE="40 HP, up to 40% of max HP", SONICBOOM="20 HP, up to 40% of max HP",
  SUPER_FANG="Half HP, up to 35% of max HP", ENDEAVOR="HP gap, up to 35% of max HP",
  SEISMIC_TOSS="Your level", NIGHT_SHADE="Your level",
}
local function number(value)
  return (string.format("%.3f",value):gsub("0+$",""):gsub("%.$",""))
end
M.number=number

-- Reach scales continuously with the species. One decimal is enough to
-- compare distances while keeping the exact timings for paid pulses.
local function px(value) return number(math.floor(value*10+.5)/10) end

function M.element(recipe,mon)
  if recipe.id:match(":MOVE_HIDDEN_POWER$") then
    local _,element=Damage.hiddenPower(mon)
    return element
  end
  return recipe.move_type
end

local function basePower(recipe,mon,action,t)
  if power[action] then return power[action] end
  if action=="HIDDEN_POWER" then
    if not mon then return "30 to 70" end
    return Damage.hiddenPower(mon)
  end
  if action=="RETURN" or action=="FRUSTRATION" then
    if not mon then return "0 to 102" end
    local friendship=tonumber(mon.friendship or mon.happiness) or 70
    return math.floor((action=="RETURN" and friendship or 255-friendship)*10/25)
  end
  if t.vine_sweet_power then return t.vine_early_power.." / "..t.vine_sweet_power.." at tips" end
  if t.no_damage or t.kind=="self" or recipe.category=="status" then return end
  local native=Pokemon.battleMove(nativeMove(recipe))
  if not native or (native.power or 0)<=1 then return end
  if t.strafe_power then return native.power.." / "..t.strafe_power.." vs sidestep" end
  if t.projectile_far_power then return native.power.." / "..t.projectile_far_power.." at range" end
  return native.power
end

function M.rows(recipe,mon)
  local action=recipe.id:match(":MOVE_(.+)$")
  local t=B.config(recipe)
  local rows={}
  for _,line in ipairs(UI.wrap(recipe.field_description,202)) do
    rows[#rows+1]={text=line}
  end
  local function stat(label,value)
    for i,line in ipairs(UI.wrap(tostring(value),117)) do
      rows[#rows+1]={label=i==1 and label or "",text=line}
    end
  end
  local stored=t.revision=="hydro" or t.revision=="solar"
  if stored then stat("Charging","20 stamina/s for up to 2 s")
  elseif t.channel and t.pulse_cost then
    stat("Stamina",number(t.pulse_cost).." every "..number(t.pulse_interval).." s")
  else stat("Stamina",loadout.cost(recipe.id)) end
  stat("Cooldown",number(t.cooldown).." s")
  if damage[action] then
    stat("Base damage",damage[action])
    stat("Field scaling",number(balance.damageMultiplier*100).."% of base damage")
  elseif action=="COUNTER" or action=="MIRROR_COAT" then
    stat("Damage cap","30% of foe's max HP")
  else
    local value=basePower(recipe,mon,action,t)
    if value then stat("Base power",value) end
  end
  if t.revision=="mega_kick" then stat("Kick reach",px(t.range*.75).." to "..px(t.range*2).." px")
  elseif t.revision=="s_magnitude" then stat("Radius","38 to 64 px")
  elseif t.range and t.range>0 and t.kind~="self" then
    local min=t.min_range or t.projectile_min_range or 0
    stat("Reach",(min>0 and px(min).." to " or "")..px(t.range).." px")
  end
  if t.lunge_distance then stat("Lunge",number(t.lunge_distance).." px") end
  if t.speed and t.speed>0 and t.kind=="projectile" then
    stat("Shot speed",action=="SHOCK_WAVE" and "125 to 180 px/s" or number(t.speed).." px/s")
  end
  if t.channel and t.damage_fraction and not stored then stat("Per pulse",number(t.damage_fraction*100).."% of move damage") end
  if t.hit_count and t.hit_count>1 then stat("Hits",t.hit_count) end
  if t.startup_armor then stat("Windup","Armored") end
  if t.revision=="stock_spit" then
    stat("Min. hit stop","100 / 125 / 150 ms")
  elseif t.min_hit_stop then stat("Min. hit stop",number(t.min_hit_stop*1000).." ms") end
  if t.hit_stun then stat("Hit stun",number(t.hit_stun*1000).." ms") end
  if t.finisher_hit_stop then stat("Final hit stop",number(t.finisher_hit_stop*1000).." ms") end
  if t.finisher_hit_stun then stat("Final hit stun",number(t.finisher_hit_stun*1000).." ms") end
  if t.revision=="future" then
    stat("Arms after",number(t.warning_seconds).." s")
    stat("Active for",number(t.ground_seconds).." s")
    stat("Trap radius",number(t.radius).." px")
    stat("Roam range",number(t.roam_range).." px")
    stat("Capture stun",number(t.capture_seconds*1000).." ms")
  end
  if t.revision=="mega_punch" or t.revision=="mega_kick" then
    stat("Full charge","1.25 s")
    stat("Damage","25% to 125%")
    stat("Full hit stop",number(t.min_hit_stop*1000+75).." ms minimum")
    if t.revision=="mega_punch" then stat("Stun","0.2 to 1.5 s") end
  end
  if t.revision=="s_secret" then
    stat("Grass","-30% speed for 4 s")
    stat("Water","Push "..number(B.pushDistance(12)).." px")
    stat("Other ground","+250 ms stagger")
  elseif t.revision=="flow_explosion" or t.revision=="flow_selfdestruct" then
    stat("Windup",action=="EXPLOSION" and "0.75 s" or "0.45 s")
    stat("Clears","Cover, enemy Spikes")
  elseif action=="CRABHAMMER" then
    stat("Breaks","Ice and ice blocks")
  end
  if t.status=="vital_throw" then stat("Throw time",number(t.throw_seconds*1000).." ms") end
  if t.status=="vital_throw" or action=="FRUSTRATION" then
    stat("Wall stagger","+"..number(t.wall_stun*1000).." ms")
  end
  if action=="REVERSAL" then stat("Push",B.pushDistance(2).." to "..B.pushDistance(20).." px")
  elseif t.knockback and t.knockback>0 then
    local distance=t.pull and t.knockback or B.pushDistance(t.knockback,t.fixed_knockback)
    stat(t.pull and "Pull" or action=="SLAM" and "Outer push" or "Base push",number(distance).." px")
  end
  if t.finisher_push then stat("Final push",number(B.pushDistance(t.finisher_push,t.fixed_knockback)).." px") end
  if t.end_stun then stat("Stun after push",number(t.end_stun).." s") end
  if t.suction_radius then stat("Draw radius",number(t.suction_radius).." px") end
  -- These moves replace the default contact sector with a line-of-sight check.
  if t.kind=="beam" and t.cone_degrees then
    stat("Attack arc",number(t.cone_degrees*2).." degrees")
  elseif t.contact_half_angle and t.revision~="q_glare" and t.revision~="q_kinesis" and t.revision~="drain" then
    stat("Attack arc",number(t.contact_half_angle*2).." degrees")
  end
  return rows
end
return M
