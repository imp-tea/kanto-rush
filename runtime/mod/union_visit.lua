-- Personal services use the visitor's own inventory, party and PC. Never
-- execute an NPC script, import a script address, or mutate the plaza VM.
local Space=require("src.core.game3.scripting.space")
local Flags=require("src.core.game3.scripting.flags")
local Vars=require("src.core.game3.constants.firered.vars").byName
local Text=require("src.core.game3.scripting.text_ir")
local Party=require("src.core.game3.party")
local Marts=require("src.core.game3.marts")
local Counter=require("src.core.game3.scripting.collision_std")
local Items=require("src.core.game3.items_data")
local ItemUse=require("src.core.game3.item_use")
local Screens=require("src.ui.game3.screens")
local Shop=require("src.ui.game3.shop_menu")
local PC=require("src.ui.game3.pc_menu")
local Summary=require("src.ui.game3.summary_menu")
local Stack=require("src.ui.game3.stack")
local Message=require("src.ui.game3.message")
local Choice=require("src.ui.game3.choice")
local Heal=require("src.core.game3.pokecenter_heal")
local V={}

-- Give each safe interaction a small, map-local index on both computers.
-- Branches are evaluated on the host. Unknown or stateful paths stay shared.
local passive={lock=true,faceplayer=true,release=true,waitse=true,playmoncry=true,
  waitmoncry=true,waitmessage=true,closemessage=true,textcolor=true}
