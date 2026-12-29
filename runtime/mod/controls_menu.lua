-- One press selects the action. The next input chooses both the new
-- binding and its device, with a separate confirmation for a swap.
local Stack=require("src.ui.game3.stack")
local Audio=require("src.core.game3.audio")
local mod,B,UI=...
local M={isMenu=true,keyboard=false}
local id="kanto_controls"
local function opened()
  local top=Stack.top()
  return top and top.mod==M
end
local function page() return B.pages[M.tab] end
local function current() return page()[M.index] end
local function clear()
  M.capture,M.pending,M.message,M.cancelAt=nil,nil,nil,nil
end
function M.show()
  clear()
  M.tab,M.index=1,1
  Stack.push(id,M,{fullscreen=true})
end
function M.listening() return M.capture and opened() end
local function changeTab(i)
  clear()
  M.tab,M.index=(i-1)%#B.pages+1,1
end
local function back()
  if M.capture or M.pending then clear()
  else Stack.pop(id) end
end
local function confirm()
  if M.pending then
    M.pending()
    clear()
    M.message="Saved"
  elseif M.index>#page() then
    M.pending,M.message=B.reset,"Reset all controls?"
  else
    M.capture,M.message=love.timer.getTime()+8,nil
    B.resetInput()
  end
end
local function capture(device,button)
  if button=="escape" then clear();return end
  local apply,other,old=B.propose(current(),device,button)
  M.capture=nil
  B.resetInput()
  if not apply then M.message=other
  elseif other then
    M.pending=apply
    M.message=(old and "Swap with " or "Take from ")..other.."?"
  else
    apply()
    M.message="Saved"
  end
  Audio.playSe(5)
end
for _,device in ipairs({"key","gamepad"}) do
  mod.hooks:wrap("input."..device,function(nextHook,game,event)
    if event.phase=="pressed" then M.keyboard=event.key~=nil end
    if not opened() then return nextHook(game,event) end
    local button,phase=event.key or event.button,event.phase
    if M.capture then
      if phase=="axis" then button,phase=game.input:triggerAxis(event.axis,event.value) end
      -- A short B press is bindable. Holding it is always a way out.
      if not event.key and button=="b" then
        if phase=="pressed" then M.cancelAt=love.timer.getTime()+.5
        elseif M.cancelAt then
          if love.timer.getTime()<M.cancelAt then capture("pad",button) else clear() end
          M.cancelAt=nil
        end
      elseif phase=="pressed" and button then capture(event.key and "key" or "pad",button) end
      return true
    end
    if button=="escape" and phase=="pressed" then back();return true end
    return nextHook(game,event)
  end,3000)
end
function M.update()
  if M.capture and love.timer.getTime()>=(M.cancelAt or M.capture) then clear();M.message="Cancelled" end
