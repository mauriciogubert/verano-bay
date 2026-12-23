--!strict
-- Studio tool: what the heist site builders share when they furnish a building with published kits (Kit_*).
--   local S = SiteKit.new(parent: Instance, origin: CFrame)     everything below is placed relative to origin
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local SiteKit = {}
SiteKit.__index = SiteKit
SiteKit.WARM, SiteKit.SOFT, SiteKit.COOL = Color3.fromRGB(255, 214, 160), Color3.fromRGB(255, 240, 218), Color3.fromRGB(206, 226, 255)

function SiteKit.new(parent: Instance, origin: CFrame): any
	return setmetatable({ parent = parent, origin = origin }, SiteKit)
end

function SiteKit:part(name: string, size: Vector3, cf: CFrame, color: Color3?, parent: Instance?): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame = name, size, self.origin * cf
	p.Color = color or Color3.new(1, 1, 1)
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored, p.CanTouch = true, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent or self.parent
	return p
end

-- A block that only keeps people out (or in): what is seen there is a mesh without collisions.
function SiteKit:block(size: Vector3, cf: CFrame): Part
	local p = self:part("Block", size, cf)
	p.Transparency, p.CastShadow = 1, false
	return p
end

function SiteKit:marker(tag: string, cf: CFrame, attributes: { [string]: any }?, size: Vector3?): Part
	local p = self:part(tag, size or Vector3.new(2, 0.4, 2), cf)
	p.Transparency, p.CanCollide, p.CanQuery, p.CastShadow = 1, false, false, false
	for key, value in attributes or {} do
		p:SetAttribute(key, value)
	end
	CollectionService:AddTag(p, tag)
	return p
end

-- People who belong here (BuildCrowd reads them): members = "anim x z yaw seat;...", seat 0 = standing.
function SiteKit:people(role: string, cf: CFrame, members: string)
	self:marker("CrowdGroup", cf, { Role = role, Members = members })
end

function SiteKit:light(x: number, y: number, z: number, range: number, brightness: number, color: Color3?)
	local p = self:part("Lamp", Vector3.new(0.4, 0.4, 0.4), CFrame.new(x, y, z))
	p.Transparency, p.CanCollide, p.CanQuery, p.CastShadow = 1, false, false, false
	local l = Instance.new("PointLight")
	l.Range, l.Brightness, l.Color, l.Shadows, l.Parent = range, brightness, color or SiteKit.WARM, false, p
end

function SiteKit:kit(name: string, cf: CFrame?, parent: Instance?): Model
	local m = ServerStorage:FindFirstChild("Kit"):FindFirstChild(name):Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("SurfaceGui") then
			local b = d.Parent :: BasePart
			d.MaxDistance = math.clamp(math.max(b.Size.X, b.Size.Y, b.Size.Z) * 22, 90, 900)
		elseif d:IsA("BasePart") then
			local kind = string.match(d.Name, "^%a+")
			if kind == "clear" then
				d.Material, d.Transparency, d.CastShadow = Enum.Material.Glass, 0.76, false
			elseif kind == "mirror" then
				d.Material, d.Reflectance = Enum.Material.Glass, 0.35
			elseif kind == "deco" then
				d.CastShadow = false
			end
		end
	end
	m:PivotTo(self.origin * (cf or CFrame.new()))
	m.Parent = parent or self.parent
	return m
end

-- Ties what is seen to an invisible handle: subject until the step is done, after from then on.
function SiteKit.tie(handle: BasePart, subject: Instance?, after: Instance?)
	for name, value in { Subject = subject :: any, After = after :: any } do
		local o = Instance.new("ObjectValue")
		o.Name, o.Value, o.Parent = name, value, handle
	end
	if after then -- not to be seen in the place as it is saved
		for _, d in after:GetDescendants() do
			if d:IsA("BasePart") then
				d:SetAttribute("Clear", d.Transparency)
				d:SetAttribute("Solid", d.CanCollide)
				d.Transparency, d.CanCollide = 1, false
			end
		end
	end
end

-- A step or a door that is only a handle from now on: what is seen there are the two models.
function SiteKit.dress(part: BasePart, subject: Instance?, after: Instance?)
	for _, d in part:GetChildren() do
		if d:IsA("ObjectValue") then
			d:Destroy()
		end
	end
	part.Transparency, part.CastShadow = 1, false
	part:SetAttribute("Clear", 1)
	SiteKit.tie(part, subject, after)
end

-- Old block work in a decor model: names in gone are removed, names in ghost stay as invisible walls and floors.
function SiteKit.sweep(decor: Instance, gone: { string }, ghost: { string })
	for _, d in decor:GetChildren() do
		if table.find(gone, d.Name) then
			d:Destroy()
		elseif d:IsA("BasePart") and table.find(ghost, d.Name) then
			d.Transparency, d.CastShadow = 1, false
			d.Name = "Block"
		end
	end
end

return SiteKit
