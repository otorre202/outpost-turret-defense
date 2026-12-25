--!strict
-- The two typefaces of every screen (owner, 2026-12-24: nicer, easier to read). Display: titles, buttons and numbers. Body: everything else.
local Fonts = {}

function Fonts.display(weight: Enum.FontWeight?): Font
	return Font.new("rbxasset://fonts/families/BuilderExtended.json", weight or Enum.FontWeight.Bold)
end

function Fonts.body(weight: Enum.FontWeight?): Font
	return Font.new("rbxasset://fonts/families/BuilderSans.json", weight or Enum.FontWeight.SemiBold)
end

return table.freeze(Fonts)
