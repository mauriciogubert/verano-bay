--!strict
-- PhoneController (GAME_PROMPT 7.10, 7.12): the in-game phone. P, DPadUp or the
-- touch PHONE button opens it. Tabs:
--   Garage   your cars (player attribute Garage, JSON from GarageService) -> SpawnCar;
--            Cruiser while on duty
--   Jobs     every robbery's state and timer (ReplicatedStorage.MapBlips)
--   Crew     invite online players, answer invites, leave, invite friends
--   Team     Criminals / Police (the server says why in a toast when it refuses)
--   Passive  passive mode on / off

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

local ACCENT = Color3.fromRGB(255, 140, 0)
local PANEL = Color3.fromRGB(20, 22, 26)
local ROW = Color3.fromRGB(34, 37, 43)
local TABS = { "Garage", "Jobs", "Crew", "Team", "Passive" }

local PhoneController = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local phone: Frame
local body: ScrollingFrame
local tabButtons: { [string]: TextButton } = {}
local touchButton: TextButton
local current = "Jobs"
local pendingInvites: { { id: number, name: string, expires: number } } = {}

local function corner(parent: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end

local function label(parent: Instance, text: string, size: number?, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, 0, 0, (size or 14) + 8)
	l.Font = Enum.Font.GothamBold
	l.TextSize = size or 14
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.Text = text
	l.Parent = parent
	return l
end

local function button(parent: Instance, text: string, onTap: () -> (), primary: boolean?): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(84, 30)
	b.BackgroundColor3 = if primary then ACCENT else Color3.fromRGB(60, 64, 72)
	b.TextColor3 = if primary then PANEL else Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.Text = text
	corner(b, 6)
	b.Activated:Connect(onTap)
	b.Parent = parent
	return b
end

-- A row: text on the left, optional buttons on the right.
local function row(text: string, buttons: { { text: string, tap: () -> (), primary: boolean? } }?)
	local r = Instance.new("Frame")
	r.Size = UDim2.new(1, 0, 0, 44)
	r.BackgroundColor3 = ROW
	corner(r, 6)
	local l = label(r, text, 13)
	l.Position = UDim2.fromOffset(10, 0)
	l.Size = UDim2.new(1, -20 - 90 * #(buttons or {}), 1, 0)
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.TextWrapped = false
	for i, def in buttons or {} do
		local b = button(r, def.text, def.tap, def.primary)
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -8 - (i - 1) * 90, 0.5, 0)
	end
	r.Parent = body
end

local function clear()
	for _, c in body:GetChildren() do
		if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
end

local function clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local render: () -> ()

local function drawGarage()
	label(body, "GARAGE", 16, ACCENT)
	local ok, list = pcall(function()
		return HttpService:JSONDecode((player:GetAttribute("Garage") :: string?) or "[]")
	end)
	if not ok or type(list) ~= "table" or #list == 0 then
		label(body, "No cars yet. Buy one at Bayview Motors.", 13)
	else
		for _, car in list do
			local spec = (Vehicles :: any)[car.modelId]
			local name = if spec and spec.displayName then spec.displayName else tostring(car.modelId)
			row(name, {
				{
					text = "Spawn",
					primary = true,
					tap = function()
						Net.fireServer("SpawnCar", tostring(car.guid))
					end,
				},
			})
		end
	end
	if player:GetAttribute("Police") == true then
		row("Police cruiser", {
			{
				text = "Spawn",
				primary = true,
				tap = function()
					Net.fireServer("SpawnCruiser")
				end,
			},
		})
	end
end

local function drawJobs()
	label(body, "JOBS", 16, ACCENT)
	local folder = ReplicatedStorage:FindFirstChild("MapBlips")
	if folder == nil then
		return
	end
	local t = Workspace:GetServerTimeNow()
	local list = {}
	for _, blip in folder:GetChildren() do
		if blip:GetAttribute("RobberyId") ~= nil then
			table.insert(list, blip)
		end
	end
	table.sort(list, function(a, b)
		return tostring(a:GetAttribute("Label")) < tostring(b:GetAttribute("Label"))
	end)
	for _, blip in list do
		local state = blip:GetAttribute("State")
		local status = tostring(state)
		if state == "CLOSED" then
			status = `opens in {clock(((blip:GetAttribute("OpensAt") :: number?) or t) - t)}`
		elseif state == "OPEN" then
			local closes = (blip:GetAttribute("ClosesAt") :: number?) or 0
			status = if closes > 0 then `open · closes in {clock(closes - t)}` else "open"
		elseif state == "COOLDOWN" then
			status = `reopens in {clock(((blip:GetAttribute("ReopensAt") :: number?) or t) - t)}`
		elseif state == "IN_PROGRESS" then
			status = "being robbed"
		end
		row(`{blip:GetAttribute("Label")}  ·  {status}`)
	end
end

local function drawCrew()
	label(body, "CREW", 16, ACCENT)
	local crew = player:GetAttribute("Crew")
	local now = os.clock()
	for i = #pendingInvites, 1, -1 do
		if pendingInvites[i].expires < now then
			table.remove(pendingInvites, i)
		end
	end
	for _, inv in pendingInvites do
		row(`Invite from {inv.name}`, {
			{
				text = "Decline",
				tap = function()
					Net.fireServer("CrewAnswer", inv.id, false)
					table.remove(pendingInvites, table.find(pendingInvites, inv) or 0)
					render()
				end,
			},
			{
				text = "Accept",
				primary = true,
				tap = function()
					Net.fireServer("CrewAnswer", inv.id, true)
					table.remove(pendingInvites, table.find(pendingInvites, inv) or 0)
					render()
				end,
			},
		})
	end
	if type(crew) == "string" and crew ~= "" then
		label(body, "Your crew", 13, Color3.fromRGB(160, 165, 175))
		for _, p in Players:GetPlayers() do
			if p:GetAttribute("Crew") == crew then
				row(p.DisplayName .. (if tostring(p.UserId) == crew then "  (leader)" else ""))
			end
		end
		row("Leave the crew", { {
			text = "Leave",
			tap = function()
				Net.fireServer("CrewLeave")
			end,
		} })
	end
	label(body, "Online players", 13, Color3.fromRGB(160, 165, 175))
	local any = false
	for _, p in Players:GetPlayers() do
		if p ~= player and (p:GetAttribute("Crew") == nil or p:GetAttribute("Crew") == "") then
			any = true
			row(p.DisplayName, {
				{
					text = "Invite",
					primary = true,
					tap = function()
						Net.fireServer("CrewInvite", p.UserId)
					end,
				},
			})
		end
	end
	if not any then
		label(body, "Nobody else free right now.", 13)
	end
	row("Invite friends to Verano Bay", {
		{
			text = "Invite",
			primary = true,
			tap = function()
				task.spawn(function()
					local ok, can = pcall(function()
						return SocialService:CanSendGameInviteAsync(player)
					end)
					if ok and can then
						SocialService:PromptGameInvite(player)
					end
				end)
			end,
		},
	})
end

local function drawTeam()
	label(body, "TEAM", 16, ACCENT)
	local cop = player:GetAttribute("Police") == true
	label(body, if cop then "You're on duty with the Verano PD." else "You're a criminal.", 13)
	label(
		body,
		"Police needs rank 5, no Heat and an empty bag. The team holds about a third of the server.",
		12,
		Color3.fromRGB(160, 165, 175)
	)
	row("Criminals", {
		{
			text = if cop then "Switch" else "Current",
			primary = cop,
			tap = function()
				Net.fireServer("SetTeam", "Criminals")
			end,
		},
	})
	row("Police", {
		{
			text = if cop then "Current" else "Join",
			primary = not cop,
			tap = function()
				Net.fireServer("SetTeam", "Police")
			end,
		},
	})
end

local function drawPassive()
	label(body, "PASSIVE MODE", 16, ACCENT)
	local on = player:GetAttribute("Passive") == true
	label(
		body,
		"Passive players can't shoot or be shot by players, and crashes don't damage their car. Any Heat or robbery turns it off.",
		12,
		Color3.fromRGB(160, 165, 175)
	)
	row(if on then "Passive mode is ON" else "Passive mode is OFF", {
		{
			text = if on then "Turn off" else "Turn on",
			primary = true,
			tap = function()
				Net.fireServer("SetPassive", not on)
			end,
		},
	})
end

render = function()
	if not phone.Visible then
		return
	end
	clear()
	for name, b in tabButtons do
		b.BackgroundColor3 = if name == current then ACCENT else ROW
		b.TextColor3 = if name == current then PANEL else Color3.new(1, 1, 1)
	end
	if current == "Garage" then
		drawGarage()
	elseif current == "Jobs" then
		drawJobs()
	elseif current == "Crew" then
		drawCrew()
	elseif current == "Team" then
		drawTeam()
	else
		drawPassive()
	end
end

-- ButtonB closes the open phone: with a tab selected, the D-pad navigates the UI instead.
local closeContext: InputContext? = nil

local function toggle()
	phone.Visible = not phone.Visible
	render()
	if closeContext then
		closeContext.Enabled = phone.Visible
	end
	if phone.Visible then
		local preferred = UserInputService.PreferredInput
		if preferred == Enum.PreferredInput.Gamepad or preferred == Enum.PreferredInput.MicroGamepad then
			task.spawn(function()
				RunService.PreRender:Wait()
				if phone.Visible then
					GuiService.SelectedObject = tabButtons[current]
				end
			end)
		end
	else
		local selected = GuiService.SelectedObject
		if selected ~= nil and selected:IsDescendantOf(phone) then
			GuiService.SelectedObject = nil
		end
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "Phone"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3

	phone = Instance.new("Frame")
	phone.AnchorPoint = Vector2.new(1, 1)
	phone.Position = UDim2.new(1, -16, 1, -16)
	phone.Size = UDim2.new(0, 320, 1, -32)
	phone.BackgroundColor3 = PANEL
	phone.Visible = false
	corner(phone, 14)
	local stroke = Instance.new("UIStroke")
	stroke.Color = ACCENT
	stroke.Thickness = 2
	stroke.Parent = phone
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(320, 460)
	sizeLimit.Parent = phone
	phone.Parent = gui

	local tabs = Instance.new("Frame")
	tabs.BackgroundTransparency = 1
	tabs.Position = UDim2.fromOffset(10, 10)
	tabs.Size = UDim2.new(1, -20, 0, 30)
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 4)
	tabLayout.Parent = tabs
	tabs.Parent = phone
	for _, name in TABS do
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(0.2, -4, 1, 0)
		b.BackgroundColor3 = ROW
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 11
		b.Text = name
		corner(b, 6)
		b.Activated:Connect(function()
			current = name
			render()
		end)
		b.Parent = tabs
		tabButtons[name] = b
	end

	body = Instance.new("ScrollingFrame")
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(10, 48)
	body.Size = UDim2.new(1, -20, 1, -58)
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollBarThickness = 4
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = body
	body.Parent = phone

	touchButton = Instance.new("TextButton")
	touchButton.AnchorPoint = Vector2.new(1, 0)
	touchButton.Position = UDim2.new(1, -100, 0.3, 96)
	touchButton.Size = UDim2.fromOffset(84, 40)
	touchButton.BackgroundColor3 = PANEL
	touchButton.TextColor3 = ACCENT
	touchButton.Font = Enum.Font.GothamBold
	touchButton.TextSize = 14
	touchButton.Text = "PHONE"
	touchButton.Position = UDim2.new(1, -16, 0.3, 96)
	corner(touchButton, 8)
	touchButton.Activated:Connect(toggle)
	touchButton.Parent = gui

	gui.Parent = player:WaitForChild("PlayerGui")
