local Collision=require("src.core.game3.collision")
local Movement=require("src.core.game3.scripting.movement")
local Objects=require("src.core.game3.objects")
local Player=require("src.core.game3.player")
local Space=require("src.core.game3.scripting.space")
local gfx=require("src.core.game3.constants.firered.event_objects").byName.OBJ_EVENT_GFX_SNORLAX
local routes={FR_ROUTE_12=5,FR_ROUTE_16=10}
local wake="kanto_field:wake_snorlax"
local dirs={{name="down",x=0,y=1},{name="up",x=0,y=-1},{name="left",x=-1,y=0},{name="right",x=1,y=0}}
local facing={down=0,right=2,up=4,left=6}

-- Walk up to four real field steps. Prefer a straight retreat, but allow a
-- corner on the Route 12 jetty or a shorter path on a cramped approach.
local function retreat(game,npc)
  local x,y=Player.cellX,Player.cellY
  local start={x=x,y=y,depth=0}
  local queue,seen={start},{[y*Collision._widthCells+x]=true}
  local dx,dy=x-npc.cellX,y-npc.cellY
  local best,distance,alignment=start,dx*dx+dy*dy,0
  local i=1
  while queue[i] do
    local node=queue[i];i=i+1
    if node.depth<4 then
      for n,d in ipairs(dirs) do
        local tx,ty=node.x+d.x,node.y+d.y
        local key=ty*Collision._widthCells+tx
        if not seen[key] and Collision.canEnter(game,tx,ty,{fromX=node.x,fromY=node.y,dir=d.name,
            elevation=Player.currentElevation,surfing=Player.surfing})
            and not Collision.warpAt(tx,ty) and not Collision.ledgeFacings(tx,ty)
            and (not Player.surfing or Collision.isWater(tx,ty)) then
          local nextNode={x=tx,y=ty,parent=node,step=n,depth=node.depth+1}
          seen[key]=true;queue[#queue+1]=nextNode
          local rx,ry=tx-npc.cellX,ty-npc.cellY
          local gap,along=rx*rx+ry*ry,rx*dx+ry*dy
          if gap>distance or (gap==distance and along>alignment) then
            best,distance,alignment=nextNode,gap,along
          end
        end
      end
    end
  end
  local steps={}
  local node=best
  while node.parent do
    table.insert(steps,1,Movement.CMD.WALK_DOWN+node.step-1)
    node=node.parent
  end
  local rx,ry=npc.cellX-best.x,npc.cellY-best.y
  local face=math.abs(rx)>math.abs(ry) and (rx>0 and "right" or "left") or (ry>0 and "down" or "up")
  steps[#steps+1]=Movement.CMD["FACE_"..face:upper()]
  steps[#steps+1]=Movement.STEP_END
  return steps
end

return function(mod,drawBody)
  mod.events:on("game.ready",function(ev)
    local game,bundle=ev.game,Space.ensureBundle(nil)
    game.fieldObjectDrawers=game.fieldObjectDrawers or {}
    game.fieldObjectDrawers[gfx]=function(actor,cx,cy)
      local awake=actor.eventObject and actor.eventObject.kantoWokeAt
      local age=love.timer.getTime()
      return drawBody(awake and "body.143.07" or "body.143.05",awake and (facing[actor.facing] or 0) or 0,
        age-(awake or 0),actor.x+8-cx,actor.y+8-cy,actor.alpha)
    end
    for map,id in pairs(routes) do
      local object=bundle.events[map].objects[id]
      local script=bundle.scripts[object.scriptKey]
      for i,row in ipairs(script) do
        if row.op=="setwildbattle" and (row.species or row[1])==143 then
          if script[i-1].op~=wake then
            table.insert(script,i,{op="closemessage"})
            table.insert(script,i+1,{op=wake,id})
            -- Allow the cry and Red's walk to play together. Hold the battle
            -- handoff until both are finished, even on the longer approaches.
            for j=i+2,#script do
              if script[j].op=="waitmoncry" then
                table.insert(script,j+1,{op="waitmovement",localId=Movement.LOCALID_PLAYER})
                break
              end
            end
          end
          break
        end
      end
    end
  end)
  mod.commands:register(wake,function(ctx,id)
    local npc=Objects.find(id)
    if not npc then return end
    npc.kantoWokeAt=love.timer.getTime()
    local vm=ctx.runner
    Movement.start(vm.ctx,Movement.LOCALID_PLAYER,retreat(ctx.game,npc),vm.adapters)
  end)
end
