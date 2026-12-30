--!strict
-- GunReload: the clock of a reload. Authored for REF_DURATION seconds and stretched to the server's reload time, so upgrades just play it faster.
-- The motion is Config/TidelineMotion (TC-16) or Rules/GunMotion; what you hear on the way is Rules/ReloadTakes.BEATS.
local GunReload = {}

GunReload.REF_DURATION = 1.8
GunReload.READY = 1.66 -- commit the ammunition, firing re-enabled

return GunReload
