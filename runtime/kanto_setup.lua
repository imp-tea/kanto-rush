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
  local part = os.getenv("KANTO_IMPORT_PART") or "all"
  assert(part == "all" or part == "firered" or part == "rescue" or part == "audio")
  if part == "all" or part == "firered" then require("kanto_import_firered")(readRom("KANTO_FIRERED")) end
  if part ~= "rescue" then require("kanto_import_audio")() end
  collectgarbage("collect")
  if part == "all" or part == "rescue" then require("kanto_import_rescue")(readRom("KANTO_RESCUE_TEAM")) end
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
