-- Leave pricing, capacity checks
-- for the purchased balls and the quest log to the regular shop.
local Shop=require("src.ui.game3.shop_menu")
local Bag=require("src.core.game3.bag")
local Catching=require("src.core.game3.battle.catching")
local ids=require("src.core.game3.constants.firered.items").byName
local handleInput=Shop.handleInput

function Shop.handleInput(input)
  local pending=Shop.mode=="buy_confirm" and Shop._pending
  if not pending or Shop._rse or Shop.qty<10 or not Catching.isBall(pending.id) then
    return handleInput(input)
  end

  local session,qty,item=Shop._session,Shop.qty,pending.id
  local before=session.bag and Bag.get(session.bag,item) or 0
  handleInput(input)
  if Shop.mode~="buy_msg" or not session.bag or Bag.get(session.bag,item)~=before+qty then return end

  local _,added=Bag.add(session.bag,ids.ITEM_PREMIER_BALL,math.floor(qty/10))
  if added>1 then
    Shop._status="Thank you! Here are "..added.." free\nPREMIER BALLS, too!"
  elseif added==1 then
    Shop._status="Thank you! Here's a free\nPREMIER BALL, too!"
  else
    Shop._status="Thank you! There's no room\nfor any free PREMIER BALLS."
  end
end
