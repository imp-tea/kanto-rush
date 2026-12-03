-- Imported save/capture ailments should not force an otherwise supported
-- encounter back into turn-based combat. New move ailments remain timed.
local C={}
local aliases={BRN='burn',BURN='burn',PSN='poison',POISON='poison',TOX='toxic',TOXIC='toxic',
 PAR='numb',PARALYSIS='numb',SLP='sleep',SLEEP='sleep',FRZ='freeze',FREEZE='freeze'}
function C.kind(status)
 if not status or status==0 or status==''then return nil end
 if type(status)=='number'then
  if status%8>0 then return 'sleep'end
  for _,row in ipairs({{128,'toxic'},{64,'numb'},{32,'freeze'},{16,'burn'},{8,'poison'}})do
   if math.floor(status/row[1])%2==1 then return row[2]end
  end
 end
 return aliases[tostring(status):upper()]
end
function C.supports(status)return not status or status==0 or status==''or C.kind(status)~=nil end
function C.bind(actor,mon)
 local kind=C.kind(mon.status)
 if not kind then return end
 actor.nativeCondition={kind=kind,mon=mon}
 local duration=3*(actor.negativeDurationScale or 1)
 if kind=='sleep'then actor.sleep=duration
 else actor.statuses[kind]={remaining=kind=='freeze'and duration or math.huge,elapsed=0,ticks=0,
   multiplier=kind=='numb'and .7 or 1}end
end
function C.fieldStatus(b)
 return b.sleep>0 and "SLP" or b.statuses.freeze and "FRZ" or b.statuses.toxic and "TOX"
    or b.statuses.poison and "PSN" or b.statuses.burn and "BRN" or b.statuses.numb and "PAR" or nil
end
function C.sync(actor)
 local native=actor.nativeCondition
 if not native then return end
 local present=native.kind=='sleep'and actor.sleep>0 or actor.statuses[native.kind]
 if not present then
  native.mon.status=nil;native.mon.sleep=0;native.mon.statusNum=0
  actor.battler.status=nil;actor.nativeCondition=nil
 end
end
return C
