-- Studio tool: low-poly hair, hats and things people carry (PP_*), built with MeshKit. Measured from the middle of an
-- R6 head (hair, hats), torso (PP_Backpack, PP_Tote) or arm (PP_Phone, PP_Cup, PP_Bag), 5 studs up. People.build(name, MK);
-- People.install(MK) publishes them all into ReplicatedStorage.PedParts, where Shared.Util.Outfit finds them.
local cos, sin, pi = math.cos, math.sin, math.pi
local Y = 5
local M = {}
local function L(K, l, c)
	K:layer(l):color(c or "#ffffff")
end
local function bx(K, c, x, y, z, w, h, d, o)
	o = o or {}
	o.bottom = true
	K:color(c)
	K:box(x, y + Y, z, w, h, d, o)
end
local function cap(K) -- the hair every style starts from
	L(K, "paint")
	bx(K, "#ffffff", 0, 0.3, 0.05, 1.36, 0.46, 1.36, { taper = { 0.8, 0.8 } })
	bx(K, "#e8e8e8", 0, -0.3, 0.42, 1.34, 0.75, 0.56)
	bx(K, "#f4f4f4", -0.6, -0.05, 0.05, 0.2, 0.5, 0.7)
	bx(K, "#f4f4f4", 0.6, -0.05, 0.05, 0.2, 0.5, 0.7)
end
function M.PP_Short(K)
	cap(K)
	bx(K, "#dddddd", -0.2, 0.42, -0.62, 0.9, 0.24, 0.2)
end
function M.PP_Quiff(K)
	cap(K)
	bx(K, "#ffffff", 0, 0.52, -0.4, 1.15, 0.5, 0.7, { taper = { 0.8, 0.6 }, shift = { 0, 0.12 } })
end
function M.PP_Bob(K)
	cap(K)
	bx(K, "#eeeeee", -0.64, -0.62, 0.12, 0.26, 1.1, 1.05)
	bx(K, "#eeeeee", 0.64, -0.62, 0.12, 0.26, 1.1, 1.05)
	bx(K, "#dddddd", 0, -0.62, 0.52, 1.4, 1.1, 0.44)
	bx(K, "#ffffff", 0, 0.36, -0.6, 1.2, 0.24, 0.2)
end
function M.PP_Long(K)
	cap(K)
	bx(K, "#eeeeee", -0.64, -0.9, 0.14, 0.24, 1.4, 0.9)
	bx(K, "#eeeeee", 0.64, -0.9, 0.14, 0.24, 1.4, 0.9)
	bx(K, "#d8d8d8", 0, -1.7, 0.6, 1.3, 2.2, 0.34, { taper = { 1.06, 1 } })
	bx(K, "#ffffff", 0.3, 0.3, -0.6, 0.7, 0.32, 0.2)
end
function M.PP_Pony(K)
	cap(K)
	bx(K, "#888888", 0, 0.26, 0.82, 0.34, 0.34, 0.2)
	K:color("#f0f0f0")
	K:blob(0, Y + 0.1, 1.08, 0.3, 0.42, 0.3, 3, 0.08)
	K:blob(0, Y - 0.5, 1.12, 0.24, 0.5, 0.22, 4, 0.08)
end
function M.PP_Bun(K)
	cap(K)
	K:color("#f0f0f0")
	K:blob(0, Y + 0.92, 0.2, 0.4, 0.34, 0.4, 5, 0.06)
end
function M.PP_Afro(K)
	L(K, "paint")
	K:color("#ffffff")
	K:blob(0, Y + 0.48, 0.2, 0.98, 0.74, 0.86, 6, 0.08)
	bx(K, "#e0e0e0", 0, -0.3, 0.4, 1.4, 0.8, 0.6)
end
function M.PP_Curly(K)
	cap(K)
	for i = 0, 8 do
		local a = i * 0.7 + 0.2
		K:color(if i % 2 == 0 then "#ffffff" else "#e4e4e4")
		K:blob(cos(a) * 0.5, Y + 0.6 + (i % 3) * 0.1, sin(a) * 0.5 + 0.05, 0.32, 0.27, 0.32, 10 + i, 0.08)
	end
end
function M.PP_Mohawk(K)
	L(K, "paint")
	for i = 0, 4 do
		bx(K, if i % 2 == 0 then "#ffffff" else "#e0e0e0", 0, 0.42 - math.max(0, i - 2) * 0.24, -0.5 + i * 0.29, 0.26, 0.62, 0.28, { taper = { 0.6, 0.5 } })
	end
end
function M.PP_Beard(K)
	L(K, "paint")
	bx(K, "#ffffff", 0, -0.78, -0.42, 0.98, 0.52, 0.5, { taper = { 1.16, 1.1 } })
end
function M.PP_Cap(K)
	L(K, "paint")
	K:color("#ffffff")
	K:cyl(0, Y + 0.3, 0.04, 0.72, 0.5, 8, { r2 = 0.5, bottom = true, turn = 22.5 })
	bx(K, "#d0d0d0", 0, 0.28, -0.86, 0.95, 0.09, 0.6)
	bx(K, "#ffffff", 0, 0.78, 0.04, 0.16, 0.08, 0.16)
end
function M.PP_Beanie(K)
	L(K, "paint")
	K:color("#ffffff")
	K:cyl(0, Y + 0.42, 0.04, 0.7, 0.5, 8, { r2 = 0.38, bottom = true, turn = 22.5 })
	K:color("#cfcfcf")
	K:cyl(0, Y + 0.2, 0.04, 0.76, 0.26, 8, { bottom = true, turn = 22.5 })
	K:blob(0, Y + 1.02, 0.04, 0.2, 0.2, 0.2, 7, 0.06)
