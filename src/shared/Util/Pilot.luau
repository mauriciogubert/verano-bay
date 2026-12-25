--!strict
-- Client: the stick of an aircraft, for VehicleController. W and S are power (a helicopter flies forward and back), A and
-- D turn, Space pulls up, Shift or Ctrl goes down. With a mouse a plane also follows the view: its nose comes round to
-- where the player looks. Gamepad: triggers for power, left stick to steer. Touch: the steering slider, GAS and BRAKE,
-- and two more buttons, UP and DOWN.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Vehicles = require("../Config/Vehicles")
local Flight = require("../Logic/Flight")

local AIM_SIDE, AIM_UP = 1.3, 1.05 -- radians the view may be ahead of the nose
local TAXI = 25 -- studs/s: slower than this the mouse only looks around

export type Pilot = {
	air: Flight.Air,
	yaw: number, -- where the plane should head
	pitch: number,
	mouse: boolean, -- the view steers
}

local Pilot = {}

local up: InputAction, down: InputAction
local context: InputContext

local function bind(name: string, keys: { Enum.KeyCode }): InputAction
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.Name = key.Name
		binding.KeyCode = key
		binding.Parent = action
	end
	local touch = Instance.new("InputBinding")
	touch.Name = "Touch"
	touch.Parent = action
	action.Parent = context
	return action
end

local function setup()
	if context then
		return
	end
	context = Instance.new("InputContext")
	context.Name = "Flying"
	context.Priority = 2001
	context.Enabled = false
	up = bind("Up", { Enum.KeyCode.Space, Enum.KeyCode.ButtonR1 })
	down = bind("Down", { Enum.KeyCode.LeftShift, Enum.KeyCode.LeftControl, Enum.KeyCode.ButtonL1 })
	context.Parent = ReplicatedStorage:WaitForChild("Inputs")
end

function Pilot.new(spec: Vehicles.VehicleSpec, cf: CFrame): Pilot?
	local air = spec.air
	if air == nil then
		return nil
	end
	setup()
	context.Enabled = true
	return { air = air, yaw = Flight.headingOf(cf.LookVector), pitch = 0, mouse = false }
end

function Pilot.stop()
	if context then
		context.Enabled = false
	end
end

-- The two touch buttons work these.
function Pilot.touch(upButton: GuiButton, downButton: GuiButton)
	local upTouch = up:FindFirstChild("Touch") :: InputBinding
	local downTouch = down:FindFirstChild("Touch") :: InputBinding
	upTouch.UIButton, downTouch.UIButton = upButton, downButton
end

function Pilot.help(air: Flight.Air): string
	local device = UserInputService.PreferredInput
	if device == Enum.PreferredInput.Touch then
		return if air.kind == "heli" then "Hold UP to take off" else "GAS to speed up, then UP to take off"
	elseif device == Enum.PreferredInput.Gamepad then
		return if air.kind == "heli" then "R1 up, L1 down, triggers fly" else "R2 power, L2 slower, stick back to climb"
	elseif air.kind == "heli" then
		return "Space up, Shift down, W S fly, A D turn"
	end
	return "W power, S slower, Space to climb, the mouse steers"
end

-- Mouse movement in radians since the last frame. False when the view should orbit instead.
function Pilot.look(self: Pilot, cf: CFrame, speed: number, moved: Vector2): boolean
	self.mouse = self.air.kind == "plane"
		and speed > TAXI
		and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	if not self.mouse then
		return false
	end
	local heading = Flight.headingOf(cf.LookVector)
	self.yaw = heading + math.clamp(Flight.wrap(self.yaw - moved.X - heading), -AIM_SIDE, AIM_SIDE)
	self.pitch = math.clamp(self.pitch - moved.Y, -AIM_UP, AIM_UP)
	return true
end

-- power: the pedals, -1..1. steer: A and D, or the left stick with its Y.
function Pilot.read(self: Pilot, cf: CFrame, power: number, steer: Vector2): Flight.Input
	local turn, lift = steer.X, 0
	if up:GetState() then
		lift += 1
	end
	if down:GetState() then
		lift -= 1
	end
	if self.air.kind == "plane" and math.abs(steer.Y) > 0.12 then
		lift = math.clamp(lift - steer.Y, -1, 1) -- the stick pulled back climbs
	end
	local aimTurn, aimLift = Flight.steer(cf, self.yaw, self.pitch)
	-- A key takes over from the mouse, which carries on from wherever the plane was brought.
	if not self.mouse or math.abs(turn) > 0.05 then
		self.yaw = Flight.headingOf(cf.LookVector)
	else
		turn = aimTurn
	end
	if self.air.kind == "plane" then
		if math.abs(lift) > 0.05 then
			self.pitch = math.clamp(Flight.pitchOf(cf), -AIM_UP, AIM_UP)
		else
			-- Hands off, it holds the pitch it has: level, once it is nearly level.
			if not self.mouse and math.abs(self.pitch) < 0.12 then
				self.pitch = 0
			end
			lift = aimLift
		end
	end
	return { throttle = power, turn = turn, lift = lift }
end

return Pilot
