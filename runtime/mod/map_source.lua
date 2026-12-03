-- Read-only authoring source. No field sessions, scripts, save state or combat.
local Native=require('src.import.gba.native_pack')
local Layout=require('src.core.game3.layout_native')
return function(P,read,builder,builderText)
 local function tableFile(path)
  local chunk=assert(loadstring(assert(read(path),'Missing cache file: '..path),'@cache/'..path))
  if setfenv then setfenv(chunk,{})end;return chunk()
 end
 local manifest=tableFile('native/manifest.lua')
 local events=tableFile('scripts/events.lua')
 local warps=tableFile('warps.lua');local connections=tableFile('connections.lua')
 local index=tableFile('mid_index.lua')
 local source={}
 -- Order within a chapter follows geography/floor number. Optional branches
 -- are labeled in the picker so an editor can follow either badge order.
 local storyOrder={};local rank=0
 local function chapter(label,focus,ids)
  for short in ids:gmatch('%S+')do
   local id='FR_'..short
   assert(manifest.layouts[id] and not storyOrder[id],'Invalid post-Erika map: '..id)
   rank=rank+1;storyOrder[id]={order=rank,chapter=label,focus=focus}
  end
 end
 chapter('Road to Fuchsia','Widen the fishing bridges and fenced trainer lanes.','ROUTE_12 ROUTE_13')
 chapter('Road to Fuchsia','Open pockets at trainers and keep the broad grass.','ROUTE_14 ROUTE_15')
 chapter('Fuchsia','Make room inside Koga’s invisible-wall maze.','FUCHSIA_CITY_GYM')
 chapter('Saffron · optional','Give the five trainers room along the sidelines.','SAFFRON_CITY_DOJO')
 for floor=2,11 do
  local focus=({[6]='Open the cramped central corridors.',[7]='Give the rival a clear battle pocket.',
   [9]='Widen the tight hospital-floor approaches.',[11]='Give Giovanni room beyond the key door.'})[floor]
  chapter('Saffron · Silph Co.',focus or 'Widen occupied office lanes around the pads and key doors.','SILPH_CO_'..floor..'F')
 end
 chapter('Saffron','Keep the pad network and open the occupied rooms.','SAFFRON_CITY_GYM')
 chapter('Surf · optional','Open the fake-item ambushes and Zapdos’s room.','POWER_PLANT')
 chapter('Seafoam · optional','Widen encounters near ladders, currents and Articuno.','SEAFOAM_ISLANDS_B1F SEAFOAM_ISLANDS_B2F SEAFOAM_ISLANDS_B3F SEAFOAM_ISLANDS_B4F')
 chapter('Cinnabar','Open encounter halls, especially on 3F. Preserve the statue and drop routes.','POKEMON_MANSION_1F POKEMON_MANSION_2F POKEMON_MANSION_3F POKEMON_MANSION_B1F')
 chapter('Cinnabar','Widen the quiz rooms and Blaine’s arena.','CINNABAR_ISLAND_GYM')
 chapter('Bill’s island trip','Widen the bridge and the forest clearings on the Lostelle route.','THREE_ISLAND_BOND_BRIDGE THREE_ISLAND_BERRY_FOREST')
 chapter('One Island · optional','Open the summit approaches and Moltres’s battle space.','MT_EMBER_SUMMIT_PATH_1F MT_EMBER_SUMMIT_PATH_2F MT_EMBER_SUMMIT_PATH_3F MT_EMBER_SUMMIT')
 chapter('Viridian','Give Giovanni and the spinner-lane trainers room.','VIRIDIAN_CITY_GYM')
 chapter('Road to the League','Widen trainer and wild lanes around the boulder puzzle, starting on 1F.','VICTORY_ROAD_1F VICTORY_ROAD_2F VICTORY_ROAD_3F')
 chapter('Postgame · Ruby','Open narrow encounter lanes on the way to the Ruby.','MT_EMBER_RUBY_PATH_1F MT_EMBER_RUBY_PATH_B1F_STAIRS MT_EMBER_RUBY_PATH_B1F MT_EMBER_RUBY_PATH_B2F_STAIRS MT_EMBER_RUBY_PATH_B2F MT_EMBER_RUBY_PATH_B3F')
 chapter('Postgame · Four Island','Open the encounter and Rocket spaces around the ice puzzle.','FOUR_ISLAND_ICEFALL_CAVE_ENTRANCE FOUR_ISLAND_ICEFALL_CAVE_1F FOUR_ISLAND_ICEFALL_CAVE_B1F FOUR_ISLAND_ICEFALL_CAVE_BACK')
 chapter('Postgame · Sapphire','Make room around Rocket trainers and conveyors.','FIVE_ISLAND_ROCKET_WAREHOUSE')
 chapter('Five Island · optional','Widen the small rock-lined encounter rooms.','FIVE_ISLAND_LOST_CAVE_ROOM2 FIVE_ISLAND_LOST_CAVE_ROOM3 FIVE_ISLAND_LOST_CAVE_ROOM4 FIVE_ISLAND_LOST_CAVE_ROOM6 FIVE_ISLAND_LOST_CAVE_ROOM9')
 chapter('Seven Island · optional','Widen occupied canyon bottlenecks.','SEVEN_ISLAND_SEVAULT_CANYON_ENTRANCE SEVEN_ISLAND_SEVAULT_CANYON')
 chapter('Tanoby · optional','Give Unown battles more open floor around the ruins.','SEVEN_ISLAND_TANOBY_RUINS_MONEAN_CHAMBER SEVEN_ISLAND_TANOBY_RUINS_LIPTOO_CHAMBER SEVEN_ISLAND_TANOBY_RUINS_WEEPTH_CHAMBER SEVEN_ISLAND_TANOBY_RUINS_DILFORD_CHAMBER SEVEN_ISLAND_TANOBY_RUINS_SCUFIB_CHAMBER SEVEN_ISLAND_TANOBY_RUINS_RIXY_CHAMBER SEVEN_ISLAND_TANOBY_RUINS_VIAPOIS_CHAMBER')
 chapter('Cerulean Cave','Open the 2F rock maze first, then the approach to Mewtwo.','CERULEAN_CAVE_1F CERULEAN_CAVE_2F CERULEAN_CAVE_B1F')
 chapter('Navel Rock · optional','Give the legendary room to spawn and turn.','NAVEL_ROCK_BASE NAVEL_ROCK_SUMMIT')
 -- Border clones take their appearance and movement from the original object.
 function source.objectTemplate(row)
  local target=row.cloneTarget
  if row.kind~=255 or not target then return row end
  local map=events[target.mapId]
  return map and map.objects and map.objects[target.localId]
 end
 function source.title(id)
  local name=id:gsub('^FR_',''):gsub('_',' '):lower()
  return (name:gsub('(%w+)',function(word)
   if word:match('^%d+[fbp]$') or word:match('^b%d+f$') or word=='ss' then return word:upper()end
   return word:sub(1,1):upper()..word:sub(2)
  end))
 end
 -- Layout-only reads for the regional editor's locked map guides.
 function source.sceneryDef(id)
  local info=assert(manifest.layouts[id],'Missing guide map '..id)
  local grid=assert(Native.decodeMidLayout(assert(read('native/'..info.file))))
  return {id=id,pair=info.pair,connections=connections[id],midLayout=Layout.fromDecoded(grid,id,info.pair)}
 end
 function source.catalog()
  local rows={}
  for id,info in pairs(manifest.layouts)do
   local layout=assert(Native.decodeMidLayout(assert(read('native/'..info.file))))
   rows[#rows+1]={id=id,name=source.title(id),width=layout.trueWidth,height=layout.trueHeight,pair=info.pair,
    postErika=storyOrder[id],connected=next(connections[id]or {})~=nil,events=#((events[id]or {}).objects or {})}
  end
  table.sort(rows,function(a,b)return a.name<b.name end)
  return rows
 end
 local scriptDigest
 local function scriptHash()
  scriptDigest=scriptDigest or P.hash(assert(read('scripts/scripts.lua')))
  return scriptDigest
 end
 -- The map editor uses these literal on-load writes to warn about tiles
 -- which the story may repaint, e.g. the six cells of a Silph key door.
 local scripts,loadTiles=nil,{}
 function source.onLoadTiles(id)
  local key=((events[id] or {}).mapScripts or {}).onLoad
  if not storyOrder[id] or type(key)~='string' then return {} end
  if loadTiles[id] then return loadTiles[id] end
  scripts=scripts or tableFile('scripts/scripts.lua')
  local tiles,coords,visited={},{},{}
  local function visit(key)
   if visited[key] then return end
   visited[key]=true
   for _,op in ipairs(scripts[key] or {})do
    if op.op=='setmetatile' then
     local x,y=op[1],op[2]
     if type(x)=='number' and type(y)=='number' and x>=0 and x<192 and y>=0 and y<192 then
      local at=y*1024+x
      if not coords[at] then tiles[#tiles+1]={x=x,y=y};coords[at]=true end
     end
    elseif type(op.target)=='string' then visit(op.target) end
   end
  end
  visit(key);loadTiles[id]=tiles
  return tiles
 end
 function source.load(id)
  local info=assert(manifest.layouts[id],'Missing map');local pair=info.pair
  local layout=assert(Native.decodeMidLayout(assert(read('native/'..info.file))))
  local def={id=id,width=layout.trueWidth,height=layout.trueHeight,pair=pair,
   warps=P.clone(warps[id] or {}),connections=P.clone(connections[id] or {}),midLayout=Layout.fromDecoded(layout,id,pair)}
  if id=='FR_PEWTER_CITY_GYM'then builder({data={maps={[id]=def}}})end
  local root='native/'..pair..'/'
  local idx=assert(read(root..'mids.idx'));local over=read(root..'mids_over.idx') or ''
  local palette=assert(read(root..'palettes.bin'))
  local cabin=id:match('^FR_SSANNE_1F_ROOM%d+$') or id:match('^FR_SSANNE_2F_ROOM%d+$') or id:match('^FR_SSANNE_B1F_ROOM%d+$')
  local gymEditable=id=='FR_VERMILION_CITY_GYM' or id=='FR_CELADON_CITY_GYM'
  local chapterInterior=id:match('^FR_POKEMON_TOWER_[1-7]F$') or id:match('^FR_ROCKET_HIDEOUT_B[1-4]F$')
   or id=='FR_ROCKET_HIDEOUT_ELEVATOR' or id=='FR_CELADON_CITY_GAME_CORNER'
  local resize=storyOrder[id]~=nil or chapterInterior and true or id=='FR_PEWTER_CITY_GYM' or id=='FR_ROUTE_1' or gymEditable or cabin~=nil
  local atlas=assert(Native.decodeIdx(idx));local context={id=id,events=events[id] or {},validMids={},validColl={},protected={},markers={},
   builder_hash=id=='FR_PEWTER_CITY_GYM' and P.hash(builderText) or P.hash('native-unmodified-v1'),
   tileset_hash=P.hash({under=P.hash(idx),over=P.hash(over),palette=P.hash(palette),behaviors=index[pair] or {}}),
   connections=def.connections,script_hash=scriptHash(),canResize=resize,dimensionLimit=storyOrder[id] and 192 or 128,
   canMoveEvents=resize or id=='FR_ROUTE_24' or id=='FR_ROUTE_25' or id=='FR_CERULEAN_CITY_GYM',
   cabin=cabin~=nil,canFaceTrainers=storyOrder[id]~=nil or chapterInterior and true or id=='FR_ROUTE_25' or gymEditable or cabin~=nil,
   atlas=atlas,over=over~='' and assert(Native.decodeIdx(over)) or nil,palette=Native.palsToRgb8(assert(Native.decodePalettes(palette))),behaviors=index[pair] or {}}
  -- Keep stock artwork available even when the arena builder replaces every
  -- occurrence (e.g. the upper half of the gym statues). Do not change the
  -- expanded baseline: existing exports fingerprint that exact layout.
  context.nativeCells={}
  for y=0,layout.trueHeight-1 do for x=0,layout.trueWidth-1 do
   local cell=P.clone(layout.cells[y*layout.width+x+1])
   context.nativeCells[#context.nativeCells+1]=cell;context.validColl[cell.coll]=true
  end end
  for _,mid in ipairs(atlas.midIds)do context.validMids[mid]=true end
  for _,cell in ipairs(def.midLayout.cells)do context.validColl[cell.coll]=true end
  local function markers(rows,kind)
   for i,row in ipairs(rows or {})do if type(row.x)=='number' and type(row.y)=='number' then
    if storyOrder[id] and row.cloneTarget and row.kind==255 and (row.x<0 or row.y<0 or row.x>=def.width or row.y>=def.height) then
     context.borderProxies=context.borderProxies or {}
     context.borderProxies[i]=row
    else
     context.markers[#context.markers+1]={x=row.x,y=row.y,kind=kind,id=row.localId or row.id or i,index=i,key=kind..':'..tostring(row.localId or row.id or i),data=P.clone(row)}
     context.protected[row.x..','..row.y]=true
    end
   end end
  end
  markers(def.warps,'Warp');markers(context.events.objects,'NPC');markers(context.events.coordEvents,'Trigger');markers(context.events.bgEvents,'Sign')
  -- Blue stands on this bridge plank before his scripted approach. Only its
  -- artwork may change; keep his collision, elevation and event identity.
  if id=='FR_CERULEAN_CITY'then context.artOnly={['22,0']=true}end
  if id=='FR_ROUTE_1'then
   local Permissions=require('src.core.CollPermissions')
   context.seams={};context.neighbors={};local hashes={}
   local expected={north={map='FR_VIRIDIAN_CITY',offset=-12,back='south'},south={map='FR_PALLET_TOWN',offset=0,back='north'}}
   assert(#def.connections==2,'Route 1 connection audit changed')
   for _,conn in ipairs(def.connections)do
    local spec=assert(expected[conn.dir],'Unexpected Route 1 connection')
    assert(conn.map==spec.map and conn.offset==spec.offset,'Route 1 alignment changed; re-audit connections')
    local info=assert(manifest.layouts[conn.map]);local decoded=assert(Native.decodeMidLayout(assert(read('native/'..info.file))))
    local neighbor={id=conn.map,width=decoded.trueWidth,height=decoded.trueHeight,
     midLayout=Layout.fromDecoded(decoded,conn.map,info.pair),connections=P.clone(connections[conn.map]),warps=P.clone(warps[conn.map]or {})}
    local reciprocal=false
    for _,back in ipairs(neighbor.connections)do if back.dir==spec.back and back.map==id and back.offset==-conn.offset then reciprocal=true end end
    assert(reciprocal,'Missing reciprocal connection to '..conn.map)
    local fingerprint=P.neighborFingerprint(neighbor,events[conn.map])
    context.neighbors[conn.map]={def=neighbor,events=P.clone(events[conn.map]),fingerprint=fingerprint};hashes[conn.map]=fingerprint
    local seam={dir=conn.dir,map=conn.map,offset=conn.offset,lanes={}}
    local ry=conn.dir=='north'and 0 or def.height-1;local ny=conn.dir=='north'and neighbor.height-1 or 0
    for x=0,def.width-1 do
     local nx=x-conn.offset;local a=def.midLayout:cellAt(x,ry);local b=neighbor.midLayout:cellAt(nx,ny)
     if nx>=0 and nx<neighbor.width and Permissions.isWalkable(a.coll)and not Permissions.isLedge(a.coll)
      and Permissions.isWalkable(b.coll)and not Permissions.isLedge(b.coll)then
      seam.lanes[#seam.lanes+1]={x=x,neighborX=nx,cells={P.clone(a),P.clone(def.midLayout:cellAt(x,ry+(conn.dir=='north'and 1 or -1)))}}
     end
    end
    assert(#seam.lanes>0,'No native walkable connection to '..conn.map)
    context.seams[#context.seams+1]=seam
   end
   context.connection_hash=P.hash({connections=context.connections,neighbors=hashes,seams=context.seams})
  end
  if storyOrder[id] and #def.connections>0 then
   context.worldSeams=true;context.edgeWidth=def.width;context.edgeHeight=def.height
   context.neighbors={};context.seams={}
   for _,conn in ipairs(def.connections)do
    local info=assert(manifest.layouts[conn.map])
    local decoded=assert(Native.decodeMidLayout(assert(read('native/'..info.file))))
    local neighbor={id=conn.map,width=decoded.trueWidth,height=decoded.trueHeight,connections=connections[conn.map],
     midLayout=Layout.fromDecoded(decoded,conn.map,info.pair)}
    context.neighbors[conn.map]={def=neighbor,events=events[conn.map]}
    context.seams[#context.seams+1]=P.readSeam(def,conn,neighbor)
   end
   context.connection_hash=P.hash({connections=def.connections,seams=context.seams})
  end
  return def,context,P.snapshot(def,context)
 end
 -- A border copy uses the other map's NPC, expressed in this map's coordinates.
 -- Resolve it after both maps have been installed so moving the trainer and
 -- resizing either side give the same result in either installation order.
 function source.alignBorderCopies(maps,bundle,reports)
  local hosts,changedMaps,changes={},{},{}
  for id,report in pairs(reports)do
   if storyOrder[id] and report.patch.version==3 then
    hosts[id]=true;changedMaps[id]=true
    for _,conn in ipairs(connections[id])do hosts[conn.map]=true end
   end
  end
  for id in pairs(hosts)do
   local host=maps[id]
   for i,row in ipairs((events[id] or {}).objects or {})do
    local target=row.cloneTarget
    if row.kind==255 and target and (changedMaps[id] or changedMaps[target.mapId]) then
     for _,conn in ipairs(connections[id] or {})do if conn.map==target.mapId then
      local owner=bundle.events[conn.map].objects[target.localId]
      local neighbor=maps[conn.map]
      local x,y=owner.x,owner.y
      if conn.dir=='east' then x,y=x+host.width,y+conn.offset
      elseif conn.dir=='west' then x,y=x-neighbor.width,y+conn.offset
      elseif conn.dir=='south' then x,y=x+conn.offset,y+host.height
      elseif conn.dir=='north' then x,y=x+conn.offset,y-neighbor.height end
      local copy=bundle.events[id].objects[i]
      if copy.x~=x or copy.y~=y then
       copy.x,copy.y=x,y
       if host.objects and host.objects[i]then host.objects[i].x,host.objects[i].y=x,y end
       changes[id]=changes[id] or {};changes[id][i]={x=x,y=y}
      end
     end end
    end
   end
  end
  return changes
 end
 return source
end
