-- Exercise the staged game's actual new-save and Continue paths in a clean identity.
return function(game)
  assert(love.filesystem.getIdentity():match("^kanto%-rush%-verify%-"))
  assert(game.phase=="boot" and game.kantoMapPatches and game.kantoMapPatches.FR_OAKS_LAB,
    "Kanto Rush field mod did not boot")
  for path in love.filesystem.lines("setup-scripts.txt") do
    assert(love.filesystem.load(path))
  end
  local Runtime = require("src.mods.Runtime")
  assert(#(Runtime.errors or {})==0, "Mod failed to load")
  game:_handleBootAction({action="new_game",name="SMOKE",rivalName="BLUE"})
  local original = assert(game.session)
  assert(game.phase=="field" and original.map=="FR_PLAYERS_HOUSE_2F")
  for _=1,3 do coroutine.yield() end
  game:returnToTitle({skipIntro=true})
  game:_handleBootAction({action="continue"})
  assert(game.phase=="field" and game.session~=original and game.session.name=="SMOKE"
    and game.session.map==original.map and game.session.trainerId==original.trainerId,
    "Could not continue the staged game's save")
  assert(#(Runtime.errors or {})==0)
  assert(love.filesystem.write("setup-smoke-ok","ok"))
  print("PASS staged game booted, saved in the bedroom and loaded through Continue")
  love.event.quit(0)
end
