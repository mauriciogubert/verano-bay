--!strict
-- NightController (docs/plans/island-city-art.md): the day/night cycle and the city's night lighting.
--   * A 20-minute cycle from the server clock, so every client shows the same time of day: 14 minutes of day
--     (06:30 to 18:30), then 6 minutes of night.
--   * At night, NightNeon parts (tower edges, crowns, bands, helipad rings) turn Neon in their DayColor, and the
--     PointLights of NightLight lamp heads switch on. By day the neon parts are a muted steel tint.
--   * NightWindow parts (tower window clusters) glow in their NightColor when their NightOn attribute is true.
--   * Searchlight anchors get a client-side beam that sweeps the sky at night.
--   * A graded night look (ambient, exposure, atmosphere, bloom, colour grade) blends in over dusk and dawn.
--   * Setting the Lighting attribute "DebugClock" (hours, 0..24) overrides the server clock, for testing the look.
--   * Parts that stream in later get the current look as they arrive.
--   * The nearest street lamp is heard when the lamps switch at dusk and dawn.
-- Lighting is local to each client, so nothing here replicates.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Places = require(ReplicatedStorage.Shared.Config.Sounds.Places)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)

local NightController = {}

local CYCLE = 20 * 60
local DAY_SHARE = 0.7
local DAY_START, DAY_END = 6.5, 18.5
local STEEL = Color3.fromRGB(70, 76, 92)
local WINDOW_OFF = Color3.fromRGB(30, 40, 64)
local BEAM_ELEVATION = math.rad(55)
local BEAM_REACH = 700
local WINDOW_GLOW = 0.6

local NIGHT_AMBIENT = Color3.fromRGB(62, 58, 92)
local NIGHT_OUTDOOR = Color3.fromRGB(78, 76, 122)
local NIGHT_EXPOSURE = 0.35
local NIGHT_ATMOSPHERE_COLOR = Color3.fromRGB(112, 88, 168)
local NIGHT_ATMOSPHERE_DECAY = Color3.fromRGB(56, 40, 108)
local NIGHT_TINT = Color3.fromRGB(232, 226, 255)

type DayLook = {
	ambient: Color3,
	outdoor: Color3,
	exposure: number,
	atmosphere: { density: number, color: Color3, decay: Color3, haze: number }?,
	bloom: { intensity: number, size: number, threshold: number }?,
}

type Searchlight = { target: Part, beam: Beam, index: number }

local isNight: boolean? = nil
local dayLook: DayLook? = nil
local atmosphereFx: Atmosphere? = nil
local bloomFx: BloomEffect? = nil
local gradeFx: ColorCorrectionEffect? = nil
local searchlights: { [Instance]: Searchlight } = {}
local searchlightCount = 0

-- Hours (0-24) at server time `t`.
local function clockAt(t: number): number
	local p = (t % CYCLE) / CYCLE
	if p < DAY_SHARE then
		return DAY_START + (p / DAY_SHARE) * (DAY_END - DAY_START)
	end
	local nightHours = 24 - (DAY_END - DAY_START)
	return (DAY_END + ((p - DAY_SHARE) / (1 - DAY_SHARE)) * nightHours) % 24
end

local function nightAt(clock: number): boolean
	return clock >= 18.75 or clock < 6.25
end

local function dimmed(color: Color3): Color3
	return Color3.new(color.R * WINDOW_GLOW, color.G * WINDOW_GLOW * 0.96, color.B * WINDOW_GLOW * 0.88)
end

local function applyNeon(part: Instance, night: boolean)
	if not part:IsA("BasePart") then
		return
	end
	local dayColor = part:GetAttribute("DayColor")
	local color = if typeof(dayColor) == "Color3" then dayColor else part.Color
	if night then
		part.Material = Enum.Material.Neon
		-- Lit windows keep their colour instead of burning out to white.
		part.Color = if part.Name == "night" then dimmed(color) else color
	else
		part.Material = Enum.Material.SmoothPlastic
		part.Color = color:Lerp(STEEL, 0.65)
	end
end

local function applyLight(head: Instance, night: boolean)
	local light = head:FindFirstChildOfClass("PointLight")
	if light then
		light.Enabled = night
	end
	if head:IsA("BasePart") then
		head.Material = if night then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