function V.catalog(def)
  local bundle=Space.ensureBundle(nil)
  local list,entries={},{}
  local function add(service)
    if #list>=255 then return end
    list[#list+1]=service
    local index=#list
    return function() return index end
  end
  local function read(key,depth)
    if depth>6 then return end
    local rows=bundle.scripts[key]
    if not rows then return end
    local checks,lines={},{}
    local text,trainer,condition
    for _,row in ipairs(rows) do
      local op=row.op
      if op=="loadword" then text=row.value
      elseif op=="callstd" and (row.std==2 or row.std==4 or row.std==6) and bundle.text[text] then
        lines[#lines+1]=text
      elseif op=="trainerbattle" then trainer=row[1]
      elseif op=="checkflag" then
        condition=function() return Flags.getFlag(Space.store,nil,row.flag) and 1 or 0 end
      elseif op=="compare_var_to_value" and row.var<0x8000 then
        condition=function()
          local v=Flags.getVar(Space.store,nil,row.var)
          return v<row.value and 0 or v==row.value and 1 or 2
        end
      elseif op=="goto_if" and condition and (row.cond==0 or row.cond==1) and #lines==0 then
        checks[#checks+1]={value=condition,wanted=row.cond,branch=read(row.target,depth+1)}
        condition=nil
      elseif op=="end" or op=="return" then
        local ordinary=#lines>0 and add({lines=lines})
        return function()
          if trainer and not Flags.isTrainerDefeated(Space.store,trainer) then return end
          for _,test in ipairs(checks) do
            if test.value()==test.wanted then return test.branch and test.branch() end
          end
          return ordinary and ordinary()
        end
      elseif not passive[op] then return end
    end
  end
  local function identify(key)
    local rows=bundle.scripts[key] or {}
    for _,row in ipairs(rows) do
      -- The standard Center nurse routine in the pinned field engine.
      if row.op=="call" and row.target=="g3:081a6578" then return add({nurse=true}) end
      if row.op=="pokemart" then
        local shop=add({mart=row.items or row.ptr})
        if key~="g3:0816a268" then return shop end
        -- The same Viridian clerk also hands over Oak's Parcel.
        return function() if Flags.getVar(Space.store,nil,Vars.VAR_MAP_SCENE_VIRIDIAN_CITY_MART)>=2 then return shop() end end
      end
      if row.op=="end" or row.op=="goto" then break end
    end
    return read(key,0)
  end
  for _,obj in ipairs(def.objects or {}) do
    local key=obj.scriptKey
    if key and entries[key]==nil then entries[key]=identify(key) or false end
  end
  function list.index(key)
    local resolve=entries[key]
    return resolve and resolve() or 0
  end
  return list
end

-- Shared pages are acknowledged before the host can skip to the next one.
-- Personal activities finish first, including private conversations.
function V.shared(w)
  local key=Space.vm and Space.vm._scriptKey
  if key and (w.area.services.index(key)>0 or key==Space.scriptKey("EventScript_PC")) then return "" end
  if not key and Stack.busy() then return "" end
  local text=Message.isOpen() and Message.currentPage() or ""
  if Choice.active then
    local rows={}
    for i,label in ipairs(Choice.options or {}) do
      rows[i]=(Choice.cursor==i and "> " or "")..tostring(label)
    end
    text=text.."  "..table.concat(rows," / ")
  end
  return text:gsub("é","e"):gsub("É","E"):gsub("’","'"):gsub("[\r\n]"," "):gsub("[^ -~]",""):sub(1,192)
end

-- A press that finishes printing can also reach the choice HUD in that
-- same game update. Hold the answer until the visitor has the new page.
function V.guardChoices(w)
  local confirm,cancel=Choice.confirm,Choice.cancel
  local function guard(action)
    return function(...)
      if Choice.active and w.area and not w.pending then
        local current=V.shared(w)
        if current~="" and (current~=w.shared or w.storyPage~=w.ack) then return end
      end
      return action(...)
    end
  end
  Choice.confirm,Choice.cancel=guard(confirm),guard(cancel)
  return function() Choice.confirm,Choice.cancel=confirm,cancel end
end

function V.guest(game,w,delta,notice)
  local input=game.input
  function w.personal()
    return w.service or w.pages or w.menu or w.savePersonal
  end
  local function close()
    if w.pages or w.showingStory then Message.reset() end
    if w.heal and Choice.active then Choice.reset() end
    w.pages,w.page,w.heal,w.showingStory=nil,nil,nil,nil
    input:reset()
  end
  function w.interrupt()
    if w.personal() then return end
    close()
    w.notice,w.jump=nil,nil
  end
  local function show(pages,heal)
    w.pages,w.page,w.heal=pages,1,heal
    w.notice=nil
    Message.show(pages[1],{session=game.session})
  end
  -- The visitor's native text window is private until the page has been
  -- dismissed. Acknowledge the host's page only once it actually opens.
  function w.updateText()
    if w.pages then
      if w.heal=="machine" then
        Heal.step()
        if not Heal.isActive() then
          Party.healAll(game.session.party)
          w.savePersonal=true
          show({"Your Pokémon are fighting fit!"})
        end
      elseif w.heal=="prompt" and Message.isWaiting() then
        w.heal="choice"
        Choice.yesNo(function(yes)
          if not yes then return close() end
          Message.reset()
          w.heal="machine"
          Heal.start()
        end)
      else Message.tick() end
    elseif not w.personal() and w.showingStory~=w.dialogue then
      close()
      if w.dialogue then
        w.showingStory=w.dialogue
        Message.show(w.dialogue,{session=game.session,speed=0})
      end
    end
  end
  function w.drawHeal(width,height)
    if w.heal~="machine" then return end
    love.graphics.push("all")
    love.graphics.translate(math.floor(width/2)-120,math.floor(height/2)-80)
    Heal.draw()
    love.graphics.pop()
  end
  -- The visitor is still on a link map, which normally disables Use.
  -- Restore personal actions without running field scripts on the plaza.
  local bagActions={}
  function bagActions.actionsForPocket(pocket,row)
    if not row then return {"CANCEL"} end
    local id=Items.toNumericId(row.id)
    if pocket=="KEY_ITEMS" then
      local kind=ItemUse.fieldUseKind(row.id,game.session)
      if id==Items.ITEM_TM_CASE or id==Items.ITEM_BERRY_POUCH or kind=="coin_case" or kind=="powder_jar" then
        return {"USE","CANCEL"}
      end
      return {"CANCEL"}
    end
    if ItemUse.needsPartyTarget(row.id) then return {"USE","GIVE","TOSS","CANCEL"} end
    return {"GIVE","TOSS","CANCEL"}
  end
  -- Keep the outer menu open across submenus. A pending battle waits
  -- until the party, item and equipped move changes have all been saved.
  local function begin(menu,restore)
    local previous=menu.fieldViewOptions
    menu.fieldViewOptions=w.fieldViewOptions
    w.service=menu
    input:reset()
    return {session=game.session,onClose=function()
      if restore then restore() end
      menu.fieldViewOptions=previous
      w.service,w.savePersonal=nil,true
      close()
    end}
  end
  local function open(menu,items)
    local options=begin(menu)
    options.items=items
    menu.show(options)
  end
  function w.openBag()
    local menu=Screens.get("bag",game.session)
    local skin=Screens.skin
    local options=begin(menu,function() Screens.skin=skin end)
    function Screens.skin(id,session)
      if id=="bag" and session==game.session and w.service==menu then return bagActions end
      return skin(id,session)
    end
    menu.show(game.session.bag,options)
  end
  function w.openParty(moves)
    local session=game.session
    if moves then
      local options=begin(Summary)
      options.fieldParty,options.page=true,Summary.PAGE_MOVES
      Summary.openMenu(session.party,1,options)
    else
      local menu=Screens.get("party",session)
      menu.show(session.party,session.move_overlay,begin(menu))
    end
  end
  function w.useService()
    local a,area=w.me,w.area
    local d=delta[a.face]
    local x,y=a.tx+d[1],a.ty+d[2]
    if not area.inside(x,y) then return false end
    if area.behaviorAt(x,y)==0x83 then open(PC);return true end
    if Counter.isCounter(area.layout:collAt(x,y)) then x,y=x+d[1],y+d[2] end
    local npc=area.trainerAt(x,y)
    local service=npc and area.services[npc.service]
    if not service then return false end
    if service.nurse then
      show({"Would you like me to heal your Pokémon?"},"prompt")
    elseif service.mart then
      local items=Marts.itemsFor(service.mart)
      if not items or #items==0 then notice("The shop is closed.") else open(Shop,items) end
    else
      local pages={}
      for _,key in ipairs(service.lines) do
        local box=Text.toTextBox(Space.bundle.text[key],{maxWidth=208})
        for _,page in ipairs(Text.splitPages(box)) do pages[#pages+1]=page end
      end
      if #pages>0 then show(pages) end
    end
    return true
  end
  function w.readPage()
    local a,b=input:wasPressed("a"),input:wasPressed("b")
    if w.heal=="machine" then return end
    if w.heal=="choice" then
      if input:wasPressed("up") then Choice.move(-1,0)
      elseif input:wasPressed("down") then Choice.move(1,0)
      elseif a then Choice.confirm()
      elseif b then Choice.cancel() end
    elseif b then close()
    elseif a then
      if not Message.isWaiting() then Message.skipReveal()
      elseif w.heal then return
      elseif w.page<#w.pages then
        w.page=w.page+1
        Message.show(w.pages[w.page],{session=game.session})
      else close() end
    end
  end
end
return V
