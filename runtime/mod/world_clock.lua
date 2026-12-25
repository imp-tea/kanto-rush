-- Each story profile stores seconds since midnight. One 60 Hz field step
-- advances one game second, including the fraction of the displayed minute.
local Clock = {}
local hour = 3600
local function time(session)
  local data = session and session.modData
  return data and data.kantoTime or 8*hour
end

function Clock.isDay(session)
  local t = time(session)
  return t >= 6*hour and t < 18*hour
end

function Clock.label(session)
  local t = time(session)
  local h = math.floor(t/hour)
  return ("%d:%02d %s"):format((h+11)%12+1, math.floor(t/60)%60, h<12 and "AM" or "PM")
end

function Clock.step(game, layer)
  local session = game.session
  if game.phase ~= "field" or not session or session.combatLab then return end
  if layer and layer.id ~= "kanto_field_flight" then
    if layer.id ~= "kanto_field_battle" then return end
    local s = layer.mod
    if s.clock.rate == 0 or s.rewardUI or s.evolving or s.choosingReplacement or s.itemPartyOpen or s.catchingUI then return end
  end
  session.modData.kantoTime = (time(session)+1) % (24*hour)
end

-- Two hours of twilight centered on each change of encounter period.
-- Ease the blue shadows in and out through a warm band at the horizon.
function Clock.light(session)
  local h = time(session)/hour
  local distance = math.abs(h-12)
  local t = math.max(0, math.min(1, (distance-5)/2))
  local night = t*t*(3-2*t)
  return night, 4*night*(1-night)
end

return Clock