end
function M.PP_Sunhat(K)
	L(K, "trim", "#e8cf94")
	K:color("#e8cf94")
	K:cyl(0, Y + 0.3, 0, 1.3, 0.1, 10, { bottom = true })
	K:cyl(0, Y + 0.4, 0, 0.72, 0.5, 10, { r2 = 0.56 })
	K:color("#c8423a")
	K:cyl(0, Y + 0.4, 0, 0.75, 0.16, 10)
end
function M.PP_Hardhat(K)
	L(K, "trim", "#ffc52e")
	K:color("#ffc52e")
	K:cyl(0, Y + 0.28, 0, 0.92, 0.08, 10, { bottom = true })
	K:cyl(0, Y + 0.36, 0, 0.76, 0.52, 10, { r2 = 0.42 })
	bx(K, "#e8a81e", 0, 0.42, 0, 0.2, 0.52, 1.4, { taper = { 1, 0.62 } })
end
function M.PP_Chef(K)
	L(K, "trim", "#f6f4ee")
	K:color("#f6f4ee")
	K:cyl(0, Y + 0.3, 0, 0.7, 0.5, 8, { bottom = true })
	K:blob(0, Y + 1.0, 0, 0.86, 0.4, 0.86, 8, 0.06)
end
function M.PP_Headphones(K)
	L(K, "paint")
	bx(K, "#ffffff", -0.7, -0.2, 0, 0.22, 0.5, 0.5)
	bx(K, "#ffffff", 0.7, -0.2, 0, 0.22, 0.5, 0.5)
	bx(K, "#d0d0d0", 0, 0.78, 0, 1.5, 0.12, 0.24)
	bx(K, "#d0d0d0", -0.72, 0.28, 0, 0.1, 0.55, 0.24)
	bx(K, "#d0d0d0", 0.72, 0.28, 0, 0.1, 0.55, 0.24)
end
function M.PP_Backpack(K)
	L(K, "paint")
	bx(K, "#ffffff", 0, -0.8, 0.86, 1.4, 1.6, 0.72, { taper = { 0.9, 0.8 } })
	bx(K, "#d0d0d0", 0, -0.7, 1.28, 1, 0.7, 0.26)
	for _, x in { -0.55, 0.55 } do
		bx(K, "#c0c0c0", x, -0.5, -0.54, 0.22, 1.5, 0.08)
		bx(K, "#c0c0c0", x, 0.98, 0, 0.22, 0.08, 1.12)
	end
end
function M.PP_Tote(K)
	L(K, "paint")
	bx(K, "#ffffff", 1.2, -1.5, 0.1, 0.4, 1.1, 1.1, { taper = { 1, 1.1 } })
	bx(K, "#d0d0d0", 1.12, -0.4, -0.25, 0.08, 1.4, 0.12)
	bx(K, "#d0d0d0", 1.12, -0.4, 0.4, 0.08, 1.4, 0.12)
end
function M.PP_Phone(K)
	L(K, "trim", "#1c1f28")
	bx(K, "#1c1f28", 0, -1.22, -0.35, 0.46, 0.1, 0.8)
	bx(K, "#7fe0ff", 0, -1.13, -0.35, 0.38, 0.04, 0.68)
end
function M.PP_Cup(K)
	L(K, "trim", "#f6f4ee")
	K:color("#f6f4ee")
	K:cyl(0, Y - 1.3, -0.5, 0.2, 0.6, 7, { r2 = 0.26, bottom = true })
	K:color("#8a5a38")
	K:cyl(0, Y - 0.72, -0.5, 0.28, 0.1, 7)
	K:color("#c8843c")
	K:cyl(0, Y - 1.12, -0.5, 0.25, 0.24, 7)
end
function M.PP_Bag(K)
	L(K, "paint")
	bx(K, "#ffffff", 0, -2.4, 0, 0.55, 1.1, 1)
	bx(K, "#c8c8c8", 0, -1.35, -0.28, 0.1, 0.42, 0.1)
	bx(K, "#c8c8c8", 0, -1.35, 0.28, 0.1, 0.42, 0.1)
end

local People = { List = {} }
for n in M do
	table.insert(People.List, n)
end
table.sort(People.List)
function People.build(name, MK)
	local K = MK.new(name)
	K:size(4, 4, 8)
	K.collide = { trim = "none", paint = "none" }
	M[name](K)
	return K
end
function People.install(MK)
	local RS = game:GetService("ReplicatedStorage")
	local folder = RS:FindFirstChild("PedParts") or Instance.new("Folder")
	folder.Name = "PedParts"
	folder.Parent = RS
	local done = 0
	for _, name in People.List do
		local made = People.build(name, MK):finish()
		local part = made:FindFirstChildWhichIsA("MeshPart", true)
		local tint = part.Name == "paint"
		part.Name = string.sub(name, 4)
		part:SetAttribute("Offset", part.Position - Vector3.new(0, Y, 0))
		part:SetAttribute("Tint", tint)
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Massless, part.CastShadow = false, false, false, false, true, false
		local old = folder:FindFirstChild(part.Name)
		if old then
			old:Destroy()
		end
		part.Parent = folder
		made:Destroy()
		done += 1
	end
	return done
end
return People