local function applyWindow(part: Instance, night: boolean)
	if not part:IsA("BasePart") then
		return
	end
	local color = part:GetAttribute("NightColor")
	if night and part:GetAttribute("NightOn") == true and typeof(color) == "Color3" then
		part.Material = Enum.Material.Neon
		part.Color = if part.Name == "lit" then dimmed(color) else color
	else
		part.Material = Enum.Material.Glass
		part.Color = WINDOW_OFF
	end
end

local function removeSearchlight(anchor: Instance)
	local state = searchlights[anchor]
	if not state then
		return
	end
	searchlights[anchor] = nil
	state.beam:Destroy()
	state.target:Destroy()
	local attachment = anchor:FindFirstChild("BeamA")
	if attachment then
		attachment:Destroy()
	end
end

local function setupSearchlight(anchor: Instance)
	if not anchor:IsA("BasePart") or searchlights[anchor] then
		return
	end
	local beamA = Instance.new("Attachment")
	beamA.Name = "BeamA"
	beamA.Parent = anchor
	local target = Instance.new("Part")
	target.Name = "SearchTarget"
	target.Size = Vector3.new(1, 1, 1)
	target.Transparency = 1
	target.Anchored = true
	target.CanCollide = false
	target.CanQuery = false
	target.CanTouch = false
	target.Position = anchor.Position
	target.Parent = anchor
	local beamB = Instance.new("Attachment")
	beamB.Name = "BeamB"
	beamB.Parent = target
	local beam = Instance.new("Beam")
	beam.Attachment0 = beamA
	beam.Attachment1 = beamB
	beam.Width0 = 3
	beam.Width1 = 70
	beam.Color = ColorSequence.new(Color3.fromRGB(190, 220, 255))
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Transparency = NumberSequence.new(0.55, 0.95)
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Enabled = isNight == true
	beam.Parent = anchor
	searchlightCount += 1
	searchlights[anchor] = { target = target, beam = beam, index = searchlightCount }
end

local function sweepSearchlights()
	local t = os.clock() * 0.35
	for anchor, state in searchlights do
		if anchor:IsA("BasePart") then
			local yaw = t + state.index * 2.1
			local flat = math.cos(BEAM_ELEVATION)
			local dir = Vector3.new(math.cos(yaw) * flat, math.sin(BEAM_ELEVATION), math.sin(yaw) * flat)
			state.target.Position = anchor.Position + dir * BEAM_REACH
		end
	end
end

-- The relays of the street lamp nearest the camera.
local function lampsSound()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local best, at = 70, nil :: Vector3?
	for _, head in CollectionService:GetTagged("NightLight") do
		if head:IsA("BasePart") and (head.Position - camera.CFrame.Position).Magnitude < best then
			best, at = (head.Position - camera.CFrame.Position).Magnitude, head.Position
		end
	end
	if at then
		Sfx.play(Places.lampsOn, at)
	end
end

local function applyAll(night: boolean)
	for _, part in CollectionService:GetTagged("NightNeon") do
		applyNeon(part, night)
	end
	for _, head in CollectionService:GetTagged("NightLight") do
		applyLight(head, night)
	end
	for _, window in CollectionService:GetTagged("NightWindow") do
		applyWindow(window, night)
	end
	for _, state in searchlights do
		state.beam.Enabled = night
	end
end

-- Hours (0-24) now: the DebugClock attribute when set, otherwise the shared server clock.
local function currentClock(): number
	local forced = Lighting:GetAttribute("DebugClock")
	if typeof(forced) == "number" then
		return forced % 24
	end
	return clockAt(Workspace:GetServerTimeNow())
end

-- 0 by day, 1 at night: ramps over 18:00-18:45 and back over 05:45-06:30, smoothed.
local function nightBlend(clock: number): number
	local k = 0
	if clock >= 18.75 or clock < 5.75 then
		k = 1
	elseif clock >= 18 then
		k = (clock - 18) / 0.75
	elseif clock < 6.5 then
		k = 1 - (clock - 5.75) / 0.75
	end
	return k * k * (3 - 2 * k)
end

