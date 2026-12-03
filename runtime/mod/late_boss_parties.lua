-- Each slot is an authored field loadout. Native slots keep their individual
-- record. Only additions specify a level; they go immediately before the ace.
local function kit(dex,...)
  return {dex=dex,moves={...}}
end
local function add(member,level)
  return {dex=member.dex,moves=member.moves,level=level}
end

local kadabra=kit(64,'PSYBEAM','TELEPORT','DISABLE','SHOCK_WAVE','REFLECT','CONFUSION','IRON_TAIL','FUTURE_SIGHT')
local mime=kit(122,'BARRIER','MAGICAL_LEAF','ENCORE','PSYBEAM','DOUBLESLAP','LIGHT_SCREEN','SHOCK_WAVE','BRICK_BREAK')
local venomoth=kit(49,'GUST','STUN_SPORE','PSYBEAM','SILVER_WIND','LEECH_LIFE','FORESIGHT','GIGA_DRAIN','AERIAL_ACE')
local hypno=kit(97,'HYPNOSIS','NIGHTMARE','HEADBUTT','PSYCHIC','DISABLE','BRICK_BREAK','POISON_GAS','SHADOW_BALL')
local slowbro=kit(80,'YAWN','WATER_PULSE','AMNESIA','HEADBUTT','PSYCHIC','SURF','ICE_BEAM','BRICK_BREAK')
local alakazam=kit(65,'TELEPORT','PSYCHIC','FUTURE_SIGHT','CALM_MIND','SHADOW_BALL','RECOVER','SHOCK_WAVE','COUNTER')

local growlithe=kit(58,'EMBER','FLAME_WHEEL','BITE','ROAR','DIG','AGILITY','AERIAL_ACE','TAKE_DOWN')
local ponyta=kit(77,'QUICK_ATTACK','FIRE_SPIN','EMBER','STOMP','BOUNCE','AGILITY','IRON_TAIL','TAKE_DOWN')
local rapidash=kit(78,'FLAMETHROWER','BOUNCE','STOMP','IRON_TAIL','AGILITY','FURY_ATTACK','SUNNY_DAY','SOLARBEAM')
local ninetales=kit(38,'WILL_O_WISP','FIRE_SPIN','CONFUSE_RAY','QUICK_ATTACK','FLAMETHROWER','SAFEGUARD','DIG','OVERHEAT')
local magmar=kit(126,'FIRE_PUNCH','SMOKESCREEN','BRICK_BREAK','CONFUSE_RAY','FLAMETHROWER','PSYCHIC','SMOG','MEGA_PUNCH')
local arcanine=kit(59,'FLAME_WHEEL','EXTREMESPEED','ROAR','FIRE_BLAST','IRON_TAIL','BITE','DIG','SUNNY_DAY')

local rhyhorn=kit(111,'ROCK_BLAST','HORN_ATTACK','SCARY_FACE','STOMP','DIG','ROCK_TOMB','IRON_TAIL','ROAR')
local aceRhyhorn=kit(111,'EARTHQUAKE','MEGAHORN','ROCK_SLIDE','SANDSTORM','TAKE_DOWN','SHOCK_WAVE','COUNTER','FURY_ATTACK')
local dugtrio=kit(51,'DIG','MUD_SLAP','SLASH','SAND_TOMB','TRI_ATTACK','ROCK_SLIDE','AERIAL_ACE','FISSURE')
local nidoqueen=kit(31,'BODY_SLAM','SLUDGE_BOMB','BITE','SUPERPOWER','EARTHQUAKE','ICE_BEAM','ROAR','ROCK_TOMB')
local nidoking=kit(34,'MEGAHORN','DOUBLE_KICK','SLUDGE_BOMB','THRASH','FOCUS_ENERGY','EARTHQUAKE','FLAMETHROWER','ROCK_SLIDE')
local marowak=kit(105,'BONEMERANG','BONE_RUSH','HEADBUTT','FOCUS_ENERGY','ROCK_TOMB','BRICK_BREAK','DIG','DOUBLE_EDGE')

