local Font=require("src.ui.game3.frlg_font")
local BagChrome=require("src.ui.game3.bag_chrome")
local BattleUI=require("src.core.game3.battle.ui")
local BallOpen=require("src.core.game3.battle.ball_open")
local Dex=require("src.core.game3.dex")
local PokedexChrome=require("src.ui.game3.pokedex_chrome")
local g=love.graphics
local V={}
local moods={grazing="Wandering",pacing="Enraged",pawing="Winding up",charging="Charging!",
  winded="Catching its breath",seeking="Following bait",eating="Eating",fleeing="Fleeing!"}
local function bit(x,y,w,h) g.rectangle("fill",math.floor(x+.5),math.floor(y+.5),w,h) end
local function lure(x,y,bait)
  if bait then
    g.setColor(.32,.20,.12);bit(x-3,y-3,6,3)
    g.setColor(.89,.61,.29);bit(x-2,y-4,4,2);bit(x-3,y-2,2,1)
    g.setColor(.41,.71,.30);bit(x+1,y-5,2,1)
  else
    g.setColor(.29,.32,.37);bit(x-3,y-3,6,3)
    g.setColor(.62,.65,.68);bit(x-2,y-4,4,3)
    g.setColor(.85,.86,.82);bit(x-1,y-4,2,1)
  end
end
function V.props(p,time,add,top)
  if p.aim then
    local t=p.aim
    add(t.x,t.y,function(x,y)
      for i=0,7 do
        local angle=i*math.pi/4
        local dx,dy=math.cos(angle)*6,math.sin(angle)*3
        g.setColor(.16,.20,.18);bit(x+dx-1,y+dy-1,3,3)
        if t.invalid then g.setColor(1,.27,.23)
        elseif t.kind=="bait" then g.setColor(.84,1,.52)
        elseif t.kind=="ball" then g.setColor(1,.86,.36)
        else g.setColor(.71,.87,1) end
        bit(x+dx,y+dy,1,1)
      end
      bit(x,y,1,1)
    end,top)
  end
  for _,bait in ipairs(p.baits)do add(bait.x,bait.y,function(x,y)lure(x,y,true)end) end
  for _,t in ipairs(p.throws) do
    local u=math.min(1,t.age/t.duration)
    local x,y=t.fromX+(t.x-t.fromX)*u,t.fromY+(t.y-t.fromY)*u
    local lift=10*(1-u)+14*math.sin(math.pi*u)
    add(x,y,function(sx,sy)
      if t.kind=="ball" then
        local img,quad=BattleUI.ballQuad(BallOpen.ballIdForItem(5),0)
        if img then
          g.setColor(1,1,1);g.draw(img,quad,sx,sy-lift-3,u*math.pi*2,.7,.7,8,8)
        end
      else lure(sx,sy-lift,t.kind=="bait") end
    end,y+8)
  end
  if p.contact then
    local hit=p.contact
    local age=time-hit.at
    if age<.09 then
      add(hit.x,hit.y,function(x,y)
        local radius=4+math.floor(age*45)
        g.setColor(1,.94,.69,1-age/.09)
        for i=0,7 do
          local angle=i*math.pi/4
          bit(x+math.cos(angle)*radius,y-4+math.sin(angle)*radius,2,2)
        end
      end,top)
    end
  end
end
function V.actors(s,add,lib)
  local w,p=s.world,s.safari.pilot
  local b=w.actors[2]
  V.props(p,w.time,add,w.h+1)
  if s.wildIntro or s.introPrompt or s.outcome then return end
  local angry=p.phase=="pawing" or p.phase=="charging"
  local alert=p.alertAt and w.time-p.alertAt<.75
  local awareness=alert or angry or p.phase=="winded"
  local caught=p.aim and not p.escaped and Dex.isCaught(s.game.session.dex,s.foe.species)
  if awareness or caught then
    local h=lib.bodies[tostring(b.species)].idle_height
    add(b.x,b.y,function(x,y)
      y=y-h-4+math.sin(w.time*5)
      if alert then
        g.setColor(.18,.15,.14);bit(x-3,y-10,7,13);g.setColor(1,.93,.58);bit(x-1,y-9,3,7);bit(x-1,y,3,2)
      elseif angry then
        g.setColor(.29,.18,.16);bit(x-2,y-7,5,10);g.setColor(1,.68,.22);bit(x-1,y-6,3,5);bit(x-1,y,3,2)
      elseif p.phase=="winded" then
        g.setColor(.89,.96,1);bit(x-2,y-3,2,3);bit(x+2,y-5,2,3)
      end
      if caught then PokedexChrome.drawCaughtMarker(math.floor(x+.5)+(awareness and 9 or -4),math.floor(y+.5)-8) end
    end,b.y+14)
  end