local function mix(a: number, b: number, k: number): number
	return a + (b - a) * k
end

-- Remember the day look once, and make sure the colour grade exists.
local function captureDayLook()
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	atmosphereFx = atmosphere
	bloomFx = bloom
	dayLook = {
		ambient = Lighting.Ambient,
		outdoor = Lighting.OutdoorAmbient,
		exposure = Lighting.ExposureCompensation,
		atmosphere = if atmosphere
			then {
				density = atmosphere.Density,
				color = atmosphere.Color,
				decay = atmosphere.Decay,
				haze = atmosphere.Haze,
			}
			else nil,
		bloom = if bloom then { intensity = bloom.Intensity, size = bloom.Size, threshold = bloom.Threshold } else nil,
	}
	local existing = Lighting:FindFirstChild("NightGrade")
	if existing and existing:IsA("ColorCorrectionEffect") then
		gradeFx = existing
	else
		local grade = Instance.new("ColorCorrectionEffect")
		grade.Name = "NightGrade"
		grade.TintColor = Color3.new(1, 1, 1)
		grade.Contrast = 0
		grade.Saturation = 0
		grade.Brightness = 0
		grade.Parent = Lighting
		gradeFx = grade
	end
end

-- Blend every graded property between the day look and the night target by k (0..1).
local function applyGrade(k: number)
	local day = dayLook
	if not day then
		return
	end
	Lighting.Ambient = day.ambient:Lerp(NIGHT_AMBIENT, k)
	Lighting.OutdoorAmbient = day.outdoor:Lerp(NIGHT_OUTDOOR, k)
	Lighting.ExposureCompensation = mix(day.exposure, NIGHT_EXPOSURE, k)
	local atmosphere, dayAtmosphere = atmosphereFx, day.atmosphere
	if atmosphere and dayAtmosphere then
		atmosphere.Density = mix(dayAtmosphere.density, 0.3, k)
		atmosphere.Color = dayAtmosphere.color:Lerp(NIGHT_ATMOSPHERE_COLOR, k)
		atmosphere.Decay = dayAtmosphere.decay:Lerp(NIGHT_ATMOSPHERE_DECAY, k)
		atmosphere.Haze = mix(dayAtmosphere.haze, 2, k)
	end
	local bloom, dayBloom = bloomFx, day.bloom
	if bloom and dayBloom then
		bloom.Intensity = mix(dayBloom.intensity, 0.32, k)
		bloom.Size = mix(dayBloom.size, 22, k)
		bloom.Threshold = mix(dayBloom.threshold, 1.35, k)
	end
	local grade = gradeFx
	if grade then
		grade.TintColor = Color3.new(1, 1, 1):Lerp(NIGHT_TINT, k)
		grade.Contrast = mix(0, 0.06, k)
		grade.Saturation = mix(0, 0.05, k)
		grade.Brightness = 0
	end
end

function NightController:Init() end

function NightController:Start()
	captureDayLook()
	CollectionService:GetInstanceAddedSignal("NightNeon"):Connect(function(part)
		applyNeon(part, isNight == true)
	end)
	CollectionService:GetInstanceAddedSignal("NightLight"):Connect(function(head)
		applyLight(head, isNight == true)
	end)
	CollectionService:GetInstanceAddedSignal("NightWindow"):Connect(function(window)
		applyWindow(window, isNight == true)
	end)
	CollectionService:GetInstanceAddedSignal("NightSearchlight"):Connect(setupSearchlight)
	CollectionService:GetInstanceRemovedSignal("NightSearchlight"):Connect(removeSearchlight)
	for _, anchor in CollectionService:GetTagged("NightSearchlight") do
		setupSearchlight(anchor)
	end
	local acc = math.huge
	RunService.Heartbeat:Connect(function(dt)
		if isNight == true then
			sweepSearchlights()
		end
		acc += dt
		if acc < 0.5 then
			return
		end
		acc = 0
		local clock = currentClock()
		Lighting.ClockTime = clock
		applyGrade(nightBlend(clock))
		local night = nightAt(clock)
		if night ~= isNight then
			if isNight ~= nil then
				lampsSound()
			end
			isNight = night
			applyAll(night)
		end
	end)
end

return NightController