local dewgong=kit(87,'ICY_WIND','DIVE','HEADBUTT','AURORA_BEAM','SIGNAL_BEAM','HAIL','SAFEGUARD','SURF')
local cloyster=kit(91,'SPIKES','CLAMP','WITHDRAW','ICICLE_SPEAR','SURF','SUPERSONIC','AURORA_BEAM','SPIKE_CANNON')
local jynx=kit(124,'LOVELY_KISS','ICE_PUNCH','PSYCHIC','DOUBLESLAP','FAKE_TEARS','POWDER_SNOW','SHADOW_BALL','REFLECT')
local tentacruel=kit(73,'WRAP','SURF','BARRIER','SLUDGE_BOMB','ICE_BEAM','GIGA_DRAIN','SUPERSONIC','WATERFALL')
local lapras=kit(131,'MIST','BODY_SLAM','ICE_BEAM','CONFUSE_RAY','HYDRO_PUMP','THUNDERBOLT','SING','SURF')
local piloswine=kit(221,'POWDER_SNOW','HORN_ATTACK','EARTHQUAKE','HAIL','ROCK_SLIDE','AMNESIA','TAKE_DOWN','BLIZZARD')
local sneasel=kit(215,'ICY_WIND','QUICK_ATTACK','METAL_CLAW','FAINT_ATTACK','TAUNT','AGILITY','SLASH','BRICK_BREAK')

local onix=kit(95,'ROCK_TOMB','BIND','ROCK_THROW','IRON_TAIL','HARDEN','SAND_TOMB','DIG','SCREECH')
local secondOnix=kit(95,'SANDSTORM','DRAGONBREATH','SLAM','ROCK_SLIDE','ROAR','DOUBLE_EDGE','EARTHQUAKE','TAUNT')
local hitmonchan=kit(107,'MACH_PUNCH','COMET_PUNCH','FIRE_PUNCH','ICE_PUNCH','THUNDERPUNCH','DETECT','SKY_UPPERCUT','PURSUIT')
local hitmonlee=kit(106,'DOUBLE_KICK','ROLLING_KICK','HI_JUMP_KICK','FOCUS_ENERGY','ROCK_SLIDE','FORESIGHT','REVERSAL','MEGA_KICK')
local primeape=kit(57,'LOW_KICK','FURY_SWIPES','CROSS_CHOP','TAUNT','ROCK_SLIDE','SEISMIC_TOSS','FOCUS_ENERGY','OVERHEAT')
local machamp=kit(68,'BULK_UP','CROSS_CHOP','SEISMIC_TOSS','FORESIGHT','ROCK_SLIDE','VITAL_THROW','EARTHQUAKE','DYNAMICPUNCH')
local steelix=kit(208,'ROCK_TOMB','CRUNCH','BIND','IRON_TAIL','HARDEN','DIG','SAND_TOMB','DRAGONBREATH')
local secondSteelix=kit(208,'SANDSTORM','SCREECH','EARTHQUAKE','ROAR','DOUBLE_EDGE','ROCK_SLIDE','SLAM','IRON_TAIL')
local heracross=kit(214,'MEGAHORN','BRICK_BREAK','BULK_UP','COUNTER','ROCK_TOMB','REVERSAL','HORN_ATTACK','EARTHQUAKE')

local gengar=kit(94,'HYPNOSIS','DREAM_EATER','LICK','SHADOW_BALL','MEAN_LOOK','GIGA_DRAIN','BRICK_BREAK','SPITE')
local aceGengar=kit(94,'CONFUSE_RAY','SHADOW_PUNCH','THUNDERBOLT','SLUDGE_BOMB','CURSE','PSYCHIC','TAUNT','SHADOW_BALL')
local golbat=kit(42,'AIR_CUTTER','BITE','CONFUSE_RAY','POISON_FANG','HAZE','WING_ATTACK','GIGA_DRAIN','MEAN_LOOK')
local haunter=kit(93,'NIGHT_SHADE','HYPNOSIS','NIGHTMARE','SHADOW_PUNCH','SPITE','THUNDERBOLT','LICK','SLUDGE_BOMB')
local arbok=kit(24,'GLARE','WRAP','ACID','BITE','DIG','IRON_TAIL','HAZE','SLUDGE_BOMB')
local weezing=kit(110,'SMOKESCREEN','SLUDGE_BOMB','TACKLE','HAZE','FLAMETHROWER','SHADOW_BALL','POISON_GAS','THUNDERBOLT')
local crobat=kit(169,'AIR_CUTTER','POISON_FANG','CONFUSE_RAY','STEEL_WING','HAZE','LEECH_LIFE','FLY','TAUNT')
local misdreavus=kit(200,'ASTONISH','CONFUSE_RAY','PSYBEAM','PAIN_SPLIT','SHADOW_BALL','MEAN_LOOK','SPITE','THUNDERBOLT')
local umbreon=kit(197,'PURSUIT','CONFUSE_RAY','MOONLIGHT','FAINT_ATTACK','MEAN_LOOK','IRON_TAIL','DIG','QUICK_ATTACK')

