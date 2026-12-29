-- Battle actions use the same logical buttons as the simulator and the
-- Union Room wire format. Physical bindings belong to this installation.
local Map=require("src.core.GamepadMap")
local B={}
local function row(id,label,key,pad)
  return {id=id,label=label,key=key,pad=pad}
end
B.pages={
  {title="Battle",context="battle",
    row("leftshoulder","Move 1","1","leftshoulder"),
    row("rightshoulder","Move 2","2","rightshoulder"),
    row("triggerleft","Move 3","3","triggerleft"),
    row("triggerright","Move 4","4","triggerright"),
    row("a","Dodge","space","a"),
    row("rightstick","Target lock","q","rightstick"),
    row("b","Next target","e","b")},
  {title="Team",context="battle",
    row("dpleft","Prev. teammate","[","dpleft"),
    row("dpright","Next teammate","]","dpright"),
    row("y","Switch","tab","y"),
    row("dpup","Previous item","z","dpup"),
    row("dpdown","Next item","c","dpdown"),
    row("x","Use item","x","x"),
    row("start","Pause","p","start"),
    row("back","Run / concede","r","back")},
  {title="Aim",context="battle",
    row("key_w","Move up","w"),row("key_s","Move down","s"),
    row("key_a","Move left","a"),row("key_d","Move right","d"),
    row("key_i","Aim up","i"),row("key_k","Aim down","k"),
    row("key_j","Aim left","j"),row("key_l","Aim right","l")},
  {title="Field",context="field",
    row("practice","Practice","x","x"),
    row("moves","Known Moves","m","leftshoulder"),
    row("party","Party",nil,"rightshoulder"),
    row("fly","Fly / land",nil,"leftstick")},
  {title="Menus",context="menu",
    row("a","Talk / confirm","z","a"),row("b","Cancel","x","b"),
    row("start","Start menu","kpenter","start"),row("select","Select","tab","back"),
    row("l","Page left","q","leftshoulder"),row("r","Page right","e","rightshoulder")},
  {title="Walk",context="menu",
    row("up","Walk up","w","dpup"),row("down","Walk down","s","dpdown"),
    row("left","Walk left","a","dpleft"),row("right","Walk right","d","dpright")},
}
B.slots={"leftshoulder","rightshoulder","triggerleft","triggerright"}
local slot={}
for i,button in ipairs(B.slots) do slot[button]=i end
B.moveSlot=slot
local byContext={battle={},field={},menu={}}
for _,page in ipairs(B.pages) do
  for _,r in ipairs(page) do
    r.context=page.context
    byContext[page.context][r.id]=r
  end
end
local game
local function settings(r)
  return r.context=="menu" and "bindings" or "kantoControls"
end
local function value(r,device)
  local data=game.options[settings(r)]
  local binding=data and data[r.id]
  if type(binding)=="string" and device=="key" then return binding end
  if type(binding)=="table" and binding[device]~=nil then return binding[device] end
  return r[device]
end
local function set(r,device,button)
  local name=settings(r)
  local data=game.options[name] or {}
  game.options[name]=data
  local binding=data[r.id] or {}
  if type(binding)=="string" then binding={key=binding} end
  binding[device]=button or false
  data[r.id]=binding
end

local labels={leftshoulder="LB",rightshoulder="RB",triggerleft="LT",triggerright="RT",
  leftstick="L3",rightstick="R3",dpleft="D-Left",dpright="D-Right",dpup="D-Up",dpdown="D-Down",
  kpenter="Num Enter",["return"]="Enter",escape="Esc",back="Back",start="Start",
  space="Space",tab="Tab",backspace="Bksp",lshift="L Shift",rshift="R Shift",
  paddle1="P1",paddle2="P2",paddle3="P3",paddle4="P4"}
local compact={dpleft="DL",dpright="DR",dpup="DU",dpdown="DD",start="St",back="Bk",
  space="Sp",["return"]="En",kpenter="NE",lshift="LS",rshift="RS",tab="Tab",
  lctrl="LC",rctrl="RC",lalt="LA",ralt="RA",pageup="PU",pagedown="PD"}
function B.label(button,short)
  if not button then return "--" end
  local raw=button:match("^joy(%d+)$")
  if raw then return (short and "#" or "Btn ")..raw end
  local name=short and compact[button] or labels[button] or button:upper()
  return short and name:sub(1,3) or name
end
function B.physical(id,keyboard,context)
  return value(byContext[context or "battle"][id],keyboard and "key" or "pad")
end
function B.hint(id,keyboard,short,context)
  local button=B.physical(id,keyboard,context)
  if button=="[" then return "Left bracket" end
  if button=="]" then return "Right bracket" end
  return B.label(button,short)
end
function B.aimHint(keyboard)
  if not keyboard then return "Right stick" end
  return B.hint("key_i",true,true)..B.hint("key_j",true,true)
    ..B.hint("key_k",true,true)..B.hint("key_l",true,true)
end

