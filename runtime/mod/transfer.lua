-- A presentation clock. The encounter returns before stepping any combat
-- systems while a transfer is active, including between recall and send-out.
local T={}
T.ink={1,.97,.69}
local function clamp(t) return math.max(0,math.min(1,t)) end
local function ease(t) t=clamp(t); return t*t*(3-2*t) end

-- A shared throw can have several participants. They use the same
-- clock, pose, cry cue and beam as a single trainer's throw.
function T.sequence(actors,mode,delay)
  local members={}
  for _,a in ipairs(actors) do members[a]=true end
  return {actors=actors,members=members,mode=mode,time=-(delay or 0),
    duration=mode=="send" and .9 or .7}
end

function T.start(s,actor,trainer,mode,done,delay)
  assert(trainer and not s.transfer,"Overlapping Pokemon transfers")
  s.transfer=T.sequence({actor},mode,delay)
  s.transfer.actor,s.transfer.trainer,s.transfer.done=actor,trainer,done
  s.attack,s.dodge=nil,nil
  -- Combat is frozen during transfer, so the next cast ID is the first
  -- move that can affect this appearance (also for a returning teammate).
  if mode=="send" then actor.firstIncomingCast=s.world.nextAttack end
  actor.withdrawn=nil
end

function T.advance(s,dt)
  local transfer=s.transfer
  transfer.time=transfer.time+dt
  if transfer.mode=='send' and not transfer.cried and transfer.time>=transfer.duration*.65 then
    transfer.cried=true
    if s.audio then
      for _,actor in ipairs(transfer.actors) do s.audio:cry(actor,'send') end
    end
  end
  return transfer.time>=transfer.duration
end

function T.update(s,dt)
  local transfer=s.transfer
  if not T.advance(s,dt) then return end
  transfer.actor.withdrawn=transfer.mode=="recall"
  if transfer.mode=="send" and s.shinyAppearance then s.shinyAppearance.start(s,transfer.actor) end
  s.transfer=nil
  if transfer.done then transfer.done() end
end

function T.progress(transfer)
  local t=clamp(transfer.time/transfer.duration)
  return transfer.mode=="send" and t or 1-t
end

function T.pose(transfer)
  local t=T.progress(transfer)
  return {
    alpha=t>=.45 and 1 or 0,
    scale=.12+.88*ease((t-.45)/.20),
    tint=1-ease((t-.65)/.35),
    flash=t>=.4 and math.sin(math.pi*clamp((t-.4)/.6)) or 0,
  }
end

-- The control point bends the arc above the endpoints and slightly sideways
-- on vertical throws. Endpoints always follow actual trainer/sprite positions.
function T.point(ax,ay,bx,by,t)
  local dx,dy=bx-ax,by-ay
  local lift=math.min(44,12+math.sqrt(dx*dx+dy*dy)*.20)
  local cx,cy=(ax+bx)/2+dy*.18,(ay+by)/2-lift
  local u=1-t
  return u*u*ax+2*u*t*cx+t*t*bx,u*u*ay+2*u*t*cy+t*t*by
end

function T.drawBeam(transfer,ax,ay,bx,by)
  if transfer.time<0 then return end
  local t=T.progress(transfer)
  if t>.58 then return end
  local head=math.min(1,t/.45)
  local tail=transfer.mode=="send" and math.max(0,head-.35) or math.min(1,head+.35)
  local fade=1-ease((t-.45)/.13)
  local g=love.graphics
  g.push("all")
  g.setLineStyle("rough")
  g.setBlendMode("add")
  for _,layer in ipairs({{width=8,alpha=.10},{width=4,alpha=.3},{width=1,alpha=.95}}) do
    g.setLineWidth(layer.width)
    for i=1,20 do
      local start=tail+(head-tail)*(i-1)/20
      local finish=tail+(head-tail)*i/20
      local x1,y1=T.point(ax,ay,bx,by,start)
      local x2,y2=T.point(ax,ay,bx,by,finish)
      g.setColor(1,.94,.55,layer.alpha*fade*i/20)
      g.line(x1,y1,x2,y2)
    end
  end
  local x,y=T.point(ax,ay,bx,by,head)
  g.setColor(1,.92,.45,.20*fade); g.circle("fill",x,y,6)
  g.setColor(1,.98,.80,fade); g.circle("fill",x,y,2)
  g.pop()
end

function T.drawFlash(pose,x,y,radius)
  if pose.flash<=0 then return end
  local g=love.graphics
  g.push("all")
  g.setBlendMode("add")
  local size=radius*(.6+.6*pose.flash)
  for i=4,1,-1 do
    g.setColor(1,.93,.55,.09*pose.flash)
    g.circle("fill",x,y,size*i/4)
  end
  g.setColor(1,.97,.72,.65*pose.flash)
  g.setLineWidth(1)
  g.ellipse("line",x,y+radius*.55,size,size*.35)
  for i=0,7 do
    local angle=i*math.pi/4
    local dx,dy=math.cos(angle),math.sin(angle)
    g.line(x+dx*size*.75,y+dy*size*.75,x+dx*size*1.25,y+dy*size*1.25)
  end
  g.pop()
end
return T
