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
  local behavior=Collision.worldBehavior(cx,cy)
  return {kind=T.classify(behavior),behavior=behavior,cellX=cx,cellY=cy,worldX=x,worldY=y}
 end
 return T
end
