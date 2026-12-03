local gfx = require("src.core.game3.constants.firered.event_objects").byName
local facing = {down=0, right=2, up=4, left=6}

-- These graphics IDs represent Pokémon wherever FireRed uses them. The roaming
-- beasts normally go straight to combat and don't have fixed map objects.
local legendaries = {
  ARTICUNO=144, ZAPDOS=145, MOLTRES=146, MEWTWO=150, MEW=151,
  RAIKOU=243, ENTEI=244, SUICUNE=245, LUGIA=249, HO_OH=250, DEOXYS_A=386,
}

local function bodyDrawer(dex, drawBody, replayVisible)
  local idle = ("body.%03d.07"):format(dex)
  local walk = ("body.%03d.00"):format(dex)
  return function(actor, cx, cy, replaySession)
    -- Old Quest Log recordings can contain a Mew from before the gate was fixed.
    if replayVisible and replaySession and not replayVisible(replaySession) then return true end
    local event = actor.eventObject
    local moving = event and event.moving or actor.moving
    local dir = facing[actor.facing] or 0
    -- A scripted diagonal step (e.g. Ho-Oh's descent) only has a cardinal
    -- FireRed facing, but the rescue sheet has the actual diagonal pose.
    if moving and event and not event.facingLocked then
      local dx, dy = event.targetX-event.cellX, event.targetY-event.cellY
      if dx~=0 and dy~=0 then
        if dx>0 then
          dir = dy>0 and 1 or 3
        else
          dir = dy>0 and 7 or 5
        end
      end
    end
    local frame,x,y,clip = drawBody(moving and walk or idle,dir,love.timer.getTime(),
      actor.x+8-cx,actor.y+8-cy,actor.alpha)
    if not frame then return false end
    return frame,x,y,clip
  end
end

return function(mod, encounters, drawBody)
  mod.events:on("game.ready",function(ev)
    local game = ev.game
    game.fieldObjectDrawers = game.fieldObjectDrawers or {}
    local drawers = game.fieldObjectDrawers
    for name,dex in pairs(legendaries) do
      drawers[assert(gfx["OBJ_EVENT_GFX_"..name])] = bodyDrawer(dex,drawBody,
        dex==151 and encounters.hasMewDexEntries)
    end
    -- The mimic shares its graphics with real pickups. Deoxys has a variable
    -- graphics ID until the island's reveal script selects its form.
    local scoped = {FR_POWER_PLANT=101, FR_BIRTH_ISLAND_EXTERIOR=386}
    for map,dex in pairs(scoped) do
      local byId = drawers[map] or {}
      drawers[map] = byId
      local draw = bodyDrawer(dex,drawBody)
      for _,id in ipairs(encounters.stationary[map][dex]) do byId[id] = draw end
    end
  end)
end
