-- Host-only script effects. The clerk still owns the live VM and return
-- warp, so commit these explicit milestones in the co-op reward journal.
local Flags=require("src.core.game3.scripting.flags")
local Space=require("src.core.game3.scripting.space")
local F=require("src.core.game3.constants.firered.flags").byName
local V=require("src.core.game3.constants.firered.vars").byName
local I=require("src.core.game3.constants.firered.items").byName
local Bag=require("src.core.game3.bag")
local Fame=require("src.core.game3.fame_checker")
local S={}
local function flag(key) return Flags.getFlag(Space.store,nil,assert(F["FLAG_"..key])) end
local function set(key,value) Flags.setFlag(Space.store,nil,assert(F["FLAG_"..key]),value~=false) end
local function var(key,value)
  local id=assert(V["VAR_"..key])
  if value then Flags.setVar(Space.store,nil,id,value) end
  return Flags.getVar(Space.store,nil,id)
end
local function gift(session,item,key,name,say)
  if key and flag(key) then return true end
  if not Bag.add(session.bag,assert(I["ITEM_"..item]),1) then
    say("Bag full. Make room and try again.")
    return false
  end
  if key then set(key) end
  say("You received "..name.."!")
  return true
end

S.scenes={
  {"OAK's aide","Your mom sent these for you.","Try on the Running Shoes!","Take the shoes"},
  {"SUPER NERD MIGUEL","We can each take one fossil.","Which one will you keep?","Dome Fossil","Helix Fossil"},
  {"BILL","I'm stuck inside this Pokemon!","Run the separator on my PC.","Help Bill"},
  {"BILL","Thanks for getting me out!","Take my ticket to the S.S. Anne.","Take the ticket"},
}
local bits={"SYS_POKEDEX_GET","SYS_B_DASH","GOT_FOSSIL_FROM_MT_MOON","HELPED_BILL_IN_SEA_COTTAGE",
  "GOT_SS_TICKET","HIDE_MISC_KANTO_ROCKETS","GOT_HELIX_FOSSIL"}
function S.state()
  local mask=0
  for i,key in ipairs(bits) do if flag(key) then mask=mask+2^(i-1) end end
  local starter=var("STARTER_MON")
  return ("%02x%02x"):format(mask,starter>=0 and starter<=2 and starter or 0)
end
function S.read(w,wire)
  local mask=tonumber(wire:sub(1,2),16)
  local function bit(i) return math.floor(mask/2^i)%2==1 end
  w.northOpen,w.shoes,w.fossil,w.helped,w.ticket,w.rocketsGone=bit(0),bit(1),bit(2),bit(3),bit(4),bit(5)
  w.helix=bit(6)
  w.rival=334-tonumber(wire:sub(3,4),16)
end
function S.notice(w,event)
  if event==1 and w.shoes then return w.name.." got the Running Shoes!" end
  if event==2 and w.fossil then return w.name.." chose the "..(w.helix and "Helix" or "Dome").." Fossil!" end
  if event==3 and w.helped then return "Bill is back to normal!" end
  if event==4 and w.ticket then return w.name.." got the S.S. Ticket!" end
  return "Host needs more Bag space."
end
function S.cleared(id)
  if id==414 then return Flags.hasBadge(Space.store,1) or flag("DEFEATED_BROCK") end
  if id==415 then return Flags.hasBadge(Space.store,2) or flag("DEFEATED_MISTY") end
  if id==170 then return flag("GOT_FOSSIL_FROM_MT_MOON") or var("MAP_SCENE_MT_MOON_B2F")>=1 end
  if id==332 then return var("MAP_SCENE_CERULEAN_CITY_RIVAL")>=1 or flag("GOT_SS_TICKET") end
  if id==356 then return var("MAP_SCENE_ROUTE24")>=1 or flag("GOT_SS_TICKET") end
  if id==355 then return flag("GOT_TM28_FROM_ROCKET") end
end
function S.available(w,event)
  if event==1 then return w.index==9 and w.trainers[414].beaten and not w.shoes end
  if event==2 then return w.index==15 and w.trainers[170].beaten and not w.fossil end
  if event==3 then return w.index==20 and not w.helped end
  if event==4 then return w.index==20 and w.helped and not w.ticket end
  return false
end
function S.apply(game,event,choice,say)
  local session=game.session
  if event==1 then
    set("SYS_B_DASH");set("HIDE_PEWTER_CITY_RUNNING_SHOES_GUY")
    var("MAP_SCENE_PEWTER_CITY",2)
    say("You received the Running Shoes!")
  elseif event==2 and not flag("GOT_FOSSIL_FROM_MT_MOON") then
    local dome=choice==1
    if gift(session,dome and "DOME_FOSSIL" or "HELIX_FOSSIL",dome and "GOT_DOME_FOSSIL" or "GOT_HELIX_FOSSIL",
        dome and "the Dome Fossil" or "the Helix Fossil",say) then
      set("GOT_FOSSIL_FROM_MT_MOON");set("HIDE_HELIX_FOSSIL");set("HIDE_DOME_FOSSIL")
    end
  elseif event==3 then
    set("HELPED_BILL_IN_SEA_COTTAGE");set("HIDE_BILL_CLEFAIRY");set("HIDE_BILL_HUMAN_SEA_COTTAGE",false)
    say("The separator worked! Talk to Bill for your ticket.")
  elseif event==4 and flag("HELPED_BILL_IN_SEA_COTTAGE") then
    if gift(session,"SS_TICKET","GOT_SS_TICKET","the S.S. Ticket",say) then
      set("GOT_SS_TICKET_DUP");set("HIDE_NUGGET_BRIDGE_ROCKET");set("SYS_NOT_SOMEONES_PC")
    end
  end
  Space.persistSession(nil,game)
end
function S.victory(game,id,say)
  local session=game.session
  if id==170 then
    set("WORLD_MAP_MT_MOON_1F");var("MAP_SCENE_MT_MOON_B2F",1)
  elseif id>=332 and id<=334 then
    set("WORLD_MAP_CERULEAN_CITY");set("HIDE_CERULEAN_RIVAL")
    var("MAP_SCENE_CERULEAN_CITY_RIVAL",1)
    if var("MAP_SCENE_ROUTE22")<2 then var("MAP_SCENE_ROUTE22",2) end
    Fame.setFlavorText(13,0,session)
    gift(session,"FAME_CHECKER","GOT_FAME_CHECKER","the Fame Checker",say)
  elseif id==356 then
    var("MAP_SCENE_ROUTE24",1)
    gift(session,"NUGGET",nil,"a Nugget",say)
  elseif id==355 then
    var("MAP_SCENE_CERULEAN_CITY_ROCKET",1)
    if gift(session,"TM28","GOT_TM28_FROM_ROCKET","TM28 Dig",say) then set("HIDE_CERULEAN_ROCKET") end
  elseif id==415 then
    set("WORLD_MAP_CERULEAN_CITY");set("DEFEATED_MISTY");Flags.setBadge(Space.store,2,true)
    Flags.setTrainerDefeated(Space.store,nil,150,true)
    Flags.setTrainerDefeated(Space.store,nil,234,true)
    Fame.setFlavorText(3,1,session)
    if not gift(session,"TM03","GOT_TM03_FROM_MISTY","TM03 Water Pulse",say) then
      say("Talk to Misty in solo play for TM03.")
    end
  end
end
return S
