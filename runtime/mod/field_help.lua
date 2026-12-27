local Stack=require("src.ui.game3.stack")
local StartMenu=require("src.ui.game3.start_menu")
local Pokemon=require("src.core.game3.pokemon")
local Audio=require("src.core.game3.audio")
local Chrome=require("src.ui.game3.summary_chrome")
local BagChrome=require("src.ui.game3.bag_chrome")
local UI,topics,passives,usingKeys=...
local text,fill=UI.text,UI.fill

-- A separate stack layer keeps the underlying Start/Summary cursor and party
-- member intact, including read-only summaries opened during a replacement.
local function open(book)
  function book.handleInput(input)
    if input:wasPressed("b") or input:wasPressed("start") then
      Stack.pop("kanto_help")
    elseif input:wasPressed("left") then book.turn(-1)
    elseif input:wasPressed("right") or input:wasPressed("a") then book.turn(1)
    elseif book.topic and input:wasPressed("up") then book.topic(-1)
    elseif book.topic and input:wasPressed("down") then book.topic(1)
    else return end
    Audio.playSe(5)
  end

  function book.click(x,y)
    if x<0 or x>=240 or y<0 or y>=160 then return end
    if y<16 and x>=186 then Stack.pop("kanto_help")
    elseif book.topic and y>=16 and y<36 then book.topic(math.floor(x/60)+1-book.group)
    elseif y>=132 then book.turn(x<120 and -1 or 1)
    else return end
    Audio.playSe(5)
  end

  function book.draw()
    fill(0,0,240,160,74,189,197)
    fill(0,0,240,16,8,123,181)
    text(book.title,6,1,UI.white,true)
    local controls=(book.topic and "{DPAD_UPDOWN} Topic    " or "").."{DPAD_LEFTRIGHT} Page    "
    UI.right(controls..(usingKeys() and "X Back" or "{B_BUTTON} Back"),235,1,UI.white)
    if book.topic then
      for index,topic in ipairs(topics) do
        local x=(index-1)*60
        if index==book.group then fill(x+1,17,58,17,255,240,157) end
        UI.center(topic.name,x,17,60,index~=book.group and UI.white or nil)
      end
    else
      text(book.owner,8,17,UI.white)
      UI.right(book.current and "Current ability" or "Possible ability",232,17,UI.white)
    end
    UI.frame(1,5,28,14)
    text(book.name,14,40,UI.blue,true)
    if book.element then Chrome.drawTypeBadge(book.element,191,42) end
    fill(14,57,212,1,181,206,222)
    for i,line in ipairs(book.lines) do text(line,14,59+(i-1)*12) end
    fill(12,134,216,16,231,247,247)
    BagChrome.drawArrow("left",13,134)
    BagChrome.drawArrow("right",211,134)
    text("Previous",31,134)
    UI.center(book.index.." / "..book.count,0,134,240,UI.blue)
    UI.right("Next",209,134)
  end
  Stack.push("kanto_help",book,{isMenu=true,fullscreen=true})
end

local function showTips()
  local book={title="TIPS",group=1}
  local function show(i)
    local group=topics[book.group]
    book.index,book.count=i,#group
    book.name,book.lines=group[i][1],UI.wrap(group[i][2],212)
  end
  function book.topic(delta)
    book.group=(book.group-1+delta)%#topics+1
    show(1)
  end
  function book.turn(delta)
    local i=book.index+delta
    if i>book.count then book.topic(1)
    elseif i<1 then book.topic(-1);show(book.count)
    else show(i) end
  end
  show(1)
  open(book)
end

local function showPassive(mon)
  local pool=passives.pool(Pokemon.speciesOf(mon))
  local active=passives.resolve(mon)
  if not active then return end
  local book={title="ABILITIES",owner=Pokemon.displayMonName(mon),count=#pool}
  function book.turn(delta)
    book.index=(book.index-1+delta)%book.count+1
    local entry=pool[book.index]
    book.name,book.current,book.element=entry.name,entry==active,entry.element
    book.lines=UI.wrap(entry.details,212)
  end
  for i,entry in ipairs(pool) do if entry==active then book.index=i end end
  book.turn(0)
  Audio.playSe(5)
  open(book)
end

local function hint() return usingKeys() and "Z Ability" or "{A_BUTTON} Ability" end
for _,entry in pairs(passives.definitions) do
  entry.openDetails,entry.detailsHint=showPassive,hint
end

return function(mod)
  mod.hooks:wrap("ui.start_menu.items",function(nextHook,game,items)
    items=nextHook(game,items)
    for i=#items,1,-1 do
      if items[i].id=="mods" then table.remove(items,i) end
    end
    if StartMenu._kind=="normal" and not StartMenu._tutorial then
      -- Preserve the native exit row and the order of the story actions.
      table.insert(items,#items,{id="tips",label="TIPS",onSelect=showTips})
    end
    return items
  end)
end
