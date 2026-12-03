-- Field-space version of FireRed's two ShinySparkle callbacks. The atlas is the
-- imported GOLD_STARS: one 16px wish star followed by the two 8px mini stars.
return function(mod)
 local S={}
 local sheet,quads
 function S.start(s,a,delay)
  if not a.shiny then return end
  s.shinyEntries=s.shinyEntries or {}
  s.shinyEntries[a]={time=-(delay or 0)}
 end
 function S.update(s,dt)
  if not s.shinyEntries then return end
  local chime
  for a,e in pairs(s.shinyEntries)do
   e.time=e.time+dt
   if s.world.actors[a.id]~=a or a.withdrawn or a.hp<=0 or e.time>=38/60 then
    s.shinyEntries[a]=nil
   elseif e.time>=0 and not e.sounded then
    e.sounded=true
    -- Simultaneous reveals each get their stars, without stacking the sound.
    if not chime or a.id<chime.id then chime=a end
   end
  end
  if chime then s.audio:cue('shiny_appearance',chime,{role='shiny',gain=.32,priority=5,follow=true})end
  if not next(s.shinyEntries)then s.shinyEntries=nil end
 end
 function S.draw(s,a,x,y,width,height,alpha)
  local e=s.shinyEntries and s.shinyEntries[a]
  if not e or e.time<0 then return end
  local g=love.graphics
  if not sheet then
   sheet=mod.assets:image('assets/shiny-stars.png')
   sheet:setFilter('nearest','nearest')
   quads={g.newQuad(0,0,16,16,sheet:getDimensions()),g.newQuad(0,16,8,8,sheet:getDimensions()),g.newQuad(8,16,8,8,sheet:getDimensions())}
  end
  local frame=math.floor(e.time*60)
  local radius=math.max(12,math.min(32,math.max(width,height)*.5+4))
  g.push('all');g.setColor(1,1,1,alpha)
  for burst=0,4 do
   local t=frame-4*burst
   local q=quads[burst==0 and 1 or burst<4 and 2 or 3]
   local half=burst==0 and 8 or 4
   local function star(dx,dy)
    g.draw(sheet,q,math.floor(x+dx+.5)-half,math.floor(y+dy+.5)-half)
   end
   if t>=0 and t*12<256 then
    local angle=t*12*math.pi/128
    star(radius*math.sin(angle),radius*math.cos(angle))
   end
   if t>=4 and t<=15 then
    local d=(-32+(t-3)*5)*radius/24
    star(d,-d)
   end
  end
  g.pop()
 end
 return S
end
