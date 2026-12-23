--!strict
-- Asset slots for the capsule drop cinematic. Every slot starts empty; an empty slot keeps the
-- built-in fallback, so the drop always plays. Paste "rbxassetid://<id>" once an asset is uploaded.
-- Specs for making each asset: docs/superpowers/specs/2026-12-16-capsule-drop-intro-design.md,
-- "Blender checklist".

export type Flipbook = {
	texture: string, -- one 1024x1024 sheet
	layout: Enum.ParticleFlipbookLayout,
	mode: Enum.ParticleFlipbookMode,
	fps: number,
	additive: boolean, -- true: rendered on BLACK, no alpha; forces LightEmission = 1 so the black adds nothing
}

return {
	-- Space sky for the establish and space shots: six 1024x1024 faces. Used only when all six are set;
	-- until then the night sky (ClockTime 0) stands in.
	sky = { -- Sky_v02 (Milky Way core), cut by make_textures.py. Roblox shows Rt at -X and Lf at +X, the other way round from the file names,
		-- and turns Up a quarter clockwise and Dn a quarter back (measured 2026-12-23): Up and Dn are Sky_v03, turned to match.
		Bk = "rbxassetid://125469424338612",
		Dn = "rbxassetid://107169887693537",
		Ft = "rbxassetid://82023403360397",
		Lf = "rbxassetid://77508186881630",
		Rt = "rbxassetid://84705951411715",
		Up = "rbxassetid://112864944695127",
	},

	-- Name of a MeshPart in ReplicatedStorage.Assets: the smooth planet, with its SurfaceAppearance.
	-- Missing: a dark Ball stands in. It is the enemy's world (owner, 2026-12-22): its SurfaceAppearance holds
	-- EnemyPlanet_Color (100898847535117) and, as a red emissive mask, EnemyPlanet_Glow (87145797117744).
	planetMesh = "Planet",
	planetFace = Vector3.new(0.107, -0.568, 0.816), -- the way its busiest enemy region faces, in the mesh's space

	-- Particle flipbooks. Emitters choose one with Flipbook = "fire" | "smoke" | "explosion" | "none";
	-- by default glowing emitters use "fire" and the rest "smoke".
	flipbooks = {
		-- GRAYSCALE flame on black: the code tints it (orange heat, cyan thrusters). Additive, so the
		-- black background never shows as square edges.
		fire = { texture = "rbxassetid://75003036964292", layout = Enum.ParticleFlipbookLayout.Grid8x8, mode = Enum.ParticleFlipbookMode.Loop, fps = 30, additive = true },
		-- RGBA smoke and dust (transparent background, straight alpha), drawn normally.
		smoke = { texture = "", layout = Enum.ParticleFlipbookLayout.Grid8x8, mode = Enum.ParticleFlipbookMode.OneShot, fps = 24, additive = false },
		-- Fireball on black, plays once: the hatch's explosive-bolt flash. Empty: the stock fire.
		explosion = { texture = "", layout = Enum.ParticleFlipbookLayout.Grid8x8, mode = Enum.ParticleFlipbookMode.OneShot, fps = 30, additive = true },
		-- plasma wrapping OUR capsule (Blender wind-tunnel sim around the Titan-Hawk's game meshes,
		-- Assets/VFX/SheathFlipbook_v02_8x8.png): grayscale on black, the shield at the frame's bottom, the wake at the top
		sheath = { texture = "", layout = Enum.ParticleFlipbookLayout.Grid8x8, mode = Enum.ParticleFlipbookMode.Loop, fps = 30, additive = true },
	} :: { [string]: Flipbook },

	-- the sheath frame in the sim's Blender units (make_plasma_sheath_v02.py): the frame is `size` square, centred
	-- `centre` downstream of the shield's centre; the shield is `shieldWidth` across (scaled to the game's Shield part)
	sheathFrame = { size = 7.8, centre = 2.815, shieldWidth = 1.34 },

	-- re-entry look (user reference 2026-12-20): white on transparent PNGs, tinted in code
	flare = "", -- 512x512 glare with short rays around the heat-shield rim (BillboardGui); empty: particle glow only

	-- Optional pre-rendered space + entry clip (VideoFrame). At most 4.4 s, ending on full white.
	-- Not loaded by clipLoadTimeout (story seconds): the live space shots play instead.
	entryClip = "",
	clipLoadTimeout = 2,

	-- Optional gun-raise animation for the avatar copy (R15), played from the draw beat.
	-- Empty: the coded draw pose runs.
	gunRaiseAnim = "",
}