end
function M.handleInput(input)
  if M.capture then return end
  if input:wasPressed("b") or input:wasPressed("start") then back()
  elseif input:wasPressed("a") then confirm()
  elseif M.pending then return
  elseif input:wasPressed("left") then changeTab(M.tab-1)
  elseif input:wasPressed("right") then changeTab(M.tab+1)
  elseif input:wasPressed("up") or input:wasPressed("down") then
    M.index=(M.index-1+(input:wasPressed("up") and -1 or 1))%(#page()+1)+1
    M.message=nil
  else return end
  Audio.playSe(5)
end
function M.click(x,y)
  if x<0 or x>=240 or y<0 or y>=160 then return end
  if M.capture or (y<16 and x>=190) then back()
  elseif M.pending then
    if y>=142 and x<120 then confirm() else back() end
  elseif y>=16 and y<33 then changeTab(math.floor(x/40)+1)
  elseif y>=46 and y<142 then
    local i=math.floor((y-46)/12)+1
    if i<=#page() then M.index=i;confirm() end
  elseif y>=142 then
    if x>=160 then M.index=#page()+1 end
    confirm()
  end
  Audio.playSe(5)
end
local fill,text,center=UI.fill,UI.text,UI.center
local icons=B.icons
local function binding(r,keys,x,y)
  local button=B.physical(r.id,keys,r.context)
  if not button and not keys and r.id:match("^key_") then
    local left=r.id:match("[wasd]$")
    icons.line({icons.get(left and "leftaxis" or "rightaxis")," Stick"},x,y,66,UI.blue)
  elseif button then
    local icon=icons.get(button,keys)
    if icon.w>62 then icon=icons.get(button,keys,true) end
    icons.draw(icon,x,y+2,66)
  else center("--",x,y,66,UI.blue) end
end
function M.draw()
  local ok=M.keyboard and icons.get("return",true) or icons.action("a",false,true,"menu")
  local cancel=M.keyboard and icons.get("escape",true) or icons.action("b",false,true,"menu")
  fill(0,0,240,160,244,250,249)
  fill(0,0,240,16,8,104,163)
  text("CONTROLS",6,1,UI.white,true)
  local nav
  if M.keyboard then nav={icons.get("left",true)," ",icons.get("right",true)}
  elseif B.physical("left",false,"menu")=="dpleft" and B.physical("right",false,"menu")=="dpright" then
    nav={icons.get("dphorizontal")}
  else nav={icons.action("left",false,true,"menu")," ",icons.action("right",false,true,"menu")} end
  nav[#nav+1]=" Page   "
  nav[#nav+1]=cancel
  nav[#nav+1]=" Back"
  icons.line(nav,235-icons.width(nav),1,nil,UI.white)
  fill(0,16,240,17,43,151,164)
  for i,p in ipairs(B.pages) do
    local x=(i-1)*40
    if M.tab==i then fill(x,17,40,16,255,234,145) end
    center(p.title,x,17,40,i~=M.tab and UI.white or nil)
  end
  fill(0,33,240,13,207,230,238)
  text("Action",10,32,UI.blue)
  center("Keyboard",106,32,66,UI.blue)
  center("Gamepad",172,32,66,UI.blue)
  for i,r in ipairs(page()) do
    local y=46+(i-1)*12
    if i==M.index then
      fill(0,y,240,12,255,239,165)
      fill(0,y,4,12,247,117,65)
    elseif i%2==0 then fill(0,y,240,12,228,242,245) end
    text(r.label,10,y-2)
    if i==M.index and M.capture then
      center("Press a key or button",106,y-2,132,UI.red)
    else
      binding(r,true,106,y-2)
      binding(r,false,172,y-2)
    end
  end
  if M.tab==4 then
    center("Steam Input grip keys",0,99,240,UI.blue)
    for i,grip in ipairs({"l4","r4","l5","r5"}) do
      icons.line({icons.get(grip),"  ",icons.get("f"..(5+i),true)},(i-1)*60,114,60)
    end
  elseif M.tab==5 then
    icons.line({icons.get("return",true)," Confirm    ",icons.get("escape",true)," Back"},0,122,240,UI.blue)
  elseif M.tab==6 then
    center("Arrow keys and left stick also work.",0,109,240,UI.blue)
  end
  fill(0,142,240,18,8,104,163)
  if M.pending then
    fill(10,91,220,44,30,86,118)
    fill(12,93,216,40,255,249,220)
    center(M.message,12,104,216,UI.blue)
    icons.line({ok," Yes"},0,143,120,UI.white)
    icons.line({cancel," Cancel"},120,143,120,UI.white)
  elseif M.capture then
    center("Hold B, Esc or click to cancel   "..math.max(0,math.ceil(M.capture-love.timer.getTime())).."s",0,143,240,UI.white)
  else
    local reset=M.index>#page()
    if reset then fill(160,143,79,16,255,234,145) end
    if M.message then text(M.message,6,143,UI.white)
    else icons.line({ok,reset and " Confirm" or " Change"},6,143,nil,UI.white) end
    center("Reset all",160,143,80,not reset and UI.white or nil)
  end
end
B.install(mod,M)
return M
