local Pokemon=require("src.core.game3.pokemon")
return function(personality)
  local letter=Pokemon.unownLetter(personality)
  if letter==26 then return "unown_emark" end
  if letter==27 then return "unown_qmark" end
  return "unown_"..string.char(97+letter)
end
