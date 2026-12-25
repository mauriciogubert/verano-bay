--!strict
-- The robberies as the phone lists them: what is open now, what opens next, how far away.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Kit = require(script.Parent.Kit)

export type Job = {
	id: string,
	name: string,
	kind: string,
	at: Vector3,
	state: string,
	open: boolean,
	status: string,
	away: number,
}

local Jobs = {}

function Jobs.here(): Vector3
	local character = Players.LocalPlayer.Character
	return if character then character:GetPivot().Position else Vector3.zero
end

function Jobs.all(): { Job }
	local folder = ReplicatedStorage:FindFirstChild("MapBlips")
	local list: { Job } = {}
	local here, now = Jobs.here(), Workspace:GetServerTimeNow()
	for _, blip in if folder then folder:GetChildren() else {} do
		local id, at = blip:GetAttribute("RobberyId"), blip:GetAttribute("Position")
		if type(id) ~= "string" or typeof(at) ~= "Vector3" then
			continue
		end
		local function left(name: string): number
			return ((blip:GetAttribute(name) :: number?) or 0) - now
		end
		local state = (blip:GetAttribute("State") :: string?) or "OPEN"
		local status = "Open"
		if state == "CLOSED" then
			status = `Opens in {Kit.clock(left("OpensAt"))}`
		elseif state == "COOLDOWN" then
			status = `Restocking, {Kit.clock(left("ReopensAt"))}`
		elseif state == "IN_PROGRESS" then
			status = "Being robbed right now"
		elseif left("ClosesAt") > 0 then
			status = `Open for {Kit.clock(left("ClosesAt"))}`
		end
		table.insert(list, {
			id = id,
			name = tostring(blip:GetAttribute("Label")),
			kind = tostring(blip:GetAttribute("Kind")),
			at = at,
			state = state,
			open = state ~= "CLOSED" and state ~= "COOLDOWN",
			status = status,
			away = (at - here).Magnitude,
		})
	end
	table.sort(list, function(a, b)
		if a.open ~= b.open then
			return a.open
		end
		return a.away < b.away
	end)
	return list
end

return Jobs
