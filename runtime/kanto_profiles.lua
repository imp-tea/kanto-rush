-- Story title screen. A row is identified by its slot even when trainers share a name.
local SaveData = require("src.core.SaveData")
local MapIds = require("src.core.game3.map_ids")
local Window = require("src.ui.game3.window")
local Audio = require("src.core.game3.audio")
local SE = require("src.core.game3.se_ids")
local Font = require("src.ui.game3.frlg_font")
local Profiles = {}

function Profiles.refresh(state)
  local rows, giftRows = {}, {}
  for _, slot in ipairs(SaveData.listSlots("firered")) do
    slot.playable = slot.engine == "game3" and MapIds.isGame3Map(slot.map, "firered")
    if slot.occupied then rows[#rows + 1] = slot end
    if slot.playable then giftRows[#giftRows + 1] = slot end
  end
  state.profiles, state.giftProfiles = rows, giftRows
  state.hasContinue = #rows > 0
end

function Profiles.open(state, purpose)
  local rows = purpose == "continue" and state.profiles or state.giftProfiles
  local index = 1
  local active = SaveData.activeSlot("firered")
  for i, row in ipairs(rows) do
    if row.id == active then index = i end
  end
  state.phase = "profiles"
  state.picker = { purpose = purpose, rows = rows, index = index, screen = "list", choice = 1 }
end

local function close(state)
  state.picker = nil
  state.phase = "menu"
end

function Profiles.update(state, input)
  local p = state.picker
  local rows = p.rows
  local row = rows[p.index]
  local function pressed(key) return input:wasPressed(key) end
  if p.error then
    if pressed("a") or pressed("b") then p.error = nil end
    return
  end
  if pressed("b") then
    if p.screen == "list" then close(state)
    elseif p.screen == "confirm" then p.screen, p.choice = "actions", 1
    else p.screen = "list" end
    return
  end
  if pressed("up") or pressed("down") then
    local step = pressed("up") and -1 or 1
    if p.screen == "list" then
      p.index = math.max(1, math.min(#rows, p.index + step))
    else
      p.choice = math.max(1, math.min(2, p.choice + step))
    end
    return
  end
  if not pressed("a") then return end
  Audio.playSe(SE.SE_SELECT)
  if p.screen == "list" and p.purpose == "continue" then
    p.screen, p.choice = "actions", 1
  elseif p.screen == "actions" and p.choice == 1 and not row.playable then
    p.screen = "list"
  elseif p.screen == "actions" and p.choice == 2 then
    p.screen, p.choice = "confirm", 1
  elseif p.screen == "confirm" then
    if p.choice == 1 then
      p.screen, p.choice = "actions", 1
    elseif SaveData.deleteSlot("firered", row.id) then
      Profiles.refresh(state)
      if not state.hasContinue then
        state.menuIndex = 1
        close(state)
      else
        p.rows = state.profiles
        p.index = math.min(p.index, #p.rows)
        p.screen = "list"
      end
    else
      p.error = "Could not delete this save."
    end
  elseif SaveData.setActiveSlot("firered", row.id) then
    return p.purpose
  else
    p.error = "Could not select this save."
  end
end

local function label(row)
  local name = row.playable and Font.truncate(row.name or "Trainer", 7) or "Unavailable"
  return "Save " .. row.id:sub(5) .. "   " .. name
end

local function progress(row)
  if not row.playable then return "Could not read this trainer." end
  return ("Badges  %d       Time  %s"):format(row.meta.badges, row.meta.timeText)
end

local function frame()
  love.graphics.clear(139 / 255, 148 / 255, 1, 1)
  Window.userFrame(Window.template(2, 1, 26, 18), 0)
end

function Profiles.draw(state)
  frame()
  if state.pendingNewGame then
    Window.printPx("Could not create a save profile.", 20, 42)
    Window.printPx("Confirm to retry or go back.", 20, 64)
    return
  end
  local p = state.picker
  local rows = p.rows
  if p.error then
    Window.printPx(p.error, 20, 46)
    Window.printPx("Confirm to return.", 20, 68)
  elseif p.screen == "list" then
    Window.printPx(p.purpose == "continue" and "Continue" or "Mystery Gift", 20, 10)
    Window.printPx(("%d / %d"):format(p.index, #rows), 166, 10)
    local first = math.max(1, p.index - 2)
    for i = first, math.min(first + 2, #rows) do
      local y = 32 + 38 * (i - first)
      if i == p.index then Window.cursorPx(20, y) end
      Window.printPx(label(rows[i]), 34, y)
      Window.printPx(progress(rows[i]), 34, y + 16, {small = true})
    end
  else
    local confirm = p.screen == "confirm"
    local row = rows[p.index]
    Window.printPx(confirm and "Delete this profile?" or "Save profile", 20, 10)
    Window.printPx(label(row), 24, 38)
    Window.printPx(progress(row), 24, 55)
    if confirm then Window.printPx("This erases your progress.", 24, 74) end
    Window.printPx(confirm and "Cancel" or row.playable and "Load" or "Back", 36, 101)
    Window.printPx("Delete", 36, 122)
    Window.cursorPx(22, p.choice == 1 and 101 or 122)
  end
end

return Profiles
