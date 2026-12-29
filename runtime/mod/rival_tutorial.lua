-- Short, acknowledged guidance over the live combat HUD, after the intro cry.
return function(library,paginate,bindings)
 local T={}
 function T.prepare(s)
  if not s.firstBattle then return end
  local pad,keys,highlights={},{},{}
  local function page(p,k,highlight)
   local pp,kp=paginate(p),paginate(k or p)
   for i=1,math.max(#pp,#kp)do
    pad[#pad+1]=pp[math.min(i,#pp)];keys[#keys+1]=kp[math.min(i,#kp)]
    highlights[#pad]=highlight
   end
  end
  local function instruction(template,highlight)
   local function render(keyboard)
    return (template:gsub("{([%w_]+)}",function(id)
     if id=="walk" then return keyboard and "the arrows" or "the left stick" end
     if id=="aim" then return bindings.aimHint(keyboard) end
     return bindings.hint(id,keyboard)
    end))
   end
   page(render(false),render(true),highlight)
  end
  page('Combat Tutorial')
  instruction('Use {walk} to move and {a} to dodge!')
  instruction('Press {rightstick} to toggle lock-on.')
  instruction('Use {aim} to aim manually.')
  instruction('Use {leftshoulder}, {rightshoulder}, {triggerleft} and {triggerright} to activate moves!', 'moves')
  page("Open SUMMARY, then KNOWN MOVES to assign battle moves.")
  instruction('Use {dpup} / {dpdown} to select items and {dpleft} / {dpright} to select party members!', 'selectors')
  if s.holdToUse then
   instruction('Hold {x} for half a second to use the selected item. Press {y} to change Pokemon.')
  else
   instruction('Press {x} to use the selected item and {y} to change Pokemon.')
  end
  page('Watch your stamina - moves and dodges deplete it!', nil, 'stamina')
  if s.canConcede then
    instruction('Hold {back} to concede this practice battle.')
  end
  page('Good luck!')
  s.tutorial={pad=pad,keys=keys,highlights=highlights,index=0}
 end
 function T.group(s)
  if s.dojo or s.tutorial or s.introPrompt or s.intro>0 or s.transfer or s.cut or s.wildIntro or s.ball or s.world.winner then return end
  local data=s.game.session.modData
  if data.kantoGroupTutorialSeen then return end
  local living=0
  for i=2,#s.world.actors do local a=s.world.actors[i];if a.hp>0 and not a.withdrawn then living=living+1 end end
  if living<2 then return end
  local first=paginate('Sometimes, multiple Pokemon will attack!')
  local pad,keys={},{}
  for _,page in ipairs(first)do pad[#pad+1]=page;keys[#keys+1]=page end
  pad[#pad+1]='Use '..bindings.hint("b",false)..' to cycle targets.'
  keys[#keys+1]='Use '..bindings.hint("b",true)..' to cycle targets.'
  s.tutorial={pad=pad,keys=keys,highlights={},index=0,group=true}
 end
 function T.update(s)
  T.group(s)
  local t=s.tutorial
  if not t or t.index>0 or s.introPrompt or s.intro>0 or s.transfer or s.audio:cryPlaying()then return end
  t.index=1;t.pageStarted=s.age
  s.attack,s.dodge,s.pendingChannel=nil,nil,nil;s.held,s.keys={},{}
 end
 function T.advance(s)
  local t=s.tutorial
  if not t or t.index==0 then return end
  t.index=t.index+1;t.pageStarted=s.age
  if t.index>#t.pad then
   if t.group then s.game.session.modData.kantoGroupTutorialSeen=true end
   s.tutorial=nil
   s.attack,s.dodge,s.pendingChannel=nil,nil,nil;s.held,s.keys={},{}
  end
 end
 function T.message(s)
  local t=s.tutorial
  if t and t.index>0 then return (s.keyboard and t.keys or t.pad)[t.index]end
 end
 return T
end
