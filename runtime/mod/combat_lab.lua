local Stack=require("src.ui.game3.stack")
local Font=require("src.ui.game3.frlg_font")
local Map=require("src.core.game3.map")
local Schema=require("src.core.game3.save_schema_firered")
local g=love.graphics
local editorId="kanto_combat_lab"
local skills={"passive","wild","trainer","gym"}
local skillName={passive="Passive",wild="Wild",trainer="Trainer",gym="Boss"}
local function clamp(v,lo,hi) return math.max(lo,math.min(hi,v)) end
local function text(value,x,y) Font.draw(value,x,y,{small=true,colors=Font.COLOR.WHITE}) end
local function panel(x,y,w,h)
  g.setColor(.07,.13,.15,.96);g.rectangle("fill",x,y,w,h)
  g.setColor(.40,.56,.51,1);g.rectangle("line",x+.5,y+.5,w-1,h-1)
end
local function selected(x,y,w,h)
  g.setColor(.15,.39,.34,1);g.rectangle("fill",x,y,w,h)
end

return function(game,makeRoster,maps,kernel,library,ground,view,assets,startBattle,stopBattle)
  local L={}
  local sim,sizeScale=kernel.sim,kernel.combat_shapes.sizeScale
  local config,roster
  local page,at,side,slot,choices,choiceTitle
  local cursorX,cursorY,carry,camX,camY
  local gx,gy,axisX,axisY,held,gridHover
  local repeatKey,repeatAfter
  local stage,world
  local function go(dest,index)
    page,at=dest,index or 1
    gridHover=false
    repeatKey=nil
  end
  local function fit(f,x,y)
    local radius=world.rules.actor_defaults.ground_radius
    radius=radius*sizeScale(f.dex)
    if x<radius or y<radius or x>world.w-radius or y>world.h-radius then return false end
    if not stage.passable[math.floor(y/16)*stage.columns+math.floor(x/16)] or sim.wallTime(world,x,y,0,0,radius) then return false end
    for _,body in ipairs(world.solidBodies) do
      if (x-body.x)^2+(y-body.y)^2<(radius+body.r)^2 then return false end
    end
    for _,other in ipairs(config.fighters) do
      if f~=other and other.x and (x-other.x)^2+(y-other.y)^2<(radius+world.rules.actor_defaults.ground_radius*sizeScale(other.dex)+2)^2 then return false end
    end
    return true
  end
  local function place(f,x,y)
    roster.body(f.dex)
    if fit(f,x,y) then f.x,f.y=x,y;return end
    local best=math.huge
    for id in pairs(stage.passable) do
      local px,py=(id%stage.columns+.5)*16,(math.floor(id/stage.columns)+.5)*16
      local distance=(x-px)^2+(y-py)^2
      if distance<best and fit(f,px,py) then best,f.x,f.y=distance,px,py end
    end
    assert(best<math.huge,"Combat Lab has no clear starting position")
  end
  local function stageArena()
    world=sim.new(library)
    stage=assert(ground.stage(game,world,nil,sim))
    for _,f in ipairs(config.fighters) do f.x,f.y=nil,nil end
    local spawns={{9,12},{15,12},{17,9},{17,15}}
    for i,f in ipairs(config.fighters) do
      place(f,spawns[i][1]*16+8,spawns[i][2]*16+8)
    end
    cursorX,cursorY=config.fighters[1].x,config.fighters[1].y
    camX,camY=cursorX-120,cursorY-80
  end
  local function loadArena(delta)
    config.layout=(config.layout-1+delta)%#maps+1
    local start=maps.install(game,config.layout)
    if game.session then
      Map.load(nil,game,start.map,start)
    else
      local session=Schema.newGame({name="Red",rivalName="Blue",start=start})
      session.modData.kantoDojo=true
      session.combatLab=true
      game:_enterField(session,"combat_lab")
    end
  end
  local function editor()
    stopBattle()
    game.session.party={}
    L.editing=true
    held,axisX,axisY,carry={},0,0,nil
    go("setup")
    game.input:reset()
    Stack.push(editorId,L,{isMenu=true})
  end
  function L.open()
    config={layout=1,fighters={}}
    loadArena(0)
    roster=makeRoster()
    config.fighters={roster.new(4),roster.new()}
    stageArena()
    editor()
  end
  function L.reset() editor() end
  local function discard()
    L.editing=false
    if not roster then return end
    roster.close()
    config,roster,stage,world=nil,nil,nil,nil
  end
  Stack.onClear(discard)
  local function leave()
    Stack.pop(editorId)
    game:returnToTitle({skipIntro=true})
    game.input:reset()
  end
  local function begin()
    Stack.pop(editorId)
    L.editing=false
    startBattle(config,roster)
  end
  local function choose(title,options,current)
    choices,choiceTitle=options,title
    local index=1
    for i,v in ipairs(options) do if v.id==current then index=i end end
    L.parentRow=at
    go("choice",index)
  end
  local function rows()
    local result={}
    local function add(name,action) result[#result+1]={name=name,action=action} end
    if page=="setup" then
      add("Begin live combat",begin)
      add("Position fighters",function() go("place") end)
      add("Arena   "..maps[config.layout].name,function(delta) loadArena(delta or 1);stageArena() end)
      for i,f in ipairs(config.fighters) do
        local label=i==1 and "Player" or "Enemy "..(i-1)
        add(label.."   "..roster.species[tostring(f.dex)].name.."   Lv"..f.level,function() side=i;go("fighter") end)
      end
      if #config.fighters<4 then
        add("Add enemy",function()
          local f=roster.new()
          config.fighters[#config.fighters+1]=f
          place(f,config.fighters[1].x+80,config.fighters[1].y)
          side=#config.fighters;go("fighter")
        end)
      end
      add("Return to title",leave)
    elseif page=="fighter" then
      local f=config.fighters[side]
      add("Species   "..roster.species[tostring(f.dex)].name,function()
        go("species",f.dex);gx,gy=0,0
      end)
      add("Level   "..f.level,function(delta) f.level=clamp(f.level+(delta or 1),1,100) end)
      add("Passive   "..roster.abilityName(f.passive),function() choose("Passive",roster.abilities(f.dex),f.passive) end)
      if side==1 then
        add("Held item   "..roster.itemName(f.item),function() choose("Held item",roster.gear,f.item) end)
      else
        add("AI   "..skillName[f.skill],function(delta)
          for i,skill in ipairs(skills) do
            if f.skill==skill then
              f.skill=skills[(i-1+(delta or 1))%#skills+1]
              break
            end
          end
          if f.skill=="gym" then roster.fill(f,8)
          else for j=5,8 do f.moves[j]=nil end end
        end)
      end
      for i=1,(side~=1 and f.skill=="gym" and 8 or 4) do
        add("Move "..i.."   "..roster.moveName(f.moves[i]),function()
          slot=i;choose("Move "..i,roster.moveOptions(f.dex),f.moves[i] or false)
        end)
      end
      if side~=1 then add("Remove enemy",function() table.remove(config.fighters,side);go("setup") end) end
      add("Done",function() go("setup",side+3) end)
    end
    return result
  end
  local function gridCursor()
    gx=12+((at-1)%9)*24+12
    gy=27+(math.floor((at-1)/9)%4)*24+12
  end
  local function gridPage(delta)
    local p=(math.floor((at-1)/36)+delta)%math.ceil(251/36)
    at=math.min(251,p*36+(at-1)%36+1)
    gridCursor()
  end
  function L.input(key)
    if page=="species" then
      if key=="cancel" then go("fighter");return end
      if key=="ok" then
        local f=config.fighters[side]
        if at~=f.dex then roster.changeSpecies(f,at);place(f,f.x,f.y) end
        go("fighter");return
      end
      if key=="prev" or key=="next" then gridPage(key=="prev" and -1 or 1);return end
      local steps={up=-9,down=9,left=-1,right=1}
      if steps[key] then at=clamp(at+steps[key],1,251);gridCursor() end
    elseif page=="choice" then
      if key=="cancel" then go("fighter",L.parentRow);return end
      if key=="ok" then
        local f=config.fighters[side]
        local id=choices[at].id
        if choiceTitle=="Passive" then f.passive=id
        elseif choiceTitle=="Held item" then f.item=id
        else
          for i,old in pairs(f.moves) do if old==id then f.moves[i]=f.moves[slot];break end end
          f.moves[slot]=id or nil
        end
        go("fighter",L.parentRow);return
      end
      local steps={up=-1,down=1,prev=-9,next=9,left=-9,right=9}
      if steps[key] then at=clamp(at+steps[key],1,#choices) end
    elseif page=="place" then
      if key=="cancel" or key=="menu" then carry=nil;go("setup",2)
      elseif key=="ok" then
        if carry then carry=nil
        else
          local distance=20^2
          for _,f in ipairs(config.fighters) do
            local d=(cursorX-f.x)^2+(cursorY-f.y)^2
            if d<distance then carry,distance=f,d end
          end
        end
      end
    else
      local list=rows()
      if key=="cancel" and page=="setup" then at=#list
      elseif key=="cancel" and page=="fighter" then go("setup",side+3)
      elseif key=="up" or key=="down" then at=(at-1+(key=="up" and -1 or 1))%#list+1
      elseif key=="ok" then list[at].action()
      elseif page=="setup" and at==3 or page=="fighter" and (at==2 or at==4 and side~=1) then
        local delta=({left=-1,right=1,prev=-10,next=10})[key]
        if delta then list[at].action(delta) end
      end
    end
  end
  local pad={dpup="up",dpdown="down",dpleft="left",dpright="right",a="ok",b="cancel",back="menu",
    start="menu",leftshoulder="prev",rightshoulder="next"}
  local keys={up="up",down="down",left="left",right="right",w="up",s="down",a="left",d="right",
    ["return"]="ok",space="ok",escape="cancel",backspace="cancel",r="menu",pageup="prev",pagedown="next"}
  function L.event(e,keyboard)
    if e.phase=="axis" then
      if e.axis=="leftx" then axisX=e.value elseif e.axis=="lefty" then axisY=e.value end
    else
      local key=keyboard and keys[e.key] or pad[e.button]
      if key then
        held[key]=e.phase=="pressed"
        if e.phase=="pressed" then
          L.input(key)
          if page~="place" and (key=="up" or key=="down" or key=="left" or key=="right") then
            repeatKey,repeatAfter=key,.32
          end
        elseif repeatKey==key then repeatKey=nil end
      end
    end
    return true
  end
  function L.update(dt)
    if repeatKey then
      repeatAfter=repeatAfter-dt
      if repeatAfter<=0 then L.input(repeatKey);repeatAfter=.09 end
    end
    local dx,dy=axisX,axisY
    if dx*dx+dy*dy<.18^2 then dx,dy=0,0 end
    if page=="place" then
      dx=dx+(held.right and 1 or 0)-(held.left and 1 or 0)
      dy=dy+(held.down and 1 or 0)-(held.up and 1 or 0)
      local speed=140/math.max(1,math.sqrt(dx*dx+dy*dy))
      cursorX=clamp(cursorX+dx*speed*dt,1,world.w-1)
      cursorY=clamp(cursorY+dy*speed*dt,1,world.h-1)
      if carry and fit(carry,cursorX,cursorY) then carry.x,carry.y=cursorX,cursorY end
    elseif page=="species" and (dx~=0 or dy~=0) then
      if not gridHover then gridCursor();gridHover=true end
      gx,gy=clamp(gx+dx*110*dt,12,227.9),clamp(gy+dy*110*dt,27,122.9)
      local p=math.floor((at-1)/36)
      at=math.min(251,1+p*36+math.floor((gx-12)/24)+9*math.floor((gy-27)/24))
      if L.edge then L.edge=math.max(0,L.edge-dt) end
      if (not L.edge or L.edge==0) and ((gx<=12 and dx<-.5) or (gx>=227.9 and dx>.5)) then
        gridPage(dx<0 and -1 or 1);gx=dx<0 and 226 or 14;L.edge=.35
      end
    end
  end
  function L.fieldViewOptions(w,h)
    local function pan(origin,pos,size,extent)
      if size>=extent then return (extent-size)/2 end
      local margin=math.min(32,size/4)
      return clamp(clamp(origin,pos-size+margin,pos-margin),0,extent-size)
    end
    camX,camY=pan(camX,cursorX,w,world.w),pan(camY,cursorY,h,world.h)
    return {cameraX=math.floor(camX),cameraY=math.floor(camY),cameraBlend=1,collectActors=function(list)
      local function add(x,y,draw)
        list[#list+1]={kind="fighter",i=#list+1,x=x-8,y=y-8,elevation=3,
          draw=function(_,cx,cy) g.push("all");draw(x-cx,y-cy);g.pop() end}
      end
      for i,f in ipairs(config.fighters) do
        roster.body(f.dex)
        add(f.x,f.y,function(x,y)
          g.setColor(i==1 and .25 or .95,i==1 and .85 or .43,.40,.9)
          g.ellipse("line",x,y,9,4)
          view.fieldBody(("body.%03d.07"):format(f.dex),i==1 and 2 or 6,0,x,y)
        end)
      end
      if page=="place" then
        add(cursorX,cursorY,function(x,y)
          g.setColor(1,.9,.35,1);g.circle("line",x,y,6)
          g.line(x-9,y,x-4,y);g.line(x+4,y,x+9,y);g.line(x,y-9,x,y-4);g.line(x,y+4,x,y+9)
        end)
      end
    end}
  end
  function L.handleInput() end
  local atlas,quads=nil,{}
  function L.draw()
    g.push("all")
    if page=="place" then
      panel(3,141,234,17);text(carry and "A / Space: release    B / Esc: done" or "Stick / arrows: move    A: grab    B: done",8,143)
    elseif page=="species" then
      panel(4,3,232,154)
      local p=math.floor((at-1)/36)
      text("Species",12,6);text(("Page %d / %d"):format(p+1,math.ceil(251/36)),161,6)
      atlas=atlas or assets:image("lab/species.png")
      for cell=0,35 do
        local dex=p*36+cell+1
        local x,y=12+cell%9*24,27+math.floor(cell/9)*24
        if dex==at then selected(x,y,24,24) end
        if dex==at then g.setColor(1,.86,.38,1) else g.setColor(.45,.60,.56,1) end
        g.rectangle("line",x+.5,y+.5,23,23)
        if dex<=251 then
          quads[dex]=quads[dex] or g.newQuad((dex-1)%18*24,math.floor((dex-1)/18)*24,24,24,atlas:getDimensions())
          g.setColor(1,1,1,1);g.draw(atlas,quads[dex],x,y)
        end
      end
      if gridHover then g.setColor(1,.91,.35,1);g.circle("line",gx,gy,3) end
      text(("%03d  %s"):format(at,roster.species[tostring(at)].name),12,125)
      text("LB/RB: page    A: choose    B: back",12,141)
    else
      local choosing=page=="choice"
      local list=choosing and choices or rows()
      local title=page=="setup" and "Combat Lab" or choosing and choiceTitle or side==1 and "Player" or "Enemy "..(side-1)
      panel(4,3,184,154);text(title,11,6)
      local first=clamp(at-4,1,math.max(1,#list-9))
      for i=first,math.min(first+8,#list) do
        local y=23+(i-first)*12
        if i==at then selected(8,y,176,12) end
        text(list[i].name,12,y-1)
      end
      local hint=choosing and "LB/RB: page   A: choose   B: back" or "D-pad: edit   A: select   B: back"
      text(hint,10,141)
    end
    g.pop()
  end
  return L
end
