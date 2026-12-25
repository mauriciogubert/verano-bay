--!strict
-- PriceTagService: papers for a stolen car. One that stands in a silver garage (tag "SilverGarage") or in a mod
-- garage's bay ("ModShop") carries a price tag; whoever brought it, or their crew, can claim it there and it is theirs
-- from then on (GarageService:Register). In a silver garage it also waits for them as long as they are in the game.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarMods = require(ReplicatedStorage.Shared.Logic.CarMods)
local Config = require(ReplicatedStorage.Shared.Config.Garages)
local Garage = require(ReplicatedStorage.Shared.Logic.Garage)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local commas = require(ReplicatedStorage.Shared.Util.Commas)
local GarageService = require(script.Parent.GarageService)
local VehicleService = require(script.Parent.VehicleService)
local GarageCars = require(script.Parent.Parent.Util.GarageCars)
local Notify = require(script.Parent.Parent.Util.Notify)

local STEP = 0.5
local PAPER = Color3.fromRGB(255, 214, 92)

type Tag = { gui: BillboardGui, note: TextLabel, prompt: ProximityPrompt, bringer: Player }

local PriceTagService = {}

local tags: { [Model]: Tag } = {}
local since: { [Model]: number } = {}
local kept: { [Model]: boolean } = {}

-- Who brought the car, while it is nobody's and they are here.
local function bringerOf(model: Model, spec: Vehicles.VehicleSpec): Player?
	local id = model:GetAttribute("LastDriver")
	local player = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
	if player == nil or player:GetAttribute("Police") == true or model:GetAttribute("Sold") == true then
		return nil
	end
	return if Garage.kind(GarageCars.read(model, spec), player.UserId) == "stolen" then player else nil
end

-- The car stands where cars are claimed. The second value: in a silver garage.
local function parked(model: Model): (boolean, boolean)
	local root = model.PrimaryPart
	if root == nil then
		return false, false
	end
	local silver = GarageCars.bayAt("SilverGarage", root.Position) ~= nil
	return silver or GarageCars.bayAt("ModShop", root.Position) ~= nil, silver
end

local function remove(model: Model)
	local tag = tags[model]
	tags[model] = nil
	if tag then
		tag.gui:Destroy()
		tag.prompt:Destroy()
	end
end

local function claim(player: Player, model: Model, spec: Vehicles.VehicleSpec)
	local tag = tags[model]
	if tag == nil or not GarageCars.mayUse(player, model) or model:GetAttribute("InShop") ~= nil then
		return
	end
	if bringerOf(model, spec) ~= tag.bringer or not parked(model) then
		return
	end
	if player ~= tag.bringer and not GarageCars.sameCrew(player, tag.bringer) then
		Notify.send(player, "Whoever brought it can claim it", "bad")
		return
	end
	if model:GetAttribute("Tracker") == true then
		Notify.send(player, "Not with a tracker in it. A Torque Bros garage takes it out.", "bad")
		return
	end
	local ok, why = GarageService:Register(player, model)
	if ok then
		remove(model)
		kept[model] = nil
	end
	Notify.send(
		player,
		if ok then `The {spec.displayName} is yours. It's in your phone's Garage.` else (why or "Can't do that"),
		if ok then "good" else "bad"
	)
end

local function label(parent: Instance, text: string, y: number, h: number, font: Enum.Font, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromScale(0.06, y)
	l.Size = UDim2.fromScale(0.88, h)
	l.Font = font
	l.TextScaled = true
	l.TextColor3 = color
	l.Text = text
	l.Parent = parent
	return l
end

local function put(model: Model, spec: Vehicles.VehicleSpec, bringer: Player)
	local price = CarMods.registerPrice(spec)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PriceTag"
	gui.Size = UDim2.fromScale(5, 2.3)
	gui.StudsOffsetWorldSpace = Vector3.new(0, spec.size.Y / 2 + 1.5, 0)
	gui.MaxDistance = Config.tagRange
	gui.LightInfluence = 0
	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = PAPER
	card.BorderSizePixel = 0
	card.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.14, 0)
	corner.Parent = card
	local ink = Color3.fromRGB(34, 28, 16)
	label(card, spec.displayName, 0.06, 0.24, Enum.Font.GothamBold, ink)
	label(card, commas(`${price}`), 0.28, 0.46, Enum.Font.GothamBlack, ink)
	local note = label(card, "", 0.74, 0.2, Enum.Font.GothamMedium, ink)
	gui.Parent = model.PrimaryPart
	local prompt = GarageCars.prompt(model, commas(`Claim for ${price}`), spec.displayName, bringer.UserId, true)
	prompt.MaxActivationDistance = Config.claimRange
	prompt.Triggered:Connect(function(player: Player)
		claim(player, model, spec)
	end)
	tags[model] = { gui = gui, note = note, prompt = prompt, bringer = bringer }
end

local function step(model: Model, now: number)
	local spec = GarageCars.spec(model)
	local root = model.PrimaryPart
	if spec == nil or root == nil then
		return
	end
	local here, silver = parked(model)
	local bringer = if here then bringerOf(model, spec) else nil
	-- Kept for whoever brought it, and an ordinary stolen car again once it leaves or they do.
	if silver and bringer and not kept[model] then
		kept[model] = true
		VehicleService:MarkOwned(model)
	elseif kept[model] and not (silver and bringer) then
		kept[model] = nil
		if model:GetAttribute("OwnerUserId") == nil then
			VehicleService:MarkStolen(model)
		end
	end
	if bringer == nil or GarageCars.speed(root) > Config.stop then
		since[model] = nil
		remove(model)
		return
	end
	if model:GetAttribute("InShop") ~= nil then
		remove(model) -- the garage's own screen has the price
		return
	end
	since[model] = since[model] or now
	if now - since[model] < Config.stand then
		return
	end
	local old = tags[model]
	if old == nil or old.bringer ~= bringer then
		remove(model)
		put(model, spec, bringer)
	end
	tags[model].note.Text = if model:GetAttribute("Tracker") == true then "tracker still in it" else "make it yours"
end

function PriceTagService:Start()
	task.spawn(function()
		while true do
			task.wait(STEP)
			local now = os.clock()
			local there: { [Model]: boolean } = {}
			for _, model in VehicleService:GetCars() do
				there[model] = true
				step(model, now)
			end
			for _, list in { tags :: any, since :: any, kept :: any } do
				for model in table.clone(list) do
					if not there[model] then
						list[model] = nil -- gone, and its tag with it
					end
				end
			end
		end
	end)
end

return PriceTagService
