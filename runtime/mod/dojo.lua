local Stack=require('src.ui.game3.stack')
local Font=require('src.ui.game3.frlg_font')
local g=love.graphics
local Pokemon=require("src.core.game3.pokemon")
return function(lib,start,pause,passives)
  local D={species={4,16},level=15,ai=false,aiMode='classic',aiSkill='wild',aiPreset=1,
    slots={{},{}} ,cursor=1,opened=false,passives={}}
  local presets={'Custom','Pursuer','Skirmisher','Terrain','Vine / seed','Powder control',
    'Electric spacing','Psychic setup','Stockpile','Ghost control','Punches','Ice / water','Mixed dragon',
    'Stored water','Stored solar','Burrow pursuit','Air emergence','Dive emergence',
    'Rain support','Sun support','Mist shelter','Water shelter','Mud shelter','Poison cloud','Smog pulse','Sand field','Hail pressure',
    'Disable pressure','Encore trap','Taunt control','Torment pressure','Physical counter','Special counter',
    'Fire rim','Sand trap','Spikes ambush','Expanding flame','Flame zones',
    'Foresight fighter','Odor follow-up','Guided shot','Sure contact','Shared seal','Revenge brace','Contact throw',
    'Beam commitment','Cannon brace','Fire bands','Root eruptions','Flail survivor','Reversal fighter',
    'HP pressure','Power tradeoff','Overheat wings','Dragon rampage','Rolling charges','Psychic overload','Mirror wings','Borrowed attack','Chance casting','Adaptive form','Changing toolkit','Mind armor','Bulk fighter','Drum gamble','Barrier decoy','Evasive healer','Detect survivor','Shell guard','Wish support','Aroma recovery','Ancient shield','Sleep fighter','Enduring fighter','Hesitation tradeoff','Glare pressure','Hypnotic pulse','Bent volley','Venom bite','Spore shelter','Drowsy pursuit','Confusing thief','Nightmare denial','Flash opening','Frightening gaze','Item suppression','Fixed dragon','Sonic spacing','Heavy claw','Cold commitment','Piercing horn','Measured swipe','Afflicted fighter','Confusing punch','Jumping exchange','Acid opening','Voice sector','Side step strike','Rage pressure','Precision edge','Spinning kicks','Charged contact','Tether fighter','Leashed opening','Roaring space','Whirlwind spacing','Level throw','Blink skirmisher','Hopping survivor','Hidden shooter','Wakeful pressure','Broad tremor','Measured magnitude','Petal commitment','Psychic opening','Grounded secret','Delayed sight','Waiting fissure','Moving vortex','Scent hunter','Type follow-up','Resistant conversion','Ghost curse','Bulky curse','Grudge timing','Bonded last stand','Shared vitality','Observed boosts','Support thief','Borrowed role','Stat exchange','Passing boosts','Reserve support','Last blast','Measured sacrifice','Diverted aim','Retreat denial','Costly weakening','Perish pressure','Position exchange','Mixed pursuit group','Crossfire group','Terrain group','Counter group','Tremor group','Control group','Medicine budget','Physical supplies','Stamina supplies','Special supplies','Cure choices','Shared supplies','Revival reserves','Guard supplies','Steel guard','Dragon variety','Dark pursuit','Bug pressure','Ghost footwork','Ice defense','Psychic budget','Ground footing','Rock shelter','Grass endurance','Poison pressure','Fire trails','Flying tempo','Normal economy','Electric focus','Water rhythm','Fighting tempo','Bold hunter','Measured defender','Circling hunter','Distant planner','Patient heavyweight','Mixed bold hunter','Cautious trickster','Committed duelist','Territorial guard','Versatile attacker','Default wing fighter','Default marsh fighter'}
  local skills={'wild','trainer','gym'}
  local roster, indices = {}, {}
  for dex in pairs(lib.bodies) do roster[#roster+1]=tonumber(dex) end
  table.sort(roster)
  for i,dex in ipairs(roster) do indices[dex]=i end
  local function choices(side) return lib.fieldMoves[tostring(D.species[side])] end
  function D.resetSlots(side)
    D.passives[side]=nil
    local pool=choices(side)
    for i=1,4 do D.slots[side][i]=pool[i] and pool[i].key or nil end
  end
  function D.applyPreset(index)
    D.aiPreset=index;D.enemyReserves=nil;D.enemyGroup=nil;D.enemyItems=nil
    if index==1 then D.aiStyle=nil;return end
    local spec=({
      [2]={19,'pursuer','versatility',{'TACKLE','QUICK_ATTACK','TAIL_WHIP','ROCK_SMASH'}},
      [3]={16,'skirmisher','glancing_flight',{'GUST','TACKLE','SAND_ATTACK'}},
      [4]={74,'terrain','wall_shelter',{'ROCK_THROW','TACKLE','DEFENSE_CURL','ROCK_TOMB'}},
      [5]={1,'terrain','take_root',{'VINE_WHIP','LEECH_SEED','POISONPOWDER','GROWTH'}},
      [6]={12,'skirmisher','shed_skin',{'PSYBEAM','SLEEP_POWDER','STUN_SPORE','GUST'}},
      [7]={25,'skirmisher','quick_charge',{'THUNDERBOLT','THUNDER_WAVE','QUICK_ATTACK','AGILITY'}},
      [8]={64,'skirmisher','interrogator',{'CALM_MIND','PSYBEAM','RECOVER','REFLECT'}},
      [9]={71,'skirmisher','toxic_hunger',{'STOCKPILE','SPIT_UP','SWALLOW','POISONPOWDER'}},
      [10]={94,'skirmisher','toxic_hunger',{'CONFUSE_RAY','SHADOW_BALL','DREAM_EATER','TOXIC'}},
      [11]={107,'pursuer','second_wind',{'MACH_PUNCH','FIRE_PUNCH','ICE_PUNCH','THUNDERPUNCH'}},
      [12]={131,'terrain','water_skin',{'ICE_BEAM','WATER_PULSE','SURF','PROTECT'}},
      [13]={149,'pursuer','gathering_power',{'DRAGON_CLAW','THUNDERBOLT','WATER_PULSE','WING_ATTACK'}},
      [14]={7,'skirmisher','water_skin',{'HYDRO_PUMP','WATER_GUN','TACKLE','BUBBLE'}},
      [15]={1,'terrain','take_root',{'SOLARBEAM','RAZOR_LEAF','LEECH_SEED','VINE_WHIP'}},
      [16]={50,'pursuer','firm_footing',{'DIG','SCRATCH','SAND_ATTACK'}},
      [17]={17,'pursuer','glancing_flight',{'FLY','GUST','QUICK_ATTACK'}},
      [18]={131,'terrain','water_skin',{'DIVE','WATER_PULSE','ICE_BEAM'}},
      [19]={60,'terrain','water_skin',{'RAIN_DANCE','WATER_GUN','BUBBLE','BODY_SLAM'}},
      [20]={37,'skirmisher','hot_blood',{'SUNNY_DAY','EMBER','QUICK_ATTACK','CONFUSE_RAY'}},
      [21]={131,'terrain','water_skin',{'MIST','ICE_BEAM','WATER_GUN'}},
      [22]={54,'terrain','water_skin',{'WATER_SPORT','WATER_PULSE','SCRATCH'}},
      [23]={74,'terrain','wall_shelter',{'MUD_SPORT','ROCK_THROW','TACKLE'}},
      [24]={88,'pursuer','toxic_hunger',{'POISON_GAS','SLUDGE','POUND'}},
      [25]={109,'terrain','toxic_hunger',{'SMOG','SLUDGE','TACKLE'}},
      [26]={27,'pursuer','firm_footing',{'SANDSTORM','SCRATCH','ROCK_TOMB'}},
      [27]={87,'terrain','water_skin',{'HAIL','ICE_BEAM','WATER_PULSE'}},
      [28]={39,'pursuer','composure',{'DISABLE','POUND','THUNDERBOLT'}},
      [29]={35,'skirmisher','composure',{'ENCORE','POUND','THUNDERBOLT'}},
      [30]={122,'skirmisher','interrogator',{'TAUNT','PSYBEAM','REFLECT'}},
      [31]={94,'skirmisher','toxic_hunger',{'TORMENT','SHADOW_BALL','CONFUSE_RAY'}},
      [32]={56,'pursuer','second_wind',{'COUNTER','KARATE_CHOP','SCRATCH'}},
      [33]={100,'skirmisher','quick_charge',{'MIRROR_COAT','THUNDERBOLT','SWIFT'}},
      [34]={4,'terrain','hot_blood',{'FIRE_SPIN','EMBER','SCRATCH'}},
      [35]={51,'terrain','firm_footing',{'SAND_TOMB','DIG','SLASH'}},
      [36]={91,'skirmisher','water_skin',{'SPIKES','WATER_PULSE','ICE_BEAM'}},
      [37]={6,'pursuer','glancing_flight',{'HEAT_WAVE','WING_ATTACK','FLAMETHROWER'}},
      [38]={146,'terrain','hot_blood',{'HEAT_WAVE','FIRE_SPIN','WING_ATTACK'}},
      [39]={66,'pursuer','second_wind',{'FORESIGHT','KARATE_CHOP','STRENGTH'}},
      [40]={58,'pursuer','hot_blood',{'ODOR_SLEUTH','TAKE_DOWN','EMBER'}},
      [41]={137,'skirmisher','composure',{'LOCK_ON','SHADOW_BALL','THUNDERBOLT'}},
      [42]={106,'pursuer','second_wind',{'MIND_READER','DOUBLE_KICK','ROCK_TOMB'}},
      [43]={37,'skirmisher','hot_blood',{'IMPRISON','EMBER','QUICK_ATTACK','CONFUSE_RAY'}},
      [44]={67,'pursuer','second_wind',{'REVENGE','KARATE_CHOP','STRENGTH'}},
      [45]={68,'pursuer','second_wind',{'VITAL_THROW','KARATE_CHOP','STRENGTH'}},
      [46]={128,'skirmisher','composure',{'HYPER_BEAM','DOUBLE_EDGE','STRENGTH'}},
      [47]={9,'skirmisher','water_skin',{'HYDRO_CANNON','SKULL_BASH','WATER_PULSE'}},
      [48]={6,'terrain','hot_blood',{'BLAST_BURN','FLAMETHROWER','WING_ATTACK'}},
      [49]={3,'terrain','take_root',{'FRENZY_PLANT','RAZOR_LEAF','GROWTH'}},
      [50]={129,'pursuer','water_skin',{'FLAIL','TACKLE'}},
      [51]={106,'pursuer','second_wind',{'REVERSAL','DOUBLE_KICK','ROCK_TOMB'}},
      [52]={20,'pursuer','versatility',{'ENDEAVOR','SUPER_FANG','QUICK_ATTACK'}},
      [53]={31,'pursuer','firm_footing',{'SUPERPOWER','BODY_SLAM','DOUBLE_KICK'}},
      [54]={146,'skirmisher','hot_blood',{'OVERHEAT','SKY_ATTACK','WING_ATTACK'}},
      [55]={149,'pursuer','gathering_power',{'OUTRAGE','DRAGON_CLAW','THUNDERBOLT'}},
      [56]={143,'pursuer','composure',{'ROLLOUT','BODY_SLAM','REST'}},
      [57]={386,'skirmisher','interrogator',{'PSYCHO_BOOST','SHADOW_BALL','SUPERPOWER'}},
      [58]={18,'skirmisher','glancing_flight',{'MIRROR_MOVE','GUST','WING_ATTACK'}},
      [59]={39,'skirmisher','composure',{'MIMIC','POUND','THUNDERBOLT'}},
      [60]={35,'skirmisher','composure',{'METRONOME','POUND','ENCORE'}},
      [61]={132,'skirmisher','composure',{'TRANSFORM'}},
      [62]={151,'skirmisher','interrogator',{'TRANSFORM','MIMIC','METRONOME','THUNDERBOLT'}},
      [63]={80,'terrain','water_skin',{'AMNESIA','WATER_PULSE','REST'}},
      [64]={66,'pursuer','second_wind',{'BULK_UP','KARATE_CHOP','ROCK_TOMB'}},
      [65]={62,'pursuer','water_skin',{'BELLY_DRUM','BODY_SLAM','WATER_PULSE'}},
      [66]={122,'skirmisher','interrogator',{'BARRIER','SUBSTITUTE','PSYBEAM','RECYCLE'}},
      [67]={35,'skirmisher','composure',{'MINIMIZE','DOUBLE_TEAM','POUND','SOFTBOILED'}},
      [68]={107,'pursuer','second_wind',{'DETECT','MACH_PUNCH','ICE_PUNCH'}},
      [69]={7,'terrain','water_skin',{'WITHDRAW','WATER_GUN','TACKLE'}},
      [70]={176,'skirmisher','composure',{'WISH','ANCIENTPOWER','METRONOME'}},
      [71]={45,'terrain','take_root',{'AROMATHERAPY','GIGA_DRAIN','MOONLIGHT'}},
      [72]={138,'pursuer','water_skin',{'ANCIENTPOWER','WATER_GUN'}},
      [73]={143,'pursuer','composure',{'SLEEP_TALK','BODY_SLAM','REST','SNORE'}},
      [74]={106,'pursuer','second_wind',{'ENDURE','DOUBLE_KICK','ROCK_TOMB'}},
      [75]={30,'pursuer','versatility',{'ATTRACT','FLATTER','BITE','POISON_STING'}},
      [76]={24,'pursuer','toxic_hunger',{'GLARE','BITE','POISON_STING'}},
      [77]={96,'pursuer','interrogator',{'HYPNOSIS','CONFUSION','POUND','SWAGGER'}},
      [78]={64,'skirmisher','interrogator',{'KINESIS','PSYBEAM','RECOVER'}},
      [79]={42,'pursuer','glancing_flight',{'POISON_FANG','WING_ATTACK','CONFUSE_RAY'}},
      [80]={47,'terrain','take_root',{'SPORE','GIGA_DRAIN','SCRATCH'}},
      [81]={79,'pursuer','water_skin',{'YAWN','WATER_GUN','CONFUSION'}},
      [82]={53,'pursuer','second_wind',{'SWAGGER','THIEF','SCRATCH'}},
      [83]={93,'pursuer','toxic_hunger',{'SPITE','HYPNOSIS','NIGHTMARE','SHADOW_BALL'}},
      [84]={52,'pursuer','versatility',{'FLASH','THIEF','BITE'}},
      [85]={111,'pursuer','firm_footing',{'SCARY_FACE','HORN_ATTACK','ROCK_BLAST'}},
      [86]={143,'pursuer','composure',{'COVET','BODY_SLAM','YAWN','REST'}},
      [87]={147,'skirmisher','gathering_power',{'DRAGON_RAGE','THUNDER_WAVE','SLAM'}},
      [88]={81,'skirmisher','quick_charge',{'SONICBOOM','THUNDERSHOCK','THUNDER_WAVE'}},
      [89]={98,'pursuer','water_skin',{'GUILLOTINE','CRABHAMMER','VICEGRIP'}},
      [90]={87,'skirmisher','water_skin',{'SHEER_COLD','ICE_BEAM','WATER_PULSE'}},
      [91]={112,'pursuer','firm_footing',{'HORN_DRILL','HORN_ATTACK','ROCK_BLAST'}},
      [92]={123,'pursuer','glancing_flight',{'FALSE_SWIPE','SLASH','AGILITY'}},
      [93]={20,'pursuer','versatility',{'FACADE','HYPER_FANG','QUICK_ATTACK'}},
      [94]={67,'pursuer','second_wind',{'DYNAMICPUNCH','KARATE_CHOP','REVENGE'}},
      [95]={106,'pursuer','second_wind',{'JUMP_KICK','HI_JUMP_KICK','DOUBLE_KICK'}},
      [96]={23,'pursuer','toxic_hunger',{'ACID','BITE','GLARE'}},
      [97]={39,'skirmisher','composure',{'HYPER_VOICE','POUND','SING'}},
      [98]={52,'pursuer','versatility',{'FAINT_ATTACK','SLASH','SCREECH'}},
      [99]={128,'pursuer','composure',{'RAGE','BODY_SLAM','TAKE_DOWN'}},
      [100]={137,'skirmisher','composure',{'SHARPEN','TACKLE','PSYBEAM'}},
      [101]={237,'pursuer','second_wind',{'TRIPLE_KICK','RAPID_SPIN','DETECT'}},
      [102]={56,'pursuer','second_wind',{'MEGA_PUNCH','MEGA_KICK','KARATE_CHOP'}},
      [103]={95,'pursuer','firm_footing',{'BIND','ROCK_THROW','TACKLE'}},
      [104]={23,'pursuer','toxic_hunger',{'WRAP','BITE','POISON_STING'}},
      [105]={58,'skirmisher','hot_blood',{'ROAR','EMBER','TAKE_DOWN'}},
      [106]={17,'skirmisher','glancing_flight',{'WHIRLWIND','GUST','QUICK_ATTACK'}},
      [107]={66,'pursuer','second_wind',{'SEISMIC_TOSS','KARATE_CHOP','ROCK_TOMB'}},
      [108]={63,'skirmisher','interrogator',{'TELEPORT','SHADOW_BALL','SEISMIC_TOSS'}},
      [109]={129,'pursuer','water_skin',{'SPLASH','TACKLE','FLAIL'}},
      [110]={120,'skirmisher','water_skin',{'CAMOUFLAGE','WATER_GUN','SWIFT'}},
      [111]={84,'pursuer','glancing_flight',{'UPROAR','PECK','FURY_ATTACK'}},
      [112]={112,'terrain','firm_footing',{'EARTHQUAKE','ROCK_BLAST','HORN_ATTACK'}},
      [113]={75,'terrain','wall_shelter',{'MAGNITUDE','ROCK_THROW','TACKLE'}},
      [114]={44,'pursuer','take_root',{'PETAL_DANCE','ACID','SLEEP_POWDER'}},
      [115]={97,'pursuer','interrogator',{'PSYCHIC','CONFUSION','HYPNOSIS'}},
      [116]={30,'pursuer','versatility',{'SECRET_POWER','BITE','POISON_STING'}},
      [117]={178,'skirmisher','interrogator',{'FUTURE_SIGHT','PSYCHIC','NIGHT_SHADE'}},
      [118]={51,'terrain','firm_footing',{'FISSURE','SLASH','SAND_TOMB'}},
      [119]={117,'skirmisher','water_skin',{'TWISTER','WATER_GUN','SMOKESCREEN'}},
      [120]={69,'skirmisher','take_root',{'SWEET_SCENT','RAZOR_LEAF','GROWTH'}},
      [121]={137,'skirmisher','composure',{'CONVERSION','PSYBEAM','TACKLE'}},
      [122]={233,'skirmisher','composure',{'CONVERSION_2','PSYBEAM','RECOVER'}},
      [123]={92,'pursuer','interrogator',{'CURSE','LICK','NIGHT_SHADE'}},
      [124]={79,'pursuer','water_skin',{'CURSE','TACKLE','WATER_GUN'}},
      [125]={38,'skirmisher','hot_blood',{'GRUDGE','EMBER','CONFUSE_RAY'}},
      [126]={94,'skirmisher','interrogator',{'DESTINY_BOND','NIGHT_SHADE','SHADOW_BALL'}},
      [127]={200,'pursuer','interrogator',{'PAIN_SPLIT','PSYWAVE','SHADOW_BALL'}},
      [128]={97,'pursuer','interrogator',{'PSYCH_UP','CONFUSION','POUND'}},
      [129]={169,'pursuer','glancing_flight',{'SNATCH','BITE','WING_ATTACK'}},
      [130]={122,'skirmisher','interrogator',{'ROLE_PLAY','CONFUSION','PSYBEAM'}},
      [131]={12,'skirmisher','interrogator',{'SKILL_SWAP','CONFUSION','GUST'}},
      [132]={122,'skirmisher','interrogator',{'BATON_PASS','CALM_MIND','CONFUSION'}},
      [133]={29,'pursuer','shed_skin',{'HELPING_HAND','SCRATCH','POISON_STING'}},
      [134]={74,'pursuer','wall_shelter',{'EXPLOSION','TACKLE','ROCK_THROW'}},
      [135]={100,'skirmisher','quick_charge',{'SELFDESTRUCT','SPARK','SWIFT'}},
      [136]={35,'skirmisher','composure',{'FOLLOW_ME','POUND','THUNDERBOLT'}},
      [137]={41,'pursuer','glancing_flight',{'MEAN_LOOK','BITE','WING_ATTACK'}},
      [138]={109,'skirmisher','toxic_hunger',{'MEMENTO','SLUDGE','TACKLE'}},
      [139]={131,'terrain','water_skin',{'PERISH_SONG','WATER_GUN','ICE_BEAM'}},
      [140]={64,'terrain','composure',{'TRICK','PSYBEAM','RECOVER'}},
      [141]={19,'pursuer','versatility',{'TACKLE','QUICK_ATTACK','TAIL_WHIP'}},
      [142]={25,'skirmisher','quick_charge',{'THUNDERBOLT','THUNDER_WAVE','QUICK_ATTACK'}},
      [143]={74,'terrain','wall_shelter',{'ROCK_THROW','TACKLE','ROCK_TOMB'}},
      [144]={122,'skirmisher','interrogator',{'BARRIER','CONFUSION','PSYBEAM'}},
      [145]={51,'terrain','wall_shelter',{'EARTHQUAKE','FISSURE','DIG'}},
      [146]={109,'skirmisher','toxic_hunger',{'SLUDGE','SMOG','TACKLE'}},
      [147]={143,'pursuer','well_nourished',{'BODY_SLAM','REST','SNORE'}},
      [148]={67,'pursuer','braced',{'KARATE_CHOP','LOW_KICK','FOCUS_ENERGY'}},
      [149]={121,'skirmisher','water_skin',{'WATER_GUN','SWIFT','RECOVER'}},
      [150]={38,'skirmisher','hot_blood',{'EMBER','CONFUSE_RAY','FLAMETHROWER'}},
      [151]={45,'terrain','perennial',{'MEGA_DRAIN','SLEEP_POWDER','AROMATHERAPY'}},
      [152]={122,'skirmisher','interrogator',{'BARRIER','CONFUSION','PSYBEAM'}},
      [153]={131,'terrain','water_skin',{'WATER_GUN','ICE_BEAM','SING'}},
      [154]={80,'terrain','water_skin',{'WATER_GUN','CONFUSION','WITHDRAW'}},
      [155]={81,'skirmisher','plating',{'THUNDERSHOCK','SWIFT','TACKLE'}},
      [156]={147,'skirmisher','scale_ward',{'DRAGON_RAGE','TWISTER','SLAM'}},
      [157]={197,'pursuer','hunter',{'BITE','PURSUIT','SHADOW_BALL'}},
      [158]={123,'pursuer','sticky_contact',{'WING_ATTACK','QUICK_ATTACK','FURY_CUTTER'}},
      [159]={92,'pursuer','haunting_step',{'LICK','NIGHT_SHADE','SHADOW_BALL'}},
      [160]={124,'skirmisher','ice_armor',{'POWDER_SNOW','ICE_PUNCH','PSYCHIC'}},
      [161]={96,'skirmisher','mind_shield',{'CONFUSION','POUND','HYPNOSIS'}},
      [162]={27,'pursuer','compacted',{'DIG','SCRATCH','SAND_TOMB'}},
      [163]={95,'terrain','stone_guard',{'ROCK_THROW','TACKLE','ROCK_TOMB'}},
      [164]={43,'terrain','take_root',{'ABSORB','ACID','STUN_SPORE'}},
      [165]={88,'pursuer','venomous',{'SLUDGE','POUND','POISON_GAS'}},
      [166]={37,'skirmisher','cinder_step',{'EMBER','QUICK_ATTACK','CONFUSE_RAY'}},
      [167]={17,'skirmisher','fleet',{'GUST','WING_ATTACK','QUICK_ATTACK'}},
      [168]={19,'pursuer','versatility',{'TACKLE','QUICK_ATTACK','THUNDERBOLT'}},
      [169]={25,'skirmisher','electrostatic',{'THUNDERSHOCK','QUICK_ATTACK','THUNDER_WAVE'}},
      [170]={7,'skirmisher','drench',{'BUBBLE','WATER_PULSE','TACKLE'}},
      [171]={66,'pursuer','braced',{'KARATE_CHOP','LOW_KICK','BULK_UP'}},
      [172]={19,false,'versatility',{'TACKLE','QUICK_ATTACK','PURSUIT'}},
      [173]={7,false,'drench',{'WATER_GUN','BITE','PROTECT'}},
      [174]={17,false,'fleet',{'GUST','QUICK_ATTACK','SAND_ATTACK'}},
      [175]={65,false,'mind_shield',{'PSYBEAM','PSYCHIC','RECOVER'}},
      [176]={143,false,'composure',{'TACKLE','THUNDERBOLT','REST'}},
      [177]={19,false,'composure',{'TACKLE','THUNDERBOLT','REST'}},
      [178]={200,false,'haunting_step',{'PSYBEAM','SHADOW_BALL','CONFUSE_RAY'}},
      [179]={212,false,'plating',{'METAL_CLAW','QUICK_ATTACK','SWORDS_DANCE'}},
      [180]={208,false,'stone_guard',{'ROCK_THROW','IRON_TAIL','SANDSTORM'}},
      [181]={148,false,'gathering_power',{'DRAGON_RAGE','TWISTER','SLAM'}},
      [182]={169,false,'glancing_flight',{'BITE','WING_ATTACK','AIR_CUTTER'}},
      [183]={195,false,'firm_footing',{'WATER_GUN','MUD_SHOT','AMNESIA'}},
    })[index]
    if index>=132 and index<=140 then D.enemyReserves={{25,{'THUNDERBOLT','QUICK_ATTACK'}},{4,{'EMBER','SCRATCH'}}} end
    D.enemyGroup=({
      [141]={{16,{'GUST','TACKLE','SAND_ATTACK'},'skirmisher','glancing_flight'},{1,{'VINE_WHIP','LEECH_SEED','GROWTH'},'terrain','take_root'}},
      [142]={{4,{'EMBER','SCRATCH'},'skirmisher','hot_blood'},{7,{'WATER_GUN','TACKLE'},'skirmisher','water_skin'}},
      [143]={{1,{'VINE_WHIP','LEECH_SEED','GROWTH'},'terrain','take_root'},{131,{'WATER_GUN','ICE_BEAM'},'terrain','water_skin'}},
      [144]={{20,{'COUNTER','SHADOW_BALL','TACKLE'},'pursuer','versatility'},{68,{'REVENGE','VITAL_THROW','SUBMISSION'},'pursuer','compacted'}},
      [145]={{18,{'GUST','WING_ATTACK'},'skirmisher','glancing_flight'},{9,{'WATER_GUN','TACKLE'},'terrain','water_skin'}},
      [146]={{35,{'FOLLOW_ME','POUND','THUNDERBOLT'},'skirmisher','composure'},{41,{'MEAN_LOOK','BITE','WING_ATTACK'},'pursuer','glancing_flight'}},
    })[index]
    if index==152 then D.enemyGroup={{20,{'COUNTER','SHADOW_BALL','TACKLE'},'pursuer','versatility'},{68,{'REVENGE','VITAL_THROW','SUBMISSION'},'pursuer','compacted'}}end
    if index==153 then D.enemyReserves={{25,{'THUNDERBOLT','QUICK_ATTACK'}},{4,{'EMBER','SCRATCH'}}}end
    D.enemyItems=({
      [147]={{'POTION',2},{'SUPER_POTION',1},{'FULL_HEAL',1}},
      [148]={{'X_ATTACK',1},{'X_DEFEND',1},{'FULL_HEAL',1}},
      [149]={{'ETHER',2},{'MAX_ETHER',1},{'FULL_RESTORE',1}},
      [150]={{'X_SPECIAL',1},{'X_ACCURACY',1},{'X_SPEED',1},{'DIRE_HIT',1}},
      [151]={{'ANTIDOTE',1},{'FULL_HEAL',2},{'POKE_FLUTE',1},{'BLUE_FLUTE',1}},
      [152]={{'SUPER_POTION',2},{'FULL_HEAL',2},{'X_DEFEND',1},{'GUARD_SPEC',1}},
      [153]={{'REVIVE',1},{'MAX_REVIVE',1},{'HYPER_POTION',1}},
      [154]={{'GUARD_SPEC',1},{'X_DEFEND',1},{'YELLOW_FLUTE',1},{'RED_FLUTE',1},{'FULL_RESTORE',1}},
      [168]={{'POTION',1}},
    })[index]
    D.species[2]=spec[1];D.resetSlots(2);D.slots[2]={}
    D.aiStyle=spec[2];D.passives[2]=spec[3];D.ai=true;D.aiMode='tactical'
    for i,name in ipairs(spec[4])do
      local key=string.format('%03d:MOVE_%s',spec[1],name)
      assert(lib.moves[key],'Missing tactical dojo preset '..key);D.slots[2][i]=key
    end
  end
  D.resetSlots(1);D.resetSlots(2)
  function D.menu()
    pause()
    D.opened=true
    Stack.push('kanto_dojo',D,{isMenu=true,fullscreen=true})
  end
  function D.start()
    Stack.pop('kanto_dojo');D.opened=false
    start(D)
  end
  function D.input(key)
    if key=='up' then D.cursor=(D.cursor-2)%17+1
    elseif key=='down' then D.cursor=D.cursor%17+1
    elseif key=='return' or key=='start' then D.start()
    elseif key=='left' or key=='right' or key=='pageup' or key=='pagedown' then
      local delta=(key=='left' or key=='pageup') and -1 or 1
      local row=D.cursor
      if row<=2 then
        local step=(key=='pageup' or key=='pagedown') and 10 or 1
        D.species[row]=roster[(indices[D.species[row]]-1+delta*step)%#roster+1]
        D.resetSlots(row)
        if row==2 then D.aiPreset=1;D.aiStyle=nil;D.enemyReserves=nil;D.enemyGroup=nil;D.enemyItems=nil end
      elseif row==3 then D.level=math.max(1,math.min(100,D.level+delta))
      elseif row==4 then
        local index=not D.ai and 0 or D.aiMode=='tactical' and 2 or 1
        index=(index+delta)%3;D.ai=index~=0;D.aiMode=index==2 and 'tactical' or 'classic'
      elseif row<=12 then
        local side=row<=8 and 1 or 2
        local slot=(row-5)%4+1
        local pool=choices(side)
        if #pool>0 then
          local index=1
          for i,r in ipairs(pool) do if r.key==D.slots[side][slot] then index=i end end
          local selected=pool[(index-1+delta)%#pool+1].key
          for old=1,4 do if old~=slot and D.slots[side][old]==selected then D.slots[side][old]=D.slots[side][slot];break end end
          D.slots[side][slot]=selected
        end
      elseif row==13 or row==14 then
        local side=row-12
        local pool=passives.pool(Pokemon.speciesFromNational(D.species[side])) or {}
        local choice=0
        for i,ability in ipairs(pool) do if ability.id==D.passives[side] then choice=i end end
        choice=(choice+delta)%(#pool+1)
        D.passives[side]=pool[choice] and pool[choice].id
      elseif row==15 then D.applyPreset((D.aiPreset-1+delta)%#presets+1)
      elseif row==16 then
        local index=1;for i,name in ipairs(skills)do if name==D.aiSkill then index=i end end
        D.aiSkill=skills[(index-1+delta)%#skills+1]
      end
    end
  end
  function D.handleInput() end -- Raw keyboard/controller events are routed by the mod.
  function D.draw()
    g.push('all');g.setColor(.055,.09,.13,1);g.rectangle('fill',0,0,240,160)
    local function text(t,x,y,c) Font.draw(t,x,y,{small=true,colors=c or Font.COLOR.WHITE}) end
    text('KANTO TRAINING DOJO',8,1)
    text('All learned levels unlocked / native stats',8,13)
    local rows={}
    for side=1,2 do rows[side]=(side==1 and 'You: ' or 'Foe: ')..string.format('%03d ',D.species[side])..lib.bodies[tostring(D.species[side])].name end
    rows[3]='Level: '..D.level
    rows[4]='Opponent: '..(D.ai and (D.aiMode=='tactical' and 'Tactical AI' or 'Sparring AI') or 'Passive dummy')
    for side=1,2 do for slot=1,4 do
      local key=D.slots[side][slot]
      rows[4+(side-1)*4+slot]=(side==1 and 'You ' or 'Foe ')..({'LB','RB','LT','RT'})[slot]..': '..(key and lib.moves[key].name or 'No implemented move')
    end end
    for side=1,2 do
      local pool=passives.pool(Pokemon.speciesFromNational(D.species[side]))
      local label=pool and "Auto" or "Native"
      for _,ability in ipairs(pool or {}) do if ability.id==D.passives[side] then label=ability.name end end
      rows[12+side]=(side==1 and "Your ability: " or "Foe ability: ")..label
    end
    rows[15]='AI preset: '..presets[D.aiPreset]
    rows[16]='Tactical skill: '..D.aiSkill
    rows[17]='START / RESET TRAINING'
    local first=math.max(1,math.min(10,D.cursor-6))
    for i=first,math.min(17,first+7) do
      local y=29+(i-first)*13
      if i==D.cursor then g.setColor(.18,.38,.44,1);g.rectangle('fill',4,y,232,13) end
      text(rows[i],8,y-1)
    end
    text('Up/Down row   Left/Right edit',8,137)
    text('Enter/A start  LB/RB/Pg: jump 10',8,148)
    g.pop()
  end
  return D
end