local gyarados=kit(130,'WATERFALL','BITE','DRAGON_DANCE','TWISTER','HYDRO_PUMP','ROAR','EARTHQUAKE','ICE_BEAM')
local dragonair=kit(148,'THUNDER_WAVE','WRAP','TWISTER','WATER_PULSE','IRON_TAIL','AGILITY','DRAGON_RAGE','ICE_BEAM')
local secondDragonair=kit(148,'RAIN_DANCE','THUNDER','WATERFALL','SLAM','SAFEGUARD','OUTRAGE','FLAMETHROWER','TWISTER')
local aerodactyl=kit(142,'ANCIENTPOWER','WING_ATTACK','BITE','ROCK_SLIDE','AGILITY','DRAGON_CLAW','STEEL_WING','ROAR')
local charizard=kit(6,'FLAMETHROWER','WING_ATTACK','METAL_CLAW','FIRE_SPIN','DRAGON_CLAW','SLASH','SCARY_FACE','EARTHQUAKE')
local dragonite=kit(149,'DRAGON_CLAW','WING_ATTACK','THUNDER_WAVE','OUTRAGE','SURF','FIRE_BLAST','SAFEGUARD','HYPER_BEAM')
local leadDragonite=kit(149,'TWISTER','WRAP','AGILITY','WATERFALL','THUNDERBOLT','STEEL_WING','DRAGON_RAGE','ROAR')
local kingdra=kit(230,'SMOKESCREEN','DRAGON_DANCE','WATERFALL','TWISTER','ICE_BEAM','AGILITY','SURF','HYDRO_PUMP')

local pidgeot=kit(18,'GUST','QUICK_ATTACK','FEATHERDANCE','WHIRLWIND','STEEL_WING','AERIAL_ACE','AGILITY','FLY')
local exeggcute=kit(102,'BARRAGE','LEECH_SEED','CONFUSION','REFLECT','STUN_SPORE','BULLET_SEED','GIGA_DRAIN','UPROAR')
local exeggutor=kit(103,'EGG_BOMB','STOMP','PSYCHIC','LEECH_SEED','LIGHT_SCREEN','SLEEP_POWDER','GIGA_DRAIN','SOLARBEAM')
local rhydon=kit(112,'ROCK_BLAST','MEGAHORN','EARTHQUAKE','STOMP','ROAR','SURF','BRICK_BREAK','ROCK_TOMB')
local tyranitar=kit(248,'SANDSTORM','CRUNCH','ROCK_SLIDE','SCARY_FACE','EARTHQUAKE','DRAGON_CLAW','FIRE_BLAST','IRON_TAIL')
local blastoise=kit(9,'WATER_PULSE','RAPID_SPIN','WITHDRAW','SKULL_BASH','ICE_BEAM','HYDRO_PUMP','BITE','BRICK_BREAK')
local venusaur=kit(3,'VINE_WHIP','LEECH_SEED','RAZOR_LEAF','SLEEP_POWDER','SLUDGE_BOMB','GIGA_DRAIN','EARTHQUAKE','GROWTH')
-- Blue's Champion aces gain their elemental finishers on taking the title.
local championWater=kit(9,'HYDRO_CANNON','RAPID_SPIN','ICE_BEAM','SKULL_BASH','RAIN_DANCE','SURF','EARTHQUAKE','WITHDRAW')
local championGrass=kit(3,'FRENZY_PLANT','LEECH_SEED','SLUDGE_BOMB','VINE_WHIP','SYNTHESIS','RAZOR_LEAF','EARTHQUAKE','SLEEP_POWDER')
local championFire=kit(6,'BLAST_BURN','FLY','DRAGON_CLAW','FLAMETHROWER','SMOKESCREEN','BRICK_BREAK','HEAT_WAVE','SLASH')

