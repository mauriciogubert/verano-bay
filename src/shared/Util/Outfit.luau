--!strict
-- Outfit: dresses an R6 body from Config.Wardrobe (clothes, faces, hair and accessories off the Roblox Marketplace). The
-- same seed always gives the same person. Used by the server (pedestrians, clerks, police, players) and by
-- AmbientCrowdController.
--   Outfit.dress(rig, seed, role?)   the whole look of somebody in that role
--   Outfit.head(rig, seed)           face and hair only (they keep their colors)
--   Outfit.wear(rig, look)           an exact look: skin color and one Wardrobe key per kind
--   Outfit.own(rig)                  what it has on now is its own (a player's Roblox avatar); then
--   Outfit.over(rig, look)           wears a look over that: kinds left out show their own, Look.NONE shows nothing
--   Outfit.hold(rig, name?)          "Phone" | "Cup" | "Bag" in the right hand, nil empties it

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HairColors = require(ReplicatedStorage.Shared.Config.HairColors)
local Wardrobe = require(ReplicatedStorage.Shared.Config.Wardrobe)

export type Look = {
	skin: string?, -- hex
	tint: string?, -- hair and beard: hex, or HairColors.OWN
	Shirt: string?,
	Pants: string?,
	Face: string?,
	Hair: string?,
	Hat: string?,
	Glasses: string?,
	Beard: string?,
	Neck: string?,
	Shoulder: string?,
	Waist: string?,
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
	faces: string?, -- instead of the everyday ones
}

local LIMBS = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local SKIN = { "#ffe0c4", "#f3c9a0", "#e0ac7c", "#c68c5f", "#a06c44", "#7d5233", "#5c3c28" }
local CLOTH = { "#e2453a", "#2f6fd0", "#ffd23e", "#2f9e6b", "#23262e", "#f3f0e8", "#8a55d8", "#ff8a3c" }
local HIS_FACE =
	"smile chill checkit err freckles knowitall joyous joyful friendly shiny smirk man smile chill tango holdit frown"
local HER_FACE = "woman woman smile glee joyful freckles joyous friendly chill colon3 smirk woman"
-- Police, guards and prisoners: nobody there is having a good day.
local ANGRY = "amused amused gritted snarl sergeantface sergeantface roar err err"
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
	dealer = { shirts = "crimsontux whitetux suitwine", pants = "slacks" },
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
		glasses = 0.15,
		faces = ANGRY,
	},
	medic = { shirts = "medic", pants = "slacks" },
	inmate = { shirts = "inmate inmatelong", pants = "inmatepants", faces = ANGRY },
	police = {
		shirts = "officer sergeant",
		pants = "officerpants",
		hats = "policecap",
		hat = 0.6,
		glasses = 0.1,
		faces = ANGRY .. " agent",
	},
	swat = { shirts = "swat", pants = "swatpants", faces = ANGRY },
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
	if
		not item.more
		and not HairColors.twins[item.key]
		and item.key ~= "mohawk"
		and item.key ~= "pinkpony"
		and item.key ~= "manga"
	then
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

-- "#123": a Marketplace item somebody bought by its id. LookService leaves what it is made of in CustomWear.
local function custom(key: string?): Instance?
	local folder = ReplicatedStorage:FindFirstChild("CustomWear")
	return if key and folder and string.sub(key, 1, 1) == "#" then folder:FindFirstChild(key) else nil
end

-- The texture of a shirt, pants or face.
local function templateOf(key: string?): string?
	local own = custom(key)
	if own then
		return own:GetAttribute("Template") :: string?
	end
	local item = key and Wardrobe.byKey[key]
	return if item then item.template else nil
end

-- What an accessory is made of here, if it is here (yet).
local function sourceOf(key: string): BasePart?
	local parts = store()
	local own = custom(key)
	local source = if own then own:FindFirstChild("Piece") else parts and parts:FindFirstChild(`W_{key}`)
	return if source and source:IsA("BasePart") then source else nil
end

function Outfit.has(key: string): boolean
	return sourceOf(key) ~= nil
end

-- Hair without its paint, in one plain color.
function Outfit.dye(part: BasePart, tint: string)
	local mesh = part:FindFirstChildOfClass("SpecialMesh")
	if mesh then
		mesh.TextureId = ""
		mesh.VertexColor = Vector3.one
	elseif part:IsA("MeshPart") then
		part.TextureID = ""
	end
	local skin = part:FindFirstChildOfClass("SurfaceAppearance")
	if skin then
		skin:Destroy()
	end
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.fromHex(tint)
end

-- A copy of one accessory and its kind. Hair and beards are dyed.
function Outfit.piece(key: string, tint: string?): (BasePart?, string?)
	local source = sourceOf(key)
	if source == nil then
		return nil, nil
	end
	local own = custom(key)
	local kind: string = if own then own:GetAttribute("Kind") :: any else Wardrobe.byKey[key].kind
	local part = source:Clone()
	part:SetAttribute("Kind", kind)
	if (kind == "Hair" or kind == "Beard") and not (own and tint == HairColors.OWN) then
		Outfit.dye(part, if tint and tint ~= HairColors.OWN then tint else HairColors.DEFAULT)
	end
	return part, kind
end

