return function()
  local cache = require("src.import.CacheFs")
  cache.prefix = require("src.core.GameVersion").cachePrefix("firered")
  local anims = assert(cache.loadActive("data/generated/gba/pokemon/battle_anims/pack.lua"))
  local moves = {}
  for id, rows in pairs(anims.moves) do moves[tostring(id)] = rows end
  local audio = {moves=moves, labels=anims.labels,
    ids=require("src.core.game3.constants.firered.moves").byName}
  assert(love.filesystem.write("kanto-audio-input.json", require("src.import.canonical_json").encode(audio)))
  cache.prefix = ""
end
