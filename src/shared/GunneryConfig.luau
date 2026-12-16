local GunneryConfig = {}

GunneryConfig.MaxLevel = 15

GunneryConfig.BaseDamage = 12
GunneryConfig.DamagePerLevel = 6
function GunneryConfig.GetDamage(level)
	return GunneryConfig.BaseDamage + (level * GunneryConfig.DamagePerLevel)
end

GunneryConfig.BaseFireCooldown = 0.34 -- ~2.9 shots/s (was 0.45)
GunneryConfig.FireCooldownPerLevel = 0.02
GunneryConfig.MinFireCooldown = 0.12
function GunneryConfig.GetFireCooldown(level)
	local cd = GunneryConfig.BaseFireCooldown - (level * GunneryConfig.FireCooldownPerLevel)
	if cd < GunneryConfig.MinFireCooldown then cd = GunneryConfig.MinFireCooldown end
	return cd
end

GunneryConfig.BaseMaxAmmo = 40
GunneryConfig.AmmoPerLevel = 10
function GunneryConfig.GetMaxAmmo(level)
	return GunneryConfig.BaseMaxAmmo + (level * GunneryConfig.AmmoPerLevel)
end

-- the first-person reload (GunReload) is authored at 1.8 s and stretched to this
GunneryConfig.BaseReloadTime = 1.8
GunneryConfig.ReloadTimePerLevel = 0.08
GunneryConfig.MinReloadTime = 1.0
function GunneryConfig.GetReloadTime(level)
	local t = GunneryConfig.BaseReloadTime - (level * GunneryConfig.ReloadTimePerLevel)
	if t < GunneryConfig.MinReloadTime then t = GunneryConfig.MinReloadTime end
	return t
end

-- Plasma visuals: one palette shared by the viewmodel muzzle flash/light, the
-- plasma bolt, its trail and its impact light, matched to the gun model's own
-- glowing canisters/core, so the effects can never drift apart in color.
GunneryConfig.PlasmaColor = Color3.fromRGB(70, 210, 255)
GunneryConfig.PlasmaCoreColor = Color3.fromRGB(215, 250, 255)

function GunneryConfig.NextCost(cost)
	return math.floor(cost * 1.6)
end

return GunneryConfig
