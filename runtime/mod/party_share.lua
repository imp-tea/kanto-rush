local Options=require('src.core.game3.options')
return function(mod)
 -- New Game can inherit the previous slot's live options before binding.
 mod.events:on('save.created',function(event)
  local game=event.game
  local options=Options.block(game.options)
  if options.kantoBattleCamera=='static' then
   options.kantoBattleCamera='dynamic'
   if game.writeOptions then game:writeOptions() end
  end
 end)
 mod.hooks:wrap('ui.options.rows',function(nextHook,game,rows)
  rows=nextHook(game,rows)
  for i=#rows,1,-1 do
   local row=rows[i]
   if row.id=='battleScene' or row.id=='battleStyle' or row.id=='voidFill' then
    table.remove(rows,i)
   elseif row.id=='buttonMode' then
    local native=row.value
    row.value=function(g)
     return Options.block(g.options).buttonMode==0 and 'STANDARD' or native(g)
    end
   end
  end
  rows[#rows+1]={id='kantoExpShare',label='PARTY EXP SHARE',
   value=function(g)return Options.block(g.options).kantoExpShare==true and 'ON' or 'OFF'end,
   step=function(g)
    local options=Options.block(g.options)
    options.kantoExpShare=options.kantoExpShare~=true
    return true
   end}
  rows[#rows+1]={id='kantoBattleCamera',label='BATTLE CAMERA',
   value=function(g)return Options.block(g.options).kantoBattleCamera=='static' and 'STATIC' or 'DYNAMIC'end,
   step=function(g)
    local options=Options.block(g.options)
    options.kantoBattleCamera=options.kantoBattleCamera=='static' and 'dynamic' or 'static'
    return true
   end}
  return rows
 end)
end
