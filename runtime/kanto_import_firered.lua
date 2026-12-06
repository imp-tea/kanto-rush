return function(bytes)
  local cache = require("src.import.CacheFs")
  local version = require("src.core.GameVersion")
  version.set("firered")
  cache.prefix = version.cachePrefix("firered")
  local sha = love.data.encode("string", "hex", love.data.hash("sha1", bytes))
  local extractor = require("src.import.RomExtractorGen3").new(bytes, nil, nil, sha)
  assert(extractor:run().extractOk)
  assert(require("src.import.CacheContract").publish("firered", cache, sha))
  cache.prefix = ""
end
