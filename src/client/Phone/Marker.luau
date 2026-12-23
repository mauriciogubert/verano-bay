--!strict
-- Sets the map marker: a place, or a robbery by its id. Nothing at all takes it away.

local Players = game:GetService("Players")

local Marker = {}

function Marker.set(at: Vector3?, label: string?, job: string?)
	local player = Players.LocalPlayer
	player:SetAttribute("MarkedJob", job)
	player:SetAttribute("WaypointLabel", label)
	player:SetAttribute("Waypoint", if job then nil else at)
end

-- "FIRST VERANO BANK" -> "First Verano Bank"
function Marker.spell(name: string): string
	return (
		string.gsub(string.lower(name), "(%a)([%a']*)", function(a: string, b: string)
			return string.upper(a) .. b
		end)
	)
end

-- The nearest map blip of a kind.
function Marker.nearest(kind: string, from: Vector3): (Vector3?, string, number)
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("MapBlips")
	local best: Vector3?, label, away = nil, "", math.huge
	for _, blip in if folder then folder:GetChildren() else {} do
		local at = blip:GetAttribute("Position")
		if blip:GetAttribute("Kind") == kind and typeof(at) == "Vector3" and (at - from).Magnitude < away then
			best, label, away = at, tostring(blip:GetAttribute("Label")), (at - from).Magnitude
		end
	end
	return best, label, away
end

return Marker
