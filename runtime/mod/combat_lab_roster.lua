local Pokemon = require("src.core.game3.pokemon")
local State = require("src.core.game3.battle.state")
local Items = require("src.core.game3.items_data")

return function(lib, module, view, kernel, passives, ids, nativeMove)
  local data = module("lab/catalog.lua")
  local R = {species=data.species, gear={}}
  local donors, extraBodies, extraMoves = {}, {}, {}
  for key,recipe in pairs(lib.moves) do
    local move = key:match(":(.+)$")
    if not donors[move] or key<donors[move].id then donors[move]=recipe end
  end
  local fieldMoveByNative={}
  for move,recipe in pairs(donors) do
    if not recipe.rescueTechnique then fieldMoveByNative[nativeMove(recipe)]=move end
  end
  for name,id in pairs(ids) do
    local info=Items.info(id)
    if info and info.pocket=="ITEMS" and (tonumber(info.holdEffect) or 0)>0
        and not name:find("BERRY") then
      R.gear[#R.gear+1]={id=id,name=Items.displayName(id)}
    end
  end
  local function byName(a,b) return a.name<b.name end
  table.sort(R.gear,byName)
  table.insert(R.gear,1,{id=0,name="None"})
  function R.moveOptions(dex)
    local species=Pokemon.speciesFromNational(dex)
    local options,seen={},{}
    local function add(move)
      if donors[move] and not seen[move] then
        seen[move]=true
        options[#options+1]={id=move,name=donors[move].name}
      end
    end
    local entry=R.species[tostring(dex)]
    for _,move in ipairs(entry.natural) do add(move) end
    for _,move in ipairs(entry.machines) do add(move) end
    for _,row in ipairs(Pokemon.learnset(species)) do add(fieldMoveByNative[row[2]]) end
    for item=ids.TM01,ids.HM08 do
      if Pokemon.canLearnTmItem(species,item) then
        add(fieldMoveByNative[Pokemon.moveFromTmItem(item)])
      end
    end
    table.sort(options,byName)
    table.insert(options,1,{id=false,name="Empty"})
    return options
  end
  function R.abilities(dex)
    local options={unpack(passives.pool(Pokemon.speciesFromNational(dex)))}
    table.sort(options,byName)
    return options
  end
  function R.moveName(id) return id and donors[id].name or "Empty" end
  function R.abilityName(id) return passives.definitions[id].name end
  function R.itemName(id) return id~=0 and Items.displayName(id) or "None" end

  function R.body(dex)
    local id=tostring(dex)
    if not lib.bodies[id] then
      local entry=R.species[id]
      local body=module(("lab/%03d.lua"):format(dex))
      lib.bodies[id],lib.fieldMoves[id]=body,{}
      kernel["data.species_scales"][dex]={size=entry.size,reach=entry.reach}
      view.labBody(body,true)
      extraBodies[id]=true
    end
    return lib.bodies[id]
  end
  local function clipFor(body,aid)
    local idle
    for _,clip in ipairs(body.clips) do
      if clip.native.body_animation_id==aid then return clip end
      if clip.native.body_animation_id==7 then idle=clip end
    end
    return idle
  end
  function R.recipe(dex,move)
    local key=("%03d:%s"):format(dex,move)
    if lib.moves[key] then return key end
    local donor=assert(donors[move])
    local entry=R.species[tostring(dex)]
    local clip=clipFor(R.body(dex),entry.poses[move] or data.poses[move])
    local recipe={}
    for k,v in pairs(donor) do recipe[k]=v end
    -- Silhouette offsets cover the donor's exact frames and cannot be shared.
    recipe.labOnly=true
    recipe._arena,recipe.sprite_fit=nil,nil
    recipe.id,recipe.body_clip=key,clip.id
    if recipe.charge_body_clip then recipe.charge_body_clip=clip.id end
    recipe.adaptation={}
    for k,v in pairs(donor.adaptation) do recipe.adaptation[k]=v end
    recipe.adaptation.species=dex
    recipe.tuning={}
    for k,v in pairs(donor.tuning) do recipe.tuning[k]=v end
    recipe.tuning.species=dex
    recipe.release_events={}
    for i,track in ipairs(clip.directions) do
      local ticks=0
      for _,frame in ipairs(track.frames) do
        if math.floor(frame.flags/2)%2==1 then break end
        ticks=ticks+frame.duration_ticks
      end
      if ticks==track.duration_ticks then ticks=math.floor(ticks/2+.5) end
      recipe.release_events[i]={ticks=ticks}
    end
    lib.moves[key],extraMoves[key]=recipe,true
    return key
  end
  function R.close()
    for key in pairs(extraMoves) do lib.moves[key]=nil end
    for id in pairs(extraBodies) do
      view.labBody(lib.bodies[id],false)
      lib.bodies[id],lib.fieldMoves[id],kernel["data.species_scales"][tonumber(id)]=nil,nil,nil
    end
  end
  function R.fill(f,limit)
    local used,roles={},{}
    local function role(id)
      local recipe=donors[id]
      local t=recipe.adaptation
      if (t.damage or 0)>0 then return (t.range or 0)<38 and "contact" or "ranged" end
      return t.kind=="self" and "support" or "control"
    end
    for i=1,limit do
      local id=f.moves[i]
      if id then used[id],roles[role(id)]=true,true end
    end
    for i=1,limit do
      if not f.moves[i] then
        local fresh,other={},{}
        for _,id in ipairs(R.species[tostring(f.dex)].natural) do
          if donors[id] and not used[id] then
            local pool=roles[role(id)] and other or fresh
            pool[#pool+1]=id
          end
        end
        local pool=#fresh>0 and fresh or other
        if #pool==0 then break end
        local id=pool[love.math.random(#pool)]
        f.moves[i],used[id],roles[role(id)]=id,true,true
      end
    end
  end
  function R.changeSpecies(f,dex)
    f.dex,f.moves=dex,{}
    local pool=assert(passives.pool(Pokemon.speciesFromNational(dex)))
    f.passive=pool[love.math.random(#pool)].id
    R.fill(f,f.skill=="gym" and 8 or 4)
  end
  function R.new(dex)
    local f={level=25,item=0,skill="trainer"}
    R.changeSpecies(f,dex or love.math.random(386))
    return f
  end
  function R.individual(f,slot)
    R.body(f.dex)
    local mon=State.makeBattler({species=Pokemon.speciesFromNational(f.dex),level=f.level,
      personality=25*slot,item=f.item,ivs={hp=15,atk=15,def=15,spa=15,spd=15,spe=15}},"player").mon
    mon.kantoPassiveSpecies,mon.kantoPassiveId=mon.species,f.passive
    local moves={}
    for i,id in pairs(f.moves) do moves[i]=R.recipe(f.dex,id) end
    return mon,moves
  end
  return R
end
