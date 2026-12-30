-- Four signed axes, four held buttons and one-shot actions. Both players
-- consume the quantized values, including on the machine that sampled them.
local bindings,hold=...
local buttons=bindings.moveSlot
local function axis(v)
  return math.floor(math.min(1,math.max(-1,v))*127+127.5)
end
local C={}
function C.new(game,match)
  local held,edges,axes,sources={},{},{},{}
  match.holdToUse=hold.enabled(game)
  -- Only submit a normal kit command after local confirmation. The peer
  -- sees the same one-shot input regardless of this player's preferences.
  local function selection()
    local side=(match.display or match.state).sides[match.seat]
    return side.kit and side.kit[side.index],side.slot
  end
  local function checkItem(released)
    local item,slot=selection()
    if hold.poll(match,item,slot,released) then edges.x=true end
  end
  local function input(event,pad)
    local k,phase=event.key or event.button,event.phase
    if phase=="axis" then
      axes[event.axis]=event.value
      if not game.input.triggerAxis then return end
      k,phase=game.input:triggerAxis(event.axis,event.value)
      if not k or not phase then return end
    end
    local physical=k
    k=bindings.battle(physical,pad)
    local pressed=phase=="pressed"
    if not k or not bindings.track(sources,physical,pad,k,pressed) then return end
    if pressed and hold.interrupts[k] then match.itemHold=nil end
    if k=="x" and match.holdToUse then
      if pressed then
        if match.tick>=360 then
          local item,slot=selection()
          hold.begin(match,game,item,slot,pad)
        end
      elseif match.itemHold then checkItem(true) end
    elseif pressed and not held[k] then edges[k]=true end
    held[k]=pressed
  end
  local function down(k)return held["key_"..k] and 1 or 0 end
  local function sample()
    if match.itemHold then checkItem() end
    -- High two bits carry one kit action. Use takes priority over cycling.
    -- The mutually exclusive reserve directions together mean Next target.
    local cycle=match.walk and edges.b and 24 or edges.dpleft and 8 or edges.dpright and 16 or 0
    local item=edges.x and 3 or edges.dpup and 1 or edges.dpdown and 2 or 0
    local flags=item*64+(edges.a and 1 or 0)+(edges.rightstick and 2 or 0)+(edges.y and 4 or 0)
      +cycle+(held.back and 32 or 0)
    local moves=0
    for button,i in pairs(buttons) do
      if held[button] then moves=moves+2^(i-1) end
      if edges[button] then moves=moves+2^(i+3) end
    end
    local pause=match.walk and edges.start
    edges={}
    -- Axes quantize to 0..254. Reserve 255 for a one-shot co-op Start
    -- press, so pause and selector inputs share the rollback timeline.
    return ("%02x%02x%02x%02x%02x%02x"):format(
      pause and 255 or axis((axes.leftx or 0)+down("d")-down("a")+down("right")-down("left")),
      axis((axes.lefty or 0)+down("s")-down("w")+down("down")-down("up")),
      axis((axes.rightx or 0)+down("l")-down("j")),axis((axes.righty or 0)+down("k")-down("i")),
      moves,flags)
  end
  return input,sample
end
function C.decode(text)
  local function byte(n)return tonumber(text:sub(2*n-1,2*n),16)end
  local function stick(n)
    local x,y=(byte(n)-127)/127,(byte(n+1)-127)/127
    if x*x+y*y<.18^2 then return 0,0 end
    return x,y
  end
  local pause=byte(1)==255
  local mx,my=stick(1)
  if pause then mx,my=0,0 end
  local ax,ay=stick(3)
  local moves,f=byte(5),byte(6)
  local function bit(v,n)return math.floor(v/2^n)%2==1 end
  local c={pause=pause,mx=mx,my=my,ax=ax,ay=ay,dodge=bit(f,0),lock=bit(f,1),swap=bit(f,2),
    cycle=(bit(f,4) and 1 or 0)-(bit(f,3) and 1 or 0),nextTarget=bit(f,3) and bit(f,4),
    forfeit=bit(f,5),item=math.floor(f/64),held={}}
  for name,i in pairs(buttons) do
    c.held[name]=bit(moves,i-1)
    if bit(moves,i+3) then c.slot=math.min(c.slot or 4,i) end
  end
  return c
end
return C
