--!strict
-- The call screen: a big picture, how long, pick up and hang up.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Interface = require(ReplicatedStorage.Shared.Config.Sounds.Interface)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)
local Kit = require(script.Parent.Parent.Kit)
local Line = require(script.Parent.Parent.Line)

local CENTRE = Enum.TextXAlignment.Center

local function round(parent: Instance, icon: any, color: Color3, x: number, tap: () -> ()): ImageButton
	local b = Instance.new("ImageButton")
	b.AnchorPoint = Vector2.new(0.5, 1)
	b.Position = UDim2.new(x, 0, 1, -44)
	b.Size = UDim2.fromOffset(76, 76)
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	Kit.round(b, 38)
	Kit.round(Kit.icon(b, icon, UDim2.new(), 76), 38)
	b.Activated:Connect(tap)
	Kit.tapped(b)
	b.Parent = parent
	return b
end

local function open(page: Frame, phone: any): () -> ()
	page.BackgroundTransparency = 0
	page.BackgroundColor3 = Color3.new(1, 1, 1)
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(Color3.fromRGB(38, 62, 92), Color3.fromRGB(12, 14, 22))
	shade.Parent = page
	local layer = Kit.frame(page, UDim2.new(), UDim2.fromScale(1, 1))
	local status: TextLabel
	local function draw()
		layer:ClearAllChildren()
		local halo =
			Kit.frame(layer, UDim2.new(0.5, -80, 0, 60), UDim2.fromOffset(160, 160), Color3.fromRGB(70, 104, 150), 80)
		halo.Name = "Halo"
		halo.BackgroundTransparency = 0.6
		Kit.portrait(layer, Line.id, UDim2.new(0.5, -66, 0, 74), 132)
		Kit.text(
			layer,
			Line.name,
			28,
			{ font = Kit.HEAVY, align = CENTRE, at = UDim2.fromOffset(16, 236), size = UDim2.new(1, -32, 0, 36) }
		)
		status = Kit.text(layer, "", 17, {
			color = Color3.fromRGB(190, 206, 230),
			align = CENTRE,
			at = UDim2.fromOffset(16, 274),
			size = UDim2.new(1, -32, 0, 24),
		})
		if Line.state == "talking" then
			Kit.text(layer, `Type in the chat to talk. Only {Line.name} and whoever stands near you can read it.`, 15, {
				color = Color3.fromRGB(160, 176, 204),
				align = CENTRE,
				wrap = true,
				at = UDim2.fromOffset(34, 318),
				size = UDim2.new(1, -68, 0, 66),
			})
		end
		if Line.state == "incoming" then
			round(layer, Art.apps.hangup, Kit.RED, 0.27, function()
				Line.answer(false)
			end)
			round(layer, Art.apps.call, Kit.GREEN, 0.73, function()
				Line.answer(true)
			end)
		elseif Line.state == "idle" then
			Kit.button(layer, "Back", Kit.LINE, function()
				phone.openApp("contacts")
			end, UDim2.fromOffset(150, 44), UDim2.new(0.5, -75, 1, -92))
		else
			round(layer, Art.apps.hangup, Kit.RED, 0.5, Line.hang)
		end
	end
	draw()
	local link = Line.changed:Connect(draw)
	local beat = RunService.RenderStepped:Connect(function()
		if Line.state == "talking" then
			status.Text = Kit.clock(os.clock() - Line.since)
		elseif Line.state == "ringing" then
			status.Text = "Ringing" .. string.rep(".", 1 + math.floor(os.clock() * 2) % 3)
		elseif Line.state == "incoming" then
			status.Text = "is calling you"
		else
			status.Text = if Line.why ~= "" then Line.why else "Call ended"
		end
		local halo = layer:FindFirstChild("Halo")
		if halo and halo:IsA("Frame") then
			local grow = if Line.state == "ringing" or Line.state == "incoming" then (os.clock() % 1.2) / 1.2 else 0
			halo.Size = UDim2.fromOffset(150 + 50 * grow, 150 + 50 * grow)
			halo.Position = UDim2.new(0.5, -75 - 25 * grow, 0, 65 - 25 * grow)
			halo.BackgroundTransparency = 0.5 + 0.5 * grow
		end
	end)
	return function()
		(link :: any):Disconnect()
		beat:Disconnect()
	end
end

-- The line can be heard: ringing either way, picked up, put down.
local function sounds()
	local ring: Sfx.Handle? = nil
	local was = Line.state
	Line.changed:Connect(function()
		local state = Line.state
		if state == was then
			if state == "idle" then
				Sfx.flat(Interface.callEnd) -- a call that never got through
			end
			return
		end
		was = state
		if ring then
			ring:stop()
			ring = nil
		end
		if state == "incoming" then
			ring = Sfx.loop(Interface.ring)
		elseif state == "ringing" then
			ring = Sfx.loop(Interface.ringBack)
		elseif state == "talking" then
			Sfx.flat(Interface.callConnect)
		else
			Sfx.flat(Interface.callEnd)
		end
	end)
end

local function start(phone: any)
	sounds()
	Line.changed:Connect(function()
		if Line.state == "incoming" then
			phone.notify("call", Line.name, "is calling. Tap to answer", 21, nil, Line.id)
		else
			phone.quiet("call")
		end
	end)
end

return {
	id = "call",
	title = "Call",
	icon = Art.apps.call,
	order = 90,
	full = true,
	hidden = true,
	open = open,
	start = start,
}
