return function(kernel)
  local S,B=kernel.sim,kernel.behaviors
  local Scope={}
  -- Eligible payloads can resolve on a different battler without assuming
  -- the recipient also started a channel, paid HP, or selected a party slot.
  local support={
    RECOVER=true,SOFTBOILED=true,SYNTHESIS=true,MOONLIGHT=true,
    HARDEN=true,DEFENSE_CURL=true,AGILITY=true,GROWTH=true,FOCUS_ENERGY=true,
    SWORDS_DANCE=true,MEDITATE=true,CALM_MIND=true,COSMIC_POWER=true,
    DRAGON_DANCE=true,MINIMIZE=true,REFLECT=true,SAFEGUARD=true,
  }
  function Scope.attach(s)
    local w=s.world
    w.snatchable=function(r)
      return B.config(r).kind=='self' and support[(r.borrowedFrom or r.id):match('MOVE_(.+)$')]
    end
    w.snatchRecipient=function(caster,r)
      if not w.snatchable(r) then return end
      local nearest,distance=nil,64^2
      for _,foe in ipairs(w.actors) do
        if foe.statuses.snatch and foe.hp>0 and not foe.withdrawn and S.hostile(caster,foe) then
          local dx,dy=foe.x-caster.x,foe.y-caster.y
          local d=dx*dx+dy*dy
          if d<=distance and (not nearest or d<distance) and not S.wallTime(w,caster.x,caster.y,dx,dy,0) then
            nearest,distance=foe,d
          end
        end
      end
      if nearest then
        nearest.statuses.snatch=nil
        S.effect(w,48,nearest.x+nearest.hurtX,nearest.y+nearest.hurtY,nearest.facing,nearest)
        S.event(w,'self',nearest,'Snatched '..r.name..'!')
      end
      return nearest
    end

    local hit=w.afterHit
    w.afterHit=function(a,b,r,c,amount,...)
      hit(a,b,r,c,amount,...)
      if amount<=0 or b.hp>0 or not b.statuses.destiny_bond or not S.hostile(a,b) then return end
      b.statuses.destiny_bond=nil
      -- A projectile can outlive its caster or its field slot.
      if a.hp<=0 or a.withdrawn or w.actors[a.id]~=a then return end
      local lost=a.hp
      a.hp=0
      if a.onHealthChange then a.onHealthChange(a,-lost,c) end
      S.effect(w,121,a.x+a.hurtX,a.y+a.hurtY,a.facing,a)
      S.event(w,'hit',b,'Destiny Bond',a.x,a.y)
      -- finishRound runs after this hit. Use the simultaneous-faint path
      -- shared with Explosion when both leads actually stayed down.
      if w.actors[1].hp<=0 and w.actors[2].hp<=0 then
        w.tFlow.lastTransaction={cast=c,playerFainted=true,foeFainted=true}
      end
    end
  end
  return Scope
end
