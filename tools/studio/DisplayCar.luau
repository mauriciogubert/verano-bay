-- Studio tool: a parked, visual-only copy of one of the game's cars (skin plus wheels), for showrooms and forecourts.
--   require(game.ServerStorage.Tools.DisplayCar).make("HaldenBrawler", cframeOnTheGround, color, parent)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DisplayCar = {}

function DisplayCar.make(id, cf, color, parent)
	local shared = script.Parent:FindFirstChild("Shared") or ReplicatedStorage.Shared
	local spec = require(shared.Config.Vehicles)[id]
	local wheels = require(shared.Vehicles.Wheels)
	local skin = ReplicatedStorage.Assets.Vehicles[spec.asset]:Clone()
	skin.Name = "Display_" .. id
	skin:ScaleTo(skin:GetScale() * spec.wheelbase / skin:GetAttribute("Wheelbase"))
	skin:PivotTo(cf)
	for _, p in skin:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			if color and p:GetAttribute("Paint") then
				p.Color = color
			end
		end
	end
	local x = spec.size.X / 2 - spec.wheelInset
	for _, sx in (if spec.bike then { 0 } else { -1, 1 }) do
		for _, sz in { -1, 1 } do
			local w = wheels.make(spec)
			w.Name = "Wheel"
			w.Anchored = true
			w.CFrame = cf * CFrame.new(sx * x, spec.wheelRadius, sz * spec.wheelbase / 2)
			w.Parent = skin
		end
	end
	-- One box to bump into.
	local hull = Instance.new("Part")
	hull.Name = "Hull"
	hull.Anchored = true
	hull.Transparency = 1
	hull.CanTouch = false
	hull.Size = Vector3.new(spec.size.X, spec.size.Y * 0.8, spec.size.Z)
	hull.CFrame = cf * CFrame.new(0, spec.size.Y * 0.4 + 0.3, 0)
	hull.Parent = skin
	skin.Parent = parent
	return skin
end

return DisplayCar
