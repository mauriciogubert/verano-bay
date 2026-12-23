--!strict
-- Client: text that reads on any background: white with a thin black outline, no box behind it. Sizes are given for a
-- screen 900 px high and follow the real one.

local Workspace = game:GetService("Workspace")

local HudText = {}

HudText.FONT = Font.fromEnum(Enum.Font.Arial)
HudText.BOLD = Font.new("rbxasset://fonts/families/Arial.json", Enum.FontWeight.Bold)
HudText.NUMBERS = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Heavy)

type Entry = { size: number, stroke: UIStroke, least: number }
local entries: { [TextLabel | TextButton]: Entry } = {}

function HudText.scale(): number
	local camera = Workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.new(1600, 900)
	-- Narrow windows and phones shrink less than their height says.
	return math.clamp(math.min(size.Y / 900, size.X / 1200), 0.5, 2)
end

local function fit(label: any, entry: Entry)
	local px = math.max(entry.least, math.round(entry.size * HudText.scale()))
	label.TextSize = px
	entry.stroke.Thickness = math.max(1.4, px * 0.055)
end

function HudText.dress(label: any, size: number, font: Font?, least: number?)
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.FontFace = font or HudText.FONT
	label.TextColor3 = Color3.new(1, 1, 1)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0, 0, 0)
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
	local entry = { size = size, stroke = stroke, least = least or 12 }
	if entries[label] == nil then
		label.Destroying:Once(function()
			entries[label] = nil
		end)
	end
	entries[label] = entry
	fit(label, entry)
	return stroke
end

function HudText.new(name: string, parent: Instance, size: number, font: Font?, least: number?): (TextLabel, UIStroke)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Text = ""
	local stroke = HudText.dress(label, size, font, least)
	label.Parent = parent
	return label, stroke
end

local function refit()
	for label, entry in entries do
		fit(label, entry)
	end
end

local watching: RBXScriptConnection? = nil
local function watch()
	if watching then
		watching:Disconnect()
	end
	local camera = Workspace.CurrentCamera
	if camera then
		watching = camera:GetPropertyChangedSignal("ViewportSize"):Connect(refit)
	end
	refit()
end
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch)
watch()

return HudText
