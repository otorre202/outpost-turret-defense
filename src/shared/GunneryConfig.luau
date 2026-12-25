local GunneryConfig = {}

-- Plasma visuals: one palette shared by the viewmodel muzzle flash/light, the
-- plasma bolt, its trail and its impact light, matched to the gun model's own
-- glowing canisters/core, so the effects can never drift apart in color.
GunneryConfig.PlasmaColor = Color3.fromRGB(70, 210, 255)
GunneryConfig.PlasmaCoreColor = Color3.fromRGB(215, 250, 255)

return GunneryConfig
