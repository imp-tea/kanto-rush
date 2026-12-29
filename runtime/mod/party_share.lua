local Options=require('src.core.game3.options')
return function(mod,controls)
 -- New Game can inherit the previous slot's live options before binding.
 mod.events:on('save.created',function(event)
  local game=event.game
  local options=Options.block(game.options)
  if options.kantoBattleCamera=='static' then
   options.kantoBattleCamera='dynamic'
   if game.writeOptions then game:writeOptions() end
  end
 end)
 -- The engine builds category links only for groups with surviving rows.
 local hidden={battleScene=true,battleStyle=true,voidFill=true,buttonMode=true,mods=true,
  textSpeed=true,speedOverworld=true,speedBattle=true,speedMenu=true,
  shaderfx=true,shaderfx2=true,tilt=true,zoom=true,eventTickets=true}
 mod.hooks:wrap('ui.options.rows',function(nextHook,game,rows)
  rows=nextHook(game,rows)
  for i=#rows,1,-1 do
   local row=rows[i]
   if hidden[row.id] then
    table.remove(rows,i)
   elseif row.id=='controls' then
    row.value=function()return 'EDIT'end
    row.activate=controls.show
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
  rows[#rows+1]={id='kantoHoldItem',label='HOLD TO USE ITEM',
   value=function(g)return Options.block(g.options).kantoHoldItem and 'ON' or 'OFF'end,
   step=function(g)
    local options=Options.block(g.options)
    options.kantoHoldItem=not options.kantoHoldItem
    return true
   end}
  return rows
 end)
end
