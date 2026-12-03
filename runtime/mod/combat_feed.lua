-- A single chronological feed shared by every combatant in this encounter.
return function(s)
  s.moveMessages={}
  local started=s.world.onAttackStarted
  s.world.onAttackStarted=function(actor,cast,recipe)
    if started then started(actor,cast,recipe) end
    local mon=actor.battler and actor.battler.mon
    local name=mon and mon.nickname
    if not name or name=='' then name=s.world.library.bodies[tostring(actor.species)].name end
    local lines=s.moveMessages
    table.insert(lines,1,{text=name..' used '..recipe.name..'!',at=s.age})
    if #lines>3 then table.remove(lines) end
  end
end
