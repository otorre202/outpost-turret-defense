--!strict
-- GunReload: when things happen in the Plasma MG's reload. The motion itself is Config/TidelineMotion, shown by GunView.
-- Authored for REF_DURATION seconds and stretched to the server's reload time, so upgrades just play it faster:
-- hand to the drum, pull it down, new drum up the guides and home, hand back to the support grip.
local GunReload = {}

GunReload.REF_DURATION = 1.8

GunReload.MARKERS = {
	{ t = 0.32, name = "Catch" }, -- the hand takes the drum
	{ t = 0.40, name = "DrumOut" },
	{ t = 1.08, name = "DrumGuide" }, -- the new one meets the guides
	{ t = 1.18, name = "DrumSeat" },
	{ t = 1.34, name = "Lock" }, -- latched as the hand lets go
	{ t = 1.66, name = "Ready" }, -- commit ammo, firing re-enabled
}

GunReload.MARKER_SOUNDS = {
	Catch = "ButtonSound",
	DrumOut = "MagDropSound",
	DrumGuide = "BeltSound",
	DrumSeat = "MagInSound",
	Lock = "CoverSnapSound",
}

return GunReload
