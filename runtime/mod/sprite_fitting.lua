-- Precomputed silhouette offsets only. No image reads, actor movement or hitbox
-- changes at runtime. Additional wall/body sweeps constrain the visual foot root.
return function(K)
 local S,P,Shapes=K.sim,K.poses,K.combat_shapes
 local F={}
 local edges=setmetatable({},{__mode='k'})
 local function smooth(t)t=math.max(0,math.min(1,t));return t*t*(3-2*t)end
 local function frameFor(w,cast,clip,facing,age)
  local c={};for k,v in pairs(cast)do c[k]=v end;c.age=age
  local actor={hp=1,sleep=0,hurt=0,statuses={},facing=facing,attack=c}
  local _,poseAge=P.select(actor,w.library,{[clip.id]=clip})
  local _,index=P.frameAt(clip,facing,poseAge,w.library.timebase.seconds_per_tick,false)
  return index
 end
 function F.windows(w,cast,clip,facing)
  local cached=edges[cast]
  if cached and cached[facing] then return cached[facing] end
  local r=w.library.moves[cast.key];local t=S.config(r)
  local active,count,interval=Shapes.contactTiming(w,cast,t)
  local projectileFinish=t.revision=='comet'
  if projectileFinish then count=math.min(count,2)end
  local list={};local blend=r.sprite_fit.blend_seconds
  for i=0,count-1 do
   local start=cast.release+i*interval
   local finish=start+(i<count-1 and math.min(active,interval) or active)
   local before=i==0 and start or math.max(0,interval-math.min(active,interval))/2
   local after=i<count-1 and math.max(0,interval-active)/2 or t.recovery
   if projectileFinish and i==count-1 then after=math.min(after,math.max(0,interval-active)/2)end
   list[#list+1]={start=start,finish=finish,lead=math.min(blend,before),tail=math.min(blend,after),
    first=frameFor(w,cast,clip,facing,start+1e-8),last=frameFor(w,cast,clip,facing,finish-1e-8)}
  end
  cached=cached or {};cached[facing]=list;edges[cast]=cached
  return list
 end
 local function sample(profile,index,facing,dx,dy,step)
  local values=assert(profile[index],'Missing fitted frame '..index)
  local d=S.dirs[facing+1]
  local delta=math.atan2(d[1]*dy-d[2]*dx,d[1]*dx+d[2]*dy)
  local at=math.max(1,math.min(#values,3+delta/step))
  local low=math.floor(at);local high=math.min(#values,low+1)
  return values[low]+(values[high]-values[low])*(at-low)
 end
 function F.correction(w,a,clip,facing,poseAge)
  local c=a.attack
  if not c or c.oStopped or a.hp<=0 or a.hurt>0 or a.sleep>0 or a.withdrawn then return 0 end
  if c.megaCharge and not c.released then return 0 end
  local r=w.library.moves[c.key];local fit=r.sprite_fit
  if not fit or clip.id~=r.body_clip or fit.disabled_directions and fit.disabled_directions[facing+1] then return 0 end
  local profile=fit.directions[facing+1]
  local size=a.mistyScale or 1
  local extra=0
  if size~=1 then
   assert(size>0 and fit.front_edge_px,'Scaled contact fitting requires its offline front edge')
   extra=fit.front_edge_px*(1/size-1)
  end
  local function correction(index)
   local value=sample(profile,index,facing,c.dx,c.dy,fit.angle_step)
   if c.contactReach then value=value+(c.contactReach-S.config(r).range)/size end
   return value+extra
  end
  local _,current=P.frameAt(clip,facing,poseAge,w.library.timebase.seconds_per_tick,false)
  for _,span in ipairs(F.windows(w,c,clip,facing))do
   local age=c.age
   if age>=span.start and age<span.finish then
    return correction(current)
   elseif span.lead>0 and age>=span.start-span.lead and age<span.start then
    return correction(span.first)*smooth((age-span.start+span.lead)/span.lead)
   elseif span.tail>0 and age>=span.finish and age<span.finish+span.tail then
    return correction(span.last)*(1-smooth((age-span.finish)/span.tail))
   end
  end
  return 0
 end
 function F.offset(w,a,clip,facing,poseAge)
  local c=a.attack;local r=c and w.library.moves[c.key]
  if not r or c.oStopped or not r.sprite_fit or clip.id~=r.body_clip or a.hp<=0 or a.hurt>0 or a.sleep>0 or a.withdrawn
      or r.sprite_fit.disabled_directions and r.sprite_fit.disabled_directions[facing+1] then return 0,0 end
  local amount=F.correction(w,a,clip,facing,poseAge)
  local size=a.mistyScale or 1
  if math.abs(amount)<1e-7 and size==1 then return 0,0 end
  local frame=P.frameAt(clip,facing,poseAge,w.library.timebase.seconds_per_tick,false)
  local scale=P.bodyOffsetScale(a,w.library,clip,facing)
  local ox,oy=frame.offset[1]*scale,frame.offset[2]*scale
  local dx,dy=ox+c.dx*amount,oy+c.dy*amount
  -- Clamp the ACTUAL rendered foot displacement. view.lua scales around the
  -- stationary actor foot; native body offsets and fitting both share it.
  if size~=1 then dx,dy=dx*size,dy*size end
  local stop=S.wallTime(w,a.x,a.y,dx,dy,a.r)
  local function body(b)
   if (a.x-b.x)*dx+(a.y-b.y)*dy>=0 then return end
   local hit=S.circleSweep(a.x,a.y,dx,dy,b.x,b.y,a.r+b.r)
   if hit and (not stop or hit<stop)then stop=hit end
  end
  for _,b in ipairs(w.solidBodies or {})do if not b.breakable and not b.trainerCrossing then body(b)end end
  for _,b in ipairs(w.actors)do if b~=a and b.hp>0 and not b.withdrawn then body(b)end end
  if stop then
   local fraction=math.max(0,stop-.05/math.max(.01,math.sqrt(dx*dx+dy*dy)))
   dx,dy=dx*fraction,dy*fraction
  end
  if size~=1 then return dx/size-ox,dy/size-oy end
  return dx-ox,dy-oy -- Preserve the size-1 arithmetic path exactly.
 end
 return F
end
