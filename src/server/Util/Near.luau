--!strict
-- Is a player standing by something with this CollectionService tag?

local CollectionService = game:GetService("CollectionService")

local Near = {}

function Near.tagged(player: Player, tag: string, distance: number): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil then
		return nil
	end
	for _, inst in CollectionService:GetTagged(tag) do
		if inst:IsA("BasePart") and inst:IsDescendantOf(workspace) then
			local p = inst.CFrame:PointToObjectSpace(root.Position)
			local half = inst.Size / 2
			local out = Vector3.new(
				math.max(0, math.abs(p.X) - half.X),
				math.max(0, math.abs(p.Y) - half.Y),
				math.max(0, math.abs(p.Z) - half.Z)
			)
			if out.Magnitude <= distance then
				return inst
			end
		end
	end
	return nil
end

return Near
