-- Called by the original Kanto Rush command-line launcher in a fresh LÖVE identity.
local M = {}
local open = require("src.core.SaveData").openNative
local function readRom(variable)
  local file = assert(open(assert(os.getenv(variable)), "rb"))
  local bytes = assert(file:read("*a"))
  file:close()
  return bytes
end
local function extract()
  local cache = require("src.import.CacheFs")
  local version = require("src.core.GameVersion")
  version.set("firered")
  cache.prefix = version.cachePrefix("firered")
  local bytes = readRom("KANTO_FIRERED")
  local sha = love.data.encode("string", "hex", love.data.hash("sha1", bytes))
  local extractor = require("src.import.RomExtractorGen3").new(bytes, nil, nil, sha)
  assert(extractor:run().extractOk)
  assert(require("src.import.CacheContract").publish("firered", cache, sha))
  local anims = assert(cache.loadActive("data/generated/gba/pokemon/battle_anims/pack.lua"))
  local moves = {}
  for id, rows in pairs(anims.moves) do moves[tostring(id)] = rows end
  local audio = {moves=moves, labels=anims.labels,
    ids=require("src.core.game3.constants.firered.moves").byName}
  assert(love.filesystem.write("kanto-audio-input.json", require("src.import.canonical_json").encode(audio)))
  cache.prefix = ""
  extractor, bytes = nil, nil
  collectgarbage("collect")
  local pmd = require("src.import.pmd.PmdImport")
  local job = pmd.job(readRom("KANTO_RESCUE_TEAM"), love.filesystem)
  while coroutine.status(job) ~= "dead" do
    local ok, result = coroutine.resume(job)
    assert(ok, result)
  end
  assert(require("src.import.Importers").readPack("pmd_red", "sprites", love.filesystem))
  local receipt = assert(open(assert(os.getenv("KANTO_IMPORT_RECEIPT")), "wb"))
  assert(receipt:write(love.filesystem.getSaveDirectory()))
  assert(receipt:close())
end
function M.run()
  local ok, message = xpcall(extract, debug.traceback)
  if not ok then print(message) end
  love.event.quit(ok and 0 or 1)
end
return M
