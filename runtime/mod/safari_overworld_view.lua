local Font=require('src.ui.game3.frlg_font')
local Bag=require('src.ui.game3.bag_chrome')
local GameViewport=require('src.render.GameViewport')
local BattleUI=require('src.core.game3.battle.ui')
local BallOpen=require('src.core.game3.battle.ball_open')
local Collision=require('src.core.game3.collision')
local FieldEffects=require('src.core.game3.field_effects')
local Player=require('src.core.game3.player')
local Dex=require('src.core.game3.dex')
local PokedexChrome=require('src.ui.game3.pokedex_chrome')
local g=love.graphics
return function(library,body,props,controls,water)
  local V={}
  local function bit(x,y,w,h) g.rectangle('fill',math.floor(x+.5),math.floor(y+.5),w,h) end
  local function eye(x,y,opacity)
    if opacity<=0 then return end
    g.setColor(.14,.12,.19,opacity)
    bit(x-4,y-2,9,3);bit(x-2,y-3,5,5);bit(x-5,y-1,11,1)
    g.setColor(1,.99,.86,opacity);bit(x-3,y-1,7,1);bit(x-2,y-2,5,3)
    g.setColor(.2,.28,.37,opacity);bit(x-1,y-2,2,3)
  end
  local function question(x,top,age)
    local sheet=FieldEffects.loadSheet('emoticons',16,16,15)
    -- FireRed's question bubble opens over two four-frame poses.
    local quad=sheet and sheet.quads[12+math.min(2,math.floor(age*15))]
    if quad then
      g.setColor(1,1,1,1)
      g.draw(sheet.image,quad,x-8,top-14)
    else
      g.setColor(.2,.15,.13);bit(x-4,top-8,9,10)
      Font.draw('?',x-2,top-12,{small=true,colors=Font.COLOR.WHITE})
    end
  end
  function V.collect(s,list,W)
    for _,actor in ipairs(list) do
      if actor.kind=='player' then actor.crouch=s.sneak and not Player.surfing and not Player.biking end
    end
    local function add(x,y,paint,sortY)
      if W.offscreen(s.camera,x,y)>45 then return end
      table.insert(list,{kind='fighter',i=#list+1,x=x-8,y=(sortY and math.min(sortY,y+32) or y)-8,
        elevation=Collision.elevationAt(math.floor(x/16),math.floor(y/16)),
        draw=function(_,cx,cy) g.push('all');paint(math.floor(x-cx+.5),math.floor(y-cy+.5));g.pop() end})
    end
    local p=s.population
    for _,a in ipairs(p.animals) do
      add(a.x,a.y,function(x,y)
        if a.phase=='capture' and s.capture and s.capture.actor==a then
          local cap=s.capture
          local img,quad=BattleUI.ballQuad(BallOpen.ballIdForItem(5),0)
          local phase=(cap.age-.48)%.72
          local rot=cap.age>.48 and phase<.24 and .32*math.sin(phase*2*math.pi/.24) or 0
          if img then g.setColor(1,1,1);g.draw(img,quad,x,y-3,rot,.8,.8,8,8) end
          return
        end
        local dir=math.floor(2-a.heading/(math.pi/4)+.5)%8
        local look=a.investigation
        local bob=a.phase=='eating' and not look and math.floor(math.sin(s.age*8)+.5) or 0
        local shape=library.bodies[tostring(a.dex)]
        local lift=look and math.floor(2*math.min(1,look.age/.10,(W.lookDuration-look.age)/.12)+.5) or 0
        local alpha=math.max(0,1-(a.fleeFade or 0)/W.fleeFadeDuration)
        if alpha<=0 then return end
        local clip=string.format('body.%03d.%02d',a.dex,a.walking and 0 or 7)
        local line
        g.push('all')
        if a.biome=='water' then
          line=y+water.surface(shape,1,1,dir)
          bob=bob+water.dip(shape,1,1,s.age,a.dex,dir)
          water.clip(x,line)
        end
        if lift>0 then
          g.translate(0,y+bob)
          g.scale(1,1+lift/math.max(1,shape.idle_height))
          g.translate(0,-y-bob)
        end
        body(clip,dir,s.age+a.id*.23,x,y+bob,alpha,a.shiny)
        g.pop()
        if line then water.wave(x,line,shape.idle_width,s.age,alpha) end
        local top=y+bob-(shape.idle_height or 16)-3-lift
        local notice=(a.notice or 0)>0
        local showEye=not a.spotted and a.phase~='flee' and a.alert>0
        if notice then
          local opacity=math.min(1,a.notice*2)
          g.setColor(.2,.15,.13,opacity);bit(x-4,top-8,9,9)
          if a.sign=='sound' then g.setColor(.75,.92,1,opacity)
          else g.setColor(1,.95,.67,opacity) end
          bit(x-1,top-7,3,4)
          bit(x,top-2,2,1)
        elseif look then question(x,top,look.age)
        elseif showEye then eye(x,top-2,a.alert/100) end
        if s.aim and not s.capture and Dex.isCaught(s.session.dex,a.mon.species) then
          PokedexChrome.drawCaughtMarker(x+((notice or look or showEye) and 9 or -4),top-9)
        end
      end)
    end
    props({baits=p.baits,aim=not s.capture and s.aim,throws=s.capture and {} or s.throws,
      contact=not s.capture and s.contact},s.age,add,s.habitat.h*16)
  end
  local kinds={'bait','rock','sneak','ball'}
  function V.hud(s,v,timeLeft)
    local pw,ph=GameViewport.pixelDimensions()
    local fit=math.min(pw/320,ph/200)
    local scale=fit>=1 and math.floor(fit) or math.min(1,pw/240,ph/160)
    local width,height=math.ceil(pw/scale),math.ceil(ph/scale)
    g.push('all');g.origin();g.scale(scale*v.width/pw,scale*v.height/ph)
    local slots={}
    for i,title in ipairs({'Bait','Rock','Sneak','Ball'}) do
      local k=kinds[i]
      local on=k=='sneak' and s.sneak or s.aim and s.aim.kind==k
      local cd=math.max(0,(s.ready[k] or 0)-s.clock)
      slots[i]={name=title,held=on,active=on,cooldown=cd,fraction=cd/2,charge=0,
        usable=cd==0 and not s.capture and (not s.aim or on or k=='sneak')}
    end
    controls.drawMoves(s,nil,width,slots)
    local count='x'..s.session.safari.balls..'   '..timeLeft
    local left=width-32-Font.measure(count,{small=true})
    g.setColor(.07,.12,.12,.82);g.rectangle('fill',left,height-22,width-left-3,19,3)
    g.setColor(1,1,1);Bag.drawItemIcon(5,left,height-25)
    Font.draw(count,left+23,height-21,{small=true,colors=Font.COLOR.WHITE})
    local note=s.notice and s.age<s.noticeUntil and s.notice or s.aim and
      (s.aim.invalid and 'Choose open ground or water' or (s.keyboard and 'IJKL' or 'Right stick')..' to aim - release to throw')
    if note then
      local noteWidth=Font.measure(note,{small=true})+9
      local y=height-(noteWidth+6>left and 40 or 19)
      g.setColor(.07,.12,.12,.82);g.rectangle('fill',3,y,noteWidth,16,3)
      Font.draw(note,7,y,{small=true,colors=Font.COLOR.WHITE})
    end
    g.pop()
  end
  return V
end