end

function PhoneController:Start()
	build()
	local context = Instance.new("InputContext")
	context.Name = "Phone"
	context.Priority = 800
	context.Parent = player
	local action = Instance.new("InputAction")
	action.Name = "Toggle"
	action.Type = Enum.InputActionType.Bool
	for _, key in { Enum.KeyCode.P, Enum.KeyCode.DPadUp } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = context
	action.Pressed:Connect(toggle)

	local closer = Instance.new("InputContext")
	closer.Name = "PhoneOpen"
	closer.Priority = 900
	closer.Sink = false
	closer.Enabled = false
	closer.Parent = player
	local close = Instance.new("InputAction")
	close.Name = "Close"
	close.Type = Enum.InputActionType.Bool
	local closeBinding = Instance.new("InputBinding")
	closeBinding.KeyCode = Enum.KeyCode.ButtonB
	closeBinding.Parent = close
	close.Parent = closer
	close.Pressed:Connect(function()
		if phone.Visible then
			toggle()
		end
	end)
	closeContext = closer

	local function syncTouch()
		touchButton.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	end
	syncTouch()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(syncTouch)

	Net.onClientEvent("CrewInvited", function(leaderUserId: number, name: string)
		table.insert(pendingInvites, { id = leaderUserId, name = name, expires = os.clock() + 60 })
		if current == "Crew" then
			render()
		end
	end)
	for _, attr in { "Crew", "Police", "Passive", "Garage" } do
		player:GetAttributeChangedSignal(attr):Connect(render)
	end
	-- Other players' Crew attribute decides who is listed as crew or free to invite.
	local crewConns: { [Player]: RBXScriptConnection } = {}
	local function watchCrew(p: Player)
		if p == player or crewConns[p] ~= nil then
			return
		end
		crewConns[p] = p:GetAttributeChangedSignal("Crew"):Connect(function()
			if current == "Crew" then
				render()
			end
		end)
	end
	for _, p in Players:GetPlayers() do
		watchCrew(p)
	end
	Players.PlayerAdded:Connect(function(p: Player)
		watchCrew(p)
		render()
	end)
	Players.PlayerRemoving:Connect(function(p: Player)
		local conn = crewConns[p]
		if conn ~= nil then
			conn:Disconnect()
			crewConns[p] = nil
		end
		task.defer(render)
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			if current == "Jobs" then
				render()
			end
		end
	end)
end

return PhoneController
