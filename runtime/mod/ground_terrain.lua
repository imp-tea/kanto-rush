-- Native behavior sampling; worldBehavior resolves connected-map offsets.
return function(Collision,MB)
 local T={};local grass={};local shallow={}
 for _,name in ipairs({'TALL_GRASS','LONG_GRASS','ASHGRASS','LONG_GRASS_SOUTH_EDGE','CYCLING_ROAD_PULL_DOWN_GRASS'})do local id=MB.id(name);if id then grass[id]=true end end
 for _,name in ipairs({'PUDDLE','SHALLOW_WATER'})do local id=MB.id(name);if id then shallow[id]=true end end
 function T.classify(behavior)
  if grass[behavior]then return 'grass' end
  if shallow[behavior]or Collision.isSurfable(behavior)then return 'water' end
  return 'stone'
 end
 function T.sample(s,a)
  local x,y=s.ground.ox+a.x,s.ground.oy+a.y
  local cx,cy=math.floor(x/16),math.floor(y/16)
  local behavior=s.ground.behaviorAt and s.ground.behaviorAt(cx,cy) or Collision.worldBehavior(cx,cy)
  return {kind=T.classify(behavior),behavior=behavior,cellX=cx,cellY=cy,worldX=x,worldY=y}
 end
 -- Keep the native tile sampler independent of the temporary battle layer.
 -- Both the windup and the release use this ordering when patches overlap.
 function T.secret(s,a)
  local tile=T.sample(s,a)
  local cell=s.surfaces and s.surfaces:at(a.x,a.y)
  if cell then
   if cell.ice or cell.sludge or cell.sand then tile.kind='stone'
   elseif cell.grassTeam then tile.kind='grass'
   elseif cell.wet then tile.kind='water' end
  end
  return tile
 end
 return T
end
