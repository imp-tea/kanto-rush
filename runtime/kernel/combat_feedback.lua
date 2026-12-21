-- Draw the current condition on its recipient. Timers and combat RNG belong to the sim.
local B = require('behaviors')
local F = {}
local glyphs = {
 up={'00100','01110','10101','00100','00100'}, down={'00100','00100','10101','01110','00100'},
 guard={'11111','10001','10001','01010','00100'}, spark={'00110','01100','11111','00110','01100'},
 cross={'00100','00100','11111','00100','00100'}, eye={'00000','01110','10101','01110','00000'},
 question={'01110','10001','00110','00000','00100'}, drop={'00100','01110','11111','11111','01110'},
 sleep={'11111','00010','00100','01000','11111'}, star={'00100','10101','01110','10101','00100'},
}
local palette={red={1,.33,.28},green={.4,1,.48},blue={.45,.8,1},gold={1,.84,.3},violet={.86,.54,1},white={.92,.96,1}}
local cues={}
local function group(names,shape,ink)
 for name in names:gmatch('%S+') do cues[name]={shape=shape,ink=palette[ink]} end
end
group('power rage','up','red')
group('growth','up','green')
group('focus','star','gold')
group('bound binding','down','green')
group('mud_guard','guard','gold')
group('light_screen skull_guard mirror_coat','guard','blue')
group('scented identified','eye','violet')
group('guard defense_up safeguard protect endure','guard','blue')
group('acid','guard','green')
group('haste evasion decoy','up','green')
group('weaken exposed special_exposed inaccurate slow','down','violet')
group('confuse','question','gold')
group('burn','spark','red')
group('stun paralyze numb','spark','gold')
group('recovery_lock','spark','blue')
group('poison toxic','drop','violet')
group('freeze mist','star','blue')
group('root seed','down','green')
group('regenerate','cross','green')
group('sure_shot detect forecast odor_sleuth','eye','gold')
group('critical countering vital_throw','star','red')
group('sleep yawn','sleep','blue')
group('sleepless camouflage','eye','green')

function F.cue(actor,time)
 if actor.hp<=0 then return end
 local active={}
 if actor.sleep>0 then active[#active+1]='sleep' end
 if actor.weaken>0 then active[#active+1]='weaken' end
 if actor.forecast then active[#active+1]='forecast' end
 for key,status in pairs(actor.statuses) do active[#active+1]=status.cue or key end
 if #active==0 then return end
 table.sort(active)
 return cues[active[math.floor(time*1.6)%#active+1]]
end

-- Body atlases pad each pose to a common cell. Anchor the badge to the first
-- visible pixel row so a small Pokémon's icon stays beside its actual head.
function F.scanTops(body,data)
 local rows={}
 for _,clip in ipairs(body.clips) do
  for _,track in ipairs(clip.directions) do
   for _,frame in ipairs(track.frames) do
    local x,y,width,height=unpack(frame.rect)
    rows[y]=rows[y] or {}
    if rows[y][x]==nil then
     local top=0
     for dy=0,height-1 do
      local found=false
      for dx=0,width-1 do
       local _,_,_,alpha=data:getPixel(x+dx,y+dy)
       if alpha>0 then found=true;break end
      end
      if found then top=dy;break end
     end
     rows[y][x]=top
    end
   end
  end
 end
 return rows
end

local tintShader
function F.tintAmount(ink,amount)
 if not tintShader then
  tintShader=love.graphics.newShader([[
   extern vec3 ink;
   extern float pulse;
   vec4 effect(vec4 color, Image sprite, vec2 uv, vec2 xy) {
    vec4 sampleColor = Texel(sprite, uv);
    return vec4(mix(sampleColor.rgb, ink, pulse), sampleColor.a) * color;
   }
  ]])
 end
 tintShader:send('ink',ink)
 tintShader:send('pulse',amount)
 love.graphics.setShader(tintShader)
end
function F.tint(cue,time)
 if cue then F.tintAmount(cue.ink,.09+.28*(.5+.5*math.cos(time*6))) end
end

local function glyph(shape,x,y,ink)
 local g=love.graphics
 local rows=glyphs[shape]
 for i,row in ipairs(rows) do for j=1,#row do
  if row:sub(j,j)=='1' then
   g.setColor(.1,.1,.13,.9);g.rectangle('fill',x+j-1,y+i,1,1)
  end
 end end
 g.setColor(ink[1],ink[2],ink[3],1)
 for i,row in ipairs(rows) do for j=1,#row do
  if row:sub(j,j)=='1' then g.rectangle('fill',x+j-1,y+i-1,1,1) end
 end end
end
function F.mark(cue,x,y,time)
 if not cue then return end
 local orbit=cue.shape=='question'
 local count=orbit and 2 or 1
 for i=1,count do
  local angle=time*4+(i-1)*math.pi
  glyph(cue.shape,math.floor(x-2+(orbit and math.cos(angle)*7 or 0)),math.floor(y+math.sin(angle)*2),cue.ink)
 end
end

function F.phaseMarker(actor,amount,time)
 if amount<=0 then return end
 local g=love.graphics
 local x,y=actor.x,actor.y
 local kind=actor.attack.phaseKind
 if kind=='earth' then
  g.setColor(.32,.2,.10,amount);g.ellipse('fill',x,y,8,4)
  g.setColor(.66,.47,.29,amount);g.ellipse('fill',x-1,y-2,5,2);g.points(x-9,y+1,x+8,y)
 elseif kind=='water' then
  g.setColor(.28,.69,.95,amount);g.ellipse('fill',x,y,8,3)
  g.setColor(.7,.95,1,amount);g.ellipse('line',x,y,8+math.sin(time*8)*2,3)
 else
  g.setColor(1,.77,.4,amount);g.ellipse('line',x,y,11,5)
  g.line(x-14,y,x-7,y);g.line(x+7,y,x+14,y);g.line(x,y-7,x,y-3);g.line(x,y+3,x,y+7)
 end
end
return F