-- Puts one accessory from the wardrobe on.
function Outfit.put(rig: Model, key: string?, tint: string?)
	local part = if key then Outfit.piece(key, tint) else nil
	if part then
		weld(rig, part, part:GetAttribute("Limb") :: any, part:GetAttribute("At") :: any)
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
	local template = templateOf(key)
	if head == nil or template == nil then
		return
	end
	local decal = head:FindFirstChildOfClass("Decal")
	if decal == nil then
		decal = Instance.new("Decal")
		decal.Name = "face"
		decal.Face = Enum.NormalId.Front
		decal.Parent = head
	end
	(decal :: Decal).Texture = template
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
	local top, bottom = templateOf(look.Shirt), templateOf(look.Pants)
	if top then
		local shirt = Instance.new("Shirt")
		shirt.ShirtTemplate = top
		shirt.Parent = rig
	end
	if bottom then
		local pants = Instance.new("Pants")
		pants.PantsTemplate = bottom
		pants.Parent = rig
	end
	face(rig, look.Face)
	for _, kind in { "Hair", "Hat", "Glasses", "Beard", "Neck", "Shoulder", "Waist", "Back" } do
		Outfit.put(rig, (look :: any)[kind], look.tint)
	end
end

-- A player is their own Roblox avatar, with things from the stores over it. What is their own stays on the body, only
-- covered (attribute Covered, which WornGear.refresh turns into something you can't see), so it can come back.
local OWN_KIND = {
	[Enum.AccessoryType.Hat] = "Hat",
	[Enum.AccessoryType.Hair] = "Hair",
	[Enum.AccessoryType.Face] = "Glasses",
	[Enum.AccessoryType.Neck] = "Neck",
	[Enum.AccessoryType.Front] = "Neck",
	[Enum.AccessoryType.Shoulder] = "Shoulder",
	[Enum.AccessoryType.Waist] = "Waist",
	[Enum.AccessoryType.Back] = "Back",
} :: { [Enum.AccessoryType]: string }

-- A shirt or pants for somebody who has none.
function Outfit.fill(rig: Model, look: Look)
	for _, kind in { "Shirt", "Pants" } do
		local template = templateOf((look :: any)[kind])
		if template and rig:FindFirstChildOfClass(kind) == nil then
			local made = Instance.new(kind :: any) :: any
			made[kind .. "Template"] = template
			made.Parent = rig
		end
	end
end

function Outfit.own(rig: Model)
	for _, child in rig:GetChildren() do
		if child:IsA("Shirt") then
			rig:SetAttribute("OwnShirt", child.ShirtTemplate)
		elseif child:IsA("Pants") then
			rig:SetAttribute("OwnPants", child.PantsTemplate)
		elseif child:IsA("ShirtGraphic") then
			rig:SetAttribute("OwnGraphic", child.Graphic)
		elseif child:GetAttribute("Outfit") == true then
			child:SetAttribute("Own", true)
		end
	end
	local head = rig:FindFirstChild("Head")
	local decal = head and head:FindFirstChildOfClass("Decal")
	rig:SetAttribute("OwnFace", if decal then decal.Texture else nil)
end

-- Puts a classic thing on, or takes it off for good when there is nothing to show.
local function classic(rig: Model, class: string, property: string, template: string?)
	local have = rig:FindFirstChildOfClass(class) :: any
	if template == nil or template == "" then
		if have then
			have:Destroy()
		end
		return
	end
	if have == nil then
		have = Instance.new(class :: any)
		have[property] = template
		have.Parent = rig
	elseif have[property] ~= template then
		have[property] = template
	end
end

function Outfit.over(rig: Model, look: Look)
	local over = look :: any
	for _, child in rig:GetChildren() do
		local own = child:GetAttribute("Own") == true
		if child:GetAttribute("Outfit") == true and not own then
			child:Destroy()
		elseif child:IsA("Accessory") or own then
			local kind = if child:IsA("Accessory") then OWN_KIND[child.AccessoryType] else child:GetAttribute("Kind")
			child:SetAttribute("Covered", if kind and over[kind] then true else nil)
		end
	end
	local function template(kind: string): string?
		return if over[kind] then templateOf(over[kind]) else rig:GetAttribute("Own" .. kind) :: string?
	end
	classic(rig, "Shirt", "ShirtTemplate", template("Shirt"))
	classic(rig, "Pants", "PantsTemplate", template("Pants"))
	classic(rig, "ShirtGraphic", "Graphic", if look.Shirt then nil else rig:GetAttribute("OwnGraphic") :: string?)
	local head = rig:FindFirstChild("Head")
	local decal = head and head:FindFirstChildOfClass("Decal")
	local texture = template("Face")
	if decal and texture then
		decal.Texture = texture
	end
	for _, kind in { "Hair", "Hat", "Glasses", "Beard", "Neck", "Shoulder", "Waist", "Back" } do
		Outfit.put(rig, over[kind], look.tint)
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
		Face = pick(rng, role.faces or if her then HER_FACE else HIS_FACE),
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
		look.Hair = pick(rng, "longbrown straightblack") -- long and flat on top, so that a hat sits on it
	end
	if look.Face ~= "agent" and rng:NextNumber() < (role.glasses or 0) then
		look.Glasses =
			pick(rng, if roleName == "office" then "nerd thick catseye" else "shades sport retro nerd angular thick")
	end
	if not her and rng:NextNumber() < 0.13 then
		look.Beard = pick(rng, "beard beard beardblonde")
	end
	if rng:NextNumber() < (role.back or 0) then
		look.Back = pick(rng, "canvas hiker upcycled canvas guitarback")
	end
	look.tint = HairColors.NATURAL[rng:NextInteger(1, #HairColors.NATURAL)]
	return look
end

function Outfit.dress(rig: Model, seed: number, roleName: string?)
	Outfit.wear(rig, Outfit.look(seed, roleName))
end

function Outfit.head(rig: Model, seed: number)
	local look = Outfit.look(seed, nil)
	face(rig, look.Face)
	Outfit.put(rig, look.Hair, look.tint)
	Outfit.put(rig, look.Beard, look.tint)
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
