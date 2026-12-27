local Pokemon = require("src.core.game3.pokemon")
local Damage = require("src.core.game3.battle.damage")
local Types = require("src.core.game3.battle.types").ID
local P = {}
local definitions = {}
P.definitions = definitions
local function passive(id, name, description, details)
  definitions[id] = {id=id, name=name, description=description, details=details}
  return id
end
local pools = {
  [Types.STEEL] = {
    passive("plating", "Plating", "Take 12% less Physical damage.",
      "Take 12% less direct damage from Physical moves, even at range. For a volley, the reduction is spread across all its hits."),
    passive("tempered", "Tempered", "Two hits of one type build a ward.",
      "Take hits from two separate moves of the same type within 5 s. The next hit of that type deals 40% less damage and breaks the ward. You can have one ward at a time."),
    passive("mirrored_surface", "Mirrored Surface", "May reflect a whole volley.",
      "The first shot that would hit you has a 25% chance to send the whole volley back, including later shots. Each shot can turn only once. Beams pass through. A reflection starts a 5 s cooldown."),
  },
  [Types.DRAGON] = {
    passive("scale_ward", "Scale Ward", "Adapt to a super-effective hit.",
      "After a super-effective hit, take 30% less damage from that type for 5 s. A new super-effective hit can change the protected type."),
    passive("gathering_power", "Gathering Power", "Land different moves to build power.",
      "Each different damaging move you land adds 5% damage, up to 15%. A new move refreshes all stacks for 5 s. Repeats keep the bonus but let the timer run down."),
    passive("majestic", "Majestic", "Resist slows and recover from stuns.",
      "Slows are 25% weaker. Stuns and hit stun end 25% sooner. Sleep and freeze still last as long as usual."),
  },
  [Types.DARK] = {
    passive("opportunist", "Opportunist", "Punish a foe's attack recovery.",
      "Hit as a foe finishes attacking to deal 25% more direct damage. The opening ends when the foe recovers, even if its move is still cooling down."),
    passive("hunter", "Hunter", "Move faster toward your target.",
      "Move 20% faster when heading toward your locked target. The bonus works even if that foe stands still or moves toward you."),
    passive("siphon", "Siphon", "Steal up to 5 stamina on hit.",
      "Land a damaging hit to steal up to 5 of the foe's remaining stamina and restore that much of your own. Once you steal stamina, wait 5 s to steal again."),
  },
  [Types.BUG] = {
    passive("shed_skin", "Shed Skin", "Harmful effects wear off faster.",
      "Timed harmful conditions last 30% less time. For example, a 4 s burn wears off after 2.8 s."),
    passive("swarm", "Swarm", "Low HP cuts attack costs in half.",
      "Below one third of max HP, damaging moves cost half as much stamina. This includes each pulse of a held attack. Dodges still cost the usual amount."),
    passive("sticky_contact", "Sticky Contact", "Melee hits slow a foe for 3 s.",
      "Your first damaging melee hit slows the foe's movement by 30% for 3 s. The effect can trigger once every 5 s."),
  },
  [Types.GHOST] = {
    passive("haunting_step", "Haunting Step", "Dodge through a foe, then hit it.",
      "Dodge through a foe to mark it for 4 s. Your next move to hit it restores 1 stamina per 1% of its max HP lost. All hits of that move count. Mark again after 6 s."),
    passive("lingering_fear", "Lingering Fear", "Near misses slow stamina recovery.",
      "When a foe misses you with a melee move within 16 px, its stamina recovers 40% slower for 4 s. You must be in reach during the swing. Cooldown is 5 s."),
    passive("last_wisp", "Last Wisp", "Heal once when a foe faints.",
      "Once per battle, if a foe faints while you are on the field, heal for 25% of that foe's max HP. A foe with 120 max HP restores 30 HP."),
  },
  [Types.ICE] = {
    passive("frostbite", "Frostbite", "Your hits slow foes for 4 s.",
      "Your first damaging hit slows the target's movement by 25% for 4 s. You can apply this slow once every 6 s."),
    passive("ice_armor", "Ice Armor", "Grow armor to halve one hit.",
      "Go 5 s without taking a direct hit to grow ice armor. It halves the next direct hit and shatters. Each direct hit restarts the timer."),
    passive("cold_trail", "Cold Trail", "Ice moves let you leave a trail.",
      "For 2 s after starting an Ice move, walk or dodge to leave ice behind you. Each patch slows enemies on it by 25% for its first 3 s. The ice stays until broken or melted."),
  },
  [Types.PSYCHIC] = {
    passive("interrogator", "Interrogator", "Hit confused foes harder.",
      "Deal 10% more direct damage to confused foes. Try landing Psybeam first, then follow up while the question marks are still visible."),
    passive("mind_shield", "Mind Shield", "Spend stamina to build a shield.",
      "Spend 35 stamina on moves to block direct damage worth 7% of max HP for up to 5 s. After the shield breaks or expires, start counting from zero again."),
    passive("insight", "Insight", "Lock on to improve evasion.",
      "Stay locked on to the same foe for 1 s to gain 10% evasion against its attacks. Changing targets or losing the lock ends the bonus."),
  },
  [Types.GROUND] = {
    passive("compacted", "Compacted", "Stand still for startup armor.",
      "Hold still as you wind up a move. Ordinary hits still hurt but cannot interrupt the windup. Armor breakers such as Astonish can still stop you."),
    passive("firm_footing", "Firm Footing", "Resist pushes and rough ground.",
      "Pushes and pulls move you 40% less. Terrain slows you only half as much. A patch that normally slows you by 30% slows you by 15% instead."),
    passive("sand_wake", "Sand Wake", "Dodge to leave blinding dust.",
      "Dodging leaves dust in a 12 px radius where you started. The cloud lasts 3 s. Foes entering it lose 20% accuracy for 4 s. Cooldown is 6 s."),
  },
  [Types.ROCK] = {
    passive("stone_guard", "Stone Guard", "Halve one hit every 10 s.",
      "Start battle protected. The next direct hit you take deals half damage and uses the guard. It returns 10 s later and stays ready until hit."),
    passive("heavy_impact", "Heavy Impact", "Physical moves push foes farther.",
      "Physical moves push foes 30% farther. A Physical move with no knockback gains a 4 px shove once per use."),
    passive("wall_shelter", "Wall Shelter", "Walls boost Defense and stamina.",
      "Stay within 12 px of a wall or breakable cover to gain 20% Defense and recover stamina 20% faster. Moving away ends both bonuses."),
  },
  [Types.GRASS] = {
    passive("take_root", "Take Root", "Stand still for 1 s to start healing.",
      "Stand still for 1 s to recover 10% of max HP over 5 s. Each extra second spent still refreshes the timer. Healing continues when you move."),
    passive("perennial", "Perennial", "Revive once per battle.",
      "The first time you would faint in battle, revive at 5% of max HP, with at least 1 HP. You are invulnerable for the next 2 s."),
    passive("clinging_growth", "Clinging Growth", "May root and slow melee attackers.",
      "A damaging melee hit has a 25% chance to root the attacker for 0.8 s, then slow it by 20% for 3 s. One chance per move. A successful root starts a 6 s cooldown."),
  },
  [Types.POISON] = {
    passive("venomous", "Venomous", "Damaging moves may poison a foe.",
      "Each move has a 20% chance to poison the first foe it damages for 5 s. Poison and Steel types are immune. A success starts a 5 s cooldown."),
    passive("toxic_hunger", "Toxic Hunger", "Hit a poisoned foe to heal 5% HP.",
      "Deal direct damage to a poisoned or badly poisoned foe to heal 5% of your max HP. You can heal this way once every 6 s."),
    passive("sludge_skin", "Sludge Skin", "Hits leave sludge at your feet.",
      "Taking direct damage leaves sludge in a 20 px radius. Foes in it move 30% slower for 4 s. The sludge stays until washed away or covered in ice. Cooldown is 8 s."),
  },
  [Types.FIRE] = {
    passive("smolder", "Smolder", "Damaging moves may burn a foe.",
      "Each move has a 20% chance to burn the first foe it damages for 4 s. Fire types are immune. A successful burn starts a 5 s cooldown."),
    passive("hot_blood", "Hot Blood", "Low HP boosts speed and windup.",
      "While below half HP, move 20% faster and wind up moves 20% faster. Healing back to half HP removes the bonus."),
    passive("cinder_step", "Cinder Step", "Dodge to leave a trail of fire.",
      "A dodge leaves fire every 4 px for 5 s. It can ignite grass and burn each foe once per trail for 4 s. You can leave a new trail after 4 s."),
  },
  [Types.FLYING] = {
    passive("fleet", "Fleet", "Move 12% faster in combat.",
      "Walk 12% faster in combat, even when moving away from a foe. Your dodge still covers the usual distance."),
    passive("tailwind", "Tailwind", "Evade a hit for a burst of speed.",
      "Dodge an incoming attack to move 50% faster for 5 s. Dodging empty space gives no bonus. Cooldown is 6 s from a successful evade."),
    passive("glancing_flight", "Glancing Flight", "Moving softens projectile hits.",
      "Keep moving to take 20% less damage from projectiles. Being pushed along by an attack does not count as moving on your own."),
  },
  [Types.NORMAL] = {
    passive("composure", "Composure", "Stand still to raise both defenses.",
      "Stand still for 0.75 s to raise Defense and Special Defense by 20% for 5 s. You can move after it starts. Cooldown is 10 s from activation."),
    passive("versatility", "Versatility", "Switch move types to save stamina.",
      "Use a different type than your last move to halve the stamina cost, including pulses and charging. The first move sets the type. Each discount starts a 2 s cooldown."),
    passive("well_nourished", "Well Nourished", "Medicine restores twice as much.",
      "Battle medicine you use from the Bag restores twice the usual HP or stamina, up to your maximum. An Ether restores 50 stamina. X items keep their usual duration."),
  },
  [Types.ELECTRIC] = {
    passive("capacitor", "Capacitor", "May stun melee attackers.",
      "Taking melee damage has a 35% chance to stun the attacker for 0.6 s. One chance per move. Ground types are immune. A successful shock starts a 4 s cooldown."),
    passive("electrostatic", "Electrostatic", "Ignore accuracy loss and evasion.",
      "Your attacks ignore accuracy penalties and the target's evasion. You still need to aim and get within reach. Dodges, cover and type immunities still work."),
    passive("quick_charge", "Quick Charge", "Wait 1.5 s for a faster windup.",
      "Go 1.5 s without starting a move. Your next move winds up 50% faster, including time spent building a stored charge. You can walk while you wait."),
  },
  [Types.WATER] = {
    passive("water_skin", "Water Skin", "Wet ground restores HP.",
      "While hurt, stand in water or on wet ground to heal 1.5% of max HP each second, up to 20 times per battle. Fractions carry over between heals. Ice blocks healing."),
    passive("flowing_footwork", "Flowing Footwork", "Dodges travel 8 px farther.",
      "Dodge an extra 8 px, or half a tile. The dodge takes the same time and gives the usual window of invulnerability."),
    passive("drench", "Drench", "Water move effects last longer.",
      "Timed effects from your Water moves last 30% longer. This includes both boosts and penalties. A 2 s slow lasts 2.6 s."),
  },
  [Types.FIGHTING] = {
    passive("second_wind", "Second Wind", "Melee hits refund a third of the cost.",
      "Land a damaging melee move to recover one third of the stamina you paid. A move that hits several times gives one refund."),
    passive("combination", "Combination", "Chain hits to build up damage.",
      "Land consecutive damaging moves to add 10% damage each time. The second deals 10% extra, the third 20%. A complete miss resets the chain. Status moves are safe. Each volley counts once."),
    passive("braced", "Braced", "Take less damage during windup.",
      "Take 30% less direct damage while winding up a Physical move. The protection ends when the attack comes out."),
  },
}
for element,ids in pairs(pools) do
  for _,id in ipairs(ids) do definitions[id].element=element end
