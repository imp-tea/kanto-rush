-- Combat-only ridge crossings. Feet, hurtboxes and emitters remain on the
-- ground plane; the short clamber lifts only the displayed Pokémon sprite.
local Ledges={duration=.25,height=4,speedScale=.5}

-- A swept point/line test catches diagonal movement and fast dodges without
-- charging a delay merely for standing on the grassy part of a ledge tile.
function Ledges.crossing(stage,x,y,nx,ny)
 local dx,dy=nx-x,ny-y
 if dx==0 and dy==0 then return false end
 -- Trigger once as the fighter’s feet enter a trainer footprint. Standing
 -- inside or leaving it must never start another crossing.
 for _,body in ipairs(stage.trainerCrossings or {})do
  local ox,oy=x-body.x,y-body.y
  if ox*ox+oy*oy>body.r^2 then
   local t=math.min(1,math.max(0,-(ox*dx+oy*dy)/(dx*dx+dy*dy)))
   local cx,cy=ox+t*dx,oy+t*dy
   if cx*cx+cy*cy<=body.r^2 then return true end
  end
 end
 local loX,hiX=math.floor(math.min(x,nx)/16),math.floor(math.max(x,nx)/16)
 local loY,hiY=math.floor(math.min(y,ny)/16),math.floor(math.max(y,ny)/16)
 for cy=math.max(0,loY),math.min(stage.rows-1,hiY)do
  for cx=math.max(0,loX),math.min(stage.columns-1,hiX)do
   local facings=stage.ledges and stage.ledges[cy*stage.columns+cx]
   if facings then
    for dir in pairs(facings)do
     local horizontal=dir=='down' or dir=='up'
     local line=(horizontal and cy or cx)*16+((dir=='down' or dir=='right')and 11 or 5)
     local start,delta=horizontal and y or x,horizontal and dy or dx
     if delta~=0 then
      local t=(line-start)/delta
      -- An endpoint on the ridge is counted on arrival, not again on exit.
      if t>0 and t<=1 then
       local along=(horizontal and x or y)+(horizontal and dx or dy)*t
       local low=(horizontal and cx or cy)*16
       if along>=low and along<=low+16 then return true end
      end
     end
    end
   end
  end
 end
 return false
end

function Ledges.lift(a)
 local t=a.ledgeClimb
 return t and math.floor(math.sin(math.pi*t.age/Ledges.duration)*Ledges.height+.5)or 0
end

function Ledges.attach(s)
 local w=s.world
 local scale=w.movementScale
 w.movementScale=function(a)
  local speed=scale and scale(a) or 1
  return a.ledgeClimb and speed*Ledges.speedScale or speed
 end
 local before=w.beforeActorStep
 w.beforeActorStep=function(a,input,dt)
  if before then before(a,input,dt)end
  local t=a.ledgeClimb
  if t then
   t.age=math.min(Ledges.duration,t.age+dt)
   if t.age>=Ledges.duration-1e-9 then a.ledgeClimb=nil end
  end
  -- Start each sweep at this simulation step's position; send-outs and
  -- teleports must not sweep the entire space between their endpoints.
  a.ledgeX,a.ledgeY=a.x,a.y
 end
 local after=w.afterStep
 w.afterStep=function(dt)
  if after then after(dt)end
  for _,a in ipairs(w.actors)do
   local physical=a.hp>0 and not a.withdrawn and not a.teleport and not a.toss
     and not(a.attack and a.attack.phaseKind)
   if physical and not a.ledgeClimb and a.ledgeX
     and (a.x-a.ledgeX)^2+(a.y-a.ledgeY)^2<32^2
     and Ledges.crossing(s.ground,a.ledgeX,a.ledgeY,a.x,a.y)then
    a.ledgeClimb={age=0}
   end
  end
 end
end

return Ledges
