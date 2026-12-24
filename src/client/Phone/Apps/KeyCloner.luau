--!strict
-- Key Cloner: opens cars that only answer to their own smart key. It finds the owner among the people around, copies the
-- key while the phone is held up close to them, and then unlocks the car from here.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local CarConfig = require(ReplicatedStorage.Shared.Config.CarMods)
local Interface = require(ReplicatedStorage.Shared.Config.Sounds.Interface)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Route = require(ReplicatedStorage.Shared.Logic.Route)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Kit = require(script.Parent.Parent.Kit)

local player = Players.LocalPlayer
local LIST_RANGE = 150
local CYAN = Color3.fromRGB(60, 214, 255)

type Car = { model: Model, id: number, name: string, distance: number, copied: boolean, lock: any }

local function here(): Vector3?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function cars(): { Car }
	local pos, folder = here(), Workspace:FindFirstChild("Vehicles")
	local list: { Car } = {}
	if pos == nil or folder == nil then
		return list
	end
	local keys = {}
	for key in string.gmatch((player:GetAttribute("Keys") :: string?) or "", "%d+") do
		keys[tonumber(key) :: number] = true
	end
	for _, model in folder:GetChildren() do
		local id = model:GetAttribute("LockId")
		local root = if model:IsA("Model") then model.PrimaryPart else nil
		if type(id) == "number" and root and (model:GetAttribute("Lock") == "key" or keys[id]) then
			local spec = Vehicles[model:GetAttribute("VehicleId") :: string]
			local d = (root.Position - pos).Magnitude
			if spec and (d < LIST_RANGE or keys[id]) then
				table.insert(list, {
					model = model :: Model,
					id = id,
					name = spec.displayName,
					distance = d,
					copied = keys[id] == true,
					lock = model:GetAttribute("Lock"),
				})
			end
		end
	end
	table.sort(list, function(a, b)
		return a.distance < b.distance
	end)
	return list
end

local function ownerOf(id: number): Model?
	for _, model in CollectionService:GetTagged("KeyOwner") do
		if model:GetAttribute("KeyFor") == id and model:IsDescendantOf(Workspace) then
			return model :: Model
		end
	end
	return nil
end

