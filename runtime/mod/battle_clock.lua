-- Independent reasons for slowing a fight. Removing a reason restores the
-- next slowest rate, so clearing a selector never overrides a pause or effect.
local Clock={}
Clock.__index=Clock

function Clock.new()
  return setmetatable({rates={},rate=1,shade=0},Clock)
end

function Clock:set(source,rate)
  if self.rates[source]==rate then return end
  self.rates[source]=rate
  self.rate=1
  for _,value in pairs(self.rates) do self.rate=math.min(self.rate,value) end
end

function Clock:step(dt)
  -- The screen treatment can ease in even while the battle is fully stopped.
  self.shade=self.shade+(1-self.rate-self.shade)*(1-math.exp(-14*dt))
  return dt*self.rate
end

return Clock
