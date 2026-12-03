-- Shared portrait-panel meters. Presentation only: no HP/stamina writes.
local Style=...
local Chrome=require('src.ui.game3.battle_chrome')
local M={width=68,hpHeight=7,staminaHeight=5,gap=1}
M.height=M.hpHeight+M.gap+M.staminaHeight
M.__index=M
local g=love.graphics
local colors={
 green={{48/255,200/255,96/255},{112/255,248/255,168/255}},
 yellow={{248/255,184/255,0},{248/255,232/255,112/255}},
 red={{240/255,80/255,64/255},{248/255,152/255,136/255}},
 stamina={{72/255,160/255,216/255},{152/255,224/255,248/255}},
}
local function ratio(value,maximum)return math.max(0,math.min(1,(value or 0)/math.max(1,maximum)))end
local function approach(value,target,dt,rate)
 local nextValue=value+(target-value)*(1-math.exp(-rate*dt))
 return math.abs(nextValue-target)<.002 and target or nextValue
end
local function meter(value)return {value=value,trail=value,target=value,hold=0}end
local function updateMeter(m,target,dt)
 if target<m.target-.00001 then m.trail=math.max(m.trail,m.value);m.hold=.08 end
 m.target=target;m.value=approach(m.value,target,dt,16)
 if target>=m.trail then m.trail=m.value;m.hold=0
 else
  local held=math.min(dt,m.hold);m.hold=m.hold-held
  m.trail=math.max(m.value,approach(m.trail,target,dt-held,9))
 end
end
function M.new(s)
 local self=setmetatable({s=s,states=setmetatable({},{__mode='k'}),lastAge=s.age},M)
 self:update(0)
 return self
end
function M:state(a)
 local st=self.states[a]
 if not st or st.species~=a.species then
  st={species=a.species,hp=meter(ratio(a.hp,a.maxHP)),stamina=meter(ratio(a.stamina,a.maxStamina or 100)),alpha=1}
  self.states[a]=st
 end
 return st
end
function M:update(dt)
 -- The shared presentation clock freezes through manual pause and hit lag;
 -- slowed selection also slows the meter interpolation. Drawing never ticks it.
 dt=dt or math.max(0,self.s.age-self.lastAge);self.lastAge=self.s.age
 local w=self.s.world
 for _,a in ipairs(w.actors)do
  local st=self:state(a)
  updateMeter(st.hp,ratio(a.hp,a.maxHP),dt)
  updateMeter(st.stamina,ratio(a.stamina,a.maxStamina or 100),dt)

 end
end
local function drawMeter(x,y,w,h,m,key,alpha)
 g.setColor(Style.ink);Style.shape(x,y,w,h,{3,2,3,2})
 g.setColor(.94,.96,.83,alpha);Style.shape(x+1,y+1,w-2,h-2,{2,1,2,1})
 local left,inner=x+2,w-4
 g.setColor(.25,.30,.28,alpha);g.rectangle('fill',left,y+2,inner,h-4)
 local fill=math.min(inner,math.max(m.value>0 and 1 or 0,math.floor(m.value*inner+.5)))
 local tail=math.min(inner,math.floor(m.trail*inner+.5));local c=colors[key]
 if tail>fill then g.setColor(.88,.89,.70,alpha);g.rectangle('fill',left+fill,y+2,tail-fill,h-4)end
 if fill>0 then
  g.setColor(c[1][1],c[1][2],c[1][3],alpha);g.rectangle('fill',left,y+2,fill,h-4)
  g.setColor(c[2][1],c[2][2],c[2][3],alpha);g.rectangle('fill',left,y+2,fill,1)
 end
end
function M:draw(a,x,y,width)
 width=width or M.width
 if a.id==1 then self.s.staminaHud={x=x,y=y+M.hpHeight+M.gap,w=width,h=M.staminaHeight}end
 local st=self:state(a)
 g.setColor(Style.ink);Style.shape(x,y,13,M.height,{3,0,3,0})
 Style.label('HP',x+3,y+1);Style.label('SP',x+3,y+M.hpHeight+M.gap)
 drawMeter(x+12,y,width-12,M.hpHeight,st.hp,Chrome.hpColor(a.hp,a.maxHP),st.alpha)
 drawMeter(x+12,y+M.hpHeight+M.gap,width-12,M.staminaHeight,st.stamina,'stamina',st.alpha)
 if a.statuses.recovery_lock then
  -- Same blue fill; a tiny stationary notch signals blocked regeneration.
  g.setColor(.84,.96,1,st.alpha)
  g.rectangle('fill',x+width-4,y+M.hpHeight+M.gap+1,1,M.staminaHeight-2)
 end
end
return M
