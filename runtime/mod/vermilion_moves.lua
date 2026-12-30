local Prize = require("src.core.game3.battle.prize")

return function(K)
  local Sim, B = K.sim, K.behaviors
  local V = {}

  function V.enter(w,a)
    a.rollEndedAt = nil
    a.furyChain = nil
    a.statuses.item_suppressed = nil
  end

  -- Pay collected coins only after the native battle accepts a victory.
  function V.settle(s,result)
    local amount = s.world.coinBank or 0
    s.world.coinBank = 0
    if result=='win' and not s.dojo and not s.practice and amount>0 then
      return Prize.apply(s.game.session,amount*(s.amuletCoin and 2 or 1))
    end
    return 0
  end

  local function collect(w,coin)
    local a = w.actors[coin.owner.id]
    if not a or a.hp<=0 or a.withdrawn or (a.x-coin.x)^2+(a.y-coin.y)^2>100 then return false end
    if w.coinsCollected and w.coinsCollected[a.id] then
      w.coinsCollected[a.id]=w.coinsCollected[a.id]+coin.value
    elseif a.id==1 then w.coinBank = w.coinBank + coin.value end
    Sim.event(w,'pickup',a,'Coin +'..coin.value)
    return true
  end

  local function dropCoin(w,a,b)
    local side = w.coinsCollected and a.id or a.team or a.id
    if (w.coinDrops[side] or 0)>=3 then return end
    w.coinDrops[side] = (w.coinDrops[side] or 0)+1
    local coin = {x=b.x,y=b.y,age=0,owner=a,value=2*a.battler.mon.level}
    if not collect(w,coin) then table.insert(w.coins,coin) end
  end

  function V.attach(s)
    local w = s.world
    w.coins,w.coinDrops,w.coinBank = {},{},0
    local start = w.onAttackStarted
    w.onAttackStarted = function(a,c,r)
      if start then start(a,c,r) end
      local rev = B.config(r).revision
      if rev=='fury_cutter' then
        local chain = a.furyChain
        c.mistyNativePower = chain and w.time<=chain.untilTime and math.min(80,2*chain.power) or 10
      end
      -- A new chain is earned on contact, so misses and interruptions reset it.
      a.furyChain = nil
      if rev=='fake_out' then
        c.afterRoll = a.rollEndedAt and w.time-a.rollEndedAt<=.25+1e-8
      elseif rev=='flash' then
        w.oContactMoves.retell(w,a,c,r,.10)
      elseif rev=='swords_dance' then
        w.oContactMoves.retell(w,a,c,r,.5)
      end
    end
    local release = w.onAttackReleased
    w.onAttackReleased = function(a,c,r)
      if release then release(a,c,r) end
      local t = B.config(r)
      if t.revision=='flash' then
        w.flashUntil=w.time+.20
        local cam=s.lastCamera
        for _,foe in ipairs(w.actors) do
          local x,y=s.ground.ox+foe.x+foe.hurtX,s.ground.oy+foe.y+foe.hurtY
          local radius=foe.hurtRadius
          if Sim.canHarm(w,a,foe) and foe.hp>0 and not foe.withdrawn and cam
            and x+radius>=cam.x and x-radius<cam.x+cam.width and y+radius>=cam.y and y-radius<cam.y+cam.height then
            -- The burst reaches across cover and through dodge invulnerability.
            local duration=math.max(t.status_duration,foe.statuses.stun and foe.statuses.stun.remaining or 0)
            local applied=B.status(foe,{status='stun',status_duration=duration,unblockable_status=true},w,a)
            if w.afterStatus then w.afterStatus(a,foe,r,c,applied) end
          end
        end
      elseif t.revision=='meditate' or t.revision=='swords_dance' then
        w.mistyStats.set(c.supportRecipient or a,t.revision,t.status_duration,{stages={attack=t.status_stages},label='ATK +'..t.status_stages})
      elseif t.revision=='faint_attack' then
        table.insert(w.trails,{shiny=a.shiny,x=a.x,y=a.y,species=a.species,clip=r.body_clip,facing=c.facing,
          poseAge=c.age,age=0,mistyScale=a.mistyScale})
        Sim.sweepBody(w,a,-12*c.dy,12*c.dx,true)
        local b = Sim.lockedTarget(w,a)
        if b and not a.manualAim then
          c.dx,c.dy = Sim.normalize(b.x+b.hurtX-a.x-a.emitterX,b.y+b.hurtY-a.y-a.emitterY)
          c.facing = Sim.facing(c.dx,c.dy,c.facing)
          a.facing = c.facing
        end
      end
    end
    local hit = w.afterHit
    w.afterHit = function(a,b,r,c,amount,shot)
      if hit then hit(a,b,r,c,amount,shot) end
      if amount<=0 then return end
      local rev = B.config(r).revision
      if rev=='pay_day' then
        dropCoin(w,a,b)
      elseif rev=='fake_out' and c.afterRoll and not Sim.startupArmored(w,b) then
        b.hurt = math.max(b.hurt,.5)
      elseif rev=='fury_cutter' then
        a.furyChain = {untilTime=w.time+4,power=c.mistyNativePower}
      elseif rev=='knock_off' and (b.battler.item or 0)>0 then
        B.status(b,{status='item_suppressed',status_duration=7},w,a)
      end
    end
    local step = w.stepRevisions
    w.stepRevisions = function(dt)
      if step then step(dt) end
      for i=#w.coins,1,-1 do
        local coin=w.coins[i]
        coin.age=coin.age+dt
        if coin.age>=3 or collect(w,coin) then table.remove(w.coins,i) end
      end
    end
  end

  function V.drawCoin(x,y,age)
    local g = love.graphics
    local half = 1+math.floor(1.99*math.abs(math.cos(age*12)))
    g.setColor(.48,.26,.04,1);g.rectangle('fill',x-half,y-3,half*2+1,6)
    g.setColor(1,.78,.17,1);g.rectangle('fill',x-half,y-2,half*2,4)
    g.setColor(1,1,.67,1);g.rectangle('fill',x-half,y-2,1,2)
  end
  return V
end
