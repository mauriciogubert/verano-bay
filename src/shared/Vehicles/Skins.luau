--!strict
-- Real-model car bodies (docs/plans/island-city-art.md). ReplicatedStorage.Assets.Vehicles.<spec.asset> holds a
-- cleaned, visual-only Model made by tools/studio/ImportSkins:
--   * it faces -Z and its pivot is on the ground midway between its axles (wheel bottoms at y = 0)
--   * it has no wheels (VehicleFxController draws ours), scripts, seats, joints or sounds
--   * its "Wheelbase" attribute is the distance between its axles; parts with Paint = true carry the body colour
-- Graybox.build hides its own body parts (the Hull still collides) and welds the skin on.

local Skins = {}

function Skins.find(asset: string): Model?
	if asset == "" then
		return nil
	end
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	local vehicles = if assets ~= nil then assets:FindFirstChild("Vehicles") else nil
	local skin = if vehicles ~= nil then vehicles:FindFirstChild(asset) else nil
	return if skin ~= nil and skin:IsA("Model") then skin else nil
end

-- Clones `skin` onto `root` (a car's Chassis part, at its model-space origin): scaled so its wheelbase is
-- `wheelbase`, with its ground at `groundY` below the root. `paint` recolours the Paint parts.
function Skins.attach(skin: Model, root: BasePart, wheelbase: number, groundY: number, paint: Color3?): Model
	local body = skin:Clone()
	body.Name = "Skin"
	local own = body:GetAttribute("Wheelbase")
	if type(own) == "number" and own > 0 then
		body:ScaleTo(body:GetScale() * wheelbase / own)
	end
	body:PivotTo(root.CFrame * CFrame.new(0, groundY, 0))
	for _, inst in body:GetDescendants() do
		if inst:IsA("BasePart") then
			inst.Anchored = false
			inst.Massless = true
			inst.CanCollide = false
			inst.CanQuery = false
			inst.CanTouch = false
			if paint ~= nil and inst:GetAttribute("Paint") == true then
				inst.Color = paint
			end
			-- A Weld (not a WeldConstraint) so CrumpleController can re-pose the part through C0.
			local weld = Instance.new("Weld")
			weld.Name = "SkinWeld"
			weld.Part0 = root
			weld.Part1 = inst
			weld.C0 = root.CFrame:ToObjectSpace(inst.CFrame)
			weld.C1 = CFrame.new()
			weld.Parent = inst
		end
	end
	body.Parent = root.Parent
	return body
end

return Skins
