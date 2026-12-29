-- A single gift per qualifying checkout. Leave pricing, capacity checks
-- for the purchased balls and the quest log to the regular shop.
local Shop=require("src.ui.game3.shop_menu")
local Bag=require("src.core.game3.bag")
local Items=require("src.core.game3.items_data")
local ids=require("src.core.game3.constants.firered.items").byName
local handleInput=Shop.handleInput

function Shop.handleInput(input)
  local pending=Shop.mode=="buy_confirm" and Shop._pending
  if not pending or Shop._rse or Shop.qty<10 or Items.toNumericId(pending.id)~=ids.ITEM_POKE_BALL then
    return handleInput(input)
  end

  local session,qty=Shop._session,Shop.qty
  local before=session.bag and Bag.get(session.bag,ids.ITEM_POKE_BALL) or 0
  handleInput(input)
  if Shop.mode~="buy_msg" or not session.bag or Bag.get(session.bag,ids.ITEM_POKE_BALL)~=before+qty then return end

  if Bag.add(session.bag,ids.ITEM_PREMIER_BALL,1) then
    Shop._status="Thank you! Here's a free\nPREMIER BALL, too!"
  else
    Shop._status="Thank you! There's no room\nfor the free PREMIER BALL."
  end
end
