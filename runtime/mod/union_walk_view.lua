-- Draw the native under/over atlases and two walking sprites directly.
-- The live field renderer would also update the story location and NPCs.
local Client=require("src.online.Client")
local Connections=require("src.core.game3.connections")
local Tiles=require("src.core.game3.tileset_native")
local FieldView=require("src.core.game3.field_view")
local Objects=require("src.core.game3.objects")
local Sprites=require("src.core.game3.ow_sprites")
local Font=require("src.ui.game3.frlg_font")
local g=love.graphics
-- Player.jumpSpriteY's high arc, sampled from distance to the landing.
-- Keep the camera, collision and sprite sort point on the ground.
local arc={-4,-6,-8,-10,-11,-12,-12,-12,-11,-10,-9,-8,-6,-4,0,0}
local function lift(p)
  if not p.jumping then return 0 end
  local left=math.abs((p.tx or p.x)*16-p.px)+math.abs((p.ty or p.y)*16-p.py)
  return arc[math.ceil((32-left)/2)] or 0
end
local function text(label,x,y)
  Font.draw(label,x,y,{colors=Font.COLOR.WHITE,small=true})
end
local function panel(x,y,width,height)
  g.setColor(.04,.12,.20,.91)
  g.rectangle("fill",x,y,width,height,3,3)
end
local function labelWidth(label)
  return Font.measure(label,{small=true})+12
end

