-- A word of lowercase letters for a number, to tell apart characters named in
-- a loop: a peer's character name holds no digit. 1 is "a", 26 "z", 27 "aa".
--
--   local letters = require("spec.helpers.letters")
return function(number)
	local word = ""
	while number > 0 do
		number = number - 1
		word = string.char(97 + number % 26) .. word
		number = math.floor(number / 26)
	end
	return word
end