local function open(page: Frame, _phone: any): () -> ()
	local scan = Kit.frame(page, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
	local list = Kit.list(page, 4, 10)

	-- The hunt: a ring that fills, bars for how close they are, and a button to hold.
	local ring = Kit.frame(scan, UDim2.new(0.5, -95, 0, 34), UDim2.fromOffset(190, 190), Kit.CARD, 95)
	local rim = Instance.new("UIStroke")
	rim.Thickness = 7
	rim.Color = Kit.LINE
	rim.Parent = ring
	local sweep = Instance.new("UIGradient")
	sweep.Rotation = 90
	sweep.Parent = rim
	Kit.icon(ring, Art.apps.cloner, UDim2.new(0.5, -40, 0.5, -58), 80)
	local percent = Kit.text(
		ring,
		"0%",
		26,
		{ font = Kit.HEAVY, align = Enum.TextXAlignment.Center, at = UDim2.new(0, 0, 0.5, 30) }
	)
	local title =
		Kit.text(scan, "", 22, { font = Kit.HEAVY, align = Enum.TextXAlignment.Center, at = UDim2.fromOffset(0, 244) })
	local where = Kit.text(scan, "", 16, {
		color = Kit.SOFT,
		align = Enum.TextXAlignment.Center,
		at = UDim2.fromOffset(20, 276),
		size = UDim2.new(1, -40, 0, 44),
		wrap = true,
	})
	local bars: { Frame } = {}
	for i = 1, 5 do
		local h = 10 + i * 9
		bars[i] = Kit.frame(scan, UDim2.new(0.5, -62 + (i - 1) * 26, 0, 388 - h), UDim2.fromOffset(18, h), Kit.LINE, 4)
	end
	local hold = Kit.button(
		scan,
		"Hold to copy",
		Kit.BLUE,
		function() end,
		UDim2.new(1, -60, 0, 62),
		UDim2.fromOffset(30, 412)
	)
	hold.TextSize = 20
	Kit.button(scan, "Stop", Kit.CARD, function()
		Net.fireServer("KeyStop")
		player:SetAttribute("KeyTargetOff", player:GetAttribute("KeyTarget"))
	end, UDim2.new(1, -60, 0, 40), UDim2.fromOffset(30, 486))

	local holding = false
	local function setHold(on: boolean)
		if holding ~= on then
			holding = on
			Net.fireServer("KeyCopy", on)
			hold.BackgroundColor3 = if on then CYAN else Kit.BLUE
		end
	end
	hold.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			setHold(true)
		end
	end)
	hold.InputEnded:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			setHold(false)
		end
	end)

	local glow = Instance.new("Highlight")
	glow.FillColor, glow.OutlineColor = CYAN, CYAN
	glow.FillTransparency = 0.55
	glow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	glow.Enabled = false
	glow.Parent = player:WaitForChild("PlayerGui")

	local signature = ""
	local heard = 0 -- tenths of the copy that have beeped
	local copies = player:GetAttributeChangedSignal("Keys"):Connect(function()
		Sfx.flat(Interface.copied)
	end)
	local function fill()
		local all = cars()
		local parts = {}
		for _, car in all do
			table.insert(parts, `{car.id}{car.copied}{car.lock}{math.floor(car.distance / 10)}`)
		end
		local sign = table.concat(parts, "|")
		if sign == signature and #all > 0 then
			return
		end
		signature = sign
		Kit.clear(list)
		Kit.heading(list, "Smart-key cars nearby")
		if #all == 0 then
			Kit.note(list, "Nothing in range. Dearer parked cars have smart keys: walk up to one and open this app.")
		end
		for _, car in all do
			local away = Route.distance(car.distance)
			Kit.row(list, {
				icon = Art.apps.cloner,
				title = car.name,
				sub = if car.lock ~= "key"
					then `Open, {away}`
					elseif car.copied then `Key copied, {away}`
					else `Locked, {away}`,
				subColor = if car.copied then Kit.GREEN else nil,
				buttons = if car.lock ~= "key"
					then nil
					elseif car.copied then {
						{
							text = "Unlock",
							color = if car.distance <= CarConfig.unlockRange then Kit.GREEN else Kit.LINE,
							tap = function()
								Net.fireServer("KeyUnlock", car.id)
							end,
						},
					}
					else {
						{
							text = "Find",
							tap = function()
								player:SetAttribute("KeyTargetOff", nil)
								Net.fireServer("KeyScan", car.id)
							end,
						},
					},
			})
		end
	end

	local acc = 1
	local link = RunService.RenderStepped:Connect(function(dt: number)
		acc += dt
		local id = player:GetAttribute("KeyTarget")
		local hunting = type(id) == "number" and player:GetAttribute("KeyTargetOff") ~= id
		scan.Visible, list.Visible = hunting, not hunting
		if not hunting then
			setHold(false)
			glow.Enabled = false
			if acc > 0.5 then
				acc = 0
				fill()
			end
			return
		end
		signature = ""
		local progress = (player:GetAttribute("KeyProgress") :: number?) or 0
		local tenth = math.floor(progress * 10)
		if tenth > heard then
			Sfx.flat(Interface.copying, 1, 1 + tenth * 0.05)
		end
		heard = tenth
		local owner = ownerOf(id :: number)
		local torso = owner and owner:FindFirstChild("Torso")
		local pos = here()
		glow.Adornee = owner
		glow.Enabled = owner ~= nil
		local d = if torso and torso:IsA("BasePart") and pos then (torso.Position - pos).Magnitude else math.huge
		local close = d <= CarConfig.keyRange
		title.Text = if d == math.huge then "Looking for the owner" elseif close then "In range" else "Owner found"
		where.Text = if d == math.huge
			then "The signal comes and goes."
			elseif close then "Stay close and hold the button."
			else `{Route.distance(d)} away. They glow blue: walk up to them.`
		percent.Text = `{math.floor(progress * 100)}%`
		rim.Color = if progress > 0 then CYAN else Kit.LINE
		sweep.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, if progress > 0 then 0.75 else 0),
			NumberSequenceKeypoint.new(math.clamp(1 - progress, 0.001, 0.998), if progress > 0 then 0.75 else 0),
			NumberSequenceKeypoint.new(math.clamp(1 - progress, 0.001, 0.998) + 0.001, 0),
			NumberSequenceKeypoint.new(1, 0),
		})
		local strength = math.clamp(math.ceil(5 - (d - CarConfig.keyRange) / 28), if d == math.huge then 0 else 1, 5)
		for i, bar in bars do
			bar.BackgroundColor3 = if i <= strength then CYAN else Kit.LINE
		end
		hold.AutoButtonColor = close
		if not holding then
			hold.BackgroundColor3 = if close then Kit.BLUE else Kit.LINE
		end
	end)
	return function()
		link:Disconnect()
		copies:Disconnect()
		setHold(false)
		glow:Destroy()
	end
end

return { id = "cloner", title = "Key Cloner", icon = Art.apps.cloner, order = 5, open = open }
