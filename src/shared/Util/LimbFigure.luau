--!strict
-- Client: a little R6 body whose limbs are coloured by their health: green, yellow, orange, red, and black when broken.
-- The HUD has one beside the map; the bandage picker makes its limbs clickable.

local Armor = require(script.Parent.Parent.Logic.Armor)
local Limbs = require(script.Parent.Parent.Logic.Limbs)

export type Figure = {
	frame: Frame,
	parts: { [string]: TextButton },
	set: (figure: Figure, limb: string, fraction: number, broken: boolean) -> (),
	armor: (figure: Figure, region: string, share: number) -> (),
}

local LimbFigure = {}

LimbFigure.ASPECT = 0.8 -- width against height
-- Where each limb is on the figure, seen from behind (your right is on the right): x, y, w, h.
local AT: { [string]: { number } } = {
	Head = { 0.335, 0, 0.33, 0.2 },
	Chest = { 0.255, 0.215, 0.49, 0.385 },
	LeftArm = { 0, 0.215, 0.24, 0.385 },
	RightArm = { 0.76, 0.215, 0.24, 0.385 },
	LeftLeg = { 0.255, 0.615, 0.237, 0.385 },
	RightLeg = { 0.508, 0.615, 0.237, 0.385 },
}
local VEST = Color3.fromRGB(96, 170, 255)

local function set(figure: Figure, limb: string, fraction: number, broken: boolean)
	local part = figure.parts[limb]
	part.BackgroundColor3 = Limbs.color(fraction, broken)
	part.BackgroundTransparency = if broken then 0.05 else 0.22
end

-- Worn armor: a blue line around the limbs of its region (Logic/Armor), thinner as it wears out.
local function armor(figure: Figure, region: string, share: number)
	for limb, part in figure.parts do
		if Armor.regionOf(limb) == region then
			local stroke = part:FindFirstChildOfClass("UIStroke") :: UIStroke
			stroke.Color = if share > 0 then VEST else Color3.new(0, 0, 0)
			stroke.Thickness = if share > 0 then 1.5 + 2 * share else 1.5
			part.ZIndex = if share > 0 then 2 else 1 -- over its neighbours' outlines
		end
	end
end

function LimbFigure.new(parent: Instance, clickable: boolean?): Figure
	local frame = Instance.new("Frame")
	frame.Name = "Body"
	frame.BackgroundTransparency = 1
	frame.Parent = parent
	local parts: { [string]: TextButton } = {}
	for _, limb in Limbs.ORDER do
		local at = AT[limb]
		local part = Instance.new("TextButton")
		part.Name = limb
		part.Text = ""
		part.AutoButtonColor = false
		part.Active = clickable == true
		part.Interactable = clickable == true
		part.Selectable = clickable == true
		part.Position = UDim2.fromScale(at[1], at[2])
		part.Size = UDim2.fromScale(at[3], at[4])
		part.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = if limb == "Head" then UDim.new(0.3, 0) else UDim.new(0, 2)
		corner.Parent = part
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Thickness = 1.5
		stroke.Color = Color3.new(0, 0, 0)
		stroke.Parent = part
		part.Parent = frame
		parts[limb] = part
	end
	local figure: Figure = { frame = frame, parts = parts, set = set, armor = armor }
	for _, limb in Limbs.ORDER do
		set(figure, limb, 1, false)
	end
	return figure
end

-- Reads a player's character ("L_<limb>" percent, "Broken").
function LimbFigure.show(figure: Figure, character: Instance)
	local broken = tostring(character:GetAttribute("Broken") or "")
	for _, limb in Limbs.ORDER do
		local percent = character:GetAttribute(`L_{limb}`)
		figure:set(
			limb,
			if type(percent) == "number" then percent / 100 else 1,
			string.find(broken, limb, 1, true) ~= nil
		)
	end
end

return LimbFigure
