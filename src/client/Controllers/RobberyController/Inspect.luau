--!strict
-- A closer look at something just stolen: it turns in two blocky hands for a moment, with its name under it.
-- Drawn in a ViewportFrame, over the game; nothing stops while it shows.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Skin = require(ReplicatedStorage.Shared.Util.Skin)

local SECONDS = 1.6
local GOLD = Color3.fromRGB(255, 205, 84)
local SILVER = Color3.fromRGB(214, 220, 228)
local DARK = Color3.fromRGB(34, 36, 42)

local Inspect = {}

local shown: CanvasGroup? = nil

local function part(parent: Instance, size: Vector3, at: CFrame, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = at
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Block
	p.Parent = parent
	return p
end

-- Each shape is built around the origin, about two studs across.
local shapes: { [string]: (parent: Instance) -> () } = {
	necklace = function(parent)
		for i = 0, 14 do
			local a = math.rad(200 + i * 10) - math.pi / 2
			local r = 0.85
			local big = if i == 7 then 0.42 else 0.17
			part(
				parent,
				Vector3.one * big,
				CFrame.new(math.cos(a + math.pi / 2) * r, math.sin(a + math.pi / 2) * r * 1.15 + 0.35, 0)
					* CFrame.Angles(0, 0, math.rad(45)),
				if i == 7 then Color3.fromRGB(90, 200, 255) else SILVER
			)
		end
	end,
	gem = function(parent)
		local color = Color3.fromRGB(150, 226, 255)
		for i = 0, 3 do
			part(parent, Vector3.new(1.1, 0.42, 1.1), CFrame.Angles(0, math.rad(i * 22.5), 0), color)
			part(
				parent,
				Vector3.new(0.72, 0.4, 0.72),
				CFrame.new(0, 0.38, 0) * CFrame.Angles(0, math.rad(i * 22.5), 0),
				color:Lerp(Color3.new(1, 1, 1), 0.4)
			)
			part(
				parent,
				Vector3.new(0.6, 0.5, 0.6),
				CFrame.new(0, -0.42, 0) * CFrame.Angles(0, math.rad(i * 22.5), 0),
				color:Lerp(Color3.new(0, 0.3, 0.6), 0.3)
			)
		end
	end,
	cash = function(parent)
		for i = 0, 2 do
			local y = -0.4 + i * 0.36
			part(
				parent,
				Vector3.new(1.7, 0.32, 0.85),
				CFrame.new(0, y, 0) * CFrame.Angles(0, math.rad(i * 7 - 7), 0),
				Color3.fromRGB(112, 168, 108)
			)
			part(
				parent,
				Vector3.new(0.4, 0.34, 0.88),
				CFrame.new(0, y, 0) * CFrame.Angles(0, math.rad(i * 7 - 7), 0),
				Color3.fromRGB(236, 226, 196)
			)
		end
	end,
	watch = function(parent)
		part(parent, Vector3.new(0.3, 1, 1), CFrame.Angles(0, math.rad(90), 0), GOLD, Enum.PartType.Cylinder)
		part(parent, Vector3.new(0.34, 0.8, 0.8), CFrame.Angles(0, math.rad(90), 0), DARK, Enum.PartType.Cylinder)
		part(parent, Vector3.new(0.05, 0.32, 0.38), CFrame.new(0, 0.14, 0), SILVER)
		part(parent, Vector3.new(0.24, 0.05, 0.38), CFrame.new(0.1, 0, 0), SILVER)
		part(parent, Vector3.new(0.14, 0.14, 0.14), CFrame.new(0.56, 0, 0), GOLD)
		for _, side in { 1, -1 } do
			for i = 1, 3 do
				part(
					parent,
					Vector3.new(0.52, 0.26, 0.14),
					CFrame.new(0, side * (0.4 + i * 0.27), -0.04 * i * i),
					if i % 2 == 0 then SILVER else GOLD
				)
			end
		end
	end,
	chips = function(parent)
		local colors = { Color3.fromRGB(196, 52, 52), DARK, Color3.fromRGB(52, 108, 196) }
		for stack = 0, 2 do
			for i = 0, 3 + stack do
				part(
					parent,
					Vector3.new(0.17, 0.72, 0.72),
					CFrame.new(-0.62 + stack * 0.62, -0.6 + i * 0.18, (stack % 2) * 0.35)
						* CFrame.Angles(0, 0, math.rad(90)),
					if i % 2 == 0 then colors[stack + 1] else Color3.fromRGB(240, 236, 224),
					Enum.PartType.Cylinder
				)
			end
		end
	end,
	bar = function(parent)
		part(parent, Vector3.new(2, 0.34, 0.92), CFrame.new(0, -0.16, 0), GOLD)
		part(parent, Vector3.new(1.86, 0.3, 0.78), CFrame.new(0, 0.12, 0), GOLD:Lerp(Color3.new(1, 1, 1), 0.2))
		part(parent, Vector3.new(0.9, 0.04, 0.4), CFrame.new(0, 0.28, 0), Color3.fromRGB(196, 146, 40))
	end,
	key = function(parent)
		part(parent, Vector3.new(0.9, 0.7, 0.24), CFrame.new(-0.45, 0, 0), DARK)
		part(parent, Vector3.new(0.3, 0.3, 0.28), CFrame.new(-0.45, 0, 0), Color3.fromRGB(214, 60, 52))
		part(parent, Vector3.new(1.1, 0.24, 0.1), CFrame.new(0.5, 0, 0), SILVER)
		part(parent, Vector3.new(0.14, 0.16, 0.1), CFrame.new(0.75, -0.18, 0), SILVER)
		part(parent, Vector3.new(0.14, 0.16, 0.1), CFrame.new(0.5, -0.18, 0), SILVER)
	end,
}

local function label(parent: Instance, y: number, size: number, color: Color3, font: Enum.Font, content: string)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromOffset(0, y)
	l.Size = UDim2.new(1, 0, 0, size + 8)
	l.Font = font
	l.TextSize = size
	l.TextColor3 = color
	l.TextStrokeTransparency = 0.4
	l.Text = content
	l.Parent = parent
end

function Inspect.show(gui: ScreenGui, shape: string, title: string, sub: string)
	if shown then
		shown:Destroy()
	end
	local build = shapes[shape]
	if build == nil then
		return
	end
	local view = math.clamp(math.min(gui.AbsoluteSize.X, gui.AbsoluteSize.Y) * 0.42, 130, 340)
	local group = Instance.new("CanvasGroup")
	group.Name = "Inspect"
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.Position = UDim2.fromScale(0.5, 0.5)
	group.Size = UDim2.fromOffset(math.max(view * 1.3, 300), view + 62)
	group.BackgroundTransparency = 1
	group.GroupTransparency = 1
	shown = group

	local frame = Instance.new("ViewportFrame")
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.fromScale(0.5, 0)
	frame.Size = UDim2.fromOffset(view * 1.3, view)
	frame.BackgroundTransparency = 1
	frame.Ambient = Color3.fromRGB(150, 146, 140)
	frame.LightColor = Color3.fromRGB(255, 244, 224)
	frame.LightDirection = Vector3.new(-0.6, -1, -0.8)
	frame.Parent = group
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 0.9, 4.6), Vector3.new(0, -0.15, 0))
	camera.Parent = frame
	frame.CurrentCamera = camera

	local item = Instance.new("Model")
	build(item)
	item.WorldPivot = CFrame.identity
	item.Parent = frame
	local skin = Skin.color(Players.LocalPlayer.Character)
	for _, side in { -1, 1 } do
		local hand = CFrame.new(side * 1.25, -0.95, 0.35) * CFrame.Angles(math.rad(-35), 0, math.rad(side * 24))
		part(frame, Vector3.new(0.6, 0.6, 0.7), hand, skin)
		part(frame, Vector3.new(0.72, 1.7, 0.8), hand * CFrame.new(0, -1.1, 0), DARK)
	end

	label(group, view, 24, GOLD, Enum.Font.GothamBlack, title)
	label(group, view + 30, 16, Color3.new(1, 1, 1), Enum.Font.GothamMedium, sub)
	group.Parent = gui

	TweenService:Create(group, TweenInfo.new(0.18), { GroupTransparency = 0 }):Play()
	local t = 0
	local spin = RunService.RenderStepped:Connect(function(dt: number)
		t += dt
		item:PivotTo(CFrame.Angles(math.rad(14), t * 2.4 - 0.9, 0) * CFrame.new(0, 0.05 * math.sin(t * 3), 0))
	end)
	group.Destroying:Connect(function()
		spin:Disconnect()
	end)
	task.delay(SECONDS, function()
		if shown == group then
			TweenService:Create(group, TweenInfo.new(0.25), { GroupTransparency = 1 }):Play()
			task.wait(0.25)
			if shown == group then
				shown = nil
			end
		end
		group:Destroy()
	end)
end

return Inspect
