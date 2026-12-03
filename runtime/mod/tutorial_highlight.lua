-- Three quick translucent flashes, then a quiet persistent outline until the
-- page is dismissed. Uses presentation time; combat can remain fully paused.
local H={period=.36,onTime=.18,count=3}
function H.sample(elapsed)
 elapsed=math.max(0,elapsed or 0)
 local flashing=elapsed<H.period*H.count
 local on=flashing and elapsed%H.period<H.onTime
 return on and .24 or 0,on and 1 or .65
end
function H.draw(rect,elapsed)
 local fill,edge=H.sample(elapsed);local g=love.graphics
 g.push('all');g.setLineStyle('rough');g.setLineWidth(1)
 if fill>0 then
  g.setColor(1,.86,.28,fill);g.rectangle('fill',rect.x,rect.y,rect.w,rect.h)
 end
 g.setColor(.12,.10,.03,.9);g.rectangle('line',rect.x-2.5,rect.y-2.5,rect.w+5,rect.h+5)
 g.setColor(1,.86,.28,edge);g.rectangle('line',rect.x-1.5,rect.y-1.5,rect.w+3,rect.h+3)
 g.pop()
end
return H
