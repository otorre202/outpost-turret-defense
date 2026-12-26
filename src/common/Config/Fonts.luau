--!strict
-- The two typefaces of every screen (owner, 2026-12-24: more sci-fi, still easy to read). Display, Goldman: titles, buttons and numbers.
-- Body, Rajdhani: everything else. Both from Roblox's own font store. Goldman has two weights, Regular and Bold.
local Fonts = {}

function Fonts.display(weight: Enum.FontWeight?): Font
	return Font.new("rbxassetid://115884882777577", weight or Enum.FontWeight.Regular)
end

function Fonts.body(weight: Enum.FontWeight?): Font
	return Font.new("rbxassetid://12187375422", weight or Enum.FontWeight.Bold)
end

return table.freeze(Fonts)