end
local function meter(x,y,label,value,r,gc,b)
  Font.draw(label,x,y,{small=true,colors=Font.COLOR.WHITE})
  local bx=x+39
  g.setColor(.28,.32,.32);bit(bx,y+5,58,5)
  g.setColor(r,gc,b);bit(bx+1,y+6,math.floor(56*value/100+.5),3)
end

local function drawOdds(s,pilot)
  local p=s.safari.pilot
  local catch="Catch "..pilot.catchPercent(p).."%"
  local flee=not p.alerted and "Unaware" or p.phase=="fleeing" and "Fleeing!" or "Flee "..pilot.fleePercent(p).."%"
  local fx=8+Font.measure(catch,{small=true})+8
  local cx=fx+Font.measure(flee,{small=true})+9
  local width=math.max(108,cx+7)
  s.hud:mark(3,3,width,43)
  g.setColor(.07,.12,.12,.86);g.rectangle("fill",3,3,width,43,3)
  meter(8,3,"Anger",p.anger,.99,.50,.28)
  meter(8,16,"Interest",p.interest,.44,.83,.62)
  Font.draw(catch,8,30,{small=true,colors=Font.COLOR.WHITE})
  Font.draw(flee,fx,30,{small=true,colors=Font.COLOR.WHITE})
  if not p.alerted or p.phase=="fleeing" then return end
  -- A full ring is a fresh interval. Its last second glows amber.
  local fraction=math.min(1,math.max(0,p.checkIn/p.checkInterval))
  for i=0,15 do
    local angle=-math.pi*.5+i*math.pi/8
    if i>=math.ceil(16*fraction) then g.setColor(.29,.33,.33)
    elseif p.checkIn<=1 then g.setColor(1,.68,.28)
    else g.setColor(.88,.94,.83) end
    bit(cx+5*math.cos(angle),37+5*math.sin(angle),1,1)
  end
end
function V.hud(s,width,height,controls,pilot)
  local p=s.safari.pilot
  local slots={}
  local kinds={"bait","rock","sneak","ball"}
  for i,name in ipairs({"Bait","Rock","Sneak","Ball"}) do
    local kind=kinds[i]
    local cooldown=math.max(0,(p.readyAt[kind] or 0)-s.world.time)
    local active=kind=="sneak" and p.sneaking or p.aim and p.aim.kind==kind
    slots[i]={name=name,cooldown=cooldown,fraction=cooldown/pilot.throwCooldown,
      charge=0,active=active,held=active,usable=cooldown==0 and not (p.dash or p.knockedDown or p.pendingCatch)
        and (kind=="sneak" or not p.aim or active)}
  end
  controls.drawMoves(s,s.world.actors[1],width,slots)
  drawOdds(s,pilot)
  local mood=moods[p.phase]
  local note=s.notice and s.age<(s.noticeUntil or 0) and s.notice
  local icons=controls.bindings.icons
  local label={note or s.enemyName.." - "..mood}
  if p.aim and not note then
    if s.keyboard then
      label={}
      for _,id in ipairs({"key_i","key_j","key_k","key_l"}) do
        label[#label+1]=icons.action(id,true,true)
        label[#label+1]=" "
      end
    else label={icons.get("rightaxis")} end
    label[#label+1]=" Aim, release to throw"
  end
  local size=icons.width(label)+9
  s.hud:mark(3,height-19,size,16)
  g.setColor(.07,.12,.12,.82);g.rectangle("fill",3,height-19,size,16,3)
  icons.line(label,7,height-19,nil,Font.COLOR.WHITE)
  local count="x"..s.safari.balls
  local bw=Font.measure(count,{small=true})+28
  s.hud:mark(width-bw-3,height-22,bw,19)
  g.setColor(.07,.12,.12,.82);g.rectangle("fill",width-bw-3,height-22,bw,19,3)
  g.setColor(1,1,1);BagChrome.drawItemIcon(5,width-bw-3,height-25)
  Font.draw(count,width-bw+20,height-21,{small=true,colors=Font.COLOR.WHITE})
end
return V
