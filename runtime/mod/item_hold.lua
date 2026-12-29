-- Use real seconds so the selector, pause and combat speed never change
-- how long the physical input must stay down. The timer is local UI state.
local H={duration=.5}
H.interrupts={dpup=true,dpdown=true,dpleft=true,dpright=true,y=true,start=true,back=true}
function H.enabled(game)
  return game.session.options.kantoHoldItem==true
end

function H.begin(owner,game,item,slot,pad)
  if not item then return end
  owner.itemHold={item=item,slot=slot,pad=pad,started=love.timer.getTime(),
    input=game.input,sources=game.input.sources}
end

function H.progress(hold)
  return math.min(1,math.max(0,(love.timer.getTime()-hold.started)/H.duration))
end

-- Consume a completed hold exactly once. Input:reset replaces sources on
-- focus loss, so time spent away from the game cannot confirm an item.
function H.poll(owner,item,slot,released)
  local hold=owner.itemHold
  if not hold then return false end
  local valid=hold.item==item and hold.slot==slot and hold.input.sources==hold.sources
  local ready=valid and H.progress(hold)>=1
  if not valid or ready or released then owner.itemHold=nil end
  return ready
end
return H
