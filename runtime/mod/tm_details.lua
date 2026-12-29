-- Keep the case open under a read-only Known Moves page.
local Case=require("src.ui.game3.tm_case")
local Pokemon=require("src.core.game3.pokemon")
local Items=require("src.core.game3.items_data")
local Audio=require("src.core.game3.audio")
local Window=require("src.ui.game3.window")
local RomText=require("src.core.game3.rom_text")

return function(examples,movePageFor,UI)
  local input,draw=Case.handleInput,Case.draw
  local function selectedKey()
    if Case.mode~="action" then return end
    local row=Case.list()[Case.cursor]
    if row and not Items.isHm(row.id) then return examples[Pokemon.moveFromTmItem(row.id)] end
  end
  function Case.handleInput(keys)
    if Case.mode=="details" then
      local page=Case.details
      page.handleInput(keys)
      if page.mode~="details" then Case.mode,Case.details="action",nil end
      return
    end
    local key=selectedKey()
    if not key then return input(keys) end
    local delta=keys:wasPressed("up") and -1 or keys:wasPressed("down") and 1
    if delta then
      Case.actionCursor=(Case.actionCursor-1+delta)%4+1
      Audio.playSe(5)
    elseif keys:wasPressed("a") and Case.actionCursor==2 then
      Case.details=movePageFor(Case._session,nil,"view",key)
      Case.mode="details"
    else
      -- The native menu still owns Use, Give, Exit and cancellation.
      if keys:wasPressed("a") and Case.actionCursor>2 then Case.actionCursor=Case.actionCursor-1 end
      return input(keys)
    end
  end
  function Case.draw()
    if Case.mode=="details" then
      UI.fill(0,0,240,160,52,100,141)
      UI.text("TM CASE",9,1,UI.white)
      UI.right(Case.details.controls(),231,1,UI.white)
      return Case.details.draw()
    end
    draw()
    if not selectedKey() then return end
    -- Extend the original three-row popup upward by one row.
    UI.frame(22,11,7,8)
    for i,label in ipairs({RomText.at("sMenuActions",0),"Details",RomText.at("sMenuActions",1),RomText.at("sMenuActions",2)}) do
      local y=90+(i-1)*16
      if Case.actionCursor==i then Window.cursorPx(177,y) end
      UI.text(label,185,y,nil,true)
    end
  end
end
