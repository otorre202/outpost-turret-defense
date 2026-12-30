--!strict
return function(Shared: any)
	local SuitKit = require(Shared.SuitKit) :: any
	local LIST = (require(Shared.Rules.ArmorRules) :: any).LIST
	return {
		["every suit dresses the whole body, and only once"] = function(t)
			local body = game:GetService("StarterPlayer"):FindFirstChild("StarterCharacter"):Clone()
			for tier, suit in LIST do
				SuitKit.wear(body, tier)
				local worn = 0
				for _, p in body:GetChildren() do
					local limb = p.Name:match("^Suit_(%a+)$")
					if limb then
						worn += 1
						t.ok((p.Position - body[limb].Position).Magnitude < 1.2, `{suit.id} {limb} is off its limb`)
					end
				end
				t.eq(worn, 15)
			end
			body:Destroy()
		end,
		["the sword stays in the hand that was moved before it was drawn"] = function(t)
			local Sword = require(Shared.SwordKit) :: any
			local sword = Sword.build(Sword.CYAN, 0.95)
			sword.Grip.Anchored, sword.Grip.CFrame = true, CFrame.new(0, 500, 0)
			sword.Parent = workspace
			local far = (sword.Blade.Position - sword.Grip.Position).Magnitude
			sword:Destroy()
			t.near(far, 1.96 * 0.95, 0.05)
		end,
		["the arms you see yourself keep the places of the plain ones"] = function(t)
			local plain = game:GetService("ReplicatedStorage").GunneryAssets.TidelineArms
			for tier in LIST do
				local arms = SuitKit.arms(tier)
				for _, name in { "Hand_Left", "Hand_Right", "LowerArm_Left", "LowerArm_Right", "UpperArm_Left", "UpperArm_Right" } do
					t.ok(arms:FindFirstChild(name) and (arms[name].Position - plain[name].Position).Magnitude < 0.4, `{tier} {name}`)
				end
			end
		end,
	}
end
