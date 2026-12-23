--!strict
-- The colour of a character's hands, for the blocky arms of close-ups.

local DEFAULT = Color3.fromRGB(204, 142, 105)

local Skin = {}

function Skin.color(character: Model?): Color3
	if character then
		for _, name in { "RightHand", "RightLowerArm", "Right Arm" } do
			local part = character:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				return part.Color
			end
		end
	end
	return DEFAULT
end

return Skin
