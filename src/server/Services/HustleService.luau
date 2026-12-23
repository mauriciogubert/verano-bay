--!strict
-- HustleService: side jobs by text. Now and then Rico (Config/Phone.hustle) wants a certain car brought to a garage, or a
-- package taken across town against the clock. HustleAnswer takes or refuses it; HustleAsk calls him for one.
-- PhoneSync "hustle": { state = "offer" | "on" | "done" | "over", text, at?, label?, ends?, pay? }.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Phone)
local CarMods = require(ReplicatedStorage.Shared.Logic.CarMods)
local Logic = require(ReplicatedStorage.Shared.Logic.Phone)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local EconomyService = require(script.Parent.EconomyService)
local HeatService = require(script.Parent.HeatService)
local ProgressionService = require(script.Parent.ProgressionService)
local VehicleService = require(script.Parent.VehicleService)
local Notify = require(script.Parent.Parent.Util.Notify)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)

local H = Config.hustle
local CAR_RANGE = 34 -- from the garage's bay
local ASK_WAIT = 90

type Spot = { at: Vector3, label: string }
type Job = {
	kind: string, -- "car" | "package"
	stage: string, -- "offer" | "fetch" | "bring"
	from: Spot?,
	to: Spot,
	car: string?,
	pay: number,
	seconds: number,
	ends: number,
	marker: BasePart?,
}

local HustleService = {}
local jobs: { [Player]: Job } = {}
local nextAt: { [Player]: number } = {}
local askedAt: { [Player]: number } = {}
local fronts: { Spot } = {}
local bays: { Spot } = {}
local kinds: { string } = {}
local rng = Random.new()

local function tell(player: Player, state: string, text: string, job: Job?, at: Spot?)
	Net.fireClient("PhoneSync", player, "hustle", {
		state = state,
		text = text,
		at = if at then at.at else nil,
		label = if at then at.label else nil,
		ends = if job and job.stage ~= "offer" then Workspace:GetServerTimeNow() + job.ends - os.clock() else nil,
		pay = if job then job.pay else nil,
	})
end

local function wait(player: Player)
	nextAt[player] = os.clock() + rng:NextNumber(H.least, H.most)
end

local function drop(player: Player)
	local job = jobs[player]
	jobs[player] = nil
	if job and job.marker then
		job.marker:Destroy()
	end
	wait(player)
end

local function done(player: Player, job: Job)
	EconomyService:Grant(player, job.pay, "hustle")
	ProgressionService:AddXP(player, 60, "hustle")
	drop(player)
	tell(player, "done", `Beautiful. ${job.pay} is yours. I never texted you.`)
	Notify.send(player, `Rico paid ${job.pay}`, "good")
end

local function groundAt(spot: Spot): Vector3
	local hit = Workspace:Raycast(spot.at + Vector3.new(0, 3, 0), Vector3.new(0, -16, 0))
	return if hit then hit.Position else spot.at - Vector3.new(0, 3, 0)
end

-- A parcel to pick up, or the place to leave it.
local function mark(player: Player, job: Job, spot: Spot, fetch: boolean)
	if job.marker then
		job.marker:Destroy()
	end
	local box = Instance.new("Part")
	box.Name = "HustlePackage"
	box.Size = Vector3.new(2.6, 1.8, 2)
	box.Color = Color3.fromRGB(176, 132, 84)
	box.Material = Enum.Material.Cardboard
	box.Anchored = true
	box.CanCollide = false
	box.CanTouch = false
	box.Transparency = if fetch then 0 else 0.55
	box.CFrame = CFrame.new(groundAt(spot) + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0)
	box:SetAttribute("For", player.UserId)
	local tape = Instance.new("Part")
	tape.Name = "Tape"
	tape.Size = Vector3.new(0.5, 1.84, 2.04)
	tape.Color = Color3.fromRGB(226, 204, 150)
	tape.Material = Enum.Material.SmoothPlastic
	tape.Transparency = box.Transparency
	tape.Anchored, tape.CanCollide, tape.CanTouch, tape.CanQuery = true, false, false, false
	tape.CFrame = box.CFrame
	tape.Parent = box
	local prompt = Instance.new("ProximityPrompt")
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
	prompt.ActionText = if fetch then "Take the package" else "Leave the package"
	prompt.ObjectText = "Package"
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt.Parent = box
	prompt.Triggered:Connect(function(who: Player)
		if who ~= player or jobs[player] ~= job or player:GetAttribute("Downed") == true then
			return
		end
		if fetch then
			job.stage = "bring"
			job.ends = os.clock() + job.seconds
			mark(player, job, job.to, false)
			tell(player, "on", `Got it? {job.to.label}, and don't open it.`, job, job.to)
		else
			done(player, job)
		end
	end)
	box.Parent = Workspace
	job.marker = box
end

local function far(from: Vector3, list: { Spot }, least: number, most: number): Spot?
	local fit = {}
	for _, spot in list do
		local d = (spot.at - from).Magnitude
		if d >= least and d <= most then
			table.insert(fit, spot)
		end
	end
	return if #fit > 0 then fit[rng:NextInteger(1, #fit)] else nil
end

