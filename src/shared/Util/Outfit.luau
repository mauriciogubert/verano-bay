--!strict
-- Outfit: dresses an R6 body from Config.Wardrobe (clothes, faces, hair and accessories off the Roblox Marketplace). The
-- same seed always gives the same person. Used by the server (pedestrians, clerks, police, players) and by
-- AmbientCrowdController.
--   Outfit.dress(rig, seed, role?)   the whole look of somebody in that role
--   Outfit.head(rig, seed)           face and hair only (they keep their colors)
--   Outfit.wear(rig, look)           an exact look: skin color and one Wardrobe key per kind
--   Outfit.hold(rig, name?)          "Phone" | "Cup" | "Bag" in the right hand, nil empties it

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Wardrobe = require(ReplicatedStorage.Shared.Config.Wardrobe)

export type Look = {
	skin: string?, -- hex
	Shirt: string?,
	Pants: string?,
	Face: string?,
	Hair: string?,
	Hat: string?,
	Glasses: string?,
	Beard: string?,
	Back: string?,
}

local Outfit = {}

-- hers: what the long-haired half wears instead, when it is given. Chances: hat, glasses, back, beard.
type Role = {
	shirts: string,
	pants: string,
	hers: string?,
	herPants: string?,
	hats: string?,
	hat: number?,
	glasses: number?,
	back: number?,
}

local LIMBS = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local SKIN = { "#ffe0c4", "#f3c9a0", "#e0ac7c", "#c68c5f", "#a06c44", "#7d5233", "#5c3c28" }
local CLOTH = { "#e2453a", "#2f6fd0", "#ffd23e", "#2f9e6b", "#23262e", "#f3f0e8", "#8a55d8", "#ff8a3c" }
local HIS_FACE =
	"smile chill checkit err freckles knowitall joyous joyful friendly shiny smirk man smile chill tango holdit frown"
local HER_FACE = "woman woman smile glee joyful freckles joyous friendly chill colon3 smirk woman"
local HATS = "cap capstripe capleather beanie beaniegrey beanieblue headphones headphonesblack flatcap bucket fedora"
local JEANS = "jeans jeansdark indigo jeansblack jeansworn jeanslight jeansmid jeansclassic"

local ROLES: { [string]: Role } = {
	street = {
		shirts = "whitetee bluetee navytee yellowtee greenpolo clubpolo rugby denim plaidblue teal guitar jersey moto redhoodie greyhoodie darkhoodie bluehoodie flannelred flannelbrown flannelgrey leather aviator leatheropen varsityred varsityblack varsityblue varsitygreen stripes sailor stripesblue tracknavy trackblack camel tank alohanavy",
		pants = `{JEANS} {JEANS} khaki tan beige sand sweats sweatsdark joggers cargo cargosand cargoblack cargogreen track trackstripe shortskhaki shortsnavy`,
		hers = "whitetee yellowtee denim teal greyhoodie bluehoodie flannelrose leatheropen varsityblue stripes stripesred sailor sweaterpink sweaterrose sweaterstripe blouse blousesoft sundress summerblue floralblue floralpink camel trackwhite tank",
		herPants = "jeans jeansdark jeanslight jeansblack whitejeans skirtdenim skirtdark skirtlight skirtblack skirtpleat skirtpink leggings leggingsgrey joggers shortsdenim beige whitepants",
		hats = HATS,
		hat = 0.2,
		glasses = 0.16,
		back = 0.12,
	},
	office = {
		shirts = "suitblack suitcharcoal suitred suitslate suitwine trench suitblack camel",
		pants = "slacks slacksgrey",
		hers = "blouse blousesoft suitcharcoal camel suitslate",
		herPants = "slacks skirtblack slacksgrey",
		glasses = 0.3,
	},
	beach = {
		shirts = "alohablue alohasun alohanavy alohasky alohaorange alohared alohapink alohagreen tank whitetee",
		pants = "shortsnavy shortsfloral shortskhaki shortsblue shortslime shortspink shortscream",
		hers = "sundress summerblue floralblue floralpink alohapink alohasky tank",
		herPants = "shortsdenim shortscream skirtlight shortspink shortsblue",
		hats = "straw sunhat beachhat bucket capstripe",
		hat = 0.4,
		glasses = 0.45,
	},
	worker = {
		shirts = "hivis hivislime hivisyellow hivisgrey",
		pants = "cargo jeansworn cargosand jeansdark",
		hats = "hardhat",
		hat = 1,
	},
	vendor = {
		shirts = "greenpolo limepolo clubpolo whitetee bluetee stripes",
		pants = "jeans khaki slacks jeansblack",
		hats = "cap capstripe",
		hat = 0.35,
	},
	cook = { shirts = "chef chefred cook", pants = "slacks slacksgrey jeansblack", hats = "chefhat", hat = 0.8 },
	farmer = {
		shirts = "flannelred flannelbrown flannelgrey plaidblue",
		pants = "jeansworn jeans cargo",
		hats = "cowboy straw cap",
		hat = 0.85,
	},
	guard = {
		shirts = "guardgrey guardblue guardwhite",
		pants = "slacks slacksgrey",
		hats = "cap",
		hat = 0.45,
		glasses = 0.3,
	},
	medic = { shirts = "medic", pants = "slacks" },
	inmate = { shirts = "inmate inmatelong", pants = "inmatepants" },
	police = { shirts = "officer sergeant", pants = "officerpants", hats = "policecap", hat = 0.6, glasses = 0.3 },
	swat = { shirts = "swat", pants = "swatpants" },
	club = {
		shirts = "leather leatheropen crimsontux whitetux suitwine alohasun alohanavy varsityblack moto trackblack",
		pants = "jeansblack slacks trackstripe jeansdark",
		hers = "tank leatheropen floralpink sweaterrose stripesred",
		herPants = "skirtblack skirtpleat leggings skirtpink skirtdark",
		hats = "headphones headphonesblack",
		hat = 0.1,
		glasses = 0.25,
	},
}

