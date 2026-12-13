local GunneryConfig = {}

GunneryConfig.MaxLevel = 15

GunneryConfig.BaseDamage = 12
GunneryConfig.DamagePerLevel = 6
function GunneryConfig.GetDamage(level)
	return GunneryConfig.BaseDamage + (level * GunneryConfig.DamagePerLevel)
end

GunneryConfig.BaseFireCooldown = 0.45
GunneryConfig.FireCooldownPerLevel = 0.025
GunneryConfig.MinFireCooldown = 0.15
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

GunneryConfig.BaseReloadTime = 2.2
GunneryConfig.ReloadTimePerLevel = 0.1
GunneryConfig.MinReloadTime = 0.8
function GunneryConfig.GetReloadTime(level)
	local t = GunneryConfig.BaseReloadTime - (level * GunneryConfig.ReloadTimePerLevel)
	if t < GunneryConfig.MinReloadTime then t = GunneryConfig.MinReloadTime end
	return t
end

function GunneryConfig.NextCost(cost)
	return math.floor(cost * 1.6)
end

return GunneryConfig