return function(w,game,seat)
  local own=Sprites.playerGraphicsId(game,{})
  local other,partner
  for _,m in ipairs(Client.plaza().members) do
    if m.slot==12-seat then
      partner={session=m.avatar}
      other=Sprites.playerGraphicsId(partner,{})
    end
  end
  local function avatar(p)
    if not w.journey then return p==w.me and own or other end
    return Sprites.playerGraphicsId(p==w.me and game or partner,{surfing=w.area.surfing,biking=w.bike})
  end
  local function elevation(x,y)
    local area=w.area
    if area.locate then area,x,y=area.locate(x,y) end
    return area and area.layout:elevAt(x,y) or 3
  end
  local function addTrainer(list,p)
    local actor={kind="npc",x=p.px,y=p.py,i=#list+1,elevation=elevation(p.x,p.y),
      oamPriority=p.jumping and 1 or nil}
    function actor.draw(_,cx,cy)
      local phase=(p.px+p.py)%16
      local stride=phase>=4 and phase<=12
      local running=p.frames==8 and (p==w.me or p.moving)
      Sprites.draw(avatar(p),p.px,p.py+lift(p),cx,cy,p.facing or p.face,stride,p.stepFlip,
        running and {running=stride and 1 or 0} or nil)
    end
    list[#list+1]=actor
  end
  local function tag(cx,cy,width,height)
    g.push("all")
    local a,b=w.me,w.peer
    -- Pin the partner label to the edge when the cameras separate.
    local size=labelWidth(w.name)
    local x,y=b.px+8-cx,b.py+lift(b)-10-cy
    local lx=math.max(3,math.min(width-size-3,math.floor(x-size/2)))
    local ly=math.max(4,math.min(height-18,y-14))
    if ly<24 and (lx<126 or lx+size>width-85) then ly=24 end
    -- Place the tag below a nearby partner if it would cover our trainer.
    local below=lx<a.px-cx+16 and lx+size>a.px-cx and ly<a.py-cy+16 and ly+17>a.py-cy-8
    if below then ly=b.py+lift(b)-cy+21 end
    panel(lx,ly,size,14)
    text(w.name,lx+6,ly-1)
    g.setColor(.35,1,.75,1)
    if x<0 or x>=width or b.py-cy<0 or b.py-cy>=height then
      local angle=math.atan2(b.py-a.py,b.px-a.px)
      g.push()
      g.translate(lx+size/2,ly+7)
      g.rotate(angle)
      g.translate(math.min(size/2/math.abs(math.cos(angle)),7/math.abs(math.sin(angle))),0)
      g.polygon("fill",3,0,-1,-3,-1,3)
      g.pop()
    elseif below then
      g.polygon("fill",x-3,ly,x+3,ly,x,ly-3)
    else
      g.polygon("fill",x-3,ly+14,x+3,ly+14,x,ly+17)
    end
    g.pop()
  end
  -- The host uses the live field. Give the label its own draw record
  -- above the foreground, without lifting the sprite above the counter.
  function w.collectPeer(list,width,height)
    local b=w.peer
    addTrainer(list,b)
    list[#list+1]={kind="tag",x=b.px,y=b.py,fixedPriority=true,priority=0,subpriority=-1,
      draw=function(_,cx,cy) tag(cx,cy,width,height) end}
  end
  local function drawWorld(_,width,height,battle,options)
    if not w.area then return end
    local a,b=w.me,w.peer
    local cx,cy=math.floor(a.px+8-width/2),math.floor(a.py+8-height/2)
    if battle then cx,cy=math.floor(options.cameraX),math.floor(options.cameraY) end
    local area=w.area
    local opening=battle and options.approach
    local back=battle and options.returning or 0
    if opening then cx,cy=opening.cx,opening.cy end
    local ts=Tiles.get(area.layout.pair)
    local link=cy<0 and area.links.north or cy+height>area.height*16 and area.links.south
      or cx<0 and area.links.west or cx+width>area.width*16 and area.links.east
    local neighbor=link and w.areas[link[1]]
    local nx,ny=link and link[2],link and link[3]
    local adjacent=neighbor and Tiles.get(neighbor.layout.pair)
    local function plane(over)
      g.setColor(1,1,1,1)
      for y=math.floor(cy/16),math.floor((cy+height-1)/16) do
        for x=math.floor(cx/16),math.floor((cx+width-1)/16) do
          local atlas,l,tx,ty=ts,area.layout,x,y
          if area.connections and not area.inside(tx,ty) then
            local n,sx,sy=Connections.atPos(area.connections,tx,ty,area.width,area.height)
            if n and n.def.midLayout then
              l,tx,ty=n.def.midLayout,sx,sy
              atlas=Tiles.get(l.pair)
            end
          elseif adjacent and neighbor.inside(x-nx,y-ny) then
            atlas,l,tx,ty=adjacent,neighbor.layout,x-nx,y-ny
          end
          local slot=Tiles.slotFor(atlas,l:midAt(tx,ty))
          if not over then
            g.draw(atlas.image,Tiles.quad(atlas,slot),x*16-cx,y*16-cy)
          elseif atlas.layered and atlas.overImage then
            g.draw(atlas.overImage,Tiles.overQuad(atlas,slot),x*16-cx,y*16-cy)
          end
        end
      end
    end
    local function light()
      local session=w.host and game.session or w.light
      if session and game.fieldLighting then
        game.fieldLighting(session,game.data.maps[area.id],width,height,false)
      end
    end
    local list={}
    local function sprite(id,px,py,face,phase,flip,level,opts)
      list[#list+1]={kind="npc",x=px,y=py,i=#list+1,elevation=level,
        draw=function() Sprites.draw(id,px,py,cx,cy,face,phase,flip,opts) end}
    end
    local function npc(id,px,py,face,flip,level)
      local stride=(px+py)%16
      sprite(id,math.floor(px+.5),math.floor(py+.5),face,stride>=4 and stride<=12 and 1 or 0,flip,level)
    end
    if not battle or opening or back>=.5 then
      if w.journey and w.host then
        for _,o in ipairs(Objects.forDraw()) do
          if tonumber(o.graphicsId) then
            npc(tonumber(o.graphicsId),o.px or o.cellX*16,o.py or o.cellY*16,o.facing,o.stepFlip,o.elevation)
          end
        end
      else
        for _,n in ipairs(area.trainers) do
          npc(n.sprite,n.px or n.x*16,n.py or n.y*16,n.face,n.flip,elevation(n.x,n.y))
        end
      end
    end
    if battle then
      local stage=battle.ground
      for i=1,2 do
        local p=options.positions[i]
        sprite(i==seat and own or other,p.x,p.y,p.face,p.phase,p.flip,stage.elevation,
          p.running and {running=p.phase} or nil)
      end
      if not opening and w.trainer and back<.5 then
        local rival=stage.posts[3]
        sprite(w.trainer.npc.sprite,stage.ox+rival.x-8,stage.oy+rival.y-8,"left",0,false,stage.elevation)
      end
      if not opening and back<.44 then options.collectActors(list) end
    else
      addTrainer(list,a)
      if w.ready then addTrainer(list,b) end
    end
    -- Use the same elevation, ground Y and effect ordering as the live field.
    local under,over=FieldView.applyDrawOrder(list,nil,nil,cy)
    plane(false)
    for _,row in ipairs(under) do row.draw(row,cx,cy) end
    plane(true)
    for _,row in ipairs(over) do row.draw(row,cx,cy) end
    light()
    if battle or not w.ready then return end
    if w.drawHeal then w.drawHeal(width,height) end
    tag(cx,cy,width,height)
  end
  -- Only move draw records. The partner can cross scenery during the
  -- countdown, without triggering a warp, switch, or another encounter.
  local function ease(t)
    t=math.max(0,math.min(1,t))
    return t*t*(3-2*t)
  end
  local function mix(x,y,t) return math.floor(x+(y-x)*t+.5) end
  local function facing(dx,dy)
    return math.abs(dx)>math.abs(dy) and (dx>0 and "right" or "left") or (dy>0 and "down" or "up")
  end
  local function arrive(stage,tick,width,height,back)
    local start=w.approach
    local lead,other=start.lead,3-start.lead
    local a,b=start[lead],start[other]
    if not start.stop then
      local dir=lead==1 and 1 or -1
      local open=w.area.walkable or w.area.open
      start.stop={a.x,a.y+16*dir}
      for _,d in ipairs({{0,dir},{-1,0},{1,0},{0,-dir}}) do
        if open(a.x/16+d[1],a.y/16+d[2]) then
          start.stop={a.x+16*d[1],a.y+16*d[2]}
          break
        end
      end
    end
    local tx,ty=unpack(start.stop)
    local dx,dy=tx-b.x,ty-b.y
    local distance=math.sqrt(dx*dx+dy*dy)
    local run=math.min(1,tick/math.min(126,math.max(28,distance*.72)))
    local enter=ease((tick-138)/96)
    local shot={}
    for i=1,2 do
      local x,y=a.x,a.y
      local face=start[i].face or "down"
      local moving=false
      if i==other then
        x,y=b.x+dx*run,b.y+dy*run
        if run<1 and distance>0 then
          face,moving=facing(dx,dy),true
        elseif tick<138 then face=facing(a.x-x,a.y-y) end
      end
      -- Wild encounters leave the trainers where they met. In a challenge
      -- they walk to their lanes only after the second trainer arrives.
      if enter>0 then
        if w.trainer then
          local post=stage.posts[i]
          local ex,ey=stage.ox+post.x-8,stage.oy+post.y-8
          moving=enter<1 and (x~=ex or y~=ey)
          face=moving and facing(ex-x,ey-y) or "right"
          x,y=mix(x,ex,enter),mix(y,ey,enter)
        else
          local target=stage.spawns[i+2] or stage.spawns[3]
          face=facing(stage.ox+target.x-x,stage.oy+target.y-y)
        end
      end
      if back>0 then
        local home=i==seat and w.me or w.peer
        local ex,ey=home.px,home.py
        moving=back<1 and (x~=ex or y~=ey)
        face=moving and facing(ex-x,ey-y) or home.face or home.facing or face
        x,y=mix(x,ex,back),mix(y,ey,back)
      end
      local stride=moving and (back>0 and back*110 or tick) or 0
      shot[i]={x=math.floor(x+.5),y=math.floor(y+.5),face=face,running=moving,
        phase=math.floor(stride/7)%2,flip=math.floor(stride/14)%2==1}
    end
    -- Begin on each player's own field camera. Follow the runner in, then
    -- pan to the same opponent that the solo introduction would frame.
    local p=shot[seat]
    local pan=ease((tick-128)/106)
    local foe=stage.spawns[3]
    shot.cx=mix(p.x+8,stage.ox+foe.x,pan)-math.floor(width/2)
    shot.cy=mix(p.y+8,stage.oy+foe.y-10,pan)-math.floor(height/2)
    return shot
  end
  function w.battleView(field,options,tick)
    local pan=field.returnPan
    local back=pan and ease(pan.age/pan.duration) or 0
    local shot=arrive(field.ground,tick,field.fieldCanvas.width,field.fieldCanvas.height,back)
    if tick<234 then options.approach=shot end
    options.positions,options.returning=shot,back
    -- Wild encounters leave the trainers where they met. Anchor beams
    -- and Poké Balls at those sprites, even across a connected map edge.
    local function origin(i)
      return {x=shot[i].x+8-field.ground.ox,y=shot[i].y+8-field.ground.oy}
    end
    field.throwFrom=field.ball and origin(field.ball.owner)
    local rival=field.ground.posts[3]
    field.transferOrigins=field.transfer and {origin(1),origin(2),rival,rival}
    field.coopOpacity=math.min(ease((tick-234)/30),1-ease(back/.44))
    options.drawWorld=function(game,width,height) drawWorld(game,width,height,field,options) end
    return options
  end
  function w.waitingForPeer(v)
    g.push("all");g.origin()
    local scale=math.max(1,math.floor(math.min(v.width/260,v.height/180)))
    g.scale(scale)
    local label="Waiting for "..w.name.."..."
    panel(4,4,labelWidth(label),18)
    text(label,10,5)
    g.pop()
  end
  function w.fieldViewOptions() return {drawWorld=drawWorld} end
  function w.draw(v)
    if w.service and not (w.ending or w.battlePending or (w.storyPage or 0)>0) then return end
    if w.journey and w.host and game.phase~="field" and not w.menu then return end
    g.push("all");g.origin()
    local scale=math.max(1,math.floor(math.min(v.width/260,v.height/180)))
    g.scale(scale)
    local width,height=v.width/scale,v.height/scale
    if w.service then
      local label=w.ending and "Visit ended. Finish here to leave." or w.battlePending and "Battle waiting. Finish here to join." or "Story waiting. Finish here to join."
      panel(4,4,labelWidth(label),18)
      text(label,10,5)
      g.pop()
      return
    end
    local area=w.localArea and w.localArea.label or w.area and w.area.label or "Traveling"
    local role=w.host and "   HOST" or "   GUEST"
    local hint=w.pad and "Start  Menu" or "Esc  Menu"
    if w.journey and w.host then hint=w.pad and "Back  Co-op" or "F6  Co-op" end
    while #area>0 and labelWidth(area..role)+labelWidth(hint)>width-16 do area=area:sub(1,-2) end
    if w.host and w.storyPage and w.ack~=w.storyPage and love.timer.getTime()-w.sentAt>.5 then
      area="Waiting for "..w.name.."..."
    end
    local title=area..role
    panel(4,4,labelWidth(title),18)
    text(title,10,5)
    panel(width-labelWidth(hint)-4,4,labelWidth(hint),18)
    text(hint,width-labelWidth(hint)+2,5)
    if w.menu then
      local h=30+20*#w.options
      local x,y=math.floor(width/2)-70,math.floor((height-h)/2)
      panel(x,y,140,h)
      text("Adventure Together",x+10,y+4)
      for i,label in ipairs(w.options) do
        if i==w.menu then g.setColor(.1,.5,.56,1);g.rectangle("fill",x+4,y+i*20+3,132,19) end
        text(label,x+12,y+i*20+4)
      end
    else
      local message
      if not w.ready then message="Waiting for "..w.name.."..."
      elseif w.pages or w.dialogue then
        -- Native Message and Choice windows draw in the field UI pass.
      elseif w.notice and love.timer.getTime()<w.untilTime then message=w.notice
      elseif not w.journey and #w.area.trainers>0 and w.me.frames==0 then
        for _,n in ipairs(w.area.trainers) do
          if math.abs(n.x-w.me.x)+math.abs(n.y-w.me.y)==1 then
            message=n.name..(n.beaten and "  Defeated" or w.pad and "  A  Talk" or "  Enter  Talk")
          end
        end
      elseif math.max(math.abs(w.me.tx-w.peer.x),math.abs(w.me.ty-w.peer.y))>=23 then
        message="Stay close or regroup automatically."
      end
      if message then
        local size=labelWidth(message)
        panel((width-size)/2,height-24,size,19)
        text(message,(width-size)/2+6,height-23)
      end
    end
    g.pop()
  end
end
