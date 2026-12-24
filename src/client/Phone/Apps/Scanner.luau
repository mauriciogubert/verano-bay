--!strict
-- Peek: point it at a car and it says what the car is worth, how it is locked, whether it is alarmed or tracked and what
-- papers for it cost. Point it at a landmark to collect it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Config = require(ReplicatedStorage.Shared.Config.Phone)
local CarMods = require(ReplicatedStorage.Shared.Logic.CarMods)
local Interface = require(ReplicatedStorage.Shared.Config.Sounds.Interface)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Route = require(ReplicatedStorage.Shared.Logic.Route)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Jobs = require(script.Parent.Parent.Jobs)
local Kit = require(script.Parent.Parent.Kit)
local Marker = require(script.Parent.Parent.Marker)

local player = Players.LocalPlayer
local TEAL = Color3.fromRGB(44, 226, 196)
local REACH = 190
local SECONDS = 0.9
local CENTRE = Enum.TextXAlignment.Center

local function found(): { [string]: boolean }
	local set = {}
	for id in string.gmatch((player:GetAttribute("Scans") :: string?) or "", "%w+") do
		set[id] = true
	end
	return set
end

type Target = { key: any, model: Model?, spec: Vehicles.VehicleSpec?, mark: Config.Landmark? }

local function look(over: boolean): Target?
	local camera = Workspace.CurrentCamera
	local at = camera.ViewportSize / 2
	if not over and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		at = UserInputService:GetMouseLocation()
	end
	local ray = camera:ViewportPointToRay(at.X, at.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if player.Character then { player.Character } else {}
	local hit = Workspace:Spherecast(ray.Origin, 1.2, ray.Direction * REACH, params)
	local model = if hit then hit.Instance:FindFirstAncestorWhichIsA("Model") else nil
	while model and model ~= Workspace do
		local id = model:GetAttribute("VehicleId") or model:GetAttribute("Spec")
		if type(id) == "string" and Vehicles[id] then
			return { key = model, model = model, spec = Vehicles[id] }
		end
		model = model:FindFirstAncestorWhichIsA("Model")
	end
	local here = Jobs.here()
	for _, place in Config.landmarks do
		local to = place.at - ray.Origin
		local miss = math.deg(math.acos(math.clamp(ray.Direction:Dot(to.Unit), -1, 1)))
		if (place.at - here).Magnitude <= place.range and miss < 13 then
			return { key = place.id, mark = place }
		end
	end
	return nil
end

local function open(page: Frame, phone: any): () -> ()
	local tab = "scan"
	local layer = Kit.frame(page, UDim2.fromOffset(0, 48), UDim2.new(1, 0, 1, -48))
	local tabs: { [string]: TextButton } = {}
	local glow = Instance.new("Highlight")
	glow.FillColor, glow.OutlineColor = TEAL, TEAL
	glow.FillTransparency = 0.75
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Enabled = false
	glow.Parent = player:WaitForChild("PlayerGui")
	local target: Target? = nil
	local since = 0
	local shown: any = nil
	local ringStroke: UIStroke? = nil
	local hint: TextLabel? = nil
	local card: Frame? = nil

	local function line(parent: Instance, y: number, what: string, value: string, color: Color3?)
		Kit.text(
			parent,
			what,
			14,
			{ color = Kit.SOFT, at = UDim2.fromOffset(16, y), size = UDim2.new(0.5, -16, 0, 20) }
		)
		Kit.text(parent, value, 15, {
			font = Kit.BOLD,
			color = color,
			at = UDim2.new(0.4, 0, 0, y),
			size = UDim2.new(0.6, -16, 0, 20),
			align = Enum.TextXAlignment.Right,
		})
	end

	local function report(t: Target)
		local c = card
		if c == nil then
			return
		end
		c:ClearAllChildren()
		c.Visible = true
		Kit.round(c, 18)
		local spec, model, mark = t.spec, t.model, t.mark
		if spec and model then
			Kit.text(
				c,
				spec.displayName,
				19,
				{ font = Kit.HEAVY, at = UDim2.fromOffset(16, 12), size = UDim2.new(1, -32, 0, 24) }
			)
			Kit.text(
				c,
				`{spec.class}, {math.round(spec.topSpeed * 0.626)} mph`,
				14,
				{ color = Kit.SOFT, at = UDim2.fromOffset(16, 36), size = UDim2.new(1, -32, 0, 18) }
			)
			local kind, tracker = CarMods.security(spec)
			local lock = model:GetAttribute("Lock")
			local parked = model:GetAttribute("Spec") ~= nil
			local mine = model:GetAttribute("OwnerUserId")
			if model:GetAttribute("VehicleId") then
				tracker = model:GetAttribute("Tracker") == true
			end
			line(c, 66, "Worth", Kit.cash(CarMods.worth(spec)), Kit.GREEN)
			line(
				c,
				92,
				"Doors",
				if mine == player.UserId
					then (if lock then "Yours, locked" else "Yours, open")
					elseif lock == "owner" then "Locked by its owner"
					elseif lock == "key" or (parked and kind == "key") then "Smart key"
					elseif lock == "hotwire" or parked then "Can be hotwired"
					else "Open",
				if mine == player.UserId or (lock == nil and not parked) then Kit.GREEN else Kit.ORANGE
			)
			line(c, 118, "Alarm", if lock == "hotwire" or (parked and kind == "hotwire") then "Yes" else "No")
			line(c, 144, "Tracker", if tracker then "Yes" else "No", if tracker then Kit.RED else nil)
			line(
				c,
				170,
				"Papers",
				if mine == player.UserId
					then "In your name"
					elseif mine ~= nil then "Has an owner"
					elseif spec.class == "Police" or spec.class == "Military" then "Not a chance"
					else Kit.cash(CarMods.registerPrice(spec))
			)
			if lock == "key" then
				Kit.button(c, "Copy its key", Kit.BLUE, function()
					phone.openApp("cloner")
				end, UDim2.new(1, -32, 0, 34), UDim2.fromOffset(16, 200))
			end
		elseif mark then
			local new = not found()[mark.id]
			Kit.text(
				c,
				mark.name,
				19,
				{ font = Kit.HEAVY, at = UDim2.fromOffset(16, 12), size = UDim2.new(1, -32, 0, 24) }
			)
			Kit.text(c, if new then `New find, +{Kit.cash(Config.landmarkPay)}` else "In your collection", 14, {
				color = if new then Kit.GREEN else Kit.SOFT,
				at = UDim2.fromOffset(16, 38),
				size = UDim2.new(1, -32, 0, 18),
			})
			Kit.text(c, mark.note, 16, { wrap = true, at = UDim2.fromOffset(16, 66), size = UDim2.new(1, -32, 0, 60) })
			if new then
				Net.fireServer("ScanLandmark", mark.id)
			end
		end
	end

	local draw: () -> ()
	draw = function()
		layer:ClearAllChildren()
		target, shown, ringStroke, card, hint = nil, nil, nil, nil, nil
		glow.Enabled = false
		for id, b in tabs do
			b.BackgroundColor3 = if id == tab then TEAL else Kit.CARD
			b.TextColor3 = if id == tab then Kit.BACK else Kit.WHITE
		end
		if tab == "scan" then
			local ring = Kit.frame(layer, UDim2.new(0.5, -52, 0, 22), UDim2.fromOffset(104, 104), Kit.CARD, 52)
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 6
			stroke.Color = Kit.LINE
			stroke.Parent = ring
			ringStroke = stroke
			Kit.icon(ring, Art.apps.scanner, UDim2.fromOffset(20, 20), 64)
			hint = Kit.text(
				layer,
				"",
				16,
				{ font = Kit.BOLD, align = CENTRE, at = UDim2.fromOffset(16, 142), size = UDim2.new(1, -32, 0, 24) }
			)
			card = Kit.frame(layer, UDim2.fromOffset(14, 178), UDim2.new(1, -28, 0, 246), Kit.CARD, 18)
			if card then
				card.Visible = false
			end
		else
			local list = Kit.list(layer, 4, 10)
			local have = found()
			local n = 0
			for _ in have do
				n += 1
			end
			Kit.heading(list, `{n} of {#Config.landmarks} found. All of them: {Kit.cash(Config.landmarkAll)}`)
			local order = table.clone(Config.landmarks)
			local here = Jobs.here()
			table.sort(order, function(a, b)
				return (a.at - here).Magnitude < (b.at - here).Magnitude
			end)
			for _, place in order do
				local got = have[place.id] == true
				Kit.row(list, {
					icon = if got then Art.apps.scanner else nil,
					title = if got then place.name else "Not found yet",
					sub = if got then place.note else `{Route.distance((place.at - here).Magnitude)} away`,
					buttons = if got
						then nil
						else {
							{
								text = "Go",
								tap = function()
									Marker.set(place.at, "Something worth a look")
									phone.openApp("maps")
								end,
							},
						},
				})
			end
		end
	end
	for i, def in { { "scan", "Scan" }, { "marks", "Landmarks" } } do
		tabs[def[1]] = Kit.button(page, def[2], Kit.CARD, function()
			tab = def[1]
			draw()
		end, UDim2.new(0.5, -18, 0, 36), UDim2.new((i - 1) * 0.5, if i == 1 then 14 else 4, 0, 4))
	end
	draw()

	local acc = 0
	local beat = RunService.RenderStepped:Connect(function(dt: number)
		acc += dt
		if tab ~= "scan" or acc < 0.08 then
			return
		end
		acc = 0
		local mouse = UserInputService:GetMouseLocation()
		local body = page:FindFirstAncestor("Body") :: Frame?
		local corner = if body then body.AbsolutePosition else Vector2.zero
		local over = body ~= nil and mouse.X > corner.X and mouse.Y > corner.Y
		local t = look(over)
		if over and t == nil and shown ~= nil then
			return -- reading the card
		end
		if (t and t.key) ~= (target and target.key) then
			target, since = t, os.clock()
		end
		local part = if t then math.clamp((os.clock() - since) / SECONDS, 0, 1) else 0
		glow.Adornee = if t and t.model then t.model:FindFirstChild("Skin") or t.model else nil
		glow.Enabled = t ~= nil and t.model ~= nil
		glow.FillTransparency = 0.9 - 0.35 * part
		if ringStroke then
			ringStroke.Color = Kit.LINE:Lerp(TEAL, part)
		end
		if hint then
			hint.Text = if t == nil
				then "Point at a car or a landmark"
				elseif part < 1 then "Hold it there" .. string.rep(".", 1 + math.floor(part * 3))
				else "Got it"
		end
		if t and part >= 1 and shown ~= t.key then
			shown = t.key
			Sfx.flat(Interface.camera)
			report(t)
		end
	end)
	return function()
		beat:Disconnect()
		glow:Destroy()
	end
end

return { id = "scanner", title = "Peek", icon = Art.apps.scanner, order = 7, open = open }