local function offer(player: Player, kind: string?): boolean
	local pos = PlayerPositions.of(player)
	if pos == nil or jobs[player] then
		return false
	end
	local job: Job? = nil
	local text = ""
	local shown: Spot? = nil
	if kind == "car" or (kind == nil and rng:NextNumber() < 0.5 and #kinds > 0) then
		local to = far(pos, bays, 500, 3500)
		local id = kinds[rng:NextInteger(1, #kinds)]
		if to and Vehicles[id] then
			local pay = Logic.carPay(CarMods.worth(Vehicles[id]))
			job = {
				kind = "car",
				stage = "offer",
				from = nil,
				to = to,
				car = id,
				pay = pay,
				seconds = H.carSeconds,
				ends = os.clock() + H.answer,
				marker = nil,
			}
			text = `Got a buyer for a {Vehicles[id].displayName}. Any colour, any owner. Bring it to {to.label}: ${pay}. You in?`
			shown = to
		end
	else
		local from = far(pos, fronts, 100, 2400)
		local to = if from then far(from.at, fronts, 900, 3600) else nil
		if from and to then
			local pay, seconds = Logic.packagePay((to.at - from.at).Magnitude)
			job = {
				kind = "package",
				stage = "offer",
				from = from,
				to = to,
				car = nil,
				pay = pay,
				seconds = seconds,
				ends = os.clock() + H.answer,
				marker = nil,
			}
			text = `Package waiting outside {from.label}. It has to be at {to.label} in {seconds // 60} min {seconds % 60} s. ${pay}. You in?`
			shown = from
		end
	end
	if job == nil then
		return false
	end
	jobs[player] = job
	tell(player, "offer", text, job, shown)
	return true
end

function HustleService:Offer(player: Player, kind: string?): boolean
	return offer(player, kind)
end

local function answer(player: Player, yes: boolean)
	local job = jobs[player]
	if job == nil then
		return
	end
	if job.stage ~= "offer" or not yes then
		drop(player)
		tell(player, "over", if job.stage == "offer" then "Your loss. I'll ask my cousin." else "You're out? Fine. I remember things.")
		return
	end
	if job.kind == "car" then
		job.stage = "bring"
		job.ends = os.clock() + job.seconds
		tell(player, "on", `Find a {Vehicles[job.car :: string].displayName}, lose the police, drive it into {job.to.label}.`, job, job.to)
	else
		job.stage = "fetch"
		job.ends = os.clock() + 300
		mark(player, job, job.from :: Spot, true)
		tell(player, "on", `It's outside {(job.from :: Spot).label}. The clock starts when you pick it up.`, job, job.from)
	end
end

local function step(player: Player, now: number)
	local job = jobs[player]
	if job == nil then
		if
			now >= (nextAt[player] or math.huge)
			and player:GetAttribute("Police") ~= true
			and player:GetAttribute("Jailed") ~= true
			and HeatService:GetHeat(player) == 0
		then
			if not offer(player) then
				wait(player)
			end
		end
		return
	end
	if now > job.ends then
		drop(player)
		tell(player, "over", if job.stage == "offer" then "Too slow. Found somebody else." else "Time's up. The buyer walked.")
		return
	end
	if job.kind == "car" and job.stage == "bring" then
		local model = VehicleService:DrivenBy(player)
		local root = if model then model.PrimaryPart else nil
		if
			model
			and root
			and model:GetAttribute("VehicleId") == job.car
			and (root.Position - job.to.at).Magnitude < CAR_RANGE
		then
			if model:GetAttribute("PersonalCar") == true then
				if model:GetAttribute("HustleTold") ~= true then
					model:SetAttribute("HustleTold", true)
					tell(player, "on", "Not your own car. I don't want your papers anywhere near this.", job, job.to)
				end
			elseif HeatService:GetHeat(player) == 0 then
				VehicleService:Eject(model)
				task.delay(0.6, function()
					if model.Parent then
						VehicleService:Despawn(model)
					end
				end)
				done(player, job)
			end
		end
	end
end

function HustleService:Init()
	Net.onServerEvent("HustleAnswer", answer)
	Net.onServerEvent("HustleAsk", function(player: Player)
		if jobs[player] then
			tell(player, "over", "One thing at a time.")
		elseif HeatService:GetHeat(player) > 0 or player:GetAttribute("Police") == true then
			tell(player, "over", "Not while the police are listening.")
		elseif os.clock() - (askedAt[player] or -math.huge) < ASK_WAIT then
			tell(player, "over", "Nothing new. Try me in a minute or two.")
		else
			askedAt[player] = os.clock()
			if not offer(player) then
				tell(player, "over", "Nothing around where you are.")
			end
		end
	end)
	local function join(player: Player)
		nextAt[player] = os.clock() + H.first
	end
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		join(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		drop(player)
		nextAt[player], askedAt[player] = nil, nil
	end)
end

function HustleService:Start()
	for _, front in CollectionService:GetTagged("StoreFront") do
		if front:IsA("BasePart") then
			-- Beside the door, clear of the cash machine.
			local at = front.Position
			for _, side in { 8, -8, 20, -20 } do
				at = front.Position + front.CFrame.LookVector * 7 + front.CFrame.RightVector * side
				local free = true
				for _, atm in CollectionService:GetTagged("Atm") do
					free = free and (atm.Position - at).Magnitude > 11
				end
				if free then
					break
				end
			end
			table.insert(fronts, {
				at = at,
				label = (front:GetAttribute("Label") :: string?) or "the store",
			})
		end
	end
	for _, bay in CollectionService:GetTagged("ModShop") do
		if bay:IsA("BasePart") and bay:GetAttribute("Blip") == true then
			table.insert(bays, { at = bay.Position, label = `Torque Bros, {Logic.area(bay.Position)}` })
		end
	end
	-- Only cars that are parked somewhere.
	local seen = {}
	for _, copy in CollectionService:GetTagged("ParkedCar") do
		local id = copy:GetAttribute("Spec")
		if type(id) == "string" and not seen[id] and Vehicles[id] and Vehicles[id].price > 0 then
			seen[id] = true
			table.insert(kinds, id)
		end
	end
	task.spawn(function()
		while task.wait(0.5) do
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				step(player, now)
			end
		end
	end)
end

return HustleService
