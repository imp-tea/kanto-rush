-- One shared curve drives both the native-pixel artwork and swept tip contacts.
return function(kernel)
 local S,B,Shapes=kernel.sim,kernel.behaviors,kernel.combat_shapes
 local V={}
 function V.extension(v,phase)
  return math.max(0,math.min(1,phase))^(v.tune.vine_extension_power or 3)
 end
 function V.point(v,side,extension,phase,along)
  local u=along or 1;local q=1-u
  local reach=(v.tune.range-4)*extension
  phase=phase or v.phase or 1
  local snapStart,snapEnd=v.tune.vine_snap_start or .76,v.tune.vine_snap_end or .92
  local snap=math.max(0,math.min(1,(phase-snapStart)/(snapEnd-snapStart)))
  snap=snap*snap*(3-2*snap)
  -- The early strand bows on the opposite side of its root-to-tip chord.
  -- A fast late reversal bends the whole strand inward, not just its tip path.
  -- Finish reversing the bend before contact, but keep the tips separated
  -- until they reach the actual meeting point. Scale the snap's lateral bend
  -- with range too, preserving its shape and timing as reach changes.
  local scale=v.tune.range/30
  local tip=(3+reach*1.2)*(1-snap)+18*scale*(1-phase)*snap
  local bend=(3+reach*.4)*(1-snap)+11*scale*extension*snap
  local forward=4+3*q*q*u*reach/3+3*q*u*u*reach*.77+u*u*u*reach
  local lateral=side*(q*q*q*3+3*q*q*u*(3+reach/3*math.tan(math.pi/6))+3*q*u*u*bend+u*u*u*tip)
  return forward*v.dx-lateral*v.dy,forward*v.dy+lateral*v.dx
 end
 local function stop(v)
  if v.retractAge then return end
  v.cast.startupArmorEnded=true
  v.retractAge=0;v.retractFrom=v.progress
  v.cast.bodyEnd=v.cast.age+v.tune.vine_retract+v.tune.recovery
 end
 local function sweetContains(v,target)
  local x=v.x+v.dx*v.tune.range-target.x-target.hurtX
  local y=v.y+v.dy*v.tune.range-target.y-target.hurtY
  return x*x+y*y<=(target.hurtRadius+(v.tune.vine_sweet_padding or 0))^2
 end
 local function hit(w,v,target,x,y,sweet)
  v.sweet=sweet
  v.connected=S.hit(w,v.actor,target,v.recipe,x,y,v.cast,1,v.dx,v.dy,
   {sweet=sweet,stun=sweet and v.tune.vine_stun or nil})
  v.cast.hadHit=v.cast.hadHit or v.connected
  stop(v)
 end
 function V.attach(w)
  w.vines={}
  w.releaseVines=function(a,cast,recipe)
   local tune=S.config(recipe)
   w.vines[#w.vines+1]={actor=a,cast=cast,recipe=recipe,tune=tune,dx=cast.dx,dy=cast.dy,
    x=a.x+a.emitterX,y=a.y+a.emitterY,progress=0,phase=0}
   cast.bodyEnd=cast.age+tune.vine_extend+tune.vine_retract+tune.recovery
  end
  w.stepVines=function(dt)
   for i=#w.vines,1,-1 do
    local v=w.vines[i]
    v.x,v.y=v.actor.x+v.actor.emitterX,v.actor.y+v.actor.emitterY
    if v.actor.attack~=v.cast or v.actor.hp<=0 or v.actor.withdrawn or w.actors[v.actor.id]~=v.actor or w.winner then stop(v) end
    if v.retractAge then
     v.retractAge=v.retractAge+dt
     v.progress=v.retractFrom*math.max(0,1-v.retractAge/v.tune.vine_retract)^2
     if v.progress==0 then table.remove(w.vines,i) end
    else
     local old=v.phase
     local oldDX,oldDY=v.dx,v.dy
     local turn=math.atan2(oldDX*v.cast.dy-oldDY*v.cast.dx,oldDX*v.cast.dx+oldDY*v.cast.dy)
     local nextPhase=math.min(1,old+dt/v.tune.vine_extend)
     -- Sample time, not just forward distance: the late sideways snap is fast.
     local samples=math.max(1,math.ceil((nextPhase-old)*v.tune.vine_extend*1200))
     for sample=1,samples do
      local from=old+(nextPhase-old)*(sample-1)/samples
      local to=old+(nextPhase-old)*sample/samples
      local first,target,contactX,contactY
      for _,side in ipairs({-1,1}) do
       -- Sweep the rotating tips as well as their extension, including during
       -- manual steering. The last snap stays committed to its final angle.
       v.dx,v.dy=Shapes.rotate(oldDX,oldDY,turn*(sample-1)/samples)
       local x,y=V.point(v,side,V.extension(v,from),from)
       v.dx,v.dy=Shapes.rotate(oldDX,oldDY,turn*sample/samples)
       local nx,ny=V.point(v,side,V.extension(v,to),to)
       x,y=x+v.x,y+v.y;nx,ny=nx+v.x,ny+v.y
       local dx,dy=nx-x,ny-y
       -- Flexible aerial vines pass over terrain and obstacles; only a body
       -- contact (or a cancelled cast) starts retraction.
       for _,foe in ipairs(w.actors) do
        if foe.id~=v.actor.id and S.castCanHit(foe,v.cast.id) and foe.hp>0 and B.phaseAmount(foe)<1 then
         local t=S.circleSweep(x,y,dx,dy,foe.x+foe.hurtX,foe.y+foe.hurtY,foe.hurtRadius+v.tune.radius)
         -- Reserve the short closing arc for the actual meeting-point check.
         -- Otherwise the hurtbox rim would intercept every possible sweet hit.
         local closing=t and from+(to-from)*t>=v.tune.vine_closing and sweetContains(v,foe)
         if t and not closing and (not first or t<first) then
          first,target,contactX,contactY=t,foe,x+dx*t,y+dy*t
         end
        end
       end
      end
      if first then
       v.dx,v.dy=Shapes.rotate(oldDX,oldDY,turn*(sample-1+first)/samples)
       v.phase=from+(to-from)*first;v.progress=V.extension(v,v.phase)
       if target then hit(w,v,target,contactX,contactY,false) else stop(v) end
       break
      end
      v.phase=to;v.progress=V.extension(v,to)
     end
     if not v.retractAge and v.progress>=1 then
      for _,target in ipairs(w.actors) do
       if target.id~=v.actor.id and S.castCanHit(target,v.cast.id) and target.hp>0 and B.phaseAmount(target)<1 and sweetContains(v,target) then
        hit(w,v,target,v.x+v.dx*v.tune.range,v.y+v.dy*v.tune.range,true)
       end
      end
      stop(v)
     end
    end
   end
  end
 end
 function V.draw(v,x,y)
  local g=love.graphics
  local function pixel(px,py,size)
   g.rectangle('fill',math.floor(x+px+.5)-math.floor(size/2),math.floor(y+py+.5)-math.floor(size/2),size,size)
  end
  for _,side in ipairs({-1,1}) do
   local samples=math.max(1,math.ceil(v.progress*v.tune.range*3))
   for layer=1,2 do
    if layer==1 then g.setColor(.13,.35,.13,1) else g.setColor(.43,.73,.22,1) end
    for i=0,samples do local px,py=V.point(v,side,v.progress,v.phase,i/samples);pixel(px,py,layer==1 and 3 or 1) end
   end
   local px,py=V.point(v,side,v.progress)
   g.setColor(.12,.32,.12,1)
   for ix=-2,2 do for iy=-2,2 do if ix*ix+iy*iy<=5 then pixel(px+ix,py+iy,1) end end end
   if v.sweet and v.connected then g.setColor(.9,1,.54,1) else g.setColor(.55,.85,.28,1) end
   pixel(px,py,3)
   g.setColor(.8,.95,.45,1);pixel(px-1,py-1,1)
  end
 end
 return V
end