local split: { [string]: { string } } = {}
local function pick(rng: Random, list: string): string
	local words = split[list]
	if words == nil then
		words = string.split(list, " ")
		split[list] = words
	end
	return words[rng:NextInteger(1, #words)]
end

local HIS_HAIR, HER_HAIR = {}, {}
for _, item in Wardrobe.byKind.Hair do
	if item.key ~= "mohawk" and item.key ~= "pinkpony" and item.key ~= "manga" then
		table.insert(if item.long then HER_HAIR else HIS_HAIR, item.key)
	end
end

local function store(): Instance?
	return ReplicatedStorage:FindFirstChild("PedParts")
end

local function weld(rig: Model, part: BasePart, limb: string, at: CFrame)
	local to = rig:FindFirstChild(limb)
	if to == nil or not to:IsA("BasePart") then
		part:Destroy()
		return
	end
	local joint = Instance.new("Weld")
	joint.Part0 = to
	joint.Part1 = part
	joint.C0 = at
	joint.Parent = part
	part.CFrame = to.CFrame * at
	part:SetAttribute("Outfit", true)
	part.Parent = rig
end

-- A thing for the hand (Kit_People).
local function attach(rig: Model, limb: string, name: string, color: string?)
	local parts = store()
	local source = parts and parts:FindFirstChild(name)
	if source and source:IsA("MeshPart") then
		local part = source:Clone()
		if color and source:GetAttribute("Tint") == true then
			part.Color = Color3.fromHex(color)
		end
		weld(rig, part, limb, CFrame.new(source:GetAttribute("Offset") :: any))
	end
end

-- Puts one accessory from the wardrobe on.
function Outfit.put(rig: Model, key: string?)
	local parts = store()
	local source = parts and key and parts:FindFirstChild(`W_{key}`)
	if source and source:IsA("BasePart") then
		local part = source:Clone()
		part:SetAttribute("Kind", Wardrobe.byKey[key :: string].kind)
		weld(rig, part, source:GetAttribute("Limb") :: any, source:GetAttribute("At") :: any)
	end
end

local function undress(rig: Model)
	for _, child in rig:GetChildren() do
		if
			child:GetAttribute("Outfit") == true
			or child:IsA("Shirt")
			or child:IsA("Pants")
			or child:IsA("ShirtGraphic")
			or child:IsA("Accessory")
		then
			child:Destroy()
		end
	end
end

local function face(rig: Model, key: string?)
	local head = rig:FindFirstChild("Head")
	local item = key and Wardrobe.byKey[key]
	if head == nil or not item or item.template == nil then
		return
	end
	local decal = head:FindFirstChildOfClass("Decal")
	if decal == nil then
		decal = Instance.new("Decal")
		decal.Name = "face"
		decal.Face = Enum.NormalId.Front
		decal.Parent = head
	end
	(decal :: Decal).Texture = item.template
end

local function paint(rig: Model, skin: Color3)
	for _, name in LIMBS do
		local part = rig:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.Color = skin
		end
	end
	local colors = rig:FindFirstChildOfClass("BodyColors")
	if colors then
		colors.HeadColor3, colors.TorsoColor3 = skin, skin
		colors.LeftArmColor3, colors.RightArmColor3 = skin, skin
		colors.LeftLegColor3, colors.RightLegColor3 = skin, skin
	end
end

function Outfit.wear(rig: Model, look: Look)
	undress(rig)
	if look.skin then
		paint(rig, Color3.fromHex(look.skin))
	end
	local top, bottom = look.Shirt and Wardrobe.byKey[look.Shirt], look.Pants and Wardrobe.byKey[look.Pants]
	if top and top.template then
		local shirt = Instance.new("Shirt")
		shirt.ShirtTemplate = top.template
		shirt.Parent = rig
	end
	if bottom and bottom.template then
		local pants = Instance.new("Pants")
		pants.PantsTemplate = bottom.template
		pants.Parent = rig
	end
	face(rig, look.Face)
	for _, kind in { "Hair", "Hat", "Glasses", "Beard", "Back" } do
		Outfit.put(rig, (look :: any)[kind])
	end
end

-- Who a seed is, in a role.
function Outfit.look(seed: number, roleName: string?): Look
	local rng = Random.new(seed)
	local role = ROLES[roleName or "street"] or ROLES.street
	local her = rng:NextNumber() < 0.5
	local look: Look = {
		skin = SKIN[rng:NextInteger(1, #SKIN)],
		Shirt = pick(rng, if her and role.hers then role.hers else role.shirts),
		Pants = pick(rng, if her and role.herPants then role.herPants else role.pants),
		Face = pick(rng, if her then HER_FACE else HIS_FACE),
	}
	if role.hats and rng:NextNumber() < (role.hat or 0) then
		look.Hat = pick(rng, role.hats)
	end
	local small = look.Hat == "headphones" or look.Hat == "headphonesblack"
	if look.Hat == nil or small then
		local list = if her then HER_HAIR else HIS_HAIR
		if her or rng:NextNumber() < 0.93 then
			look.Hair = list[rng:NextInteger(1, #list)]
		end
	elseif her then
		look.Hair = pick(rng, "longbrown longblack straightblack") -- long and flat on top, so that a hat sits on it
	end
	if rng:NextNumber() < (role.glasses or 0) then
		look.Glasses =
			pick(rng, if roleName == "office" then "nerd thick catseye" else "shades sport retro nerd angular thick")
	end
	if not her and rng:NextNumber() < 0.13 then
		look.Beard = pick(rng, "beard beard beardblonde")
	end
	if rng:NextNumber() < (role.back or 0) then
		look.Back = pick(rng, "canvas hiker upcycled canvas guitarback")
	end
	return look
end

function Outfit.dress(rig: Model, seed: number, roleName: string?)
	Outfit.wear(rig, Outfit.look(seed, roleName))
end

function Outfit.head(rig: Model, seed: number)
	local look = Outfit.look(seed, nil)
	face(rig, look.Face)
	Outfit.put(rig, look.Hair)
	Outfit.put(rig, look.Beard)
end

function Outfit.hold(rig: Model, name: string?)
	for _, child in rig:GetChildren() do
		if child:IsA("MeshPart") and (child.Name == "Phone" or child.Name == "Cup" or child.Name == "Bag") then
			child:Destroy()
		end
	end
	if name then
		attach(rig, "Right Arm", name, CLOTH[math.random(1, #CLOTH)])
	end
end

return Outfit
