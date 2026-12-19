--!strict
-- Point-in-box tests against tagged zone parts (robbery volumes, safehouses, hideouts).

local CollectionService = game:GetService("CollectionService")

local Zones = {}

function Zones.contains(part: BasePart, point: Vector3): boolean
	local p = part.CFrame:PointToObjectSpace(point)
	local half = part.Size / 2
	return math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z
end

-- The first part with `tag` that contains the point, or nil.
function Zones.find(tag: string, point: Vector3): BasePart?
	for _, inst in CollectionService:GetTagged(tag) do
		if inst:IsA("BasePart") and Zones.contains(inst, point) then
			return inst
		end
	end
	return nil
end

return Zones
