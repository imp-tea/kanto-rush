return function(bytes)
  local pmd = require("src.import.pmd.PmdImport")
  local job = pmd.job(bytes, love.filesystem)
  while coroutine.status(job) ~= "dead" do
    local ok, result = coroutine.resume(job)
    assert(ok, result)
  end
  assert(require("src.import.Importers").readPack("pmd_red", "sprites", love.filesystem))
end
