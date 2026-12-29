local Chrome=require("src.ui.game3.summary_chrome")
local BagChrome=require("src.ui.game3.bag_chrome")
local Window=require("src.ui.game3.window")
local Audio=require("src.core.game3.audio")
local category={physical="Physical",special="Special",status="Status"}
local options={"Assign to Slot","View Details"}
local detailHeight=7
local arrowX,upY,downY=223,19,103

return function(lib,loadout,usingKeys,summaries,UI,Stamina,info,bindings)
  local text,fill=UI.text,UI.fill
  local icons=bindings.icons
  local function slotIcon(i) return icons.action(bindings.slots[i],usingKeys(),true) end
  return function(session,mon,access,previewKey)
    local moves,known,capacity,regen
    if previewKey then
      moves,known={previewKey},{previewKey}
    else
      if not mon.personality then return end
      moves,known=loadout.equipped(session,mon)
      capacity,regen=Stamina.stats(mon)
    end
    local editable=access~="view"
    local page={moves=moves,options=known,cursor=1,first=1,mode="list",choice=1}
    local function rebuild()
      local assigned,rows={},{}
      for i=1,4 do
        rows[i]=moves[i] or false
        if moves[i] then assigned[moves[i]]=true end
      end
      for _,key in ipairs(known)do
        if not assigned[key] then rows[#rows+1]=key end
      end
      page.rows=rows
    end
    rebuild()

    local function selected() return lib.moves[page.rows[page.cursor]] end
    local function selectRow(index)
      page.cursor=math.max(1,math.min(#page.rows,index))
      page.first=math.max(page.cursor-3,math.min(page.first,page.cursor,math.max(1,#page.rows-3)))
      local recipe=selected()
      local desc=recipe and summaries[recipe.id:match(":MOVE_(.+)$")]
      page.brief=UI.wrap(desc or (#known==0 and "No known field moves." or "Choose a known move below to fill this slot."),105)
    end
    selectRow(1)
    function page.selectMove(key)
      for i,row in ipairs(page.rows) do
        if row==key then selectRow(i);return end
      end
    end
    function page.assign(slot)
      if not editable or (page.mode~="list" and page.mode~="assign") then return end
      local key=page.rows[page.cursor]
      if not key then return end
      for old=1,4 do if moves[old]==key then moves[old]=nil end end
      moves[slot]=key
      loadout.save(session,mon,moves,true)
      rebuild()
      page.mode="list"
      selectRow(slot)
      Audio.playSe(5)
    end
    local function openDetails()
      if not selected() then return end
      if page.mode~="details" then page.returnMode=page.mode end
      page.mode,page.detailFirst="details",1
      page.details=info.rows(selected(),mon)
      -- Empty quick slots have rows in the list, but no details page.
      page.detailCount=0
      for i,key in ipairs(page.rows) do
        if key then page.detailCount=page.detailCount+1 end
        if i==page.cursor then page.detailIndex=page.detailCount end
      end
      Audio.playSe(5)
    end
    local function nextDetail(delta)
      if page.detailCount<=1 then return end
      local i=page.cursor
      repeat i=(i-1+delta)%#page.rows+1 until page.rows[i]
      selectRow(i)
      openDetails()
    end
    local function scrollDetails(delta)
      page.detailFirst=math.max(1,math.min(#page.details-detailHeight+1,page.detailFirst+delta))
    end
    local function back()
      if page.mode=="list" then return false end
      if page.mode=="details" then page.mode=page.returnMode
      elseif page.mode=="assign" then page.mode="options"
      else page.mode="list" end
      Audio.playSe(5)
      return true
    end
    local function chooseSlot()
      if not editable or not selected() then return end
      page.mode,page.slot,page.choice="assign",1,1
      for i=1,4 do if not moves[i] then page.slot=i;break end end
      if page.cursor<=4 then page.slot=page.cursor end
      Audio.playSe(5)
    end
    local function confirm()
      if not selected() then return end
      if page.mode=="details" then return back() end
      if page.mode=="assign" then return page.assign(page.slot) end
      if not editable or (page.mode=="options" and page.choice==2) then return openDetails() end
      if page.mode=="options" then return chooseSlot() end
      page.mode,page.choice="options",1
      Audio.playSe(5)
    end

    -- Input is polled on the same 60 Hz ticks as the native Bag menu.
    local heldKey,heldMode,heldFrames
    local function scrollDirection(input)
      local key=input:wasPressed("down") and "down" or input:wasPressed("up") and "up"
      if key then
        heldKey,heldMode,heldFrames=key,page.mode,0
      elseif heldKey and heldMode==page.mode and input:isDown(heldKey)
          and (page.mode=="list" or page.mode=="details") then
        heldFrames=heldFrames+1
        local interval=heldFrames<54 and 6 or 3
        if heldFrames>=18 and (heldFrames-18)%interval==0 then key=heldKey end
      else heldKey=nil end
      if key then return key=="down" and 1 or -1 end
    end
    function page.handleInput(input)
      local delta=scrollDirection(input)
      if input:wasPressed("b") or input:wasPressed("start") then return back()
      elseif input:wasPressed("a") then confirm()
      elseif delta then
        if page.mode=="list" then selectRow(page.cursor+delta)
        elseif page.mode=="options" then page.choice=3-page.choice
        elseif page.mode=="assign" then page.slot=(page.slot-1+delta)%4+1
        else scrollDetails(delta) end
      elseif page.mode=="details" then
        if input:wasPressed("left") then nextDetail(-1)
        elseif input:wasPressed("right") then nextDetail(1) end
      elseif page.mode=="list" then
        if input:wasPressed("left") then return false end
        if input:wasPressed("right") then openDetails() end
      end
      return true
    end
    local function canScrollUp() return page.first>1 end
    local function canScrollDown() return page.first+3<#page.rows end
    local function optionY() return page.cursor-page.first>=2 and 24 or 88 end
    function page.click(x,y)
      if x<0 or x>=240 or y<0 or y>=160 then return false end
      if y<16 and x>=196 then
        if not back() then require("src.ui.game3.summary_menu").close() end
        return true
      end
      if page.mode=="details" then
        if y>=132 then nextDetail(x<120 and -1 or 1)
        elseif y>=40 then scrollDetails(y<86 and -1 or 1) end
      elseif page.mode=="options" then
        local top=optionY()
        if x>=120 and x<240 and y>=top and y<top+40 then
          page.choice=y<top+20 and 1 or 2
          confirm()
        else back() end
      elseif x>=120 and x<240 and y>=18 and y<130 then
        local row=math.floor((y-18)/28)
        if page.mode=="assign" then page.assign(row+1)
        elseif x>=arrowX and y>=upY and y<upY+16 and canScrollUp() then selectRow(page.first-1)
        elseif x>=arrowX and y>=downY and y<downY+16 and canScrollDown() then selectRow(page.first+4)
        else selectRow(page.first+row);confirm() end
      elseif page.mode=="list" and x>=120 and y>=143 and editable then chooseSlot()
      elseif page.mode=="list" and ((x<120 and y>=98) or (y>=130 and y<143)) then openDetails()
      else return false end
      return true
    end

    function page.controls()
      local cancel=usingKeys() and "X Back" or "{B_BUTTON} Back"
      if page.mode=="details" then return (#page.details>detailHeight and "{DPAD_UPDOWN} Scroll  " or "")..cancel end
      if not selected() then return cancel end
      local action=page.mode=="assign" and "Set" or editable and "Select" or "View"
      return (usingKeys() and "Z " or "{A_BUTTON} ")..action.."  "..cancel
    end

    local function drawDetails(recipe)
      UI.frame(1,3,28,16)
      text(recipe.name,13,23,UI.blue,true)
      UI.right(category[recipe.category],186,24)
      if previewKey and recipe.id:match(":MOVE_HIDDEN_POWER$") then
        UI.right("Varies",225,24,UI.blue)
      else
        Chrome.drawTypeBadge(info.element(recipe,mon),192,25)
      end
      fill(13,40,213,1,181,206,222)
      for i=0,detailHeight-1 do
        local index=page.detailFirst+i
        local row=page.details[index]
        if not row then break end
        local y=42+i*13
        if row.label then
          if index%2==0 then fill(11,y+1,205,13,231,247,247) end
          text(row.label,13,y,UI.blue)
          text(row.text,98,y)
        else text(row.text,13,y) end
      end
      if page.detailFirst>1 then BagChrome.drawArrow("up",217,42) end
      if page.detailFirst+detailHeight<=#page.details then BagChrome.drawArrow("down",217,117) end
      fill(12,136,216,15,222,237,247)
      if page.detailCount>1 then
        BagChrome.drawArrow("left",13,135)
        BagChrome.drawArrow("right",211,135)
      end
      UI.center(previewKey and "Move Details" or "Move "..page.detailIndex.." / "..page.detailCount,0,135,240,UI.blue)
    end
    local function drawRow(i,y)
      local recipe=lib.moves[page.rows[i]]
      if i<=4 then
        icons.draw(slotIcon(i),127,y+8,17)
      end
      local x=i<=4 and 147 or 129
      if not recipe then text("Empty",x,y+6);return end
      text(recipe.name,x,y-1,nil,true)
      Chrome.drawTypeBadge(info.element(recipe,mon),x,y+14)
      text(category[recipe.category],x+35,y+12)
    end
    local function drawPreview(recipe,assign)
      fill(3,99,114,59,117,91,150)
      fill(5,101,110,55,255,255,255)
      if assign then
        local old=lib.moves[moves[page.slot]]
        text("Set "..recipe.name,8,102,UI.blue)
        if old==recipe then text("Already here",8,123)
        elseif not old then text("Empty slot",8,123)
        else
          text("Replaces",8,120)
          text(old.name,8,134,UI.red)
        end
      else
        fill(5,101,110,14,231,237,255)
        if recipe then
          local cost=loadout.costLabel(recipe.id)
          text(cost:find("/pulse") and cost or "STA "..cost,8,100,UI.blue)
          UI.right("CD "..info.number(recipe.adaptation.cooldown).." s",112,100,UI.blue)
        else text("Empty slot",8,100,UI.blue) end
        for i,line in ipairs(page.brief) do text(line,8,114+(i-1)*13) end
      end
    end
    function page.draw()
      local recipe=selected()
      if page.mode=="details" then return drawDetails(recipe) end
      local assign=page.mode=="assign"
      local first=assign and 1 or page.first
      -- Give the popup two whole rows so no clipped names peek out behind it.
      local top=page.mode=="options" and optionY()
      for row=1,4 do
        if not top or (row<=2)==(top==88) then drawRow(first+row-1,19+(row-1)*28) end
      end
      local cursor=assign and page.slot or page.cursor
      Chrome.drawMoveSelectionCursor(120,18+(cursor-first)*28,assign)
      if page.mode=="list" then
        if canScrollUp() then BagChrome.drawArrow("up",arrowX,upY) end
        if canScrollDown() then BagChrome.drawArrow("down",arrowX,downY) end
      end
      drawPreview(recipe,assign)
      if assign then
        UI.center("Choose a slot",121,131,116,UI.blue)
        icons.line({slotIcon(1),"  ",slotIcon(2),"  ",slotIcon(3),"  ",slotIcon(4)},121,143,116)
      elseif top then
        UI.frame(16,top/8,13,5)
        for i,label in ipairs(options) do
          local y=top+2+(i-1)*19
          if i==page.choice then Window.cursorPx(131,y) end
          text(label,142,y,nil,true)
        end
      else
        if recipe then
          text("{DPAD_RIGHT} Details",125,130,UI.blue)
        end
        text("Max STA "..capacity,125,143,UI.blue)
        UI.right(("+%.1f/s"):format(regen),235,143,UI.blue)
        UI.right(page.cursor.."/"..#page.rows,235,130)
      end
    end
    if previewKey then openDetails() end
    return page
  end
end