local muk=kit(89,'ACID_ARMOR','SLUDGE','POISON_GAS','STRENGTH','DIG','DISABLE','THUNDERBOLT','GIGA_DRAIN')
local raticate=kit(20,'HYPER_FANG','PURSUIT','QUICK_ATTACK','FOCUS_ENERGY','SUPER_FANG','DIG','IRON_TAIL','SCARY_FACE')
local graveler=kit(75,'ROCK_THROW','ROLLOUT','DEFENSE_CURL','MAGNITUDE','STRENGTH','DIG','ROCK_BLAST','DOUBLE_EDGE')
local persian=kit(53,'FAKE_OUT','SLASH','FAINT_ATTACK','SCREECH','PAY_DAY','TAUNT','WATER_PULSE','IRON_TAIL')
local parasect=kit(47,'SPORE','SLASH','LEECH_LIFE','GROWTH','BULLET_SEED','DIG','SLUDGE_BOMB','AERIAL_ACE')
local vileplume=kit(45,'SLEEP_POWDER','PETAL_DANCE','SLUDGE_BOMB','GIGA_DRAIN','MOONLIGHT','CUT','STUN_SPORE','SOLARBEAM')
local murkrow=kit(198,'PURSUIT','NIGHT_SHADE','TAUNT','FLY','HAZE','STEEL_WING','FAINT_ATTACK','MEAN_LOOK')
local houndoom=kit(229,'CRUNCH','FLAMETHROWER','ROAR','SHADOW_BALL','TAUNT','IRON_TAIL','SMOG','OVERHEAT')
local voltorb=kit(100,'SPARK','SONICBOOM','ROLLOUT','CHARGE','LIGHT_SCREEN','SWIFT','SCREECH','SHOCK_WAVE')
local electrode=kit(101,'THUNDERBOLT','MIRROR_COAT','ROLLOUT','FLASH','TAUNT','SONICBOOM','SWIFT','THUNDER')
local magnemite=kit(81,'THUNDERSHOCK','SUPERSONIC','METAL_SOUND','SONICBOOM','TACKLE','REFLECT','SWIFT','THUNDER_WAVE')
local magneton=kit(82,'LOCK_ON','ZAP_CANNON','TRI_ATTACK','METAL_SOUND','SPARK','THUNDER_WAVE','REFLECT','SWIFT')
local electabuzz=kit(125,'THUNDERPUNCH','BRICK_BREAK','LIGHT_SCREEN','QUICK_ATTACK','PSYCHIC','SCREECH','THUNDERBOLT','SWIFT')
local porygon=kit(137,'CONVERSION','TRI_ATTACK','RECOVER','SHARPEN','PSYBEAM','AGILITY','ICE_BEAM','ZAP_CANNON')

return {
  [420]={kadabra,mime,venomoth,add(hypno,39),add(slowbro,41),alakazam},
  [419]={growlithe,ponyta,rapidash,add(ninetales,43),add(magmar,45),arcanine},
  [350]={rhyhorn,dugtrio,nidoqueen,nidoking,add(marowak,47),aceRhyhorn},
  [742]={weezing,add(primeape,37),add(raticate,37),add(arbok,38),add(graveler,38),muk},

  -- Route 22, first championship, and rematch. Each trio follows the native starter branches.
  [435]={pidgeot,rhyhorn,growlithe,exeggcute,alakazam,blastoise},
  [436]={pidgeot,rhyhorn,gyarados,growlithe,alakazam,venusaur},
  [437]={pidgeot,rhyhorn,exeggcute,gyarados,alakazam,charizard},
  [438]={pidgeot,alakazam,rhydon,arcanine,exeggutor,championWater},
  [439]={pidgeot,alakazam,rhydon,gyarados,arcanine,championGrass},
  [440]={pidgeot,alakazam,rhydon,exeggutor,gyarados,championFire},
  [739]={heracross,alakazam,tyranitar,arcanine,exeggutor,championWater},
  [740]={heracross,alakazam,tyranitar,gyarados,arcanine,championGrass},
  [741]={heracross,alakazam,tyranitar,exeggutor,gyarados,championFire},

  [410]={dewgong,cloyster,slowbro,jynx,add(tentacruel,53),lapras},
  [411]={onix,hitmonchan,hitmonlee,secondOnix,add(primeape,54),machamp},
  [412]={gengar,golbat,haunter,arbok,add(weezing,55),aceGengar},
  [413]={gyarados,dragonair,secondDragonair,aerodactyl,add(charizard,57),dragonite},
  [735]={dewgong,cloyster,piloswine,jynx,add(sneasel,65),lapras},
  [736]={steelix,hitmonchan,hitmonlee,secondSteelix,add(heracross,66),machamp},
  [737]={gengar,crobat,misdreavus,arbok,add(umbreon,67),aceGengar},
  [738]={gyarados,leadDragonite,kingdra,aerodactyl,add(charizard,69),dragonite},

  -- Rocket Warehouse: control, pursuit, then Gideon's electric laboratory.
  [543]={muk,arbok,add(persian,52),add(parasect,52),add(tentacruel,53),vileplume},
  [544]={golbat,weezing,add(raticate,52),add(murkrow,53),add(sneasel,54),houndoom},
  [545]={voltorb,electrode,magnemite,magneton,add(electabuzz,46),porygon},
}