local function find(context,device,button)
  if not button then return end
  for _,r in pairs(byContext[context]) do
    if value(r,device)==button then return r end
  end
end
local arrows={left=true,right=true,up=true,down=true}
function B.battle(button,pad)
  if not pad then
    if button=="escape" then return "start" end
    if arrows[button] then return "key_"..button end
  end
  local r=find("battle",pad and "pad" or "key",button)
  return r and r.id
end
-- Known Moves still needs normal menu navigation if a battle slot was
-- bound to a direction, confirm or cancel.
function B.shortcut(button,pad)
  local native=(pad and game.input.padBindings or game.input.keyBindings)[button]
  if native and native~="l" and native~="r" then return end
  return B.battle(button,pad)
end
function B.field(button,pad)
  local r=find("field",pad and "pad" or "key",button)
  if r then return r.id end
  if pad and button=="y" and not game.input.padBindings.y
    and value(byContext.field.moves,"pad")=="leftshoulder" then return "moves" end
end
-- A field shortcut can also be a battle input. Keep attacks and movement
-- available in practice and show Pause as the way home in that case.
function B.practiceExit(pad)
  local device=pad and "pad" or "key"
  local button=value(byContext.field.practice,device)
  local r=find("battle",device,button)
  if not button or r and (r.id:match("^key_") or slot[r.id]) then
    return value(byContext.battle.start,device)
  end
  return button
end
-- Ignore duplicate presses and keep a hold live until both devices release.
function B.track(sources,physical,pad,action,down)
  local source=(pad and "pad:" or "key:")..physical
  if down and sources[source] then return false end
  sources[source]=down and action or nil
  for key,held in pairs(sources) do
    if key~=source and held==action then return false end
  end
  return true
end
-- Ignore subsequent analog reports from a held trigger until it releases,
-- even if the captured button has just become the new confirm button.
function B.resetInput()
  local held=game.input.triggerHeld
  game.input:reset()
  game.input.triggerHeld=held
end
local function save()
  game.input:applyBindings(game.options.bindings)
  B.resetInput()
  game:writeOptions()
end
function B.reset()
  game.options.kantoControls,game.options.bindings=nil,nil
  save()
end
-- Return a proposed change so conflicts can be confirmed before either
-- binding moves. Battle, team and aiming all share one input context.
function B.propose(r,device,button)
  if device=="key" then
    if arrows[button] or button=="return" or button=="backspace" or button=="unknown"
        or button=="-" or button=="=" or button=="kp-" or button=="kp+"
        or button:match("^f%d+$") then return nil,"Reserved key" end
  end
  local old=value(r,device)
  local other=find(r.context,device,button)
  if other==r then return nil,"Unchanged" end
  if r.context=="field" then
    local native=(device=="pad" and game.input.padBindings or game.input.keyBindings)[button]
    if native and native~="l" and native~="r" and native~="b" then
      local entry=byContext.menu[native]
      return nil,"Used by "..(entry and entry.label or native)
    end
  end
  if r.context=="menu" and r.id~="l" and r.id~="r" and r.id~="b" then
    local action=find("field",device,button)
    if action then return nil,"Used by "..action.label end
  end
  local function apply()
    if other then set(other,device,old) end
    set(r,device,button)
    save()
  end
  return apply,other and other.label,old
end

-- Recognized pads also emit raw joystick events. Ignore the physical
-- duplicates of standard buttons, including buttons mapped to trigger axes.
local standard={"a","b","x","y","back","guide","start","leftstick","rightstick",
  "leftshoulder","rightshoulder","dpup","dpdown","dpleft","dpright",
  "triggerleft","triggerright","leftx","lefty","rightx","righty"}
local function extra(joy,index)
  if Map.isAccelerometer(joy) then return false end
  if not Map.ignoreRawForJoystick(joy) then return true end
  if not joy.getGamepadMapping then return false end
  for _,name in ipairs(standard) do
    local kind,n=joy:getGamepadMapping(name)
    if kind=="button" and n==index then return false end
  end
  return true
end
function B.install(mod,menu)
  -- Some Steam Input layouts present only a standard Xbox pad. Give
  -- the four grips distinct optional key signals in the gamepad column.
  local grips={f6="l4",f7="r4",f8="l5",f9="r5"}
  mod.hooks:wrap("input.key",function(nextHook,g,event)
    local grip=grips[event.key]
    if not grip then return nextHook(g,event) end
    return g["gamepad"..event.phase](g,nil,grip)
  end,3500)
  mod.events:on("game.ready",function(event)
    game=event.game
    for _,phase in ipairs({"pressed","released"}) do
      local native=game["joystick"..phase]
      game["joystick"..phase]=function(self,joy,index)
        local button="joy"..index
        if (menu.listening() or find("battle","pad",button) or find("field","pad",button)
            or find("menu","pad",button)) and extra(joy,index) then
          return self["gamepad"..phase](self,joy,button)
        end
        return native(self,joy,index)
      end
    end
  end)
end
return B
