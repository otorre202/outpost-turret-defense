--!strict
-- The enemy you hit flashes red, so you can see which one your bolts are landing on. Only the shooter sees it, and only
-- for hits the server confirmed. Not through cover: it must not give away an enemy you cannot see.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local FADE = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("HitConfirmed").OnClientEvent:Connect(function(enemy: Instance?)
	if not enemy then
		return -- not streamed in here
	end
	local flash = enemy:FindFirstChild("HitFlash") :: Highlight?
	if not flash then
		local new = Instance.new("Highlight")
		new.Name, new.FillColor, new.OutlineColor = "HitFlash", Color3.fromRGB(255, 60, 40), Color3.fromRGB(255, 170, 150)
		new.DepthMode = Enum.HighlightDepthMode.Occluded
		new.Parent = enemy -- goes when the enemy does
		flash = new
	end
	assert(flash)
	flash.Enabled, flash.FillTransparency, flash.OutlineTransparency = true, 0.2, 0.3
	local fade = TweenService:Create(flash, FADE, { FillTransparency = 1, OutlineTransparency = 1 })
	fade.Completed:Once(function(how)
		if how == Enum.PlaybackState.Completed then -- not when the next hit took over
			flash.Enabled = false
		end
	end)
	fade:Play()
end)
