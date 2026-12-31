--!strict
-- The knife takedowns, both bodies and the camera, made in Blender (tools/knife: bake.py writes the files in here) at 30 pictures a second,
-- slow motion included. One file each: a script holds 200,000 characters at most. Rules/KnifeRules reads them.
-- Places are studs from the floor under whoever has the knife, looking along -Z.
export type Event = { t: number, kind: string, at: Vector3, out: Vector3 }
export type Take = {
	apart: number, face: number, -- where he stands, and how many degrees he is turned from the way you look
	kill: number, ends: number, frames: number,
	mine: Vector3, his: Vector3, -- where they end up (x, z) and how far turned (y, degrees)
	room: { Vector3 }, -- where they come on the way
	slow: { NumberRange }, -- when the picture all but stands still
	events: { Event },
	data: string, -- per picture 116 numbers of two bytes (KnifeRules.at)
}
return {
	Breaker = require(script:WaitForChild("Breaker")) :: Take,
	Widow = require(script:WaitForChild("Widow")) :: Take,
	Ghost = require(script:WaitForChild("Ghost")) :: Take,
	Vault = require(script:WaitForChild("Vault")) :: Take,
	Throw = require(script:WaitForChild("Throw")) :: Take,
} :: { [string]: Take }
