local Player=require("src.core.game3.player")
local Follower=require("src.world.game3.Follower")
local Pokemon=require("src.core.game3.pokemon")
local Objects=require("src.core.game3.objects")
local Space=require("src.core.game3.scripting.space")
local FieldMoves=require("src.core.game3.field_moves")

return function(sim,ground)
  local P={}
  local function copy(value)
    if type(value)~="table" then return value end
    local result={}
    for k,v in pairs(value) do result[k]=copy(v) end
    return result
  end

  function P.create(game,library)
    local mon=game.session.party[1]
    local follower=Follower.current()
    if not mon or not follower or follower.hidden or Pokemon.isEgg(mon) or (mon.hp or 0)<=0
        or not library.bodies[tostring(Pokemon.national(mon.species))] then return end
    local w=sim.new(library)
    w.practice=true
    local stage=ground.stage(game,w,nil,sim)
    if not stage then return end
    -- Several move implementations use a stable second actor even during KO
    -- presentation. A withdrawn, off-map endpoint lets those moves whiff.
    local a,empty=w.actors[1],w.actors[2]
    empty.hp,empty.withdrawn,empty.moves=0,true,{}
    w.target=function(actor)return sim.target(w,actor)end
    local facing=follower.facing or Player.facing
    a.facing=({up=4,down=0,left=6,right=2})[facing] or 0
    local dir=sim.dirs[a.facing+1]
    local lead=copy(mon)
    return {practice=true,world=w,ground=stage,game=game,mon=lead,team={lead},opponents={},
      slot=1,swapRemaining=0,age=0,accumulator=0,hitLag=0,intro=0,blackout=0,walkSpeed=a.speed,
      ax=dir[1],ay=dir[2],lx=0,ly=0,rx=0,ry=0,keys={},held={},healthNumbers={},cancel=function()end}
  end

  function P.attachCut(s)
    local w=s.world
    local previous=w.onAttackReleased
    w.onAttackReleased=function(a,cast,recipe)
      if previous then previous(a,cast,recipe) end
      if not cast.key:match(":MOVE_CUT$") then return end
      for i=#w.solidBodies,1,-1 do
        local body=w.solidBodies[i]
        local npc=body.eventObject
        local def=npc and npc.def
        if def and (def.graphicsId or def.gfx)==FieldMoves.GFX_IDS.CUT_TREE then
          local dx,dy=body.x-a.x,body.y-a.y
          if dx*dx+dy*dy<=sim.config(recipe).range^2
              and not sim.wallTime(w,a.x,a.y,dx,dy,0) then
            if not FieldMoves.hasBadge({store=Space.store,session=s.game.session},"CUT") then
              s.notice,s.noticeUntil="The Cascade Badge is needed to cut trees.",s.age+2
              return
            end
            if Objects.removeObject(npc.localId or def.localId or def.index) then
              table.remove(w.solidBodies,i)
            end
          end
        end
      end
    end
  end
  return P
end