end
-- Build from permanent species data. A dual-type individual becomes eligible
-- when both complete pools ship, so all six choices are available on day one.
local choices = {}
function P.pool(species)
  if not species then return end
  if choices[species] then return choices[species] end
  if not Pokemon.isInternalSpecies(species) then return end
  local types = Pokemon.types(species)
  -- The native types accessor also returns Normal/Normal for a missing row.
  if not (Pokemon._types and Pokemon._types[species]) then return end
  local first, second = pools[types[1]], pools[types[2]]
  if not first or not second then return end
  local list = {}
  for _, id in ipairs(first) do list[#list+1] = definitions[id] end
  if first ~= second then
    for _, id in ipairs(second) do list[#list+1] = definitions[id] end
  end
  choices[species] = list
  return list
end

function P.resolve(mon)
  local species = Pokemon.speciesOf(mon)
  local options = P.pool(species)
  if not options then
    if species and mon.kantoPassiveSpecies ~= species then
      mon.kantoPassiveId, mon.kantoPassiveSpecies = nil, nil
    end
    return
  end
  if mon.kantoPassiveSpecies == species then
    for _, ability in ipairs(options) do
      if ability.id == mon.kantoPassiveId then return ability end
    end
  end
  -- No gameplay RNG is consumed when opening Summary, reloading or migrating.
  -- Mix the whole PID and both halves of the OT identity, then take a bucket
  -- from the high bits. Species gives each evolved form an independent draw.
  local trainer = tonumber(mon.otId) or 0
  local secret = trainer >= 65536 and math.floor(trainer / 65536) or tonumber(mon.otSecretId) or 0
  local hash = 317
  for _, value in ipairs({species, trainer % 65536, secret % 65536, mon.personality or 0}) do
    hash = (hash * 48271 + (tonumber(value) or 0)) % 2147483647
  end
  hash = (hash * 48271) % 2147483647
  hash = (hash * 48271) % 2147483647
  local ability = options[1 + math.floor(hash * #options / 2147483647)]
  mon.kantoPassiveId, mon.kantoPassiveSpecies = ability.id, species
  return ability
end

function P.attach(s, kernel, fireFlying, grassPoison, groundRock, icePsychic, bugGhost, dragonDark, steel, damaging)
  local w, B = s.world, kernel.behaviors
  local chains, healing = {}, {}
  w.combinationCount=function(a)
    local chain=a.battler and chains[a.battler.mon]
    return chain and chain.count or 0
  end
  local function has(actor, id)
    return actor and actor.battler and actor.battler.customPassive == id
  end
  local uses, shockReady = {}, {}
  -- The portrait reads the same cooldowns as combat. Drawing a cue never
  -- rolls a chance, spends a charge, or advances a timer.
  local flashes = {}
  if s.track then s.track(chains,healing,uses,shockReady,flashes) end
  w.passiveChecks = {}
  w.passiveUsed = function(a)
    local flash=flashes[a.battler.mon] or {}
    flash.id,flash.untilTime=a.battler.customPassive,w.time+.8
    flashes[a.battler.mon]=flash
  end
  w.passiveCooldown = function(id, timers, field)
    w.passiveChecks[id] = function(a)
      local value = timers[a.battler.mon]
      if field and value then value = value[field] end
      if w.time >= (value or 0) then return "ready" end
    end
  end
  w.passiveCue = function(a)
    if not a.battler or a.hp<=0 or a.withdrawn then return end
    local id = a.battler.customPassive
    local flash = flashes[a.battler.mon]
    if flash and flash.id==id and flash.untilTime>w.time then return "triggered" end
    local check = w.passiveChecks[id]
    if check then return check(a) end
  end
  w.passiveCooldown("capacitor",shockReady)
  w.passiveChecks.quick_charge = function(a) return a.quickChargeReady and "ready" end
  w.passiveChecks.hot_blood = function(a) return a.hp<a.maxHP*.5 and "active" end
  w.passiveChecks.flowing_footwork = function(a) return a.dodge and "active" end
  w.passiveChecks.majestic = function(a)
    return (a.hurt>0 or a.statuses.stun or a.statuses.slow) and "active"
  end
  w.onPassiveStatusApplied = function(a,status,owner,extended,harmful)
    if extended and has(owner,"drench") then w.passiveUsed(owner) end
    if harmful and has(a,"shed_skin") then w.passiveUsed(a) end
  end
  w.passiveChecks.braced = function(a)
    local startup = a.attack and not a.attack.released and a.attack or a.chargingHydro
    local move = startup and w.library.moves[startup.key]
    return move and move.category=="physical" and "active"
  end
  local function moveType(actor, recipe)
    if (recipe.borrowedFrom or recipe.id):match(":MOVE_HIDDEN_POWER$") then
      local _, element = Damage.hiddenPower(actor.battler.mon)
      return element
    end
    return Types[recipe.move_type]
  end
  local function memory(actor)
    local mon = actor.battler.mon
    if not uses[mon] then uses[mon] = {quiet=0, still=0, discountReady=0, composureReady=0} end
    return uses[mon]
  end
  w.composureReady=function(a)
    local state=a.battler and uses[a.battler.mon]
    return has(a,'composure') and w.time>=(state and state.composureReady or 0)
  end
  w.passiveCostScale = function(actor, key)
    if key == "dodge" or not has(actor, "versatility") then return 1 end
    local state = memory(actor)
    return state.lastType and state.lastType ~= moveType(actor, w.library.moves[key]) and w.time >= state.discountReady and .5 or 1
  end
  w.passiveChecks.versatility = function(a)
    for _,key in pairs(a.moves) do
      if w.library.moves[key] and w.passiveCostScale(a,key)<1 then return "ready" end
    end
  end
  local function accepted(actor, use, recipe)
    if has(actor, "versatility") then
      local state = memory(actor)
      use.costScale = w.passiveCostScale(actor, use.key)
      if use.costScale < 1 then state.discountReady = w.time + 2; w.passiveUsed(actor) end
      state.lastType = moveType(actor, recipe)
    elseif has(actor, "hot_blood") and actor.hp < actor.maxHP*.5 then
      use.startupRate = 1.2
    elseif has(actor, "quick_charge") then
      local state = memory(actor)
      if state.quiet >= 1.5 - 1e-8 then use.startupRate = 1.5; w.passiveUsed(actor) end
      state.quiet, actor.quickChargeReady = 0, nil
    end
  end
  -- Stored charging starts before a regular attack object exists. Its eventual
  -- discharge is part of that same input, including an early tap release.
  w.onStoredChargeStart = accepted
  local start = w.onAttackStarted
  w.onAttackStarted = function(actor, cast, recipe)
    if start then start(actor, cast, recipe) end
    if not actor.hydroFiring then accepted(actor, cast, recipe) end
    if has(actor,"combination") and damaging(w,recipe,cast) then
      -- An empty node represents a missed cast. Keep its predecessor on the
      -- cast so a projectile can still land after another move has started.
      local mon = actor.battler.mon
      cast.combinationMon, cast.combinationPrevious = mon, chains[mon]
      cast.combinationNode = {}
      chains[mon] = cast.combinationNode
    end
  end
  w.ignoresAccuracy = function(actor) return has(actor, "electrostatic") end
  w.itemEffectScale = function(actor) return has(actor, "well_nourished") and 2 or 1 end
  w.dodgeBonus = function(actor) return has(actor, "flowing_footwork") and 8 or 0 end
  w.statusDurationScale = function(owner, recipe)
    return recipe.move_type == "WATER" and has(owner, "drench") and 1.3 or 1
  end
  local reduce = w.reduceDirectHit
  w.reduceDirectHit = function(owner, target, recipe, cast, amount)
    if has(target, "braced") and w.passiveChecks.braced(target) then
      amount = math.max(1, math.floor(amount * .7))
      w.passiveUsed(target)
    end
    return reduce and reduce(owner, target, recipe, cast, amount) or amount
  end
  local afterHit = w.afterHit
  w.afterHit = function(owner, target, recipe, cast, damage, shot)
    if afterHit then afterHit(owner, target, recipe, cast, damage, shot) end
    if damage <= 0 or owner.hp <= 0 or owner.withdrawn then return end
    if has(target, "capacitor") and not shot and B.config(recipe).kind == "melee" then
      local mon = target.battler.mon
      cast.capacitorChecked = cast.capacitorChecked or {}
      if not cast.capacitorChecked[mon] then
        cast.capacitorChecked[mon] = true
        local stun = owner.statuses.stun
        if w.time >= (shockReady[mon] or 0) and B.roll(w, .35)
          and owner.battler and owner.battler.type1 ~= Types.GROUND and owner.battler.type2 ~= Types.GROUND
          and B.status(owner, {status="stun",status_duration=math.max(.6,stun and stun.remaining or 0)}, w, target) then
          shockReady[mon] = w.time + 4
          w.passiveUsed(target)
        end
      end
    end
    if has(owner, "second_wind") and not cast.secondWind and kernel.sim.hostile(owner,target)
      and B.config(recipe).kind == "melee" and (not shot or B.config(recipe).revision == "toss" or cast.vitalThrowDistance) then
      owner.stamina = math.min(owner.maxStamina, owner.stamina + (cast.staminaPaid or 0) / 3)
      cast.secondWind = true
      w.passiveUsed(owner)
    elseif cast.combinationNode and owner.battler and cast.combinationMon == owner.battler.mon
      and not cast.combinationNode.count and kernel.sim.hostile(owner,target) then
      cast.combinationNode.count = 1 + (cast.combinationPrevious and cast.combinationPrevious.count or 0)
      w.passiveUsed(owner)
    end
  end
  w.waterSkinRemaining = function(a)
    local state=a.battler and healing[a.battler.mon]
    return has(a,"water_skin") and math.max(0,20-(state and state.pulses or 0)) or 0
  end
  w.passiveChecks.water_skin = function(a)
    local state = healing[a.battler.mon]
    if (state and state.pulses >= 20) or a.hp>=a.maxHP or a.toss or B.phaseAmount(a)>0 then return end
    local cell,i=s.surfaces:at(a.x,a.y)
    if i and not (cell and cell.ice) and ((cell and cell.wet) or s.surfaces:baseAt(i)=="water") then return "active" end
  end
  local afterStep = w.afterStep
  w.afterStep = function(dt)
    if afterStep then afterStep(dt) end
    if w.winner then return end
    for _, actor in ipairs(w.actors) do
      if actor.hp > 0 and not actor.withdrawn and (has(actor,"quick_charge") or has(actor,"composure")) then
        local state = memory(actor)
        if has(actor,"quick_charge") then
          state.quiet = math.min(1.5, state.quiet + dt)
          actor.quickChargeReady = state.quiet >= 1.5 - 1e-8
        else
          local continuous = state.lastStep and math.abs(w.time - dt - state.lastStep) < 1e-6
          if continuous and (actor.x ~= state.x or actor.y ~= state.y) then state.still = 0
          elseif not continuous then state.still = dt
          else state.still = state.still + dt end
          state.lastStep, state.x, state.y = w.time, actor.x, actor.y
          if state.still >= .75 - 1e-8 and w.time >= state.composureReady then
            state.composureReady, state.buffUntil = w.time + 10, w.time + 5
            actor.statuses.composure = {remaining=5,elapsed=0,ticks=0}
          elseif continuous and not actor.statuses.composure then
            state.buffUntil = nil
          elseif not continuous then
            local remaining = (state.buffUntil or 0) - w.time
            actor.statuses.composure = remaining > 0 and {remaining=remaining,elapsed=5-remaining,ticks=0} or nil
          end
        end
      end
      if has(actor, "water_skin") and actor.hp > 0 and not actor.withdrawn then
        local mon = actor.battler.mon
        local state = healing[mon]
        if w.passiveChecks.water_skin(actor) then
          if not state then
            state = {elapsed=0, fraction=0, pulses=0}
            healing[mon] = state
          end
          state.elapsed = state.elapsed + dt
          while state.elapsed >= 1-1e-8 and state.pulses < 20 and actor.hp < actor.maxHP do
            state.elapsed, state.pulses = state.elapsed-1, state.pulses+1
            local amount = state.fraction + actor.maxHP*.015
            local whole = math.floor(amount+1e-8)
            state.fraction = amount-whole
            if whole>0 then B.heal(actor,whole) end
          end
        elseif state and actor.hp >= actor.maxHP then
          state.elapsed, state.fraction = 0, 0
        end
      end
    end
  end
  fireFlying(s,kernel,has)
  grassPoison(s,kernel,has)
  groundRock(s,kernel,has)
  icePsychic(s,kernel,has,moveType)
  bugGhost(s,kernel,has,damaging)
  local function combinationPercent(owner,cast)
    if not cast.combinationNode or not owner.battler or cast.combinationMon ~= owner.battler.mon then return 0 end
    -- All contacts of one cast keep its first landed contact's multiplier.
    if cast.combinationNode.count then return (cast.combinationNode.count-1)*10 end
    return (cast.combinationPrevious and cast.combinationPrevious.count or 0)*10
  end
  dragonDark(s,kernel,has,moveType,combinationPercent)
  steel(s,kernel,has,moveType)
end
return P
